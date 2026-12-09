# frozen_string_literal: true

# Tests release-train.rb expire against a made-up App Store Connect (R8 in docs/specs/release-train).
# Usage: ruby scripts/test-train-expiry.rb

require 'minitest/autorun'
require_relative 'release-train'
require_relative 'train_test_support'

class TrainExpiryTest < Minitest::Test
  # Builds 10 to 15 on both platforms: 14 is the newest that external testers can install, 15 waits for review,
  # 11 is held by an App Store version, 12 failed processing.
  def setup
    @external = Hash.new('NOT_APPLICABLE').merge(14 => 'IN_BETA_TESTING', 13 => 'BETA_APPROVED',
                                                 15 => 'WAITING_FOR_BETA_REVIEW')
    @processing = Hash.new('VALID').merge(12 => 'FAILED')
    @attached = { 'old' => '11', 'next' => nil }
    @client = FakeStoreClient.new(answers)
    @lines = []
  end

  def answers
    StoreAnswers.app_answers.merge(
      '/v1/builds' => ->(params) { builds(params.fetch('filter[preReleaseVersion.platform]')) },
      '/v1/apps/app/appStoreVersions' => [{ 'id' => 'old' }, { 'id' => 'next' }]
    )
  end

  def builds(platform)
    (10..15).map do |number|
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
    kept = 'keeps build 14 for external testers and 13 below it; would expire 10 (run with --apply)'
    assert_equal ["IOS: #{kept}", "MAC_OS: #{kept}"], @lines
  end

  def test_apply_expires_the_older_builds_on_both_platforms
    train.expire('--apply')
    assert_equal %w[/v1/builds/IOS-10 /v1/builds/MAC_OS-10], expired_paths
    assert_equal 'IOS: keeps build 14 for external testers and 13 below it; expired 10', @lines.first
  end

  def test_keeps_the_newer_build_waiting_for_review_and_a_build_a_version_holds
    train.expire('--apply')
    refute(expired_paths.any? { |path| path.end_with?('-15', '-14', '-11', '-12') })
  end

  def test_refuses_on_both_platforms_when_one_has_nothing_external_testers_can_install
    @external = Hash.new('NOT_APPLICABLE').merge(15 => 'WAITING_FOR_BETA_REVIEW')
    error = assert_raises(TrainError) { train.expire('--apply') }
    assert_match(/IOS has no build external testers can install/, error.message)
    assert_empty @client.writes
  end

  def test_says_so_when_nothing_is_older
    @external = Hash.new('NOT_APPLICABLE').merge(10 => 'IN_BETA_TESTING')
    train.expire
    assert_equal 'IOS: keeps build 10 for external testers; nothing older to expire', @lines.first
  end

  def test_an_approved_build_never_displaces_the_one_testers_are_on
    @external = Hash.new('NOT_APPLICABLE').merge(14 => 'BETA_APPROVED', 13 => 'IN_BETA_TESTING')
    train.expire('--apply')
    assert_equal %w[/v1/builds/IOS-10 /v1/builds/MAC_OS-10], expired_paths
    assert_equal 'IOS: keeps build 13 for external testers and 11 below it; expired 10', @lines.first
  end

  def test_an_approved_build_is_kept_when_none_is_in_testing
    @external = Hash.new('NOT_APPLICABLE').merge(14 => 'BETA_APPROVED')
    train.expire
    assert_match(/keeps build 14 for external testers and 13 below it; would expire 10 /, @lines.first)
  end

  def test_keeps_the_one_build_just_below_even_when_it_is_older_than_a_held_one
    @external = Hash.new('NOT_APPLICABLE').merge(15 => 'IN_BETA_TESTING')
    train.expire('--apply')
    assert_equal %w[/v1/builds/IOS-13 /v1/builds/IOS-10 /v1/builds/MAC_OS-13 /v1/builds/MAC_OS-10], expired_paths
    assert_equal 'IOS: keeps build 15 for external testers and 14 below it; expired 10, 13', @lines.first
  end

  def test_refuses_another_argument
    assert_raises(TrainError) { train.expire('--yes') }
    assert_empty @client.writes
  end
end
