#!/usr/bin/env ruby
# frozen_string_literal: true

# Runs train_store.rb against a stand-in for App Store Connect. Nothing is sent anywhere.

require 'minitest/autorun'
require_relative 'train_store'
require_relative 'train_test_support'

class TrainStoreTest < Minitest::Test
  def setup
    @client = FakeStoreClient.new
    @naps = []
    @store = TrainStore.new(@client, 'io.example.App', sleeper: ->(seconds) { @naps << seconds })
  end

  def answer(path, data)
    @client.answers[path] = data
  end

  def ios_plan
    @store.submission_plans('1.2.0', '12').first
  end

  def all_versions(state)
    answer('/v1/apps/app/appStoreVersions', ->(params) { [StoreAnswers.version(params['filter[platform]'], state)] })
  end

  # Gives each platform (platform => state) its own state.
  def versions(states)
    answer('/v1/apps/app/appStoreVersions', lambda { |params|
      platform = params.fetch('filter[platform]')
      [StoreAnswers.version(platform, states.fetch(platform))]
    })
  end

  def refused_build
    assert_raises(StoreError) { @store.released_build('1.2.0') }.message
  end

  def test_an_unknown_app_is_refused
    answer('/v1/apps', [])
    error = assert_raises(StoreError) { @store.app_id }
    assert_match(/no app io.example.App/, error.message)
  end

  def test_names_the_platforms_that_have_a_build
    answer('/v1/builds', ->(params) { params['filter[preReleaseVersion.platform]'] == 'IOS' ? [] : [{}] })
    assert_equal ['MAC_OS'], @store.platforms_with_build('12')
  end

  def test_a_missing_or_unprocessed_build_is_refused
    answer('/v1/builds', [])
    assert_match(/no build 12/, assert_raises(StoreError) { @store.processed_build('12', 'IOS') }.message)
    answer('/v1/builds', [StoreAnswers.build('IOS', 'PROCESSING')])
    assert_match(/PROCESSING/, assert_raises(StoreError) { @store.processed_build('12', 'IOS') }.message)
  end

  def test_reads_a_version_from_testflight
    assert_equal [12], @store.build_numbers('1.2.0', 'IOS')
    assert_equal({ build: '12', internal: 'IN_BETA_TESTING', external: 'READY_FOR_BETA_SUBMISSION' },
                 @store.testflight_state('1.2.0', 'IOS'))
    answer('/v1/builds', [])
    assert_equal '', @store.testflight_state('1.2.0', 'IOS').fetch(:build)
  end

  def test_reads_a_version_from_the_store
    assert_equal({ state: 'PREPARE_FOR_SUBMISSION', build: '12', id: 'IOS-version' },
                 @store.store_state('1.2.0', 'IOS'))
    answer('/v1/appStoreVersions/IOS-version/build', nil)
    assert_equal '', @store.store_state('1.2.0', 'IOS').fetch(:build)
    answer('/v1/apps/app/appStoreVersions', [])
    assert_equal 'NONE', @store.store_state('1.2.0', 'IOS').fetch(:state)
  end

  def test_an_older_record_gives_its_state_the_old_way
    assert_equal 'READY_FOR_SALE', TrainStore.state('attributes' => { 'appStoreState' => 'READY_FOR_SALE' })
  end

  def test_the_released_build_comes_from_every_released_state
    %w[READY_FOR_DISTRIBUTION PROCESSING_FOR_DISTRIBUTION READY_FOR_SALE].each do |state|
      all_versions(state)
      assert_equal '12', @store.released_build('1.2.0'), state
    end
  end

  def test_a_platform_that_waits_for_its_release_is_named_with_what_to_do
    versions('IOS' => 'PENDING_DEVELOPER_RELEASE', 'MAC_OS' => 'READY_FOR_DISTRIBUTION')
    message = refused_build
    assert_match(/IOS 1\.2\.0 is PENDING_DEVELOPER_RELEASE/, message)
    assert_match(/Release it first/, message)
    refute_match(/MAC_OS/, message)
  end

  def test_every_platform_that_is_not_released_is_named
    versions('IOS' => 'PENDING_DEVELOPER_RELEASE', 'MAC_OS' => 'WAITING_FOR_REVIEW')
    message = refused_build
    assert_match(/IOS 1\.2\.0 is PENDING_DEVELOPER_RELEASE/, message)
    assert_match(/MAC_OS 1\.2\.0 is WAITING_FOR_REVIEW/, message)
  end

  def test_a_version_apple_has_not_approved_is_not_told_to_be_released
    %w[IN_REVIEW WAITING_FOR_REVIEW REJECTED DEVELOPER_REJECTED PREPARE_FOR_SUBMISSION
       PENDING_APPLE_RELEASE].each do |state|
      versions('IOS' => 'READY_FOR_DISTRIBUTION', 'MAC_OS' => state)
      message = refused_build
      assert_match(/MAC_OS 1\.2\.0 is #{state}, which is not released/, message)
      refute_match(/Release it first/, message)
    end
  end

  def test_a_platform_without_the_version_is_not_released
    answer('/v1/apps/app/appStoreVersions', [])
    assert_match(/IOS 1\.2\.0 is NONE/, refused_build)
  end

  def test_the_released_build_must_be_the_same_on_both
    all_versions('READY_FOR_SALE')
    answer('/v1/appStoreVersions/MAC_OS-version/build', { 'attributes' => { 'version' => '14' } })
    assert_match(/12 and 14/, refused_build)
  end

  def test_planning_a_submission_changes_nothing
    plans = @store.submission_plans('1.2.0', '12')
    assert_equal(%w[IOS MAC_OS], plans.map { |plan| plan.fetch(:platform) })
    assert_empty @client.writes
  end

  def test_a_build_of_another_version_is_refused
    answer('/v1/builds/MAC_OS-build/preReleaseVersion', { 'attributes' => { 'version' => '1.1.0' } })
    error = assert_raises(StoreError) { @store.submission_plans('1.2.0', '12') }
    assert_match(/MAC_OS build 12 is of version 1.1.0/, error.message)
  end

  def test_a_platform_in_review_is_refused
    answer('/v1/apps/app/reviewSubmissions', [{ 'id' => 'old', 'attributes' => { 'state' => 'UNRESOLVED_ISSUES' } }])
    error = assert_raises(StoreError) { @store.submission_plans('1.2.0', '12') }
    assert_match(/UNRESOLVED_ISSUES/, error.message)
  end

  def test_a_platform_without_a_version_to_edit_is_refused
    answer('/v1/apps/app/appStoreVersions', [])
    error = assert_raises(StoreError) { @store.submission_plans('1.2.0', '12') }
    assert_match(/push the listing first/, error.message)
  end

  def test_the_version_is_named_and_released_by_hand
    @store.attach(ios_plan)
    data = @client.writes.first.last.fetch(:data)
    assert_equal({ versionString: '1.2.0', releaseType: 'MANUAL' }, data.fetch(:attributes))
    assert_equal 'IOS-build', data.dig(:relationships, :build, :data, :id)
  end

  def test_the_submission_holds_the_version_and_is_sent
    @store.send_to_review(@store.add_to_review(ios_plan))
    item = @client.writes.find { |write| write[1] == '/v1/reviewSubmissionItems' }.last
    assert_equal 'IOS-version', item.dig(:data, :relationships, :appStoreVersion, :data, :id)
    assert_equal({ submitted: true }, @client.writes.last.last.dig(:data, :attributes))
  end

  def test_an_unsent_submission_of_an_earlier_try_is_used_again
    drafts = ->(params) { params['filter[state]'] == 'READY_FOR_REVIEW' ? [{ 'id' => 'draft' }] : [] }
    answer('/v1/apps/app/reviewSubmissions', drafts)
    assert_equal 'draft', @store.add_to_review(ios_plan)
    refute_includes @client.paths(:post), '/v1/reviewSubmissions'
  end

  def test_a_version_that_is_already_in_the_submission_is_not_added_twice
    item = { 'relationships' => { 'appStoreVersion' => { 'data' => { 'id' => 'IOS-version' } } } }
    answer(%r{\A/v1/reviewSubmissions/[^/]+/items\z}, [item])
    @store.add_to_review(ios_plan)
    refute_includes @client.paths(:post), '/v1/reviewSubmissionItems'
  end

  def test_a_submission_holding_something_else_is_refused
    plan = ios_plan
    answer(%r{\A/v1/reviewSubmissions/[^/]+/items\z}, [{ 'relationships' => {} }])
    error = assert_raises(StoreError) { @store.add_to_review(plan) }
    assert_match(/something else/, error.message)
    refute_includes @client.paths(:post), '/v1/reviewSubmissionItems'
  end

  def test_waits_for_the_version_to_be_ready_and_then_goes_on
    answer('/v1/appStoreVersions/IOS-version', StoreAnswers.version('IOS'))
    @store.wait_until_ready(ios_plan)
    assert_equal TrainStore::READY_POLLS, @naps.length
  end
end
