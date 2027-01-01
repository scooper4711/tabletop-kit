#!/usr/bin/env ruby
# frozen_string_literal: true

# Moves an App Store app along its release train: VERSION names the version being worked toward, every upload gets a
# testflight/<version>-<build> tag, and v<version> marks the build Apple accepted. Specified in
# docs/specs/release-train. Run it from the app's checkout; it never changes the working tree.
#
# Usage: release-train.rb status           where the version stands, in git and in App Store Connect
#        release-train.rb upload [note]    build in CI, deliver to the internal testers, tag the commit
#        release-train.rb beta [build]     promote an uploaded build to the Public beta group (default: the newest)
#        release-train.rb submit <build>   add both platforms at Apple's, cut release/<version> at the build, send both
#        release-train.rb release <build> [ios|mac] [--apply]  put the approved version on the App Store (R9)
#        release-train.rb accept           once it is released: tag v<version>, write the release, open the next version
#        release-train.rb expire [--apply] expire TestFlight builds older than the App Store's (R8)
#        release-train.rb expire <build>... [--apply]  expire the named builds, unless testers need them (R8.7)
# ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_FILE   the App Store Connect API key
# TRAIN_XCODE   upload: build with this Xcode version instead of the one CI's Macs test on (with a warning)
# TRAIN_OLD_KIT_PIN=1   upload, beta: go on although the app's workflow pins older kit scripts than its code uses

require 'date'
require_relative 'changelog'
require_relative 'train_acceptance'
require_relative 'train_expiry'
require_relative 'train_github'
require_relative 'train_kit_pin'
require_relative 'train_release'
require_relative 'train_repository'
require_relative 'train_store'
require_relative 'train_submission'

