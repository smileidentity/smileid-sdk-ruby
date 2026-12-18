# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [13.7.0] - 2026-12-18

### Added

- `device_details:` on every job-creating operation: `enhanced_kyc.verify` and `verify_sync`, `basic_kyc.verify` and `verify_sync`, `documents.verify`, `verify_enhanced` and `verify_residency`, `biometric_kyc.verify`, `biometric.enroll`, `authenticate` and `compare`, `address.verify`, `phone.verify`, `aml.submit` and `submit_sync`, and `aml_monitoring.submit`. Pass an array such as `[{ name: 'ip', value: '102.89.1.10' }]` with the end user's IP address as your server saw it. It is sent as a JSON part, and not sent when omitted. Send either `device_details` or `metadata`, not both.
- The `device_signals` hash on `BasicKycResult`, `EnhancedKycResult` and `OneTimeAmlResult` now carries `device_details` with the canonical `ip` and its `ip_information`, when the request sent `device_details`.

## [13.6.0] - 2026-12-09

### Added

- `EnhancedKycResult#id_fields`, from the `id_fields` object the spec now lists in the Enhanced KYC result: what the ID authority returned, as an `EnhancedKycIdFields` with an `EnhancedKycAddress` in `address`. It is `nil` on block and error outcomes.

## [13.5.0] - 2026-12-08

### Added

- `use_enrolled_image:` on `documents.verify`, `documents.verify_enhanced` and `documents.verify_residency`. With `use_enrolled_image: true` the document is compared against the enrolled selfie of `user_id`, which is then required. The grant is bound into the job's token, `selfie_image` is not sent because the API ignores it, and `liveness_images` may be left out or sent to be checked against the enrolled selfie.
- `JobStatus#created_at`, from the `created_at` field that `GET /v3/status/{job_id}` always returns: when the API generated the status response.
- `services.id_status` takes an optional `sandbox_status:` query parameter, for sandbox only. It fakes the provider's state: `online` (the default), `interruption`, `offline` or `no_data` (a 400 no-data error). Production ignores it but still rejects a value not on that list.

### Changed

- `documents.verify`, `documents.verify_enhanced` and `documents.verify_residency` no longer require `selfie_image` and `liveness_images`, which the spec marks optional. The API still requires them unless the job's token grants `use_enrolled_image`, and it rejects a job that is missing them.
- `smile_links.update` (`PUT /v3/smile_links/{refId}`) is retried on connection errors and on 408, 429 and 5xx, like a read. The update sends no emails or webhooks and charges nothing, so a repeat is safe.
- `aml.submit_sync` is retried in the same way when it is given an `idempotency_key:`, because the server answers a repeated key with the original result. Without a key it is still never retried.
- `aml.submit_sync` checks `idempotency_key:` before sending: a key that is not 16 to 128 characters of `A-Z a-z 0-9 - _` raises `ValidationError`, as in the other SDKs.
- Any 2xx response is a success. Before, only the exact status the spec lists for each operation was, and the token request accepted only 200. The status endpoint's 404 still returns a `not_found` status. `Operation#success_statuses` now lists only the non-2xx statuses an operation returns instead of raising, and is empty for operations with none.
- `user_id` is sent in the request body instead of the legacy `User-ID` header on `enhanced_kyc.verify`, `enhanced_kyc.verify_sync`, `documents.verify`, `documents.verify_enhanced`, `documents.verify_residency`, `biometric_kyc.verify` and `biometric.enroll`. `aml.submit`, `aml.submit_sync` and `aml_monitoring.submit` already sent it in the body and no longer send the header as well. The token still carries the same `user_id`. Method signatures are unchanged.
- `documents.verify`, `documents.verify_enhanced`, `documents.verify_residency` and `biometric_kyc.verify` no longer send the `SmileID-Partner-ID` header. The API ignored it there, because the token names the partner. The token request still sends it.
- `allow_new_enroll: true` on `biometric.enroll` and `biometric.compare` now takes effect: a passing job replaces the enrolled user's selfie. Until now the SDK sent it in the job body, where the API discards it, so check any call that passes it before you upgrade. It is a token grant, so the SDK now sends it on the `POST /v3/token` request, as it does `use_enrolled_image`. It needs `user_id`, which the SDK binds into the same token, and raises `ValidationError` before any request without one or for a value other than `true`, `false` or `nil`. A token request with both `allow_new_enroll` and `use_enrolled_image` raises `ValidationError` too.

## [13.4.0] - 2026-12-02

### Added

- `services.reset_id_number_rate_limit` (`POST /v3/services/id_number_rate_limit_reset`): clears the rate limit block on one ID number, given `country`, `id_type` and `id_number`. It returns a `RateLimitResetResponse` and succeeds whether or not the number was blocked. It needs no product claim, so a token bound to a product is refused with a 403.

## [13.3.0] - 2026-12-01

### Added

- Address verification: `address.verify` (`POST /v3/address`), async with the result on the callback URL. Its token is minted with the `address_verification` product claim.
- Phone verification: `phone.verify` (`POST /v3/phone`), async with the result on the callback URL. Its token is minted with the `phone_number_verification` product claim.
- Smile Links: `smile_links.create`, `smile_links.get`, `smile_links.list` and `smile_links.update`. They return `SmileLinkCreated`, `SmileLink` and `SmileLinkList`. These calls need no product claim.
- `id_types` is sent as a JSON multipart part.

## [13.2.0] - 2026-11-24

### Added

