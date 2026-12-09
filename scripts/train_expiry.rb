# frozen_string_literal: true

# Expires old TestFlight builds for release-train.rb expire. Specified in docs/specs/release-train (R8).

require_relative 'train_store'

# Which TestFlight builds may go, per platform, and expiring them. Only builds older than the App Store's build go:
# "We're doing this to clear out the builds that were leading up to the App Store release" (Stephen, 2026-12-09).
class TrainExpiry
  # The kept build: the newest one testers are on, or failing that the newest Apple approved. An approved build may
  # not be installable yet, so it never displaces one in testing (R8.1).
  KEPT_STATES = %w[IN_BETA_TESTING BETA_APPROVED].freeze
  # Processed builds kept just below the external one, to go back to (Stephen, 2026-12-09: "one build below it").
  KEEP_BELOW = 1
  # Builds queued with Beta App Review are never expired: "or that we're queuing up" (R8.2).
  QUEUED_STATES = %w[WAITING_FOR_BETA_REVIEW IN_BETA_REVIEW].freeze
  # An App Store version in one of these states is the one on sale (R8.2).
  ON_SALE_STATES = %w[READY_FOR_SALE READY_FOR_DISTRIBUTION].freeze

  def initialize(store)
    @store = store
  end

  # Per platform, the build kept for external testers, the builds kept below it, the App Store's build number (nil
  # when none is on sale) and the builds to expire, as
  # { 'IOS' => { kept: build, below: [build], on_sale: 218, expire: [build, ...] } }. Refuses when a platform has no
  # build external testers can install (R8.4).
  def plan
    TrainStore::PLATFORMS.to_h { |platform| [platform, platform_plan(platform)] }
  end

  def expire(plan)
    plan.each_value { |platform| platform.fetch(:expire).each { |build| @store.expire_build(build.fetch('id')) } }
  end

  def self.number(build)
    build.dig('attributes', 'version').to_i
  end

  private

  def platform_plan(platform)
    builds = @store.unexpired_builds(platform).select { |build| processed?(build) }
                   .sort_by { |build| -number(build) }
    states = builds.to_h { |build| [build.fetch('id'), @store.beta_states(build).fetch(:external)] }
    kept = kept_build(builds, states, platform)
    versions = @store.version_builds(platform)
    held = versions.map { |version| version.fetch(:number) }
    below = builds.select { |build| below?(build, kept, held) }.first(KEEP_BELOW)
    on_sale = on_sale_number(versions)
    keep = held + @store.group_build_numbers(platform) + [kept, *below, *builds.first(1)].map { |b| number(b) }
    expire = builds.select { |build| on_sale && number(build) < on_sale }
                   .reject { |build| keep.include?(number(build)) || QUEUED_STATES.include?(states[build['id']]) }
    { kept: kept, below: below, on_sale: on_sale, expire: expire }
  end

  def kept_build(builds, states, platform)
    kept = KEPT_STATES.lazy.filter_map { |state| builds.find { |build| states[build.fetch('id')] == state } }.first
    raise TrainError, "#{platform} has no build external testers can install, so nothing is expired" unless kept

    kept
  end

  # The one below never counts a build an App Store version holds: that one is kept anyway (Stephen, for Mapsmith).
  def below?(build, kept, held)
    number(build) < number(kept) && !held.include?(number(build))
  end

  def on_sale_number(versions)
    versions.select { |version| ON_SALE_STATES.include?(version.fetch(:state)) }
            .map { |version| version.fetch(:number) }.max
  end

  def number(build)
    self.class.number(build)
  end

  def processed?(build)
    build.dig('attributes', 'processingState') == 'VALID'
  end
end
