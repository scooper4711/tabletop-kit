# frozen_string_literal: true

# Tests release-train.rb expire against a made-up App Store Connect (R8 in docs/specs/release-train).
# Usage: ruby scripts/test-train-expiry.rb

require 'minitest/autorun'
require_relative 'release-train'
require_relative 'train_test_support'

class TrainExpiryTest < Minitest::Test
  # Builds 10 to 15 on both platforms: 14 is the newest that external testers can install, 15 waits for review,
  # 11 is the App Store's build, 12 failed processing.
  def setup
    @external = Hash.new('NOT_APPLICABLE').merge(14 => 'IN_BETA_TESTING', 13 => 'BETA_APPROVED',
                                                 15 => 'WAITING_FOR_BETA_REVIEW')
    @processing = Hash.new('VALID').merge(12 => 'FAILED')
    @attached = { 'old' => '11', 'next' => nil }
    @on_sale_state = 'READY_FOR_SALE'
    @group_newest = nil
    @mac_numbers = (10..15).to_a
    @client = FakeStoreClient.new(answers)
    @lines = []
  end

  def answers
    StoreAnswers.app_answers.merge(
      '/v1/builds' => ->(params) { builds(params) },
      '/v1/apps/app/appStoreVersions' => ->(_params) { versions },
      '/v1/apps/app/betaGroups' => [{ 'id' => 'testers' }]
    )
  end

  def versions
    [{ 'id' => 'old', 'attributes' => { 'appStoreState' => @on_sale_state } },
     { 'id' => 'next', 'attributes' => { 'appStoreState' => 'PREPARE_FOR_SUBMISSION' } }]
  end

  def builds(params)
    platform = params.fetch('filter[preReleaseVersion.platform]')
    if params['filter[betaGroups]']
      # A group's newest counts only while testers can install it, so the query must leave expired builds out.
      return platform_builds(platform, params['filter[expired]'] == 'false' ? [@group_newest].compact : [])
    end

    platform_builds(platform, platform == 'MAC_OS' ? @mac_numbers : (10..15).to_a)
  end

  def platform_builds(platform, numbers)
    numbers.map do |number|
      { 'id' => "#{platform}-#{number}",
        'attributes' => { 'version' => number.to_s, 'processingState' => @processing[number] } }
    end
  end

  def train
    @client.answers.merge!(beta_details, version_builds)
    store = TrainStore.new(@client, 'io.example.App')
    ReleaseTrain.new(repository: nil, github: nil, store: store, log: ->(line) { @lines << line })
  end

  def beta_details
    %w[IOS MAC_OS].product((10..15).to_a).to_h do |platform, number|
      ["/v1/builds/#{platform}-#{number}/buildBetaDetail",
       { 'attributes' => { 'internalBuildState' => 'IN_BETA_TESTING', 'externalBuildState' => @external[number] } }]
    end
  end

  def version_builds
    @attached.to_h do |id, number|
      ["/v1/appStoreVersions/#{id}/build", number && { 'attributes' => { 'version' => number } }]
    end
  end

  def expired_paths
    @client.writes.select { |method, _path, body| method == :patch && body.dig(:data, :attributes, :expired) }
           .map { |_method, path, _body| path }
  end

  def test_a_dry_run_says_what_it_would_expire_and_changes_nothing
    train.expire
    assert_empty @client.writes
    kept = 'keeps build 14 for external testers and 13 below it; would expire 10, older than the App Store ' \
           'build 11 (run with --apply)'
    assert_equal ["IOS: #{kept}", "MAC_OS: #{kept}"], @lines
  end

  def test_apply_expires_the_older_builds_on_both_platforms
    train.expire('--apply')
    assert_equal %w[/v1/builds/IOS-10 /v1/builds/MAC_OS-10], expired_paths
    assert_equal 'IOS: keeps build 14 for external testers and 13 below it; expired 10, older than the App Store ' \
                 'build 11', @lines.first
  end

  def test_keeps_the_newer_build_waiting_for_review_and_the_store_build
    train.expire('--apply')
    refute(expired_paths.any? { |path| path.end_with?('-15', '-14', '-11', '-12') })
  end

  def test_refuses_on_both_platforms_when_one_has_nothing_external_testers_can_install
    @external = Hash.new('NOT_APPLICABLE').merge(15 => 'WAITING_FOR_BETA_REVIEW')
    error = assert_raises(TrainError) { train.expire('--apply') }
    assert_match(/IOS has no build external testers can install/, error.message)
    assert_empty @client.writes
  end

  def test_says_so_when_nothing_is_older_than_the_store_build
    @external = Hash.new('NOT_APPLICABLE').merge(10 => 'IN_BETA_TESTING')
    train.expire
    assert_equal 'IOS: keeps build 10 for external testers; nothing older than the App Store build 11 to expire',
                 @lines.first
  end

  def test_expires_nothing_without_a_build_on_the_app_store
    @on_sale_state = 'PENDING_DEVELOPER_RELEASE'
    train.expire('--apply')
    assert_empty @client.writes
    assert_equal 'IOS: keeps build 14 for external testers and 13 below it; nothing expired, since no build is ' \
                 'on the App Store', @lines.first
  end

  def test_an_approved_build_never_displaces_the_one_testers_are_on
    @external = Hash.new('NOT_APPLICABLE').merge(14 => 'BETA_APPROVED', 13 => 'IN_BETA_TESTING')
    train.expire('--apply')
    assert_empty expired_paths
    assert_equal 'IOS: keeps build 13 for external testers and 10 below it; nothing older than the App Store ' \
                 'build 11 to expire', @lines.first
  end

  def test_an_approved_build_is_kept_when_none_is_in_testing
    @external = Hash.new('NOT_APPLICABLE').merge(14 => 'BETA_APPROVED')
    train.expire
    assert_match(/keeps build 14 for external testers and 13 below it; would expire 10, /, @lines.first)
  end

  # Mapsmith on 2026-12-09: Public beta 238, store 218, and 210 kept as the one below.
  def test_the_one_below_skips_the_store_build
    @attached = { 'old' => '14', 'next' => nil }
    @external = Hash.new('NOT_APPLICABLE').merge(15 => 'IN_BETA_TESTING')
    train.expire('--apply')
    assert_equal %w[/v1/builds/IOS-11 /v1/builds/IOS-10 /v1/builds/MAC_OS-11 /v1/builds/MAC_OS-10], expired_paths
    assert_equal 'IOS: keeps build 15 for external testers and 13 below it; expired 10, 11, older than the App ' \
                 'Store build 14', @lines.first
  end

  def test_keeps_the_newest_build_of_every_tester_group
    @group_newest = 10
    train.expire('--apply')
    assert_empty @client.writes
  end

  def test_keeps_an_older_build_queued_for_review
    @external = @external.merge(10 => 'WAITING_FOR_BETA_REVIEW')
    train.expire('--apply')
    assert_empty @client.writes
  end

  def test_refuses_another_argument
    assert_raises(TrainError) { train.expire('--yes') }
    assert_empty @client.writes
  end

  # R8.7: builds Stephen names, whatever their age.

  def test_a_named_dry_run_says_what_it_would_expire_and_changes_nothing
    train.expire('13')
    assert_empty @client.writes
    assert_equal ['IOS: would expire 13 (run with --apply)', 'MAC_OS: would expire 13 (run with --apply)'], @lines
  end

  def test_apply_expires_a_named_build_newer_than_the_store_build
    train.expire('13', '--apply')
    assert_equal %w[/v1/builds/IOS-13 /v1/builds/MAC_OS-13], expired_paths
    assert_equal ['IOS: expired 13', 'MAC_OS: expired 13'], @lines
  end

  def test_apply_may_come_first_and_names_several_builds
    train.expire('--apply', '13', '10')
    assert_equal %w[/v1/builds/IOS-10 /v1/builds/IOS-13 /v1/builds/MAC_OS-10 /v1/builds/MAC_OS-13], expired_paths.sort
    assert_equal 'IOS: expired 10, 13', @lines.first
  end

  def test_a_named_build_only_one_platform_has
    @mac_numbers = (11..15).to_a
    train.expire('10', '--apply')
    assert_equal %w[/v1/builds/IOS-10], expired_paths
    assert_equal ['IOS: expired 10', 'MAC_OS: has none of those builds'], @lines
  end

  def test_refuses_the_build_external_testers_are_on
    assert_refused('14', /IOS build 14 is the one external testers are on/)
  end

  def test_refuses_a_build_waiting_for_review
    assert_refused('15', /IOS build 15 is WAITING_FOR_BETA_REVIEW/)
  end

  def test_refuses_the_newest_build
    @external = @external.merge(15 => 'NOT_APPLICABLE')
    assert_refused('15', /IOS build 15 is the newest build/)
  end

  def test_refuses_the_newest_build_of_a_tester_group
    @group_newest = 10
    assert_refused('10', /IOS build 10 is the newest build of a tester group/)
  end

  def test_refuses_a_build_an_app_store_version_holds
    assert_refused('11', /IOS build 11 is held by an App Store version/)
  end

  def test_refuses_a_build_that_was_not_processed
    assert_refused('12', /IOS build 12 is FAILED, not processed/)
  end

  def test_refuses_every_named_build_when_one_is_kept
    assert_refused(%w[10 14], /build 14 is the one external testers are on/)
  end

  def test_refuses_a_build_no_platform_has
    assert_refused('99', /no platform has an unexpired build 99/)
  end

  def test_a_named_build_still_needs_a_build_testers_can_install
    @external = Hash.new('NOT_APPLICABLE').merge(15 => 'WAITING_FOR_BETA_REVIEW')
    assert_refused('10', /IOS has no build external testers can install/)
  end

  def test_refuses_a_named_build_that_is_not_a_number
    assert_raises(TrainError) { train.expire('417a', '--apply') }
    assert_empty @client.writes
  end

  private

  def assert_refused(numbers, message)
    error = assert_raises(TrainError) { train.expire(*Array(numbers), '--apply') }
    assert_match(message, error.message)
    assert_empty @client.writes
  end
end