- Basic KYC: `basic_kyc.verify` (async, result on the callback URL) and `basic_kyc.verify_sync` (result returned inline). The inline result is a `BasicKycResult` with a verdict per field in `match_results`, and it carries the `SmileID-Job-ID`, `User-ID`, `Response-Signature` and `Response-Timestamp` response headers. Both operations mint their token with the `basic_kyc` product claim.
- Enhanced KYC: `enhanced_kyc.verify_sync`, which runs the same verification as `enhanced_kyc.verify` and returns the result inline. It takes the same arguments, sends no default callback URL, and does not retry a 408, 424 or 500. The result is an `EnhancedKycResult` with the full callback payload in `raw`. Its `job_id` and `user_id` come from the `SmileID-Job-ID` and `User-ID` response headers, or from the body when a header is absent, and `response_signature` and `response_timestamp` from the `Response-Signature` and `Response-Timestamp` headers, for your own webhook verification code. Its token is minted with the `enhanced_kyc` product claim.
- `SmileIDError#job_id`: the job id from the `SmileID-Job-ID` response header, or `nil` when the response had none. It is set on every error raised from an HTTP response. When `basic_kyc.verify_sync` or `enhanced_kyc.verify_sync` fails with a 408 or 424, or a 500 with a `job_id`, read the outcome with `verifications.retrieve(error.job_id)` instead of resubmitting. When `aml.submit_sync` fails with a 408, resubmit; a 500 with a `job_id` can be read the same way.
- `SmileID::Errors.job_id_from` and `SmileID::Errors.header_value`, which read a response header by name, ignoring case. `BasicKycResult`, `EnhancedKycResult` and `OneTimeAmlResult` read their response headers this way, so `.from` also accepts a plain hash of headers in any casing.

## [13.1.0] - 2026-11-19

### Added

- One-Time AML: `aml.submit` (async, result on the callback URL) and `aml.submit_sync` (result returned inline, with an optional `idempotency_key:`). The inline result is a `OneTimeAmlResult` that also carries the `SmileID-Job-ID`, `Response-Signature` and `Response-Timestamp` response headers.
- AML Monitoring: `aml_monitoring.submit` and `aml_monitoring.news`, which reads the news articles for one person in a monitoring result.
- `countries` and `aliases` are sent as JSON multipart parts, as the AML endpoints require.

### Fixed

- `aml_monitoring.news` now mints its token with the `aml` product claim, as the spec's `x-smile-token-product` requires. Each operation's product now comes from the generated operations table (`Operation#product`), and `Client::PRODUCT_BY_PATH` is derived from it.

## [13.0.0] - 2026-11-09

Version 12.2.0 was never published. Its changes are in this release, which is a major version because it breaks the 12.1.0 API.

### Breaking changes

- `biometric.authenticate` no longer takes `use_enrolled_image:`. Use `biometric_kyc.verify(use_enrolled_image: true, user_id: ...)` instead.
- `biometric.authenticate` now requires `selfie_image:` and `liveness_images:`. Pass both on every call.
- `SmileID::TokenManager` has been removed. The client now mints a token for each request, so you do not need to manage tokens.

### Changed

- Each request mints its own token, bound to that request's `user_id` and product, instead of reusing one cached token. A 401 is no longer retried with a refreshed token.
- A `user_id` that is empty or padded with whitespace raises `ValidationError` before any request is sent.
- `biometric.authenticate` takes `selfie_image:` and `liveness_images:` as required keywords.

### Added

- `biometric_kyc.verify(use_enrolled_image: true, user_id: ...)` verifies against the user's enrolled selfie; the grant is bound into the job's token and the selfie and liveness images may be omitted.

### Removed

- `use_enrolled_image` from `biometric.authenticate`; selfie and liveness images are now always required.

## [12.1.0] - 2026-10-01

### Added

- Residency Document Verification: `documents.verify_residency`.

## [12.0.0] - 2026-08-20

First public release.

### Products

- Enhanced KYC, Biometric KYC, Document Verification and Enhanced Document
  Verification.
- SmartSelfie enrollment, authentication and compare.

### Verifications

- Job status retrieval, plus a `wait_until_complete` helper that polls until
  a job reaches a terminal decision.
- Callback replay.
- User fraud reporting, with `flag_fraud` / `clear_fraud` convenience
  wrappers.

### Client

- Sandbox and production environments, with a `base_url` override for other
  hosts. `base_url` and callback URLs must be https, checked before any
  request is sent.
- Internal JWT authentication, cached and refreshed automatically on 401.
- Automatic retries with backoff for idempotent calls.
- Typed errors under `SmileID::Errors`, keyed on HTTP status.
- Bank codes, supported ID types and supported documents lookups.

[Unreleased]: https://github.com/smileidentity/smileid-sdk-ruby/compare/v13.7.0...HEAD
[13.7.0]: https://github.com/smileidentity/smileid-sdk-ruby/compare/v13.6.0...v13.7.0
[13.6.0]: https://github.com/smileidentity/smileid-sdk-ruby/compare/v13.5.0...v13.6.0
[13.5.0]: https://github.com/smileidentity/smileid-sdk-ruby/compare/v13.4.0...v13.5.0
[13.4.0]: https://github.com/smileidentity/smileid-sdk-ruby/compare/v13.3.0...v13.4.0
[13.3.0]: https://github.com/smileidentity/smileid-sdk-ruby/compare/v13.2.0...v13.3.0
[13.2.0]: https://github.com/smileidentity/smileid-sdk-ruby/compare/v13.1.0...v13.2.0
[13.1.0]: https://github.com/smileidentity/smileid-sdk-ruby/compare/v13.0.0...v13.1.0
[13.0.0]: https://github.com/smileidentity/smileid-sdk-ruby/compare/v12.1.0...v13.0.0
[12.1.0]: https://github.com/smileidentity/smileid-sdk-ruby/compare/v12.0.0...v12.1.0
[12.0.0]: https://github.com/smileidentity/smileid-sdk-ruby/releases/tag/v12.0.0
