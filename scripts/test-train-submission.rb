#!/usr/bin/env ruby
# frozen_string_literal: true

# Runs `submit` with the real TrainStore against a stand-in for App Store Connect that remembers what it was given,
# and stops it once at every step. Nothing is sent anywhere.

require 'minitest/autorun'
require_relative 'app_store_refusals'
require_relative 'train_submission'
require_relative 'train_test_support'

# App Store Connect's side of a submission: versions, their builds and the submissions they are in.
class FakeAppReview < FakeStoreClient
  attr_reader :versions, :submissions
  # The write to fail at once, as [method, path or test of it, error]; with reached, it goes through before it fails.
  attr_accessor :failure, :reached

  def initialize
    super
    @versions = %w[IOS MAC_OS].to_h do |platform|
      ["#{platform}-version", { platform: platform, state: 'PREPARE_FOR_SUBMISSION', name: '1.2.0', build: nil,
                                release: 'AFTER_APPROVAL' }]
    end
    @submissions = {}
    answer_from_state
  end

  def post(path, body)
    write(:post, path, body) { path.end_with?('Items') ? add_item(body) : open_submission(body) }
  end

  def patch(path, body)
    write(:patch, path, body) { path.include?('appStoreVersions') ? change(path, body) : send_submission(path) }
  end

  def sent
    @submissions.select { |_, submission| submission[:state] == 'WAITING_FOR_REVIEW' }.values.map { |s| s[:platform] }
  end

  private

  def write(method, path, body)
    failing = @failure && @failure[0] == method && @failure[1] === path # rubocop:disable Style/CaseEquality
    error = @failure[2] if failing
    @failure = nil if failing
    raise error if failing && !@reached

    @writes << [method, path, body]
    result = yield
    raise error if failing

    result
  end

  def answer_from_state
    @answers['/v1/apps/app/appStoreVersions'] = method(:listed_versions)
    @answers['/v1/apps/app/reviewSubmissions'] = method(:listed_submissions)
    @versions.each_key do |id|
      @answers["/v1/appStoreVersions/#{id}"] = ->(_) { record(id) }
      @answers["/v1/appStoreVersions/#{id}/build"] = lambda do |_|
        @versions[id][:build] && { 'attributes' => { 'version' => @versions[id][:build] } }
      end
    end
    @answers.delete(%r{\A/v1/reviewSubmissions/[^/]+/items\z})
    %w[IOS MAC_OS].each do |platform|
      @answers["/v1/reviewSubmissions/#{platform}-draft/items"] = ->(_) { items("#{platform}-draft") }
    end
  end

  def record(id)
    version = @versions.fetch(id)
    { 'id' => id, 'attributes' => { 'versionString' => version[:name], 'appVersionState' => version[:state],
                                    'releaseType' => version[:release] } }
  end

  def listed_versions(params)
    states = params.fetch('filter[appVersionState]').split(',')
    @versions.select { |_, v| v[:platform] == params['filter[platform]'] && states.include?(v[:state]) }
             .map { |id, _| record(id) }
  end

  def listed_submissions(params)
    states = params.fetch('filter[state]').split(',')
    @submissions.select { |_, s| s[:platform] == params['filter[platform]'] && states.include?(s[:state]) }
                .map { |id, s| { 'id' => id, 'attributes' => { 'state' => s[:state] } } }
  end

  def items(id)
    @submissions.fetch(id)[:items].map do |version|
      { 'relationships' => { 'appStoreVersion' => { 'data' => { 'id' => version } } } }
    end
  end

  def change(path, body)
    version = @versions.fetch(path.split('/').last)
    raise 'a version in a submission was changed' unless version[:state] == 'PREPARE_FOR_SUBMISSION'

    version[:build] = '12' if body.dig(:data, :relationships, :build)
    version.merge!(name: body.dig(:data, :attributes, :versionString),
                   release: body.dig(:data, :attributes, :releaseType))
    {}
  end

  def open_submission(body)
    platform = body.dig(:data, :attributes, :platform)
    raise "a second submission for #{platform}" if @submissions.key?("#{platform}-draft")

    @submissions["#{platform}-draft"] = { platform: platform, state: 'READY_FOR_REVIEW', items: [] }
    { 'data' => { 'id' => "#{platform}-draft" } }
  end

  def add_item(body)
    version = body.dig(:data, :relationships, :appStoreVersion, :data, :id)
    items = @submissions.fetch(body.dig(:data, :relationships, :reviewSubmission, :data, :id))[:items]
    raise 'the version was added twice' if items.include?(version)

    items << version
    @versions.fetch(version)[:state] = 'READY_FOR_REVIEW'
    {}
  end

  def send_submission(path)
    submission = @submissions.fetch(path.split('/').last)
    submission[:state] = 'WAITING_FOR_REVIEW'
    submission[:items].each { |version| @versions.fetch(version)[:state] = 'WAITING_FOR_REVIEW' }
    {}
  end
