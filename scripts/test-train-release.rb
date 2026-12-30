# frozen_string_literal: true

# Tests release-train.rb release against a made-up App Store Connect (R9 in docs/specs/release-train). Nothing leaves
# the machine.
# Usage: ruby scripts/test-train-release.rb

require 'minitest/autorun'
require_relative 'release-train'
require_relative 'train_test_support'

# Stands in for TrainRepository: build 12 of 1.2.0 is on release/1.2.0, build 11 is of 1.1.0.
class FakeReleaseRepository
  attr_accessor :branches, :on_branch

  def initialize
    @branches = ['release/1.2.0']
    @on_branch = true
  end

  def fetch; end
  def release_branches = @branches
  def train_branch = @branches.first
  def ancestor?(_commit, _descendant) = @on_branch
  def version(_commit) = '1.2.0'
  def tag?(_name) = false
  def tagged_builds(_version) = [12]

  def version_of_build(build)
    { '12' => '1.2.0', '11' => '1.1.0' }.fetch(build) { raise TrainError, "found no tag for #{build}" }
  end
end

# Records a release request like the real client's caller sees it, then does what the test says Apple does.
class FakeReleaseClient < FakeStoreClient
  attr_writer :on_post

  def post(path, body)
    super
    @on_post&.call(body.dig(:data, :relationships, :appStoreVersion, :data, :id))
    { 'data' => { 'id' => 'request' } }
  end
end

