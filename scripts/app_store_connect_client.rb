# frozen_string_literal: true

# The App Store Connect API client that the pipeline scripts share. Specified in docs/specs/app-store-pipeline.

require 'base64'
require 'json'
require 'net/http'
require 'openssl'
require 'uri'

class AppStoreConnectError < StandardError; end

# What the client needs of the world outside: the network and the clock. Tests bring their own.
class AppStoreConnection
  def send_request(request, uri)
    Net::HTTP.start(uri.host, uri.port, use_ssl: true) { |http| http.request(request) }
  end

  def now
    Time.now.to_i
  end

  def wait(seconds, reason)
    warn reason
    sleep seconds
  end
end

# Signs requests to the App Store Connect API.
class AppStoreConnectClient
  BASE = 'https://api.appstoreconnect.apple.com'
  TOKEN_LIFETIME = 900
  # How far ahead of Apple's this machine's clock may be: a token from the future could be refused.
  CLOCK_TOLERANCE = 60
  # Apple can refuse a good token between requests that it takes, as it did in Field Guide's build 693. A wrong key is
  # refused every time.
  PAUSES_AFTER_401 = [5, 15, 30].freeze

  def initialize(key_id:, issuer_id:, key_file:, connection: AppStoreConnection.new)
    @key_id = key_id
    @issuer_id = issuer_id
    @key = read_key(key_file)
    @connection = connection
  end

  def get(path, params = {})
    uri = URI("#{BASE}#{path}")
    uri.query = URI.encode_www_form(params) unless params.empty?
    send_request(Net::HTTP::Get.new(uri), uri).fetch('data')
  end

  def post(path, body)
    send_json(Net::HTTP::Post, path, body)
  end

  def patch(path, body)
    send_json(Net::HTTP::Patch, path, body)
  end

  def delete(path)
    uri = URI("#{BASE}#{path}")
    send_request(Net::HTTP::Delete.new(uri), uri)
  end

  private

  def read_key(key_file)
    OpenSSL::PKey.read(File.read(key_file))
  rescue OpenSSL::PKey::PKeyError
    raise AppStoreConnectError, "#{key_file} isn't a readable App Store Connect key"
  end

  def send_json(request_class, path, body)
    uri = URI("#{BASE}#{path}")
    request = request_class.new(uri)
    request['Content-Type'] = 'application/json'
    request.body = JSON.generate(body)
    send_request(request, uri)
  end

  def send_request(request, uri)
    response = answer(request, uri)
    raise_unless_success(request, uri, response)
    response.body.to_s.empty? ? {} : JSON.parse(response.body)
  rescue JSON::ParserError
    raise AppStoreConnectError, "#{request.method} #{uri.path} gave a response that isn't JSON"
  end

  # Apple's answer, asked for again with a new token after a 401. Apple did nothing with a request it answers so,
  # which makes sending it twice safe, for a submission too.
  def answer(request, uri)
    PAUSES_AFTER_401.each do |pause|
      response = send_signed(request, uri)
      return response unless response.is_a?(Net::HTTPUnauthorized)

      @connection.wait(pause, "#{request.method} #{uri.path} got HTTP 401, trying again in #{pause} s")
    end
    send_signed(request, uri)
  end

  def send_signed(request, uri)
    request['Authorization'] = "Bearer #{token}"
    @connection.send_request(request, uri)
  end

  def raise_unless_success(request, uri, response)
    return if response.is_a?(Net::HTTPSuccess)

    raise AppStoreConnectError, "#{request.method} #{uri.path} failed: HTTP #{response.code}#{reasons(response.body)}"
  end

  # Apple's reasons, one per line, with those of the records it names below the error they belong to. A body of
  # another shape is given as it is.
  def reasons(body)
    errors = JSON.parse(body.to_s).fetch('errors')
    errors.flat_map { |error| ["\n  #{reason(error)}", *associated_reasons(error)] }.join
  rescue JSON::ParserError, KeyError, NoMethodError, TypeError
    " #{body}"
  end

  def reason(error)
    code = [error['code'], *error['source']&.values].compact.join(', ')
    "#{[error['title']&.chomp('.'), error['detail']].compact.join(': ')} (#{code})"
  end

  def associated_reasons(error)
    records = error.dig('meta', 'associatedErrors') || {}
    records.flat_map { |path, errors| errors.map { |associated| "\n    #{path}: #{reason(associated)}" } }
  end

  def token
    now = @connection.now
    header = { alg: 'ES256', kid: @key_id, typ: 'JWT' }
    claims = { iss: @issuer_id, iat: now - CLOCK_TOLERANCE, exp: now + TOKEN_LIFETIME, aud: 'appstoreconnect-v1' }
    signed = [header, claims].map { |part| encode(JSON.generate(part)) }.join('.')
    "#{signed}.#{encode(raw_signature(signed))}"
  end

  # OpenSSL gives a DER signature; a JWT wants the two 32-byte numbers side by side.
  def raw_signature(data)
    numbers = OpenSSL::ASN1.decode(@key.sign(OpenSSL::Digest.new('SHA256'), data)).value
    numbers.map { |number| number.value.to_s(2).rjust(32, "\0") }.join
  end

  def encode(bytes)
    Base64.urlsafe_encode64(bytes, padding: false)
  end
end