end

# Origin's release branches.
class FakeBranches
  attr_reader :release_branches, :cuts
  attr_accessor :refusal

  def initialize
    @release_branches = []
    @cuts = 0
  end

  def ancestor?(_commit, _branch) = true

  def create_branch(name, _commit)
    refusal = @refusal
    @refusal = nil
    raise refusal if refusal

    @cuts += 1
    @release_branches << name
  end
end

class TrainSubmissionTest < Minitest::Test
  BRANCH = 'release/1.2.0'
  ITEMS = '/v1/reviewSubmissionItems'
  REFUSED = AppStoreConnectError.new("POST #{ITEMS} failed: HTTP 409 #{AppStoreRefusals::FIRST_SUBMISSION}")

  def setup
    @apple = FakeAppReview.new
    @branches = FakeBranches.new
    @lines = []
    store = TrainStore.new(@apple, 'io.example.App', sleeper: ->(_) {})
    @submission = TrainSubmission.new(repository: @branches, store: store, log: ->(line) { @lines << line })
  end

  def submit(build = '12')
    @submission.submit('1.2.0', build, 'commit')
  end

  def stopped(build = '12')
    assert_raises(TrainError, StoreError) { submit(build) }.message
  end

  def assert_submitted
    assert_equal %w[IOS MAC_OS], @apple.sent
    assert_equal 1, @branches.cuts
    assert_equal 2, @apple.paths(:post).count(ITEMS)
    assert_equal ["1.2.0 build 12 is with App Review on both platforms; #{BRANCH} is frozen"], @lines
    assert(@apple.versions.each_value.all? { |version| version[:build] == '12' && version[:release] == 'MANUAL' })
  end

  # Fails this write once; with reached, only its answer gets lost.
  def fail_at(method, path, error, reached: false)
    @apple.failure = [method, path, error]
    @apple.reached = reached
  end

  def fail_adding(platform, error = REFUSED, reached: false)
    return fail_at(:post, ITEMS, error, reached: reached) if platform == 'IOS'

    # The Mac is added second: let the first through by failing only once its own submission is open.
    fail_at(:post, ->(path) { path == ITEMS && @apple.submissions.key?('MAC_OS-draft') }, error, reached: reached)
  end

  def test_both_platforms_are_taken_before_the_branch_and_sent_after_it
    cut_after = nil
    writes = @apple.writes
    @branches.define_singleton_method(:create_branch) do |name, commit|
      cut_after = writes.map { |write| write[1] }
      super(name, commit)
    end
    submit
    assert_equal %w[/v1/appStoreVersions/IOS-version /v1/appStoreVersions/MAC_OS-version /v1/reviewSubmissions
                    /v1/reviewSubmissionItems /v1/reviewSubmissions /v1/reviewSubmissionItems], cut_after
    assert_equal %w[/v1/reviewSubmissions/IOS-draft /v1/reviewSubmissions/MAC_OS-draft], @apple.paths.last(2)
    assert_submitted
  end

  def test_a_refusal_of_the_first_platform_freezes_and_sends_nothing
    fail_adding('IOS')
    message = stopped
    assert_match(/Nothing was sent.*No release branch was cut.*No version was added/, message)
    assert_match(/App Privacy can only be seen.*App Store Connect > the app > App Privacy.*published/, message)
    assert_empty @branches.release_branches
    assert_empty @apple.sent
    submit
    assert_submitted
  end

  def test_a_refusal_of_the_second_platform_freezes_and_sends_nothing
    fail_adding('MAC_OS')
    assert_match(/No release branch was cut.*IOS waits at Apple, unsent.*run submit 12 again/, stopped)
    assert_equal('READY_FOR_REVIEW', @apple.versions['IOS-version'][:state])
    assert_empty @branches.release_branches
    assert_empty @apple.sent
    submit
    assert_submitted
  end

  def test_a_refusal_of_one_platform_after_the_other_goes_on_from_there
    fail_adding('IOS')
    stopped
    fail_adding('MAC_OS')
    stopped
    submit
    assert_submitted
  end

  def test_app_privacy_is_only_named_when_apple_names_it
    fail_adding('IOS', AppStoreConnectError.new('HTTP 409 something else'))
    refute_match(/App Privacy/, stopped)
  end

  def test_a_refused_build_and_a_refused_submission_are_tried_again
    fail_at(:patch, '/v1/appStoreVersions/MAC_OS-version', AppStoreConnectError.new('HTTP 409'))
    assert_match(/No release branch was cut/, stopped)
    fail_at(:post, '/v1/reviewSubmissions', AppStoreConnectError.new('HTTP 500'))
    assert_match(/No version was added/, stopped)
    submit
    assert_submitted
  end

  def test_an_add_whose_answer_got_lost_is_not_made_twice
    fail_adding('IOS', Net::ReadTimeout.new, reached: true)
    assert_match(/No release branch was cut/, stopped)
    submit
    assert_submitted
  end

  def test_an_answer_of_an_unknown_shape_still_says_what_is_left_behind
    fail_adding('MAC_OS', KeyError.new('key not found: "data"'))
    assert_match(/key not found: "data"\nNothing was sent.*IOS waits at Apple, unsent/, stopped)
    submit
    assert_submitted
  end

  def test_nothing_is_sent_when_the_branch_cannot_be_cut
    @branches.refusal = TrainError.new('git push failed')
    assert_match(/git push failed\nNothing was sent.*Both versions wait at Apple, unsent.*run submit 12/, stopped)
    assert_empty @apple.sent
    submit
    assert_submitted
  end

  def test_a_failed_first_send_is_made_again_without_a_second_branch
    fail_at(:patch, '/v1/reviewSubmissions/IOS-draft', AppStoreConnectError.new('HTTP 500'))
    assert_match(%r{release/1.2.0 is frozen, and no platform is known to be with App Review}, stopped)
    assert_empty @apple.sent
    submit
    assert_submitted
  end

  def test_a_failed_second_send_names_the_platform_and_the_button
    fail_at(:patch, '/v1/reviewSubmissions/MAC_OS-draft', AppStoreConnectError.new('HTTP 500'))
    message = stopped
    assert_match(/IOS is with App Review, but MAC_OS isn't/, message)
    assert_match(/Don't run submit again.*send MAC_OS in App Store Connect.*Submit for Review/, message)
    assert_equal %w[IOS], @apple.sent
    assert_match(/IOS already has a submission that is WAITING_FOR_REVIEW/, stopped)
    assert_equal %w[IOS], @apple.sent
  end

  def test_a_resubmission_says_that_its_branch_was_there_before
    @branches.release_branches << BRANCH
    fail_adding('IOS')
    assert_match(%r{release/1.2.0 was there before and stays}, stopped)
    submit
    assert_equal %w[IOS MAC_OS], @apple.sent
    assert_equal 0, @branches.cuts
  end

  def test_an_added_version_with_other_contents_stops_before_any_change
    { build: '11', name: '1.1.9', release: 'AFTER_APPROVAL' }.each do |field, value|
      setup
      fail_adding('MAC_OS')
      stopped
      @apple.versions['IOS-version'][field] = value
      writes = @apple.writes.length
      assert_match(/IOS has an unsent submission with .*#{value}.*take the version out/, stopped)
      assert_equal writes, @apple.writes.length
      assert_empty @branches.release_branches
    end
  end
end
