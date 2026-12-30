# frozen_string_literal: true

# What `release-train.rb release` does with a version that Apple approved and that waits for its release. Specified in
# docs/specs/release-train (R9).

require_relative 'train_repository'
require_relative 'train_store'

# Releases the version under review to the App Store, on both platforms or on the one named. Apple can't take a release
# back, so every check comes before the first request, and a request whose answer is unclear is never sent again.
class TrainRelease
  PLATFORM_NAMES = { 'ios' => 'IOS', 'mac' => 'MAC_OS' }.freeze
  WAITING = 'PENDING_DEVELOPER_RELEASE'
  # A platform in one of these states has been released already: it is on sale, or Apple is putting it there.
  RELEASED = %w[PROCESSING_FOR_DISTRIBUTION READY_FOR_DISTRIBUTION READY_FOR_SALE].freeze

  def initialize(repository:, store:, log:)
    @repository = repository
    @store = store
    @log = log
  end

  # What a release of the build would do, per platform, as [{ platform:, version:, build:, state:, id: }]. Stops unless
  # every platform asked for waits for its release, or has been released, with exactly this build. Changes nothing.
  def plan(build, platforms)
    version = version_under_review(build)
    platforms.map do |platform|
      record = @store.store_state(version, platform)
      refuse_other_build(record, version, build, platform)
      refuse_other_state(record, version, platform)
      record.merge(platform: platform, version: version)
    end
  end

  def describe(plan)
    plan.each do |entry|
      next @log.call("#{line(entry)}; already released, so it is skipped") unless waiting?(entry)

      @log.call("#{line(entry)}; would send POST #{TrainStore::RELEASE_PATH} for appStoreVersions " \
                "#{entry.fetch(:id)} (run with --apply; it can't be undone)")
    end
  end

  # Sends the releases, one platform after the other. Stops at the first that Apple doesn't confirm.
  def release(plan)
    plan.reject { |entry| waiting?(entry) }.each { |entry| @log.call("#{line(entry)}; already released, skipped") }
    waiting = plan.select { |entry| waiting?(entry) }
    waiting.each_with_index do |entry, index|
      send_release(entry, waiting.drop(index + 1))
      @log.call("#{name(entry)}: Apple took the release")
    end
  end

  private

  # The version comes from the release branch, not from the build: only what is under review can be released.
  def version_under_review(build)
    branch = @repository.release_branches.first
    raise TrainError, 'no version is under review: origin has no release/<version> branch' unless branch

    version = branch.delete_prefix('release/')
    built_as = @repository.version_of_build(build)
    raise TrainError, "build #{build} is of version #{built_as}, but #{branch} is under review" if built_as != version
    return version if @repository.ancestor?("refs/tags/testflight/#{version}-#{build}", "origin/#{branch}")

    raise TrainError, "build #{build} isn't on #{branch}, which is under review"
  end

  def refuse_other_build(record, version, build, platform)
    return if record.fetch(:build) == build

    attached = record.fetch(:build).empty? ? 'no build' : "build #{record.fetch(:build)}"
    raise TrainError, "#{platform} #{version} is #{record.fetch(:state)} with #{attached}, not build #{build}, " \
                      'so nothing is released'
  end

  def refuse_other_state(record, version, platform)
    state = record.fetch(:state)
    return if state == WAITING || RELEASED.include?(state)

    raise TrainError, "#{platform} #{version} is #{state}, not #{WAITING}, so nothing is released"
  end

  # Rescues every error, not only a refusal: after a lost connection the release may have been made.
  def send_release(entry, rest)
    @store.release_version(entry.fetch(:id))
  rescue StandardError => e
    unsent = rest.map { |other| "#{other.fetch(:platform)} wasn't sent." }
    raise TrainError, ["#{name(entry)}: #{e.message}", state_now(entry), *unsent].join("\n")
  end

  def state_now(entry)
    state = @store.store_state(entry.fetch(:version), entry.fetch(:platform)).fetch(:state)
    advice = state == WAITING ? 'It may lag behind: look with status before another try.' : "Don't send it again."
    "It wasn't sent again. App Store Connect now says #{state}. #{advice}"
  rescue StandardError => e
    "It wasn't sent again, and its state can't be read now (#{e.message}). Look with status before another try."
  end

  def waiting?(entry)
    entry.fetch(:state) == WAITING
  end

  def name(entry)
    "#{@store.bundle_id} #{entry.fetch(:platform)} #{entry.fetch(:version)} build #{entry.fetch(:build)}"
  end

  def line(entry)
    "#{name(entry)}: #{entry.fetch(:state)}"
  end
end
