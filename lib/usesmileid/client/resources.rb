# frozen_string_literal: true

module SmileID
  # Resource namespaces exposing the public SDK surface (spec section 4).
  # Each maps a verb to an operation, coerces and validates input, and wraps the
  # response in a typed model.
  module Resources
    # Shared behaviour for all resources.
    class Base
      def initialize(client)
        @client = client
      end

      private

      def coerce_consent(consent)
        Consent.coerce(consent)
      end

      def coerce_user_details(user_details)
        UserDetails.coerce(user_details)
      end

      # Use an explicit callback_url, else fall back to the configured default.
      # Per-request callback URLs must be https (fleet standard); validated
      # before any request is made. The default was validated at construction.
      def resolve_callback(callback_url)
        Config.validate_callback_url!(callback_url) if callback_url
        callback_url || @client.config.default_callback_url
      end

      def require_images!(selfie_image, liveness_images, condition = nil)
        return unless selfie_image.nil? || liveness_images.nil? || Array(liveness_images).empty?

        message = ['selfie_image and liveness_images are required', condition].compact.join(' ')
        raise Errors::ValidationError.new(message)
      end

      # use_enrolled_image is a token grant for one named user. Checked before
      # any request is made.
      def check_enrolled_image!(use_enrolled_image, user_id)
        unless [true, false].include?(use_enrolled_image)
          raise Errors::ValidationError.new('use_enrolled_image must be true or false')
        end
        return unless use_enrolled_image && user_id.to_s.strip.empty?

        raise Errors::ValidationError.new('user_id is required when use_enrolled_image is true')
      end

      def accepted(response)
        Generated::Models::AcceptedResponse.from(response.json)
      end
    end

    # POST /v3/enhanced_kyc and /v3/enhanced_kyc/sync
    class EnhancedKyc < Base
      # Queues an Enhanced KYC verification. The result arrives on callback_url.
      def verify(country:, id_type:, id_number:, user_details:, consent:,
                 callback_url: nil, bank_code: nil, operator: nil,
                 partner_params: nil, metadata: nil, device_details: nil, user_id: nil, timeout: nil)
        form = enhanced_kyc_form(
          country: country, id_type: id_type, id_number: id_number,
          user_details: user_details, consent: consent,
          callback_url: resolve_callback(callback_url), bank_code: bank_code,
          operator: operator, partner_params: partner_params, metadata: metadata,
          device_details: device_details, user_id: user_id
        )
        accepted(@client.call(:enhanced_kyc, form: form, timeout: timeout))
      end

      # Runs the same verification and returns the result in the response.
      # The API ignores callback_url here, so the client's default callback
      # URL is never sent; a callback_url passed on the call is checked and
      # sent as given. A verification that could not be completed raises
      # SmileIDError with status_code 424, 408 or 500. The job may still have
      # run, and resubmitting runs and bills a second lookup, so don't
      # resubmit automatically: read the outcome with
      # verifications.retrieve(error.job_id). A 500 with no job_id means the
      # job was not created.
      def verify_sync(country:, id_type:, id_number:, user_details:, consent:,
                      callback_url: nil, bank_code: nil, operator: nil,
                      partner_params: nil, metadata: nil, device_details: nil, user_id: nil, timeout: nil)
        Config.validate_callback_url!(callback_url) if callback_url
        form = enhanced_kyc_form(
          country: country, id_type: id_type, id_number: id_number,
          user_details: user_details, consent: consent, callback_url: callback_url,
          bank_code: bank_code, operator: operator, partner_params: partner_params,
          metadata: metadata, device_details: device_details, user_id: user_id
        )
        response = @client.call(:enhanced_kyc_sync, form: form, timeout: timeout)
        Generated::Models::EnhancedKycResult.from(response.json, response.headers)
      end

      private

      def enhanced_kyc_form(country:, id_type:, id_number:, user_details:, consent:, callback_url:,
                            bank_code:, operator:, partner_params:, metadata:, device_details:, user_id:)
        {
          'country' => country,
          'id_type' => id_type,
          'id_number' => id_number,
          'user_id' => user_id,
          'user_details' => coerce_user_details(user_details),
          'consent' => coerce_consent(consent),
          'callback_url' => callback_url,
          'bank_code' => bank_code,
          'operator' => operator,
          'partner_params' => partner_params,
          'metadata' => metadata,
          'device_details' => device_details
        }.compact
      end
    end

    # POST /v3/basic_kyc and /v3/basic_kyc/sync
    class BasicKyc < Base
      # Queues a Basic KYC verification. The result arrives on callback_url.
      def verify(country:, id_type:, id_number:, user_details:, consent:,
                 callback_url: nil, bank_code: nil, operator: nil,
                 partner_params: nil, metadata: nil, device_details: nil, timeout: nil)
        form = basic_kyc_form(
          country: country, id_type: id_type, id_number: id_number,
          user_details: user_details, consent: consent,
          callback_url: resolve_callback(callback_url), bank_code: bank_code,
          operator: operator, partner_params: partner_params, metadata: metadata,
          device_details: device_details
        )
        accepted(@client.call(:basic_kyc, form: form, timeout: timeout))
      end

      # Runs the same verification and returns the result in the response.
      # The API ignores callback_url here, so the client's default callback
      # URL is never sent; a callback_url passed on the call is checked and
      # sent as given. A verification that could not be completed raises
      # SmileIDError with status_code 424, 408 or 500. The job may still have
      # run, and resubmitting runs and bills a second lookup, so don't
      # resubmit automatically: read the outcome with
      # verifications.retrieve(error.job_id). A 500 with no job_id means the
      # job was not created.
      def verify_sync(country:, id_type:, id_number:, user_details:, consent:,
                      callback_url: nil, bank_code: nil, operator: nil,
                      partner_params: nil, metadata: nil, device_details: nil, timeout: nil)
        Config.validate_callback_url!(callback_url) if callback_url
        form = basic_kyc_form(
          country: country, id_type: id_type, id_number: id_number,
          user_details: user_details, consent: consent, callback_url: callback_url,
          bank_code: bank_code, operator: operator, partner_params: partner_params,
          metadata: metadata, device_details: device_details
        )
        response = @client.call(:basic_kyc_sync, form: form, timeout: timeout)
        Generated::Models::BasicKycResult.from(response.json, response.headers)
      end

      private

      def basic_kyc_form(country:, id_type:, id_number:, user_details:, consent:, callback_url:,
                         bank_code:, operator:, partner_params:, metadata:, device_details:)
        {
          'country' => country,
          'id_type' => id_type,
          'id_number' => id_number,
          'user_details' => coerce_user_details(user_details),
          'consent' => coerce_consent(consent),
          'callback_url' => callback_url,
          'bank_code' => bank_code,
          'operator' => operator,
          'partner_params' => partner_params,
          'metadata' => metadata,
          'device_details' => device_details
        }.compact
      end
    end

    # POST /v3/document_verification, /v3/enhanced_document_verification and
    # /v3/residency_document_verification
    #
    # selfie_image and liveness_images are optional, as in the spec. The API
    # requires them unless the job's token grants use_enrolled_image. With
    # use_enrolled_image: true the document is compared against user_id's
    # enrolled selfie: selfie_image is not sent, because the API would ignore
    # it, and liveness_images may be left out or sent to be checked against
    # the enrolled selfie. The grant is bound into this job's token, never
    # sent in the body.
    class Documents < Base
      def verify(document:, consent:, country:, user_details:, selfie_image: nil, liveness_images: nil,
                 document_back: nil, id_type: nil, callback_url: nil, use_enrolled_image: false,
                 partner_params: nil, metadata: nil, device_details: nil, user_id: nil, timeout: nil)
        check_enrolled_image!(use_enrolled_image, user_id)
        form = document_form(
          selfie_image: selfie_image, liveness_images: liveness_images, document: document,
          document_back: document_back, consent: consent, country: country, id_type: id_type,
          user_details: user_details, callback_url: callback_url, use_enrolled_image: use_enrolled_image,
          partner_params: partner_params, metadata: metadata, device_details: device_details, user_id: user_id
        )
        submit(:document_verification, form, use_enrolled_image, timeout)
      end

      # id_type is REQUIRED for enhanced document verification (spec section 6.3).
      def verify_enhanced(id_type:, document:, consent:, country:, user_details:,
                          selfie_image: nil, liveness_images: nil, document_back: nil, callback_url: nil,
                          use_enrolled_image: false, partner_params: nil, metadata: nil,
                          device_details: nil, user_id: nil,
                          timeout: nil)
        if id_type.to_s.empty?
          raise Errors::ValidationError.new('id_type is required for enhanced document verification')
        end

        check_enrolled_image!(use_enrolled_image, user_id)
        form = document_form(
          selfie_image: selfie_image, liveness_images: liveness_images, document: document,
          document_back: document_back, consent: consent, country: country, id_type: id_type,
          user_details: user_details, callback_url: callback_url, use_enrolled_image: use_enrolled_image,
          partner_params: partner_params, metadata: metadata, device_details: device_details, user_id: user_id
        )
        submit(:enhanced_document_verification, form, use_enrolled_image, timeout)
      end

      # POST /v3/residency_document_verification. The document is a passport
      # and the visa endorsed in it is read as well, so id_type defaults to, and must be, PASSPORT.
      def verify_residency(document:, visa:, consent:, country:, user_details:,
                           selfie_image: nil, liveness_images: nil, id_type: 'PASSPORT', document_back: nil,
                           callback_url: nil, use_enrolled_image: false, partner_params: nil, metadata: nil,
                           device_details: nil,
                           user_id: nil, timeout: nil)
        id_type = 'PASSPORT' if id_type.to_s.empty?
        unless id_type.to_s == 'PASSPORT'
          raise Errors::ValidationError.new('id_type must be PASSPORT for residency document verification')
        end
        if visa.nil? || (visa.respond_to?(:empty?) && visa.empty?)
          raise Errors::ValidationError.new('visa is required for residency document verification')
        end

        check_enrolled_image!(use_enrolled_image, user_id)
        form = document_form(
          selfie_image: selfie_image, liveness_images: liveness_images, document: document,
          document_back: document_back, consent: consent, country: country, id_type: id_type,
          user_details: user_details, callback_url: callback_url, use_enrolled_image: use_enrolled_image,
          partner_params: partner_params, metadata: metadata, device_details: device_details, user_id: user_id
        ).merge('visa' => visa)
        submit(:residency_document_verification, form, use_enrolled_image, timeout)
      end

      private

      def submit(op_key, form, use_enrolled_image, timeout)
        accepted(@client.call(op_key, form: form, timeout: timeout, use_enrolled_image: use_enrolled_image))
      end

      def document_form(selfie_image:, liveness_images:, document:, document_back:, consent:,
                        country:, id_type:, user_details:, callback_url:, use_enrolled_image:,
                        partner_params:, metadata:, device_details:, user_id:)
        {
          'country' => country,
          'id_type' => id_type,
          'user_id' => user_id,
          'selfie_image' => (selfie_image unless use_enrolled_image),
          'liveness_images' => liveness_images,
          'document' => document,
          'document_back' => document_back,
          'user_details' => coerce_user_details(user_details),
          'consent' => coerce_consent(consent),
          'callback_url' => resolve_callback(callback_url),
          'partner_params' => partner_params,
          'metadata' => metadata,
          'device_details' => device_details
        }.compact
      end
    end

    # POST /v3/biometric_kyc
    class BiometricKyc < Base
      # With use_enrolled_image: true the job verifies against user_id's enrolled
      # selfie, so the images may be omitted. The grant is bound into this job's
      # token, never sent in the body. user_id goes in the body.
      def verify(consent:, country:, id_type:, id_number:, user_details:,
                 selfie_image: nil, liveness_images: nil, use_enrolled_image: false,
                 callback_url: nil, sandbox_result: nil,
                 partner_params: nil, metadata: nil, device_details: nil, user_id: nil, timeout: nil)
        check_enrolled_image!(use_enrolled_image, user_id)
        unless use_enrolled_image
          require_images!(selfie_image, liveness_images, 'unless use_enrolled_image is true')
        end

        form = {
          'country' => country,
          'id_type' => id_type,
          'id_number' => id_number,
          'user_id' => user_id,
          'selfie_image' => selfie_image,
          'liveness_images' => liveness_images,
          'user_details' => coerce_user_details(user_details),
          'consent' => coerce_consent(consent),
          'callback_url' => resolve_callback(callback_url),
          'sandbox_result' => sandbox_result,
          'partner_params' => partner_params,
          'metadata' => metadata,
          'device_details' => device_details
        }.compact
        accepted(@client.call(:biometric_kyc, form: form, timeout: timeout,
                                              use_enrolled_image: use_enrolled_image))
      end
    end

    # POST /v3/registration, /v3/authentication, /v3/compare
    class Biometric < Base
      # user_id goes in the body. allow_new_enroll: true lets a passing job
      # replace an enrolled user's selfie; it needs user_id and is bound into
      # this job's token, never sent in the body.
      def enroll(selfie_image:, liveness_images:, consent:, user_details:,
                 allow_new_enroll: nil, callback_url: nil, sandbox_result: nil,
                 partner_params: nil, metadata: nil, device_details: nil, user_id: nil, timeout: nil)
        validate_allow_new_enroll!(allow_new_enroll, user_id)
        form = {
          'selfie_image' => selfie_image,
          'liveness_images' => liveness_images,
          'user_id' => user_id,
          'user_details' => coerce_user_details(user_details),
          'consent' => coerce_consent(consent),
          'callback_url' => resolve_callback(callback_url),
          'sandbox_result' => sandbox_result,
          'partner_params' => partner_params,
          'metadata' => metadata,
          'device_details' => device_details
        }.compact
        accepted(@client.call(:registration, form: form, timeout: timeout,
                                             allow_new_enroll: allow_new_enroll))
      end

      # user_id goes in the BODY here (required), not the User-ID header.
      def authenticate(user_id:, consent:, user_details:, selfie_image:, liveness_images:,
                       callback_url: nil, sandbox_result: nil,
                       partner_params: nil, metadata: nil, device_details: nil, timeout: nil)
        require_images!(selfie_image, liveness_images)
        form = {
          'user_id' => user_id,
          'selfie_image' => selfie_image,
          'liveness_images' => liveness_images,
          'user_details' => coerce_user_details(user_details),
          'consent' => coerce_consent(consent),
          'callback_url' => resolve_callback(callback_url),
          'sandbox_result' => sandbox_result,
          'partner_params' => partner_params,
          'metadata' => metadata,
          'device_details' => device_details
        }.compact
        accepted(@client.call(:authentication, form: form, timeout: timeout))
      end

      # user_id is optional here, and goes in the BODY when present. As with
      # enroll, allow_new_enroll is bound into the token and needs user_id.
      def compare(selfie_image:, comparison_image:, comparison_image_type:, consent:, user_details:,
                  liveness_images: nil, allow_new_enroll: nil, user_id: nil, callback_url: nil,
                  sandbox_result: nil, partner_params: nil, metadata: nil, device_details: nil, timeout: nil)
        validate_allow_new_enroll!(allow_new_enroll, user_id)
        form = {
          'selfie_image' => selfie_image,
          'comparison_image' => comparison_image,
          'comparison_image_type' => comparison_image_type,
          'liveness_images' => liveness_images,
          'user_details' => coerce_user_details(user_details),
          'consent' => coerce_consent(consent),
          'user_id' => user_id,
          'callback_url' => resolve_callback(callback_url),
          'sandbox_result' => sandbox_result,
          'partner_params' => partner_params,
          'metadata' => metadata,
          'device_details' => device_details
        }.compact
        accepted(@client.call(:compare, form: form, timeout: timeout,
                                        allow_new_enroll: allow_new_enroll))
      end

      private

      # Checked before the images are read into the request body.
      def validate_allow_new_enroll!(allow_new_enroll, user_id)
        unless [nil, true, false].include?(allow_new_enroll)
          raise Errors::ValidationError.new('allow_new_enroll must be true or false')
        end
        return unless allow_new_enroll && user_id.to_s.strip.empty?

        raise Errors::ValidationError.new('user_id is required when allow_new_enroll is true')
      end
    end

    # POST /v3/address
    class Address < Base
      UTILITY_TYPES = %w[PrePaid PostPaid].freeze

      # Queues an address verification. The result arrives on callback_url. A
      # Nigerian address is identified by utility_number with utility_provider
      # and utility_type; a South African one by id_number. user_id goes in the
      # body, and is minted for you when omitted.
      def verify(address:, country:, user_details:, consent:, id_number: nil, utility_number: nil,
                 utility_provider: nil, utility_type: nil, user_id: nil, callback_url: nil,
                 partner_params: nil, metadata: nil, device_details: nil, timeout: nil)
        if id_number.to_s.empty? && utility_number.to_s.empty?
          raise Errors::ValidationError.new('either id_number or utility_number is required')
        end
        if utility_type && !UTILITY_TYPES.include?(utility_type.to_s)
          raise Errors::ValidationError.new("utility_type must be one of #{UTILITY_TYPES.join(', ')}")
        end

        form = {
          'address' => address,
          'country' => country,
          'id_number' => id_number,
          'utility_number' => utility_number,
          'utility_provider' => utility_provider,
          'utility_type' => utility_type,
          'user_id' => user_id,
          'user_details' => coerce_user_details(user_details),
          'consent' => coerce_consent(consent),
          'callback_url' => resolve_callback(callback_url),
          'partner_params' => partner_params,
          'metadata' => metadata,
          'device_details' => device_details
        }.compact
        accepted(@client.call(:address_verification, form: form, timeout: timeout))
      end
    end

    # POST /v3/phone
    class Phone < Base
      OPERATORS = %w[MTN VODAFONE AIRTELTIGO].freeze

      # Queues a phone number verification. The result arrives on callback_url.
      # phone_number is the number to check, in E.164 format; the phone number in
      # user_details is the person's contact number. operator is required for
      # Ghana and id_number for Kenya. user_id goes in the body.
      def verify(country:, phone_number:, user_details:, consent:, operator: nil, id_number: nil,
                 user_id: nil, callback_url: nil, partner_params: nil, metadata: nil,
                 device_details: nil, timeout: nil)
        if country.to_s == 'KE' && id_number.to_s.empty?
          raise Errors::ValidationError.new('id_number is required for KE')
        end
        if operator && !OPERATORS.include?(operator.to_s)
          raise Errors::ValidationError.new("operator must be one of #{OPERATORS.join(', ')}")
        end

        form = {
          'country' => country,
          'phone_number' => phone_number,
          'operator' => operator,
          'id_number' => id_number,
          'user_id' => user_id,
          'user_details' => coerce_user_details(user_details),
          'consent' => coerce_consent(consent),
          'callback_url' => resolve_callback(callback_url),
          'partner_params' => partner_params,
          'metadata' => metadata,
          'device_details' => device_details
        }.compact
        accepted(@client.call(:phone_verification, form: form, timeout: timeout))
      end
    end

    # /v3/smile_links: hosted verification links you hand to end users.
    class SmileLinks < Base
      # id_types is an array of { country:, id_type:, verification_method: }
      # hashes. expires_at may be a Time or an ISO 8601 string. Returns a
      # SmileLinkCreated; read the full link with get(ref_id).
      def create(id_types:, name:, notice_privacy_policy_url:, is_single_use:, company_name: nil,
                 callback_url: nil, description: nil, expires_at: nil, logo_url: nil,
                 redirect_url: nil, theme_color: nil, partner_params: nil, user_id: nil, timeout: nil)
        require_id_types!(id_types)
        form = {
          'id_types' => id_types,
          'name' => name,
          'company_name' => company_name,
          'notice_privacy_policy_url' => notice_privacy_policy_url,
          'is_single_use' => is_single_use,
          'callback_url' => resolve_callback(callback_url),
          'description' => description,
          'expires_at' => expires_at.respond_to?(:getutc) ? expires_at.getutc.iso8601(3) : expires_at,
          'logo_url' => logo_url,
          'redirect_url' => redirect_url,
          'theme_color' => theme_color,
          'partner_params' => partner_params,
          'user_id' => user_id
        }.compact
        response = @client.call(:create_smile_link, form: form, timeout: timeout)
        Generated::Models::SmileLinkCreated.from(response.json)
      end

      # One page of links. limit is 1 to 100 (default 20) and page starts at 1.
      # single_use: true or false filters; omit it to list both.
      def list(limit: nil, page: nil, single_use: nil, timeout: nil)
        query = { 'limit' => limit, 'page' => page, 'single_use' => single_use }.compact
        response = @client.call(:list_smile_links, query: query, timeout: timeout)
        Generated::Models::SmileLinkList.from(response.json)
      end

      def get(ref_id, timeout: nil)
        response = @client.call(:get_smile_link, path_params: { 'ref_id' => ref_id }, timeout: timeout)
        Generated::Models::SmileLink.from(response.json)
      end

      # Replaces the link's id_types, and/or disables (is_disabled: true) or
      # re-enables (false) it. At least one is required. Returns the updated link.
      def update(ref_id, id_types: nil, is_disabled: nil, timeout: nil)
        if id_types.nil? && is_disabled.nil?
          raise Errors::ValidationError.new('at least one of id_types or is_disabled is required')
        end

        require_id_types!(id_types) unless id_types.nil?
        form = { 'id_types' => id_types, 'is_disabled' => is_disabled }.compact
        response = @client.call(:update_smile_link, path_params: { 'ref_id' => ref_id },
                                                    form: form, timeout: timeout)
        Generated::Models::SmileLink.from(response.json)
      end

      private

      def require_id_types!(id_types)
        return unless !id_types.is_a?(Array) || id_types.empty?

        raise Errors::ValidationError.new('id_types must be a non-empty array')
      end
    end

    # POST /v3/aml and /v3/aml/sync
    class Aml < Base
      IDEMPOTENCY_KEY = /\A[A-Za-z0-9_-]{16,128}\z/
      private_constant :IDEMPOTENCY_KEY

      # Queues a One-Time AML screening. The result arrives on callback_url.
      def submit(countries:, full_name:, user_details:, consent:, birth_year: nil,
                 strict_match: nil, aliases: nil, search_existing_user: nil,
                 callback_url: nil, partner_params: nil, metadata: nil,
                 device_details: nil, user_id: nil, timeout: nil)
        form = aml_form(
          countries: countries, full_name: full_name, user_details: user_details,
          consent: consent, birth_year: birth_year, strict_match: strict_match,
          aliases: aliases, search_existing_user: search_existing_user,
          callback_url: resolve_callback(callback_url), partner_params: partner_params,
          metadata: metadata, device_details: device_details, user_id: user_id
        )
        accepted(@client.call(:one_time_aml, form: form, timeout: timeout))
      end

      # Runs the same screening and returns the terminal result in the response.
      # callback_url is optional: no callback is sent, but a given one is kept
      # for replay. Send the same idempotency_key on a retry to get the original
      # result instead of a second, billed screening. With an idempotency_key
      # the call is retried like a GET, on connection errors and on 408, 429
      # and 5xx; without one it is never retried. A provider timeout raises
      # SmileIDError with status_code 408; nothing is billed and the job is
      # final in `error`, so resubmit rather than poll. A 500 with a job_id
      # can be read with verifications.retrieve(error.job_id).
      def submit_sync(countries:, full_name:, user_details:, consent:, birth_year: nil,
                      strict_match: nil, aliases: nil, search_existing_user: nil,
                      callback_url: nil, partner_params: nil, metadata: nil,
                      device_details: nil, user_id: nil,
                      idempotency_key: nil, timeout: nil)
        Config.validate_callback_url!(callback_url) if callback_url
        if !idempotency_key.nil? && !IDEMPOTENCY_KEY.match?(idempotency_key.to_s)
          raise Errors::ValidationError.new(
            'idempotency_key must be 16 to 128 characters of A-Z, a-z, 0-9, - and _'
          )
        end

        form = aml_form(
          countries: countries, full_name: full_name, user_details: user_details,
          consent: consent, birth_year: birth_year, strict_match: strict_match,
          aliases: aliases, search_existing_user: search_existing_user,
          callback_url: callback_url, partner_params: partner_params,
          metadata: metadata, device_details: device_details, user_id: user_id
        )
        extra_headers = idempotency_key ? { 'SmileID-Idempotency-Key' => idempotency_key } : nil
        response = @client.call(:one_time_aml_sync, form: form, timeout: timeout,
                                                    extra_headers: extra_headers)
        Generated::Models::OneTimeAmlResult.from(response.json, response.headers)
      end

      private

      def aml_form(countries:, full_name:, user_details:, consent:, birth_year:, strict_match:,
                   aliases:, search_existing_user:, callback_url:, partner_params:, metadata:,
                   device_details:, user_id:)
        {
          'countries' => countries,
          'full_name' => full_name,
          'birth_year' => birth_year,
          'strict_match' => strict_match,
          'aliases' => aliases,
          'search_existing_user' => search_existing_user,
          'user_id' => user_id,
          'user_details' => coerce_user_details(user_details),
          'consent' => coerce_consent(consent),
          'callback_url' => callback_url,
          'partner_params' => partner_params,
          'metadata' => metadata,
          'device_details' => device_details
        }.compact
      end
    end

    # POST /v3/aml/monitoring and GET /v3/aml/monitoring/{job_id}/news/{reference}
    class AmlMonitoring < Base
      NEWS_CATEGORIES = %w[
        arms_trafficking credit_update environmental_crime financial_crime
        human_rights_violation leadership_change legal_risk location_change narcotics
        other other_crime ownership_change product_change regulatory sexual_crime
        technology_event terrorism violent_crime
      ].freeze

      # full_name is required unless search_existing_user is true, which takes
      # the name from the user's earlier KYC record and needs user_id.
      def submit(countries:, user_details:, consent:, full_name: nil, birth_year: nil,
                 strict_match: nil, aliases: nil, search_existing_user: nil,
                 callback_url: nil, partner_params: nil, metadata: nil,
                 device_details: nil, user_id: nil, timeout: nil)
        form = {
          'countries' => countries,
          'full_name' => full_name,
          'birth_year' => birth_year,
          'strict_match' => strict_match,
          'aliases' => aliases,
          'search_existing_user' => search_existing_user,
          'user_id' => user_id,
          'user_details' => coerce_user_details(user_details),
          'consent' => coerce_consent(consent),
          'callback_url' => resolve_callback(callback_url),
          'partner_params' => partner_params,
          'metadata' => metadata,
          'device_details' => device_details
        }.compact
        accepted(@client.call(:aml_monitoring, form: form, timeout: timeout))
      end

      def news(job_id, reference, news_category:, page: nil, limit: nil, timeout: nil)
        unless NEWS_CATEGORIES.include?(news_category.to_s)
          raise Errors::ValidationError.new("news_category must be one of #{NEWS_CATEGORIES.join(', ')}")
        end

        query = { 'news_category' => news_category, 'page' => page, 'limit' => limit }.compact
        response = @client.call(:aml_monitoring_news,
                                path_params: { 'job_id' => job_id, 'reference' => reference },
                                query: query, timeout: timeout)
        Generated::Models::AmlMonitoringNewsResponse.from(response.json)
      end
    end

    # GET /v3/status, POST /v3/replay, plus the wait_until_complete poll helper.
    class Verifications < Base
      def retrieve(job_id, timeout: nil)
        response = @client.call(:status, path_params: { 'job_id' => job_id }, timeout: timeout)
        Generated::Models::JobStatus.from(response.json)
      end

      def wait_until_complete(job_id, interval: 2, timeout: 60, treat_not_found_as_pending: true)
        deadline = monotonic + timeout
        loop do
          status = retrieve(job_id)
          return status if status.complete?
          return status if status.not_found? && !treat_not_found_as_pending

          if monotonic >= deadline
            raise Errors::TimeoutError.new(
              "wait_until_complete timed out after #{timeout}s waiting for #{job_id}"
            )
          end
          sleep_interval(interval)
        end
      end

      # The optional callback_url override goes in a multipart body (any other
      # content type gets a 415 from the backend); no override, no body.
      def replay(job_id, callback_url: nil, timeout: nil)
        Config.validate_callback_url!(callback_url) if callback_url
        form = callback_url ? { 'callback_url' => callback_url } : nil
        response = @client.call(:replay, path_params: { 'job_id' => job_id },
                                         form: form, timeout: timeout)
        Generated::Models::AcceptedStatusResponse.from(response.json)
      end

      private

      def monotonic
        Process.clock_gettime(Process::CLOCK_MONOTONIC)
      end

      def sleep_interval(interval)
        sleep(interval)
      end
    end

    # POST /v3/users/{user_id}/report_fraud, plus flag/clear convenience wrappers.
    class Users < Base
      REASONS = %w[
        FIRST_PARTY_FRAUD SECOND_PARTY_FRAUD THIRD_PARTY_FRAUD SYNTHETIC_IDENTITY
        ACCOUNT_TAKEOVER DOCUMENT_FORGERY IDENTITY_FARMING MULE_ACCOUNT OTHER
      ].freeze

      def report_fraud(user_id, is_fraud:, reported_by:, reason: nil, notes: nil, timeout: nil)
        validate_fraud!(is_fraud, reason, notes)
        form = {
          'is_fraud' => is_fraud,
          'reported_by' => reported_by,
          'reason' => reason,
          'notes' => notes
        }.compact
        response = @client.call(:report_fraud, path_params: { 'user_id' => user_id },
                                               form: form, timeout: timeout)
        Generated::Models::AcceptedStatusResponse.from(response.json)
      end

      def flag_fraud(user_id, reason:, reported_by:, notes: nil, timeout: nil)
        report_fraud(user_id, is_fraud: true, reason: reason, notes: notes,
                              reported_by: reported_by, timeout: timeout)
      end

      def clear_fraud(user_id, notes:, reported_by:, timeout: nil)
        report_fraud(user_id, is_fraud: false, notes: notes, reported_by: reported_by, timeout: timeout)
      end

      private

      def validate_fraud!(is_fraud, reason, notes)
        if is_fraud
          raise Errors::ValidationError.new('reason is required when is_fraud is true') if reason.to_s.empty?
          unless REASONS.include?(reason.to_s)
            raise Errors::ValidationError.new("reason must be one of #{REASONS.join(', ')}")
          end
          if reason.to_s == 'OTHER' && notes.to_s.empty?
            raise Errors::ValidationError.new('notes is required when reason is OTHER')
          end
        elsif notes.to_s.empty?
          raise Errors::ValidationError.new('notes is required when is_fraud is false')
        end
      end
    end

    # GET /v3/services/*
    class Services < Base
      def bank_codes(country: nil, timeout: nil)
        response = @client.call(:bank_codes, query: { 'country' => country }.compact, timeout: timeout)
        Generated::Models::BankCodesResponse.from(response.json)
      end

      def supported_id_types(country: nil, timeout: nil)
        response = @client.call(:supported_id_types, query: { 'country' => country }.compact,
                                                     timeout: timeout)
        Generated::Models::SupportedIdTypesResponse.from(response.json)
      end

      def supported_documents(continent: nil, country_code: nil, locale: nil, timeout: nil)
        query = { 'continent' => continent, 'country_code' => country_code, 'locale' => locale }.compact
        response = @client.call(:supported_documents, query: query, timeout: timeout)
        Generated::Models::SupportedDocumentsResponse.from(response.json)
      end

      # sandbox_status is sandbox only: it fakes the provider's availability
      # (online, interruption, offline or no_data; the API defaults to online).
      # Production ignores it but still rejects a value not on that list.
      def id_status(country:, id_type:, sandbox_status: nil, timeout: nil)
        query = { 'country' => country, 'id_type' => id_type, 'sandbox_status' => sandbox_status }.compact
        response = @client.call(:id_status, query: query, timeout: timeout)
        Generated::Models::IdStatusResponse.from(response.json)
      end

      # Clears the rate limit block on one ID number. Succeeds whether or not the
      # number was blocked. Needs a token with no product claim.
      def reset_id_number_rate_limit(country:, id_type:, id_number:, timeout: nil)
        form = { 'country' => country, 'id_type' => id_type, 'id_number' => id_number }
        response = @client.call(:reset_id_number_rate_limit, form: form, timeout: timeout)
        Generated::Models::RateLimitResetResponse.from(response.json)
      end
    end
  end
end
