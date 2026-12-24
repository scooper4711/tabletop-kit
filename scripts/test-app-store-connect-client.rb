#!/usr/bin/env ruby
# frozen_string_literal: true

# Checks how app_store_connect_client.rb words a refusal. Nothing is sent anywhere. Runs with macOS's own Ruby too.

require 'minitest/autorun'
require 'tempfile'
require_relative 'app_store_connect_client'
require_relative 'app_store_refusals'

class AppStoreConnectClientTest < Minitest::Test
  def setup
    key = Tempfile.new('key')
    key.write(OpenSSL::PKey::EC.generate('prime256v1').to_pem)
    key.flush
    @client = AppStoreConnectClient.new(key_id: 'KEY', issuer_id: 'ISSUER', key_file: key.path)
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