class TrainReleaseTest < Minitest::Test
  WAITING = 'PENDING_DEVELOPER_RELEASE'
  PATH = '/v1/appStoreVersionReleaseRequests'

  def setup
    @states = { 'IOS' => WAITING, 'MAC_OS' => WAITING }
    @client = FakeReleaseClient.new(StoreAnswers.healthy.merge('/v1/apps/app/appStoreVersions' => method(:versions)))
    @client.on_post = ->(id) { @states[id.delete_suffix('-version')] = 'PROCESSING_FOR_DISTRIBUTION' }
    @repository = FakeReleaseRepository.new
    @lines = []
  end

  def versions(params)
    platform = params.fetch('filter[platform]')
    state = @states.fetch(platform)
    raise state if state.is_a?(StandardError)

    state && params.fetch('filter[versionString]') == '1.2.0' ? [StoreAnswers.version(platform, state)] : []
  end

  def release(*arguments)
    ReleaseTrain.new(repository: @repository, github: nil, store: TrainStore.new(@client, 'io.example.App'),
                     log: ->(line) { @lines << line }).release(*arguments)
  end

  def refused(pattern, *arguments)
    error = assert_raises(TrainError) { release(*arguments) }
    assert_match pattern, error.message
    error.message
  end

  def refused_unsent(pattern, *arguments)
    refused(pattern, *arguments)
    assert_empty @client.writes
  end

  def released_ids
    @client.writes.map do |method, path, body|
      assert_equal [:post, PATH, 'appStoreVersionReleaseRequests'], [method, path, body.dig(:data, :type)]
      body.dig(:data, :relationships, :appStoreVersion, :data).then do |version|
        assert_equal 'appStoreVersions', version.fetch(:type)
        version.fetch(:id)
      end
    end
  end

  def test_a_dry_run_names_what_it_would_send_and_sends_nothing
    release('12')
    assert_empty @client.writes
    assert_equal(%w[IOS MAC_OS].map do |platform|
      "io.example.App #{platform} 1.2.0 build 12: #{WAITING}; would send POST #{PATH} for appStoreVersions " \
        "#{platform}-version (run with --apply; it can't be undone)"
    end, @lines)
  end

  def test_apply_releases_both_platforms_and_prints_the_status
    release('12', '--apply')
    assert_equal %w[IOS-version MAC_OS-version], released_ids
    assert_equal 'io.example.App IOS 1.2.0 build 12: Apple took the release', @lines.first
    assert_match(/\AMAC_OS: .*App Store PROCESSING_FOR_DISTRIBUTION, build 12\z/, @lines.last)
  end

  def test_a_named_platform_goes_alone_whatever_the_other_one_says
    @states['IOS'] = 'IN_REVIEW'
    release('12', 'mac', '--apply')
    assert_equal ['MAC_OS-version'], released_ids
  end

  def test_the_options_come_in_any_order
    release('12', '--apply', 'ios')
    assert_equal ['IOS-version'], released_ids
  end

  def test_one_platform_that_does_not_wait_stops_both
    %w[IN_REVIEW WAITING_FOR_REVIEW PENDING_APPLE_RELEASE REJECTED PREPARE_FOR_SUBMISSION].each do |state|
      @states['MAC_OS'] = state
      refused_unsent(/\AMAC_OS 1\.2\.0 is #{state}, not #{WAITING}, so nothing is released\z/, '12', '--apply')
    end
  end

  def test_a_platform_without_the_version_is_refused
    @states['MAC_OS'] = nil
    refused_unsent(/MAC_OS 1\.2\.0 is NONE with no build/, '12', '--apply')
  end

  def test_another_or_no_attached_build_is_refused
    @client.answers['/v1/appStoreVersions/MAC_OS-version/build'] = { 'attributes' => { 'version' => '13' } }
    refused_unsent(/MAC_OS 1\.2\.0 is #{WAITING} with build 13, not build 12/, '12', '--apply')
    @client.answers['/v1/appStoreVersions/MAC_OS-version/build'] = nil
    refused_unsent(/with no build, not build 12/, '12', '--apply')
  end

  def test_a_released_platform_is_skipped
    %w[READY_FOR_SALE READY_FOR_DISTRIBUTION PROCESSING_FOR_DISTRIBUTION].each do |state|
      @states['IOS'] = state
      release('12')
      assert_match(/IOS 1\.2\.0 build 12: #{state}; already released, so it is skipped/, @lines.shift(2).first)
    end
    release('12', '--apply')
    assert_equal ['MAC_OS-version'], released_ids
    assert_match(/IOS .*already released, skipped/, @lines.first)
  end

  def test_a_released_platform_with_another_build_is_refused
    @states['IOS'] = 'READY_FOR_SALE'
    @client.answers['/v1/appStoreVersions/IOS-version/build'] = { 'attributes' => { 'version' => '11' } }
    refused_unsent(/IOS 1\.2\.0 is READY_FOR_SALE with build 11/, '12', '--apply')
  end

  def test_when_both_are_released_nothing_is_sent
    @states.transform_values! { 'READY_FOR_SALE' }
    release('12', '--apply')
    assert_empty @client.writes
  end

  def test_a_build_of_another_version_is_refused
    refused_unsent(/build 11 is of version 1\.1\.0, but release\/1\.2\.0 is under review/, '11', '--apply')
  end

  def test_a_build_that_is_not_on_the_release_branch_is_refused
    @repository.on_branch = false
    refused_unsent(%r{build 12 isn't on release/1\.2\.0}, '12', '--apply')
  end

  def test_without_a_release_branch_nothing_is_released
    @repository.branches = []
    refused_unsent(/no version is under review/, '12', '--apply')
  end

  def test_a_build_without_a_tag_is_refused
    refused_unsent(/found no tag for 99/, '99', '--apply')
  end

  def test_unknown_or_repeated_options_are_refused
    [['12', '--aply'], ['12', 'macos'], %w[12 ios mac], ['12', '--apply', '--apply'], ['12', 'mac', 'mac'],
     ['--apply'], ['mac', '12'], ['12x'], ['']].each { |arguments| refused_unsent(/\Ausage/, *arguments) }
    assert_match(/\Ausage/, assert_raises(TrainError) { ReleaseTrain.run(['release']) }.message)
  end

  def test_a_refusal_by_apple_stops_before_the_other_platform
    @client.on_post = ->(_id) { raise AppStoreConnectError, "POST #{PATH} failed: HTTP 403" }
    message = refused(/IOS 1\.2\.0 build 12: POST .* HTTP 403/, '12', '--apply')
    assert_equal ['IOS-version'], released_ids
    assert_includes message, "It wasn't sent again. App Store Connect now says #{WAITING}."
    assert_includes message, "MAC_OS wasn't sent."
    assert_empty @lines
  end

  def test_a_lost_answer_is_not_sent_again_but_read_back
    @client.on_post = lambda do |_id|
      @states['IOS'] = 'PROCESSING_FOR_DISTRIBUTION'
      raise Net::ReadTimeout
    end
    message = refused(/IOS 1\.2\.0 build 12/, '12', '--apply')
    assert_equal ['IOS-version'], released_ids
    assert_includes message, "App Store Connect now says PROCESSING_FOR_DISTRIBUTION. Don't send it again."
  end

  def test_a_lost_answer_and_an_unreadable_state_say_so
    @client.on_post = lambda do |_id|
      @states['IOS'] = SocketError.new('no network')
      raise SocketError, 'no network'
    end
    refused(/its state can't be read now \(no network\)/, '12', '--apply')
    assert_equal ['IOS-version'], released_ids
  end

  def test_a_stop_at_the_second_platform_says_the_first_went
    @client.on_post = ->(id) { raise AppStoreConnectError, 'HTTP 500' if id == 'MAC_OS-version' }
    message = refused(/MAC_OS 1\.2\.0 build 12: HTTP 500/, '12', '--apply')
    assert_equal ['io.example.App IOS 1.2.0 build 12: Apple took the release'], @lines
    refute_includes message, "wasn't sent."
  end
end

# The same check against a real repository: the branch, the tag and what lies between them.
class TrainReleaseRepositoryTest < Minitest::Test
  def setup
    @app = ScratchApp.new
    @build = @app.git('rev-list', '--count', 'HEAD')
    @app.git('tag', '-s', "testflight/1.2.0-#{@build}", '-m', 'Upload')
    @app.push('release/1.2.0')
    @app.git('push', '--quiet', 'origin', '--tags')
    answers = StoreAnswers.healthy.merge(
      '/v1/apps/app/appStoreVersions' =>
        ->(params) { [StoreAnswers.version(params.fetch('filter[platform]'), 'PENDING_DEVELOPER_RELEASE')] }
    )
    %w[IOS MAC_OS].each do |platform|
      answers["/v1/appStoreVersions/#{platform}-version/build"] = { 'attributes' => { 'version' => @build } }
    end
    @client = FakeStoreClient.new(answers)
    @lines = []
    @train = ReleaseTrain.new(repository: TrainRepository.new(@app.shell), github: nil,
                              store: TrainStore.new(@client, 'io.example.App'), log: ->(line) { @lines << line })
  end

  def teardown
    @app.remove
  end

  def test_the_build_on_the_branch_goes_and_one_beside_it_does_not
    @train.release(@build)
    assert_equal 2, @lines.length
    @app.write('extra.txt' => 'on main only')
    @app.push
    @app.git('tag', '-s', 'testflight/1.2.0-99', '-m', 'Upload')
    @app.git('push', '--quiet', 'origin', '--tags')
    assert_match(%r{isn't on release/1\.2\.0}, assert_raises(TrainError) { @train.release('99') }.message)
    assert_empty @client.writes
  end
end
