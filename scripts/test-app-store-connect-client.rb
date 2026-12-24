#!/usr/bin/env ruby
# frozen_string_literal: true

# Checks how app_store_connect_client.rb words a refusal, and tries again after a 401. Nothing is sent
# anywhere. Runs with macOS's own Ruby too.

require 'minitest/autorun'
require 'tempfile'
require_relative 'app_store_connect_client'
require_relative 'app_store_refusals'

# Gives the prepared answers in turn, and keeps what was sent and how long the client waited.
class FakeConnection
  attr_reader :sent, :waits

  def initialize(answers)
    @answers = answers
    @sent = []
    @waits = []
  end

  def send_request(request, _uri)
    @sent << [request.method, request.body, request['Authorization']]
    status, body = @answers.length > 1 ? @answers.shift : @answers.first
    response = Net::HTTPResponse::CODE_TO_OBJ.fetch(status).new('1.1', status, '')
    response.define_singleton_method(:body) { body }
    response
  end

  # A clock that only the waits move.
  def now
    1_000_000 + @waits.sum
  end

  def wait(seconds, _reason)
    @waits << seconds
  end
end

class AppStoreConnectClientTest < Minitest::Test
  UNAUTHORIZED = ['401', '{"errors":[{"code":"NOT_AUTHORIZED","title":"Invalid"}]}'].freeze

  def setup
    key = Tempfile.new('key')
    key.write(OpenSSL::PKey::EC.generate('prime256v1').to_pem)
    key.flush
    @key_file = key
    @client = client(FakeConnection.new([]))
  end

  def client(connection)
    AppStoreConnectClient.new(key_id: 'KEY', issuer_id: 'ISSUER', key_file: @key_file.path, connection: connection)
  end

  # What the client raises when App Store Connect answers 409 with this body.
  def refusal(body)
    response = Net::HTTPConflict.new('1.1', '409', 'Conflict')
    response.define_singleton_method(:body) { body }
    uri = URI("#{AppStoreConnectClient::BASE}/v1/reviewSubmissionItems")
    request = Net::HTTP::Post.new(uri)
    request['Authorization'] = 'Bearer secret'
    assert_raises(AppStoreConnectError) { @client.send(:raise_unless_success, request, uri, response) }.message
  end

  def test_a_401_is_tried_again_with_a_new_token_and_the_same_body
    connection = FakeConnection.new([UNAUTHORIZED, ['200', '{"data":{"id":"note"}}']])
    client(connection).patch('/v1/betaBuildLocalizations/note', data: { id: 'note' })
    assert_equal [5], connection.waits
    assert_equal [['PATCH', '{"data":{"id":"note"}}']] * 2, (connection.sent.map { |sent| sent.first(2) })
    assert_equal 2, connection.sent.map(&:last).uniq.length
  end

  def test_a_token_is_signed_for_the_time_it_is_sent_and_a_minute_back
    connection = FakeConnection.new([UNAUTHORIZED, ['200', '{"data":[]}']])
    client(connection).get('/v1/apps')
    claims = connection.sent.map { |sent| JSON.parse(Base64.urlsafe_decode64(sent.last.split('.')[1])) }
    assert_equal [[999_940, 1_000_900], [999_945, 1_000_905]], (claims.map { |claim| claim.values_at('iat', 'exp') })
    assert_operator AppStoreConnectClient::TOKEN_LIFETIME + AppStoreConnectClient::CLOCK_TOLERANCE, :<, 1200
  end

  def test_a_key_that_apple_always_refuses_stops_after_three_more_tries
    connection = FakeConnection.new([UNAUTHORIZED])
    error = assert_raises(AppStoreConnectError) { client(connection).get('/v1/apps') }
    assert_equal "GET /v1/apps failed: HTTP 401\n  Invalid (NOT_AUTHORIZED)", error.message
    assert_equal [5, 15, 30], connection.waits
    assert_equal 4, connection.sent.length
  end

  def test_no_other_refusal_is_tried_again
    %w[403 409 500].each do |status|
      connection = FakeConnection.new([[status, '{}']])
      assert_raises(AppStoreConnectError) { client(connection).post('/v1/reviewSubmissions', {}) }
      assert_equal 1, connection.sent.length
    end
  end

  def test_every_reason_gets_a_line_with_the_record_it_belongs_to
    lines = refusal(AppStoreRefusals::FIRST_SUBMISSION).lines(chomp: true)
    assert_equal 'POST /v1/reviewSubmissionItems failed: HTTP 409', lines[0]
    assert_match(/\A  appStoreVersions with id 'version' is not in valid state: This resource cannot be/, lines[1])
    assert_match(%r{\A    /v1/apps/app: .*'contentRightsDeclaration' .*\.REQUIRED, /data/attributes/}, lines[2])
    assert_match(%r{\A    /v1/ageRatingDeclarations/rating: .*'advertising'}, lines[3])
    assert_match(%r{\A    /v1/ageRatingDeclarations/rating: .*'gambling'}, lines[4])
    assert_match(/You must have published answers.*\(STATE_ERROR\.APP_DATA_USAGES_REQUIRED\)\z/, lines[5])
    assert_equal 6, lines.length
  end

  def test_an_error_without_details_still_gives_its_title_and_code
    assert_equal "POST /v1/reviewSubmissionItems failed: HTTP 409\n  Not now (BUSY)",
                 refusal('{"errors":[{"code":"BUSY","title":"Not now"}]}')
  end

  def test_an_answer_of_another_shape_is_given_as_it_is
    ['<html>Down</html>', '', '[]', '{"message":"no"}', '{"errors":"no"}', '{"errors":["no"]}',
     '{"errors":[{"code":"A","meta":{"associatedErrors":["b"]}}]}'].each do |body|
      assert_equal "POST /v1/reviewSubmissionItems failed: HTTP 409 #{body}", refusal(body)
    end
  end

  def test_the_request_is_never_part_of_the_message
    refute_match(/secret|Bearer/, refusal(AppStoreRefusals::FIRST_SUBMISSION))
  end
end
