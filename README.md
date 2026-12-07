# usesmileid

[![Gem Version](https://img.shields.io/gem/v/usesmileid.svg)](https://rubygems.org/gems/usesmileid)
[![License](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

Official Smile ID server-side SDK for Ruby, covering the V3 APIs.

The SDK handles authentication, request serialization, retries and typed errors so you can call Smile ID from Ruby with plain method calls. You never handle tokens yourself.

Requires Ruby 3.0 or later.

## Installation

Add the gem to your Gemfile:

```ruby
gem "usesmileid"
```

Or install it directly:

```bash
gem install usesmileid
```

## Getting started

Construct one client with your partner id and API key. The client is thread-safe and can be shared across your application.

```ruby
require "usesmileid"

smile = SmileID::Client.new(
  partner_id: "1234",
  api_key: ENV.fetch("SMILE_API_KEY"),
  environment: :sandbox,                              # default
  default_callback_url: "https://app.example.com/cb"  # optional
)
```

Partner ids are displayed zero-padded (for example 002) but must be passed without leading zeros (2).

Authentication is internal: before each request the SDK fetches a short-lived token from the API. A job's token is bound to that job's product and, when the job names one, its user; other calls get a token with neither. A 401 raises `AuthenticationError` without a retry. You never see or pass a token.

### Environment selection

The client uses the sandbox by default. Set `environment: :production` to go live. Only `:sandbox` and `:production` are named.

| Environment | Base URL |
|---|---|
| `:sandbox` (default) | `https://testapi.smileidentity.com` |
| `:production` | `https://api.smileidentity.com` |

Any other host needs an explicit `base_url:`, which wins over `environment`:

```ruby
smile = SmileID::Client.new(
  partner_id: "2",
  api_key: ENV.fetch("SMILE_API_KEY"),
  base_url: "https://your-environment.example.com"
)
```

A custom `base_url` must be an absolute https URL with no query string or fragment. There is deliberately no way to use plain http. Callback URLs (`default_callback_url` and any per-request `callback_url`) must also be https; an insecure callback raises a validation error before any request is sent.

Non-production environments match test identities on given names + last name + email; an unrecognised identity resolves to `block`.

### Other client options

| Option | Default | Purpose |
|---|---|---|
| `timeout` | 30 | Per-request timeout in seconds. Every method also accepts a per-call `timeout:` override. |
| `max_retries` | 2 | Retries for idempotent calls only: reads, `smile_links.update`, `aml.submit_sync` with an `idempotency_key:`, and the internal token fetch. Other job submissions are never retried automatically. |
| `http_client` | SDK default | Inject your own `Faraday::Connection` for testing or proxies. |

## Shared inputs

All verification submissions need consent and user details.

```ruby
consent = SmileID::Consent.granted(
  granted_at: Time.now.utc,
  notice_language: "EN",
  notice_privacy_policy_url: "https://example.com/privacy"
)

user_details = {
  given_names: "John",
  last_name: "Doe",
  email: "john@example.com"   # at least one of email / phone_number is required
}
```

Image inputs accept a file path (`"selfie.jpg"`), raw bytes, an IO object, or a hash such as `{ path: "front.png", content_type: "image/png" }`.

## Methods

### Enhanced KYC

```ruby
accepted = smile.enhanced_kyc.verify(
  country: "NG",
  id_type: "NIN",
  id_number: "12345678901",
  user_details: user_details,
  consent: consent,
  user_id: "user_01h8x9y2z3a4b5c6d7e8f9g0h1"  # optional
)
accepted.job_id     # => "job_..."
accepted.accepted?  # => true
```

`enhanced_kyc.verify_sync` takes the same arguments but returns the result in the response. The API ignores `callback_url` on this call, so the client's `default_callback_url` isn't sent. The result carries the `Response-Signature` and `Response-Timestamp` headers as `response_signature` and `response_timestamp`, so you can check them with your own webhook signature verification code. The SDK doesn't verify them. If the verification can't be completed, it raises `SmileID::Errors::SmileIDError` with `status_code` 424, 408 or 500. The job may still have run, and resubmitting runs and bills a second lookup, so don't resubmit automatically. On a 408 or 424 the job is recorded: read its outcome with `verifications.retrieve(error.job_id)`. Do the same for a 500 that has a `job_id`. A 500 with no `job_id` means the job wasn't created.

```ruby
result = smile.enhanced_kyc.verify_sync(
  country: "NG", id_type: "NIN", id_number: "12345678901",
  user_details: user_details, consent: consent
)
result.status   # => "clear", "block", "attention" or "error"
result.raw      # the full callback payload, including the ID authority's record
result.job_id   # from the SmileID-Job-ID header, else the body's job_id
```

```ruby
begin
  result = smile.enhanced_kyc.verify_sync(...)
rescue SmileID::Errors::SmileIDError => e
  # Only a 408, 424 or 500 that names a job has an outcome to read.
  raise unless [408, 424, 500].include?(e.status_code) && e.job_id

  status = smile.verifications.retrieve(e.job_id)  # don't resubmit
end
```

### Basic KYC

Basic KYC checks the details you submit against the ID authority's record and reports a match verdict per field. It never returns the record itself. `basic_kyc.verify` takes the same arguments as Enhanced KYC, apart from `user_id`, and sends the result to your callback URL:

```ruby
accepted = smile.basic_kyc.verify(
  country: "NG",
  id_type: "NIN",
  id_number: "12345678901",
  user_details: user_details,
  consent: consent,
  callback_url: "https://example.com/callback"  # optional if a default is configured
)
```

`basic_kyc.verify_sync` returns the result in the response. The API ignores `callback_url` on this call, so the client's `default_callback_url` isn't sent. If the verification can't be completed, it raises `SmileID::Errors::SmileIDError` with `status_code` 424, 408 or 500. The job may still have run, and resubmitting runs and bills a second lookup, so don't resubmit automatically. On a 408 or 424 the job is recorded: read its outcome with `verifications.retrieve(error.job_id)`. Do the same for a 500 that has a `job_id`. A 500 with no `job_id` means the job wasn't created.

```ruby
result = smile.basic_kyc.verify_sync(
  country: "NG", id_type: "NIN", id_number: "12345678901",
  user_details: user_details, consent: consent
)
result.status                         # => "clear", "block", "attention" or "error"
result.match_results["overall"]       # => "exact_match", "partial_match", "transposed", "no_match" or "not_provided"
result.job_id                         # from the SmileID-Job-ID header
```

```ruby
begin
  result = smile.basic_kyc.verify_sync(...)
rescue SmileID::Errors::SmileIDError => e
  # Only a 408, 424 or 500 that names a job has an outcome to read.
  raise unless [408, 424, 500].include?(e.status_code) && e.job_id

  status = smile.verifications.retrieve(e.job_id)  # don't resubmit
end
```

### AML screening

One-Time AML screens a name against sanctions, PEP and adverse-media lists. `aml.submit` queues the screening and the result goes to your callback URL:

```ruby
accepted = smile.aml.submit(
  countries: ["NG", "KE"],
  full_name: "John Doe",
  user_details: user_details,
  consent: consent,
  callback_url: "https://example.com/callback"  # optional if a default is configured
)
```

`aml.submit_sync` takes the same arguments but returns the result in the response, so `callback_url` is optional. Pass an `idempotency_key:` (16 to 128 characters of `A-Z a-z 0-9 - _`; any other key raises `ValidationError` before a request is sent) so a retry returns the original result instead of a second billed screening. With a key the SDK retries the call itself on connection errors and on 408, 429 and 5xx, up to `max_retries`; without one it never retries. A provider timeout raises `SmileID::Errors::SmileIDError` with `status_code` 408. Nothing is billed and the job is final in `error`, so resubmit rather than reading its status, with the same `idempotency_key:` to make the resubmission safe to repeat. A 500 that has a `job_id` means the job exists: read its outcome with `verifications.retrieve(error.job_id)`.

```ruby
result = smile.aml.submit_sync(
  countries: ["NG"], full_name: "John Doe",
  user_details: user_details, consent: consent,
  idempotency_key: "onboarding-8f14e45fceea167a"
)
result.status               # => "clear", "block", "attention" or "error"
result.no_of_persons_found  # => 0
result.job_id               # from the SmileID-Job-ID header
```

AML Monitoring enrols the person for ongoing screening. `aml_monitoring.submit` takes the same arguments (`full_name:` is optional with `search_existing_user: true` and a `user_id:`). `aml_monitoring.news` reads the news articles behind a person reference in a result:

```ruby
smile.aml_monitoring.submit(countries: ["NG"], full_name: "Jane Doe",
                            user_details: user_details, consent: consent)
news = smile.aml_monitoring.news("a1b2c3d4e5", "ref_001", news_category: "financial_crime", page: 1, limit: 25)
news.news.first.title
```

### Address and phone verification

`address.verify` checks an address against the address on record with a data provider. A Nigerian address is identified by `utility_number`, `utility_provider` and `utility_type` (`"PrePaid"` or `"PostPaid"`), a South African one by `id_number`. The result arrives on your callback URL:

```ruby
accepted = smile.address.verify(
  address: "12 Marina Rd, Lagos", country: "NG",
  utility_number: "45012345678", utility_provider: "ikeja_electric", utility_type: "PrePaid",
  user_details: user_details, consent: consent,
  callback_url: "https://example.com/callback"  # optional if a default is configured
)
accepted.job_id
```

`phone.verify` checks that a phone number is registered to the person. `phone_number` is the number to check; `operator:` (`"MTN"`, `"VODAFONE"` or `"AIRTELTIGO"`) is required for Ghana and `id_number:` for Kenya:

```ruby
smile.phone.verify(country: "GH", phone_number: "+233241234567", operator: "MTN",
                   user_details: user_details, consent: consent)
```

Both take an optional `user_id:`, sent in the request body.

### Smile Links

`smile_links` manages hosted verification links. `create` returns the link URL and its `ref_id`; `get`, `list` and `update` work on a link by `ref_id`:

```ruby
created = smile.smile_links.create(
  id_types: [{ country: "NG", id_type: "NIN", verification_method: "enhanced_kyc" }],
  name: "Onboarding", notice_privacy_policy_url: "https://example.com/privacy",
  is_single_use: false
)
created.link                                  # the URL to give the end user
link = smile.smile_links.get(created.ref_id)
page = smile.smile_links.list(limit: 20, page: 1, single_use: false)
page.links.first.total_jobs                   # outcome counts are on listed links
page.meta["total_pages"]
smile.smile_links.update(created.ref_id, is_disabled: true)  # or id_types: [...]
```

### Document verification

```ruby
accepted = smile.documents.verify(
  selfie_image: "selfie.jpg",
  liveness_images: ["live1.jpg", "live2.jpg", "live3.jpg",
                    "live4.jpg", "live5.jpg", "live6.jpg"],
  document: "doc_front.jpg",
  document_back: "doc_back.jpg",  # optional
  country: "NG",
  user_details: user_details,
  consent: consent
)
```

To compare the document against a user's enrolled selfie instead of a fresh capture, set `use_enrolled_image: true` and pass the enrolled `user_id`. The SDK then does not send `selfie_image`, which the API would ignore. `liveness_images` may be left out, or sent to be checked against the enrolled selfie. If the user has no enrolled selfie, the job ends with status `error`. The same option works on `verify_enhanced` and `verify_residency`.

```ruby
accepted = smile.documents.verify(
  use_enrolled_image: true,
  user_id: "user-123",
  document: "doc_front.jpg",
  country: "NG",
  user_details: user_details,
  consent: consent
)
```

### Enhanced document verification

Same shape as document verification, but `id_type` is required.

```ruby
accepted = smile.documents.verify_enhanced(
  id_type: "PASSPORT",
  selfie_image: "selfie.jpg",
  liveness_images: ["live1.jpg", "live2.jpg", "live3.jpg",
                    "live4.jpg", "live5.jpg", "live6.jpg"],
  document: "doc_front.jpg",
  country: "NG",
  user_details: user_details,
  consent: consent
)
```

### Residency document verification

Same shape as enhanced document verification, plus the `visa` endorsed in the
passport (JPEG or PNG). `id_type` is optional and defaults to `PASSPORT`, the
only value accepted. The visa details arrive in
`additional_documents` on the callback.

```ruby
accepted = smile.documents.verify_residency(
  selfie_image: "selfie.jpg",
  liveness_images: ["live1.jpg", "live2.jpg", "live3.jpg",
                    "live4.jpg", "live5.jpg", "live6.jpg"],
  document: "passport.jpg",
  visa: "visa.jpg",
  country: "ZA",
  user_details: user_details,
  consent: consent
)
```

### Biometric KYC

```ruby
accepted = smile.biometric_kyc.verify(
  selfie_image: "selfie.jpg",
  liveness_images: ["live1.jpg", "live2.jpg", "live3.jpg",
                    "live4.jpg", "live5.jpg", "live6.jpg"],
  country: "NG",
  id_type: "NIN",
  id_number: "12345678901",
  user_details: user_details,
  consent: consent
)
```

To verify against a user's enrolled selfie instead of a fresh capture, set `use_enrolled_image: true` and pass the enrolled `user_id`; the selfie and liveness images may then be omitted.

```ruby
accepted = smile.biometric_kyc.verify(
  use_enrolled_image: true,
  user_id: "user-42",
  country: "NG",
  id_type: "NIN",
  id_number: "12345678901",
  user_details: user_details,
  consent: consent
)
```

### Biometric enrollment

```ruby
accepted = smile.biometric.enroll(
  selfie_image: "selfie.jpg",
  liveness_images: ["live1.jpg", "live2.jpg", "live3.jpg",
                    "live4.jpg", "live5.jpg", "live6.jpg"],
  user_details: user_details,
  consent: consent,
  user_id: "user-42"  # optional partner-provided id
)
```

To let a passing job replace the selfie of a user who is already enrolled, set `allow_new_enroll: true` and pass that user's `user_id`. `biometric.compare` takes the same option. The SDK sends it on the token request, the only place the API accepts it.

### Biometric authentication

`user_id` is required and must match an enrolled user. The selfie and liveness images are always required.

```ruby
accepted = smile.biometric.authenticate(
  user_id: "user-42",
  selfie_image: "selfie.jpg",
  liveness_images: ["live1.jpg", "live2.jpg", "live3.jpg",
                    "live4.jpg", "live5.jpg", "live6.jpg"],
  user_details: user_details,
  consent: consent
)
```

### Biometric compare

```ruby
accepted = smile.biometric.compare(
  selfie_image: "selfie.jpg",
  comparison_image: "id_photo.jpg",
  comparison_image_type: "ID_PHOTO",  # DOCUMENT | ID_PHOTO | PORTRAIT
  user_details: user_details,
  consent: consent
)
```

### Check a verification's status

```ruby
status = smile.verifications.retrieve("job_01h8x9y2z3a4b5c6d7e8f9g0h1")
status.status      # "processing", "not_found", or the decision: "clear", "block", "attention", "error"
status.complete?   # true when terminal, i.e. neither processing nor not_found
status.message     # e.g. "Job completed"
status.created_at  # when the API generated this response, e.g. "2026-07-07T12:34:56.000Z"
```

A job the API does not know yet returns a status of `not_found` rather than raising an error, so you can poll safely right after submission.

### Wait for a verification to complete

```ruby
status = smile.verifications.wait_until_complete(
  "job_01h8x9y2z3a4b5c6d7e8f9g0h1",
  interval: 2,   # seconds between polls (default 2)
  timeout: 60    # give up after this many seconds (default 60)
)
```

Polling stops as soon as the job reaches a terminal decision (`clear`, `block`, `attention` or `error`). Raises `SmileID::Errors::TimeoutError` if the job does not complete in time. Pass `treat_not_found_as_pending: false` to return immediately when the job is unknown instead of polling on.

### Replay a callback

```ruby
smile.verifications.replay(
  "job_01h8x9y2z3a4b5c6d7e8f9g0h1",
  callback_url: "https://app.example.com/cb"  # optional override
)
```

Replaying a job that is still processing raises `SmileID::Errors::ConflictError`.

### Report user fraud

```ruby
smile.users.report_fraud(
  "user-42",
  is_fraud: true,
  reason: "ACCOUNT_TAKEOVER",
  reported_by: "risk@example.com"
)
```

Or use the convenience wrappers:

```ruby
smile.users.flag_fraud("user-42", reason: "ACCOUNT_TAKEOVER", reported_by: "risk@example.com")
smile.users.clear_fraud("user-42", notes: "Cleared after review", reported_by: "risk@example.com")
```

When flagging, `reason` is required (and `notes` too if the reason is `OTHER`). When clearing, `notes` is required.

### Services

Bank codes, supported ID types and supported documents need no authentication.

```ruby
smile.services.bank_codes(country: "NG").bank_codes
# => [{ "code" => "044", "country" => "NG", "name" => "Access Bank" }, ...]

smile.services.supported_id_types(country: "NG").id_types
# => [{ "country" => "NG", "type" => "BVN", "label" => ..., "regex" => ..., ... }, ...]

smile.services.supported_documents(country_code: "NG").valid_documents
# => [{ "country" => { "code" => "NG", ... }, "id_types" => [...] }, ...]

smile.services.id_status(country: "NG", id_type: "BVN")
# => #<IdStatusResponse last_known_status="online" last_hour_success_rate="95%" ...>

# Sandbox only: fake the provider's state to test how your flow handles it.
# One of online (the default), interruption, offline or no_data (a 400 error).
smile.services.id_status(country: "NG", id_type: "BVN", sandbox_status: "offline")

smile.services.reset_id_number_rate_limit(country: "NG", id_type: "BVN", id_number: "00000000000")
# => #<RateLimitResetResponse message="Rate limit reset successful" status="OK">
```

## Error handling

Every API failure raises a typed error under `SmileID::Errors`, keyed on the HTTP status:

| Error | Raised on |
|---|---|
| `InvalidRequestError` | 400, 415, and failed client-side validation (`ValidationError` subclass) |
| `AuthenticationError` | 401 |
| `PaymentRequiredError` | 402 — insufficient wallet balance |
| `PermissionError` | 403 |
| `NotFoundError` | 404 (except `verifications.retrieve`, which returns a `not_found` status) |
| `ConflictError` | 409 — for example replaying a job that is still processing |
| `PayloadTooLargeError` | 413 |
| `RateLimitError` | 429 |
| `APIError` | any 5xx |
| `ConnectionError` | network failure or timeout with no HTTP response |
| `TimeoutError` | `wait_until_complete` deadline passed (no HTTP response) |
| `UnexpectedResponseError` | a 2xx response whose body is not the expected JSON object, for example proxy interference |

Each error exposes `status_code`, `status`, `message`, `code`, `request_id`, `job_id` and `raw_body`. `job_id` comes from the `SmileID-Job-ID` response header and is `nil` when the response had none.

```ruby
begin
  smile.enhanced_kyc.verify(...)
rescue SmileID::Errors::PaymentRequiredError => e
  e.status_code  # 402
  e.message      # "Insufficient wallet balance."
rescue SmileID::Errors::SmileIDError => e
  # catch-all for anything the API raised
end
```

## Telemetry

The SDK sends three telemetry headers on every request: `SmileID-Source-SDK` (`ruby`), `SmileID-Source-SDK-Version` and a `User-Agent` identifying the SDK and Ruby version. These identify the SDK for observability. They are never used for authentication and carry no personal data.

## Development

```bash
bundle install
bundle exec rspec     # unit tests, fully offline
bundle exec rubocop
```

The end-to-end sandbox test runs only when `SMILE_PARTNER_ID` and `SMILE_API_KEY` are set in the environment; otherwise it skips. Set `SMILE_BASE_URL` to run it against a host other than the sandbox.

## Contributing

See [SECURITY.md](SECURITY.md) for how to report a security issue.
