# frozen_string_literal: true

# What release-train.rb and public-beta.rb read from, and change in, an app's App Store Connect record.
# Specified in docs/specs/release-train.

require_relative 'app_store_connect_client'

class StoreError < AppStoreConnectError; end

# One app in App Store Connect: its builds, its App Store versions and its submissions to App Review.
class TrainStore
  PLATFORMS = %w[IOS MAC_OS].freeze
  EDITABLE = %w[PREPARE_FOR_SUBMISSION DEVELOPER_REJECTED REJECTED METADATA_REJECTED INVALID_BINARY].freeze
  ADDED = 'READY_FOR_REVIEW' # in a submission that isn't sent yet
  WAITING = 'PENDING_DEVELOPER_RELEASE' # approved by Apple, and for us to release
  # Released: on sale, or Apple is putting it there.
  RELEASED = %w[PROCESSING_FOR_DISTRIBUTION READY_FOR_DISTRIBUTION READY_FOR_SALE].freeze
  IN_REVIEW = %w[WAITING_FOR_REVIEW IN_REVIEW UNRESOLVED_ISSUES].freeze
  RELEASE_PATH = '/v1/appStoreVersionReleaseRequests'
  READY_POLLS = 10
  READY_POLL_SECONDS = 15

  attr_reader :bundle_id

  def initialize(client, bundle_id, sleeper: ->(seconds) { sleep seconds })
    @client = client
    @bundle_id = bundle_id
    @sleeper = sleeper
  end

  def app_id
    @app_id ||= begin
      apps = @client.get('/v1/apps', 'filter[bundleId]' => @bundle_id, 'limit' => 200)
      app = apps.find { |candidate| candidate.dig('attributes', 'bundleId') == @bundle_id }
      app&.fetch('id') || raise(StoreError, "App Store Connect has no app #{@bundle_id}")
    end
  end

  # The platforms that have a build with this number.
  def platforms_with_build(number)
    PLATFORMS.select { |platform| find_builds(platform, 'filter[version]' => number.to_s).any? }
  end

  # A platform's processed build with this number. Stops when there is none, or Apple hasn't finished with it.
  def processed_build(number, platform)
    build = find_builds(platform, 'filter[version]' => number.to_s).first
    raise StoreError, "#{platform} has no build #{number}" unless build

    state = build.dig('attributes', 'processingState')
    raise StoreError, "#{platform} build #{number} is #{state}, not processed" unless state == 'VALID'

    build
  end

  # A platform's build numbers for a version, newest upload first.
  def build_numbers(version, platform)
    uploads(version, platform).map { |build| build.dig('attributes', 'version').to_i }
  end

  def marketing_version(build)
    @client.get("/v1/builds/#{build.fetch('id')}/preReleaseVersion").dig('attributes', 'version')
  end

  # The TestFlight states of a platform's newest upload of a version, as { build:, internal:, external: }. Without
  # an upload, the build is empty.
  def testflight_state(version, platform)
    newest = uploads(version, platform).first
    return { build: '', internal: 'NONE', external: 'NONE' } unless newest

    beta_states(newest).merge(build: newest.dig('attributes', 'version'))
  end

  # A build's TestFlight states, as { internal:, external: }.
  def beta_states(build)
    detail = @client.get("/v1/builds/#{build.fetch('id')}/buildBetaDetail").fetch('attributes')
    { internal: detail['internalBuildState'], external: detail['externalBuildState'] }
  end

  # A platform's App Store record of a version, as { state:, build:, id: }. Without a record, the state is NONE.
  def store_state(version, platform)
    record = @client.get("/v1/apps/#{app_id}/appStoreVersions", 'filter[versionString]' => version,
                                                                'filter[platform]' => platform, 'limit' => 1).first
    return { state: 'NONE', build: '', id: '' } unless record

    build = @client.get("/v1/appStoreVersions/#{record.fetch('id')}/build")
    { state: TrainStore.state(record), build: build ? build.dig('attributes', 'version').to_s : '',
      id: record.fetch('id') }
  end

  # The build number the version was released with. Stops unless both platforms are released with the same build, and
  # names each that isn't.
  def released_build(version)
    records = PLATFORMS.to_h { |platform| [platform, store_state(version, platform)] }
    missing = records.reject { |_platform, record| RELEASED.include?(record.fetch(:state)) }
    raise StoreError, unreleased(version, missing) if missing.any?

    builds = records.values.map { |record| record.fetch(:build) }.uniq
    raise StoreError, "the platforms were released with builds #{builds.join(' and ')}" if builds.length > 1

    builds.first
  end

  # What sending the build to App Review needs, per platform. Stops unless both platforms can go; changes nothing.
  def submission_plans(version, number)
    PLATFORMS.map { |platform| submission_plan(version, number, platform) }
  end

  # Puts the build on the version and sets its release by hand. A version that an earlier try added has both already.
  def attach(plan)
    return if plan.fetch(:added)

    @client.patch("/v1/appStoreVersions/#{plan.fetch(:record_id)}", data: {
                    type: 'appStoreVersions', id: plan.fetch(:record_id),
                    attributes: { versionString: plan.fetch(:version), releaseType: 'MANUAL' },
                    relationships: { build: { data: { type: 'builds', id: plan.fetch(:build_id) } } }
                  })
  end

  # Puts the version into the platform's unsent submission and gives the submission's id. Apple checks the version
  # here, and refuses it when something is missing.
  def add_to_review(plan)
    submission_id = draft_submission(plan.fetch(:platform))
    add_version(submission_id, plan.fetch(:record_id))
    submission_id
  end

  # App Store Connect takes a moment to accept the item. After the wait, sending says what is wrong, if anything.
  def wait_until_ready(plan)
    READY_POLLS.times do
      return if TrainStore.state(@client.get("/v1/appStoreVersions/#{plan.fetch(:record_id)}")) == ADDED

      @sleeper.call(READY_POLL_SECONDS)
    end
  end

  def send_to_review(submission_id)
    @client.patch("/v1/reviewSubmissions/#{submission_id}", data: {
                    type: 'reviewSubmissions', id: submission_id, attributes: { submitted: true }
                  })
  end

  # Releases an approved version to the App Store; it can't be undone.
  def release_version(record_id)
    @client.post(RELEASE_PATH, data: {
                   type: 'appStoreVersionReleaseRequests',
                   relationships: { appStoreVersion: { data: { type: 'appStoreVersions', id: record_id } } }
                 })
  end

  # The platform's TestFlight builds that haven't expired (at most 200, newest uploads first).
  def unexpired_builds(platform)
    find_builds(platform, 'filter[expired]' => 'false', 'sort' => '-uploadedDate')
  end

  # The builds that the app's App Store versions hold on the platform, in any state, as [{ number:, state: }].
  def version_builds(platform)
    records = @client.get("/v1/apps/#{app_id}/appStoreVersions", 'filter[platform]' => platform, 'limit' => 200)
    records.filter_map do |record|
      number = @client.get("/v1/appStoreVersions/#{record.fetch('id')}/build")&.dig('attributes', 'version')
      number && { number: number.to_i, state: TrainStore.state(record) }
    end
  end

  # The build numbers of the newest unexpired build each of the app's beta groups, internal and external, has on the
  # platform. A group that gets every build has none of its own: the newest build is what it has.
  def group_build_numbers(platform)
    groups = @client.get("/v1/apps/#{app_id}/betaGroups", 'limit' => 200)
    groups.filter_map do |group|
      newest = find_builds(platform, 'filter[betaGroups]' => group.fetch('id'), 'filter[expired]' => 'false',
                                     'sort' => '-uploadedDate', 'limit' => 1).first
      newest&.dig('attributes', 'version')&.to_i
    end
  end

  # Ends a build's TestFlight testing; it can't be undone.
  def expire_build(build_id)
    @client.patch("/v1/builds/#{build_id}", data: { type: 'builds', id: build_id, attributes: { expired: true } })
  end

  def self.state(version_record)
    version_record.dig('attributes', 'appVersionState') || version_record.dig('attributes', 'appStoreState')
  end

  private

  # Why a version can't be closed yet, per platform, and what to do about one that only waits for its release.
  def unreleased(version, records)
    lines = records.map { |platform, record| "#{platform} #{version} is #{record.fetch(:state)}, which is not released" }
    waiting = records.values.any? { |record| record.fetch(:state) == WAITING }
    lines << 'Release it first, with the release command or in App Store Connect, then run accept again' if waiting
    lines.join("\n")
  end

  def uploads(version, platform)
    find_builds(platform, 'filter[preReleaseVersion.version]' => version, 'sort' => '-uploadedDate')
  end

  def find_builds(platform, filters)
    @client.get('/v1/builds', { 'filter[app]' => app_id, 'filter[preReleaseVersion.platform]' => platform,
                                'limit' => 200 }.merge(filters))
  end

  def submissions(platform, states)
    @client.get("/v1/apps/#{app_id}/reviewSubmissions", 'filter[platform]' => platform,
                                                        'filter[state]' => states.join(','))
  end

  def submission_plan(version, number, platform)
    build = processed_build(number, platform)
    uploaded_as = marketing_version(build)
    raise StoreError, "#{platform} build #{number} is of version #{uploaded_as}" if uploaded_as != version

    open = submissions(platform, IN_REVIEW).first
    raise StoreError, "#{platform} already has a submission that is #{open.dig('attributes', 'state')}" if open

    record = editable_record(platform)
    added = TrainStore.state(record) == ADDED
    refuse_other_contents(record, version, number, platform) if added
    { platform: platform, version: version, build_id: build.fetch('id'), record_id: record.fetch('id'), added: added }
  end

  # The App Store version that can still be changed, or that an earlier try added to a submission it didn't send. The
  # store listing push makes it and names it.
  def editable_record(platform)
    records = @client.get("/v1/apps/#{app_id}/appStoreVersions",
                          'filter[platform]' => platform, 'filter[appVersionState]' => [*EDITABLE, ADDED].join(','))
    records.first || raise(StoreError, "#{platform} has no version being prepared; push the listing first")
  end

  # Whether Apple lets a version change while it is in a submission isn't known, so an added one has to be right.
  def refuse_other_contents(record, version, number, platform)
    attached = @client.get("/v1/appStoreVersions/#{record.fetch('id')}/build")&.dig('attributes', 'version')
    found = [record.dig('attributes', 'versionString'), attached, record.dig('attributes', 'releaseType')]
    return if found == [version, number.to_s, 'MANUAL']

    raise StoreError, "#{platform} has an unsent submission with version #{found[0]}, build #{found[1] || 'none'}, " \
                      "release #{found[2]}, not #{version}, build #{number}, release MANUAL; take the version out of " \
                      'it in App Store Connect (the app > App Review > the draft submission) and run submit again'
  end

  # An app has one unsent submission per platform at most: an earlier try's is used again.
  def draft_submission(platform)
    draft = submissions(platform, [ADDED]).first
    return draft.fetch('id') if draft

    @client.post('/v1/reviewSubmissions', data: {
                   type: 'reviewSubmissions', attributes: { platform: platform },
                   relationships: { app: { data: { type: 'apps', id: app_id } } }
                 }).dig('data', 'id')
  end

  def add_version(submission_id, record_id)
    items = @client.get("/v1/reviewSubmissions/#{submission_id}/items", 'include' => 'appStoreVersion')
    versions = items.map { |item| item.dig('relationships', 'appStoreVersion', 'data', 'id') }
    return if versions == [record_id]
    raise StoreError, 'the unsent submission holds something else; clear it in App Store Connect' unless items.empty?

    @client.post('/v1/reviewSubmissionItems', data: {
                   type: 'reviewSubmissionItems',
                   relationships: { reviewSubmission: { data: { type: 'reviewSubmissions', id: submission_id } },
                                    appStoreVersion: { data: { type: 'appStoreVersions', id: record_id } } }
                 })
  end
end