# One app's train. Each command is safe to run again after it stopped halfway.
class ReleaseTrain
  USAGE = 'usage: release-train.rb status | upload [note] | beta [build] | submit <build> | ' \
          'release <build> [ios|mac] [--apply] | accept | expire [build...] [--apply]'
  ARGUMENTS = { 'status' => 0..0, 'upload' => 0..1, 'beta' => 0..1, 'submit' => 1..1, 'release' => 1..3,
                'accept' => 0..0, 'expire' => (0..) }.freeze

  # xcode: another Xcode version for appstore.yml to build an upload with (its xcode input), or '' for the one CI's
  # Macs test on. kit_pin: what checks a workflow's kit pin before it starts.
  def initialize(repository:, github:, store:, log: ->(line) { puts line }, today: -> { Date.today }, xcode: '',
                 kit_pin: TrainKitPin.new(repository, log: log))
    @xcode = xcode
    @kit_pin = kit_pin
    @repository = repository
    @github = github
    @store = store
    @log = log
    @acceptance = TrainAcceptance.new(repository: repository, github: github, store: store, log: log, today: today)
    @submission = TrainSubmission.new(repository: repository, store: store, log: log)
    @release = TrainRelease.new(repository: repository, store: store, log: log)
  end

  def status
    @repository.fetch
    branch = @repository.train_branch
    version = @repository.version("origin/#{branch}")
    @log.call("Version #{version}: #{position(version, branch)}")
    TrainStore::PLATFORMS.each { |platform| @log.call(platform_status(version, platform)) }
    uploads = TrainStore::PLATFORMS.flat_map { |platform| @store.build_numbers(version, platform) }.uniq.sort
    untagged = uploads - @repository.tagged_builds(version)
    @log.call("Uploads without a tag: #{untagged.join(', ')}") if untagged.any?
  end

  def upload(note = '')
    @repository.fetch
    branch = @repository.train_branch
    commit = @repository.commit("origin/#{branch}")
    refuse_closed(@repository.version(commit))
    # A build that is already at Apple's is only tagged: this is the second run after a failed tag.
    commit = build_in_ci(branch, commit, note) unless uploaded?(@repository.build_number(commit))
    tag_upload(commit)
  end

  def beta(build = '')
    @repository.fetch
    build = newest_tagged_build if build.empty?
    @repository.version_of_build(build)
    @kit_pin.check('origin/main', 'public-beta.yml')
    @github.watch(@github.dispatch('public-beta.yml', 'main', build: build))
  end

  # Prints what would go; with --apply, expires it. Nothing is expired unless every platform keeps a build (R8).
  # Named builds go instead of the old ones, unless testers need them (R8.7).
  def expire(*arguments)
    apply = arguments.include?('--apply')
    numbers = arguments - ['--apply']
    raise TrainError, USAGE unless numbers.all? { |number| number.match?(/\A\d+\z/) }

    expiry = TrainExpiry.new(@store)
    plan = numbers.empty? ? expiry.plan : expiry.named_plan(numbers.map(&:to_i))
    expiry.expire(plan) if apply
    plan.each { |platform, builds| @log.call(expiry_line(platform, builds, !apply)) }
  end

  def submit(build)
    @repository.fetch
    version = @repository.version_of_build(build)
    refuse_closed(version)
    @submission.submit(version, build, @repository.commit("refs/tags/testflight/#{version}-#{build}"))
  end

  # Prints what would be released; with --apply, releases it and prints the status. Without a platform, both go.
  def release(build, *options)
    named = options - ['--apply']
    platforms = named.empty? ? TrainStore::PLATFORMS : [TrainRelease::PLATFORM_NAMES[named.first]]
    understood = build.match?(/\A\d+\z/) && options.uniq == options && named.length <= 1 && platforms.all?
    raise TrainError, USAGE unless understood

    @repository.fetch
    plan = @release.plan(build, platforms)
    return @release.describe(plan) unless options.include?('--apply')

    @release.release(plan)
    status
  end

  def accept
    @acceptance.accept
  end

  # Runs one command line, in the checkout the command was started from.
  def self.run(arguments)
    command, *rest = arguments
    raise TrainError, USAGE unless ARGUMENTS[command]&.cover?(rest.length)

    shell = Shell.new
    repository = TrainRepository.new(shell)
    client = AppStoreConnectClient.new(key_id: ENV.fetch('ASC_KEY_ID'), issuer_id: ENV.fetch('ASC_ISSUER_ID'),
                                       key_file: ENV.fetch('ASC_KEY_FILE'))
    new(repository: repository, github: TrainGitHub.new(shell), store: TrainStore.new(client, repository.bundle_id),
        xcode: ENV.fetch('TRAIN_XCODE', ''),
        kit_pin: TrainKitPin.new(repository, allow_older: ENV[TrainKitPin::OVERRIDE] == '1'))
      .public_send(command, *rest)
  end

  private

  def position(version, branch)
    return "closed, v#{version} is accepted; raise VERSION to open the next" if @repository.tag?("v#{version}")

    branch == 'main' ? 'open on main' : "in review on #{branch}; main may not upload"
  end

  def platform_status(version, platform)
    beta = @store.testflight_state(version, platform)
    store = @store.store_state(version, platform)
    testflight = "build #{beta.fetch(:build)}, internal #{beta.fetch(:internal)}, external #{beta.fetch(:external)}"
    testflight = 'no build' if beta.fetch(:build).empty?
    attached = store.fetch(:build).empty? ? 'no build' : "build #{store.fetch(:build)}"
    "#{platform}: TestFlight #{testflight}; App Store #{store.fetch(:state)}, #{attached}"
  end

  def expiry_line(platform, builds, dry_run)
    return named_expiry_line(platform, builds.fetch(:named), dry_run) if builds.key?(:named)

    numbers = builds.fetch(:expire).map { |build| TrainExpiry.number(build) }.sort
    kept = "#{platform}: keeps build #{TrainExpiry.number(builds.fetch(:kept))} for external testers"
    below = builds.fetch(:below).map { |build| TrainExpiry.number(build) }
    kept += " and #{below.join(', ')} below it" unless below.empty?
    on_sale = builds.fetch(:on_sale)
    return "#{kept}; nothing expired, since no build is on the App Store" unless on_sale
    return "#{kept}; nothing older than the App Store build #{on_sale} to expire" if numbers.empty?

    expired = "#{dry_run ? 'would expire' : 'expired'} #{numbers.join(', ')}"
    "#{kept}; #{expired}, older than the App Store build #{on_sale}#{dry_run ? ' (run with --apply)' : ''}"
  end

  def named_expiry_line(platform, builds, dry_run)
    numbers = builds.map { |build| TrainExpiry.number(build) }.sort.join(', ')
    return "#{platform}: has none of those builds" if builds.empty?

    dry_run ? "#{platform}: would expire #{numbers} (run with --apply)" : "#{platform}: expired #{numbers}"
  end

  def refuse_closed(version)
    return unless @repository.tag?("v#{version}")

    raise TrainError, "version #{version} is closed: v#{version} marks the accepted build, so raise VERSION first"
  end

  # Whether Apple has the build. One that only some platforms have is neither tagged nor built again: Apple refuses a
  # build number it already has.
  def uploaded?(build)
    present = @store.platforms_with_build(build)
    missing = TrainStore::PLATFORMS - present
    return present.any? if present.empty? || missing.empty?

    raise TrainError, "Apple has build #{build} for #{present.join(', ')}, but not for #{missing.join(', ')}. " \
                      'If its run is still going or has just ended, try again when it is done. Otherwise the upload ' \
                      "stopped halfway: the next one needs a new build number, so a new commit on the train's branch"
  end

  # Starts appstore.yml on the branch and gives the commit it built.
  def build_in_ci(branch, commit, note)
    note = Changelog.new(@repository.file(commit, 'CHANGELOG.md')).note if note.empty?
    raise TrainError, 'CHANGELOG.md has nothing under Unreleased; pass a What to Test note' if note.empty?
    raise TrainError, 'the What to Test note is over 4,000 characters' if note.length > Changelog::NOTE_LIMIT

    @kit_pin.check(commit, 'appstore.yml')
    inputs = { upload: true, internal_testers: true, notes: note }
    inputs[:xcode] = @xcode unless @xcode.empty? # only then: an app without the input would refuse it
    run = @github.dispatch('appstore.yml', branch, inputs)
    @github.watch(run)
    @repository.fetch
    @github.run_commit(run)
  end

  def tag_upload(commit)
    version = @repository.version(commit)
    build = @repository.build_number(commit)
    @repository.tag("testflight/#{version}-#{build}", commit, "TestFlight build #{build} of #{version}")
    @log.call("testflight/#{version}-#{build} marks #{commit[0, 7]}")
  end

  def newest_tagged_build
    version = @repository.version("origin/#{@repository.train_branch}")
    builds = @repository.tagged_builds(version)
    raise TrainError, "version #{version} has no uploaded build yet" if builds.empty?

    builds.last.to_s
  end
end

if $PROGRAM_NAME == __FILE__
  begin
    ReleaseTrain.run(ARGV)
  rescue TrainError, ChangelogError, AppStoreConnectError, KeyError, SystemCallError => e
    warn "release-train: #{e.message}"
    exit 1
  end
end
