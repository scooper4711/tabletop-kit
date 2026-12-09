# frozen_string_literal: true

# Expires old TestFlight builds for release-train.rb expire. Specified in docs/specs/release-train (R8).

require_relative 'train_store'

# Which TestFlight builds may go, per platform, and expiring them.
class TrainExpiry
  INSTALLABLE = %w[IN_BETA_TESTING BETA_APPROVED].freeze

  def initialize(store)
    @store = store
  end

  # Per platform, the build kept for external testers and the builds to expire, as
  # { 'IOS' => { kept: build, expire: [build, ...] } }. Refuses when a platform has no build they can install (R8.4).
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
                   .sort_by { |build| -self.class.number(build) }
    kept = builds.find { |build| INSTALLABLE.include?(@store.beta_states(build).fetch(:external)) }
    raise TrainError, "#{platform} has no build external testers can install, so nothing is expired" unless kept

    held = @store.attached_build_numbers(platform)
    older = builds.select { |build| self.class.number(build) < self.class.number(kept) }
    { kept: kept, expire: older.reject { |build| held.include?(self.class.number(build)) } }
  end

  def processed?(build)
    build.dig('attributes', 'processingState') == 'VALID'
  end
end
