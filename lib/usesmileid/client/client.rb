# frozen_string_literal: true

require 'erb'
require 'json'

module SmileID
  # The Smile ID client (spec section 2.1, 4). Construct once, then call
  # resource verbs, e.g. client.enhanced_kyc.verify(...).
  class Client
    # Product claim by path, taken from the spec's x-smile-token-product via the
    # generated operations table. Kept for compatibility; the client reads each
    # operation's product directly.
    PRODUCT_BY_PATH = Generated::Operations::OPS.values
                                                .select(&:product)
                                                .to_h { |op| [op.path, op.product] }.freeze

    IDEMPOTENCY_KEY_HEADER = 'SmileID-Idempotency-Key'
    private_constant :IDEMPOTENCY_KEY_HEADER

    attr_reader :config

    def initialize(partner_id:, api_key:, environment: :sandbox,
                   default_callback_url: nil, base_url: nil, timeout: Config::DEFAULT_TIMEOUT,
                   max_retries: Config::DEFAULT_MAX_RETRIES, http_client: nil)
      @config = Config.new(
        partner_id: partner_id, api_key: api_key, environment: environment,
        default_callback_url: default_callback_url,
        base_url: base_url, timeout: timeout, max_retries: max_retries, http_client: http_client
      )
      @transport = Transport.new(@config)
    end

    def enhanced_kyc
      @enhanced_kyc ||= Resources::EnhancedKyc.new(self)
    end

    def basic_kyc
      @basic_kyc ||= Resources::BasicKyc.new(self)
    end

    def documents
      @documents ||= Resources::Documents.new(self)
    end

    def biometric_kyc
      @biometric_kyc ||= Resources::BiometricKyc.new(self)
    end

    def biometric
      @biometric ||= Resources::Biometric.new(self)
    end

    def verifications
      @verifications ||= Resources::Verifications.new(self)
    end

    def users
      @users ||= Resources::Users.new(self)
    end

    def aml
      @aml ||= Resources::Aml.new(self)
    end

    def aml_monitoring
      @aml_monitoring ||= Resources::AmlMonitoring.new(self)
    end

    def address
      @address ||= Resources::Address.new(self)
    end

    def phone
      @phone ||= Resources::Phone.new(self)
    end

    def smile_links
      @smile_links ||= Resources::SmileLinks.new(self)
    end

    def services
      @services ||= Resources::Services.new(self)
    end

    # Execute an operation end to end: mint its token, build the request, attach
    # auth and telemetry, send it, and either return the response or raise a
    # typed error (spec section 2A, 7). Every authenticated call mints its own
    # token; retries of an idempotent call reuse it. A call that carries a
    # SmileID-Idempotency-Key header is retried too: the server answers a
    # repeated key with the original result instead of running the job again.
    #
    # The SDK's own resources send user_id in the form. user_id_header sends
    # the legacy User-ID header instead and is kept only for direct callers.
    # use_enrolled_image and allow_new_enroll are token grants: they go on the
    # token request, never in the job body.
    #
    # @return [SmileID::Response] on any 2xx status, or a non-2xx status the
    #   operation lists in success_statuses (the status endpoint's 404).
    def call(op_key, form: nil, path_params: {}, query: {}, user_id_header: nil, timeout: nil,
             use_enrolled_image: false, allow_new_enroll: false, extra_headers: nil)
      op = Generated::Operations.fetch(op_key)
      url = @config.base_url + interpolate(op.path, path_params)
      content_type, body = serialize(op, form)
      if op.authenticated
        grants = { 'use_enrolled_image' => use_enrolled_image, 'allow_new_enroll' => allow_new_enroll }
        token = mint_token(op, form, user_id_header, grants, timeout)
      end

      headers = build_headers(op, content_type, user_id_header, token).merge(extra_headers || {})
      retryable = op.idempotent || headers.keys.any? { |name| name.to_s.casecmp?(IDEMPOTENCY_KEY_HEADER) }
      response = @transport.send_request(
        method: op.http_method, url: url, headers: headers, query: query || {},
        body: body, retryable: retryable, timeout: timeout
      )
      handle(op, response)
    end

    private

    # Multipart bodies only; an op with an optional body (replay) sends no
    # body at all when there are no fields.
    def serialize(op, form)
      return [nil, nil] unless op.body_kind == :multipart
      return [nil, nil] if form.nil? || form.empty?

      Helpers::Multipart.build(form)
    end

    def build_headers(op, content_type, user_id_header, token)
      headers = Telemetry.headers
      headers['Content-Type'] = content_type if content_type
      headers['SmileID-Token'] = token if token
      headers['SmileID-Partner-ID'] = @config.partner_id if op.partner_id_header
      headers['User-ID'] = user_id_header if user_id_header
      headers
    end

    # The token is bound to this one request's user and product. A grant
    # authorises something for one user (use_enrolled_image: a captureless job;
    # allow_new_enroll: replacing their enrolled selfie), so it must never reach
    # another call's token. The API takes grants only from the token request
    # and discards them on the job itself. Each needs user_id, and the API
    # refuses a token with both.
    def mint_token(op, form, user_id_header, grants, timeout)
      product = op.product
      # Only true grants: a truthy value such as "false" must never replace a selfie.
      granted = grants.select { |_name, value| value == true }.keys
      user_id = job_user_id(form, user_id_header) if product || granted.any?
      raise Errors::ValidationError.new("#{granted.join(' and ')} cannot both be true") if granted.size > 1
      if granted.any? && user_id.nil?
        raise Errors::ValidationError.new("user_id is required when #{granted.first} is true")
      end

      claims = { 'user_id' => user_id, 'product' => product }.compact
      granted.each { |name| claims[name] = true }
      request_token(claims, timeout)
    end

    def request_token(claims, timeout)
      content_type, body = Helpers::Multipart.build(claims) unless claims.empty?
      response = @transport.send_request(
        method: :post,
        url: "#{@config.base_url}/v3/token",
        headers: token_headers(content_type),
        body: body,
        retryable: true,
        timeout: timeout
      )

      unless success?(response.status)
        raise Errors.from_response(
          status_code: response.status,
          body: response.json,
          raw_body: response.raw_body,
          headers: response.headers
        )
      end

      jwt = response.json && response.json['token']
      if jwt.nil? || jwt.to_s.empty?
        raise Errors::UnexpectedResponseError.new(
          'token endpoint returned no token',
          status_code: response.status,
          request_id: Errors.request_id_from(response.headers),
          raw_body: response.raw_body,
          job_id: Errors.job_id_from(response.headers)
        )
      end

      jwt
    end

    # The API trims the legacy User-ID header but not the token's user_id
    # claim, so a padded id would mint a token for a different user than the
    # job names.
    def job_user_id(form, user_id_header)
      user_id = user_id_header.nil? ? form && form['user_id'] : user_id_header
      return nil if user_id.nil?

      text = user_id.to_s
      if text.empty? || text != text.strip
        raise Errors::ValidationError.new('user_id must not be empty or padded with whitespace')
      end

      user_id
    end

    def token_headers(content_type)
      headers = Telemetry.headers.merge(
        'smileid-partner-id' => @config.partner_id,
        'smileid-api-key' => @config.api_key
      )
      headers['Content-Type'] = content_type if content_type
      headers
    end

    def handle(op, response)
      if success?(response.status) || op.success_statuses.include?(response.status)
        return response if response.json.is_a?(Hash)

        raise Errors::UnexpectedResponseError.new(
          'expected a JSON object response body',
          status_code: response.status,
          request_id: Errors.request_id_from(response.headers),
          raw_body: response.raw_body,
          job_id: Errors.job_id_from(response.headers)
        )
      end

      raise Errors.from_response(
        status_code: response.status,
        body: response.json,
        raw_body: response.raw_body,
        headers: response.headers
      )
    end

    def success?(status)
      (200..299).cover?(status)
    end

    def interpolate(path, path_params)
      path.gsub(/\{(\w+)\}/) do
        key = Regexp.last_match(1)
        value = path_params[key] || path_params[key.to_sym]
        raise ArgumentError, "missing path parameter: #{key}" if value.nil?

        ERB::Util.url_encode(value.to_s)
      end
    end
  end
end
