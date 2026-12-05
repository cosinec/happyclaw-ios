#!/usr/bin/env ruby
# frozen_string_literal: true

# Queries App Store Connect API for the target app + MARKETING_VERSION:
# 1. Fails fast when the pre-release train is already closed by an approved
#    App Store release (avoids spending ~10m archiving only to fail on upload).
# 2. Prints the next monotonic CFBundleVersion integer (max existing + 1, or 1).
#
# Required env:
#   APP_STORE_CONNECT_KEY_ID
#   APP_STORE_CONNECT_ISSUER_ID
#   APP_STORE_CONNECT_KEY_PATH
#   BUNDLE_ID
#   MARKETING_VERSION
# Optional env:
#   REQUESTED_BUILD_NUMBER  explicit override

require 'base64'
require 'json'
require 'net/http'
require 'openssl'
require 'uri'

def base64url(bytes)
  Base64.urlsafe_encode64(bytes, padding: false)
end

def der_to_raw_ecdsa(der_sig)
  asn1 = OpenSSL::ASN1.decode(der_sig)
  r = asn1.value[0].value.to_s(2).rjust(32, "\x00")[-32, 32]
  s = asn1.value[1].value.to_s(2).rjust(32, "\x00")[-32, 32]
  r + s
end

def make_jwt(issuer_id, key_id, key_path)
  now = Time.now.to_i
  header = { alg: 'ES256', kid: key_id, typ: 'JWT' }
  payload = {
    iss: issuer_id,
    iat: now,
    exp: now + 600,
    aud: 'appstoreconnect-v1'
  }
  signing_input = "#{base64url(JSON.generate(header))}.#{base64url(JSON.generate(payload))}"
  pkey = OpenSSL::PKey.read(File.read(key_path))
  der = pkey.sign(OpenSSL::Digest.new('SHA256'), signing_input)
  "#{signing_input}.#{base64url(der_to_raw_ecdsa(der))}"
end

def asc_get(path, token)
  uri = URI("https://api.appstoreconnect.apple.com#{path}")
  req = Net::HTTP::Get.new(uri)
  req['Authorization'] = "Bearer #{token}"
  req['Accept'] = 'application/json'
  res = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true) { |http| http.request(req) }
  unless res.is_a?(Net::HTTPSuccess)
    warn "ASC API GET #{path} failed (#{res.code}): #{res.body}"
    exit 1
  end
  JSON.parse(res.body)
end

requested = ENV['REQUESTED_BUILD_NUMBER'].to_s.strip
if !requested.empty?
  unless requested.match?(/\A[0-9]+\z/)
    warn "Invalid REQUESTED_BUILD_NUMBER: #{requested}"
    exit 1
  end
  puts requested
  exit 0
end

key_id = ENV.fetch('APP_STORE_CONNECT_KEY_ID')
issuer_id = ENV.fetch('APP_STORE_CONNECT_ISSUER_ID')
key_path = ENV.fetch('APP_STORE_CONNECT_KEY_PATH')
bundle_id = ENV.fetch('BUNDLE_ID')
marketing_version = ENV.fetch('MARKETING_VERSION')

token = make_jwt(issuer_id, key_id, key_path)

apps = asc_get("/v1/apps?filter[bundleId]=#{URI.encode_www_form_component(bundle_id)}", token)
app = (apps['data'] || []).first
unless app
  warn "No App Store Connect app found for bundleId=#{bundle_id}"
  exit 1
end
app_id = app['id']

if ENV['ENFORCE_OPEN_TRAIN'] == '1'
  versions = asc_get(
    "/v1/apps/#{app_id}/appStoreVersions?filter[platform]=IOS&filter[versionString]=#{URI.encode_www_form_component(marketing_version)}",
    token
  )
  closed_states = %w[READY_FOR_SALE PENDING_DEVELOPER_RELEASE PROCESSING_FOR_APP_STORE]
  closed = (versions['data'] || []).find { |v| closed_states.include?(v.dig('attributes', 'appStoreState')) }
  if closed
    warn "Version train #{marketing_version} is already closed (#{closed.dig('attributes', 'appStoreState')}). Bump MARKETING_VERSION first."
    exit 1
  end
end

builds = asc_get(
  "/v1/builds?filter[app]=#{app_id}&filter[preReleaseVersion.version]=#{URI.encode_www_form_component(marketing_version)}&limit=200",
  token
)

max_build = (builds['data'] || [])
  .map { |b| b.dig('attributes', 'version').to_s }
  .select { |v| v.match?(/\A[0-9]+\z/) }
  .map(&:to_i)
  .max || 0

puts(max_build + 1)
