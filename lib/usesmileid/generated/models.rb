# frozen_string_literal: true

module SmileID
  module Generated
    # Wire response models (spec section 5.2). Field names mirror the wire
    # verbatim. These live under generated/ because a generator would own them
    # later; the hand-written client and helpers must survive regeneration.
    module Models
      # Response from the seven entry endpoints (HTTP 202). The `status` value
      # differs by endpoint ("Accepted" or "accepted"); use #accepted? rather
      # than branching on raw casing.
      class AcceptedResponse
        attr_reader :status, :message, :job_id, :user_id, :created_at, :raw

        def initialize(status:, message: nil, job_id: nil, user_id: nil, created_at: nil, raw: nil)
          @status = status
          @message = message
          @job_id = job_id
          @user_id = user_id
          @created_at = created_at
          @raw = raw
        end

        # Normalized accessor — true when status is "accepted" in any casing.
        def accepted?
          status.to_s.downcase == 'accepted'
        end

        def self.from(hash)
          new(
            status: hash['status'],
            message: hash['message'],
            job_id: hash['job_id'],
            user_id: hash['user_id'],
            created_at: hash['created_at'],
            raw: hash
          )
        end
      end

      # Response from GET /v3/status (spec section 5.2, 6.8). `status` is
      # `processing` while the job runs, `not_found` for a job the API does not
      # know, and otherwise the terminal decision itself: `clear`, `block`,
      # `attention` or `error`. `message` carries no sub-state. `created_at` is
      # when the API generated this status response, as an ISO 8601 string.
      class JobStatus
        attr_reader :status, :job_id, :user_id, :message, :created_at, :raw

        def initialize(status:, job_id: nil, user_id: nil, message: nil, created_at: nil, raw: nil)
          @status = status
          @job_id = job_id
          @user_id = user_id
          @message = message
          @created_at = created_at
          @raw = raw
        end

        # Terminal when the job is neither still running nor unknown — the
        # status is then the decision (clear/block/attention/error).
        def complete?
          return false if status.to_s.empty?

          !processing? && !not_found?
        end

        def processing?
          status.to_s == 'processing'
        end

        def not_found?
          status.to_s == 'not_found'
        end

        def self.from(hash)
          new(
            status: hash['status'],
            job_id: hash['job_id'],
            user_id: hash['user_id'],
            message: hash['message'],
            created_at: hash['created_at'],
            raw: hash
          )
        end
      end

      # Wraps the accepted-shaped responses from replay and report_fraud.
      class AcceptedStatusResponse
        attr_reader :status, :message, :job_id, :user_id, :raw

        def initialize(status:, message: nil, job_id: nil, user_id: nil, raw: nil)
          @status = status
          @message = message
          @job_id = job_id
          @user_id = user_id
          @raw = raw
        end

        def accepted?
          status.to_s.downcase == 'accepted'
        end

        def self.from(hash)
          new(
            status: hash['status'],
            message: hash['message'],
            job_id: hash['job_id'],
            user_id: hash['user_id'],
            raw: hash
          )
        end
      end

      # Result of a One-Time AML screening: the body of POST /v3/aml/sync, which
      # is the payload the async callback would have delivered. `status` is
      # `clear`, `block`, `attention` or `error`. The response headers are kept
      # alongside the body: the job and user ids, and the signature and
      # timestamp that webhook verification code can check unchanged.
      class OneTimeAmlResult
        attr_reader :status, :message, :reason, :created_at, :completed_at, :product,
                    :partner_params, :kyc_receipt, :strict_match, :no_of_persons_found,
                    :people, :user_provided_info, :consent, :antifraud, :device_signals,
                    :job_id, :user_id, :response_signature, :response_timestamp, :raw

        def initialize(hash, headers = {})
          @status = hash['status']
          @message = hash['message']
          @reason = hash['reason']
          @created_at = hash['created_at']
          @completed_at = hash['completed_at']
          @product = hash['product']
          @partner_params = hash['partner_params']
          @kyc_receipt = hash['kyc_receipt']
          @strict_match = hash['strict_match']
          @no_of_persons_found = hash['no_of_persons_found']
          @people = hash['people'] || []
          @user_provided_info = hash['user_provided_info']
          @consent = hash['consent']
          @antifraud = hash['antifraud']
          @device_signals = hash['device_signals']
          @job_id = Errors.job_id_from(headers)
          @user_id = Errors.header_value(headers, 'user-id')
          @response_signature = Errors.header_value(headers, 'response-signature')
          @response_timestamp = Errors.header_value(headers, 'response-timestamp')
          @raw = hash
        end

        def self.from(hash, headers = {})
          new(hash, headers)
        end
      end

      # Result of a Basic KYC verification: the body of POST /v3/basic_kyc/sync,
      # which is the payload the async callback would have delivered. `status`
      # is `clear`, `block`, `attention` or `error`. `match_results` is a plain
      # hash with string keys: one verdict per submitted field (`overall`,
      # `names`, `first_name`, `last_name`, `other_names`, `date_of_birth`,
      # `gender`, `phone_number`, `secondary_id_number`), each one of
      # `exact_match`, `partial_match`, `transposed`, `no_match` or
      # `not_provided`. It is nil when no verdict was produced. Basic KYC never
      # returns the ID record itself. The response headers are kept alongside
      # the body, as for OneTimeAmlResult.
      class BasicKycResult
        attr_reader :status, :message, :reason, :created_at, :completed_at, :product,
                    :partner_params, :match_results, :user_provided_info, :consent,
                    :antifraud, :device_signals, :kyc_receipt,
                    :job_id, :user_id, :response_signature, :response_timestamp, :raw

        def initialize(hash, headers = {})
          @status = hash['status']
          @message = hash['message']
          @reason = hash['reason']
          @created_at = hash['created_at']
          @completed_at = hash['completed_at']
          @product = hash['product']
          @partner_params = hash['partner_params']
          @match_results = hash['match_results']
          @user_provided_info = hash['user_provided_info']
          @consent = hash['consent']
          @antifraud = hash['antifraud']
          @device_signals = hash['device_signals']
          @kyc_receipt = hash['kyc_receipt']
          @job_id = Errors.job_id_from(headers)
          @user_id = Errors.header_value(headers, 'user-id')
          @response_signature = Errors.header_value(headers, 'response-signature')
          @response_timestamp = Errors.header_value(headers, 'response-timestamp')
          @raw = hash
        end

        def self.from(hash, headers = {})
          new(hash, headers)
        end
      end

      # The address split into parts, in `EnhancedKycIdFields#address`. A part
      # is nil when the authority returns only `address_unparsed`.
      class EnhancedKycAddress
        FIELDS = %w[address_line_1 address_line_2 locality sub_admin_area main_admin_area
                    postal_code country].freeze

        attr_reader(*FIELDS, :raw)

        def initialize(hash)
          FIELDS.each { |name| instance_variable_set("@#{name}", hash[name]) }
          @raw = hash
        end

        def self.from(hash)
          new(hash)
        end
      end

      # What the ID authority returned for the ID, in `EnhancedKycResult#id_fields`.
      # A field is nil when the authority does not return it. `address` is an
      # EnhancedKycAddress, or nil when the body has none.
      class EnhancedKycIdFields
        FIELDS = %w[first_name other_names last_name full_name id_number date_of_birth gender
                    issuance_date is_deceased expiration_date photo_url phone_number
                    phone_number_2 document_link address_unparsed secondary_id_number nationality
                    country_of_birth place_of_birth place_of_issuance occupation email title
                    date_of_death id_status region_of_origin local_area_of_origin marital_status].freeze

        attr_reader(*FIELDS, :address, :raw)

        def initialize(hash)
          FIELDS.each { |name| instance_variable_set("@#{name}", hash[name]) }
          @address = hash['address'] && EnhancedKycAddress.from(hash['address'])
          @raw = hash
        end

        def self.from(hash)
          new(hash)
        end
      end

      # Result of an Enhanced KYC verification: the body of
      # POST /v3/enhanced_kyc/sync, which is the payload the async callback
      # would have delivered. `status` is `clear`, `block`, `attention` or
      # `error`. `id_fields` is an EnhancedKycIdFields, or nil when the ID
      # authority returned nothing (block and error outcomes). Anything the
      # spec doesn't list is in `raw`. `job_id` and `user_id` come from the SmileID-Job-ID and User-ID
      # headers, or from the body when a header is absent or blank.
      # `response_signature` and `response_timestamp` are the
      # Response-Signature and Response-Timestamp headers, or nil.
      class EnhancedKycResult
        attr_reader :status, :message, :reason, :created_at, :completed_at, :product,
                    :partner_params, :id_fields, :user_provided_info, :consent, :antifraud,
                    :device_signals, :kyc_receipt,
                    :job_id, :user_id, :response_signature, :response_timestamp, :raw

        def initialize(hash, headers = {})
          @status = hash['status']
          @message = hash['message']
          @reason = hash['reason']
          @created_at = hash['created_at']
          @completed_at = hash['completed_at']
          @product = hash['product']
          @partner_params = hash['partner_params']
          @id_fields = hash['id_fields'] && EnhancedKycIdFields.from(hash['id_fields'])
          @user_provided_info = hash['user_provided_info']
          @consent = hash['consent']
          @antifraud = hash['antifraud']
          @device_signals = hash['device_signals']
          @kyc_receipt = hash['kyc_receipt']
          @job_id = Errors.job_id_from(headers) || hash['job_id']
          @user_id = header_text(headers, 'user-id') || hash['user_id']
          @response_signature = Errors.header_value(headers, 'response-signature')
          @response_timestamp = Errors.header_value(headers, 'response-timestamp')
          @raw = hash
        end

        def self.from(hash, headers = {})
          new(hash, headers)
        end

        private

        # A response header's value with surrounding whitespace removed, or
        # nil when it is absent or blank.
        def header_text(headers, name)
          value = Errors.header_value(headers, name).to_s.strip
          value.empty? ? nil : value
        end
      end

      # One article in an AML Monitoring news response.
      class AmlMonitoringNewsItem
        attr_reader :body, :published_date, :publisher, :publisher_country_code,
                    :title, :url, :raw

        def initialize(hash)
          @body = hash['body']
          @published_date = hash['published_date']
          @publisher = hash['publisher']
          @publisher_country_code = hash['publisher_country_code']
          @title = hash['title']
          @url = hash['url']
          @raw = hash
        end

        def self.from(hash)
          new(hash)
        end
      end

      # Response from GET /v3/aml/monitoring/{job_id}/news/{reference}. `meta`
      # is a plain hash with string keys (`current_page`, `limit`,
      # `total_count`); `news` holds AmlMonitoringNewsItem objects.
      class AmlMonitoringNewsResponse
        attr_reader :job_id, :product, :user_id, :meta, :news, :raw

        def initialize(hash)
          @job_id = hash['job_id']
          @product = hash['product']
          @user_id = hash['user_id']
          @meta = hash['meta']
          @news = (hash['news'] || []).map { |item| AmlMonitoringNewsItem.from(item) }
          @raw = hash
        end

        def self.from(hash)
          new(hash)
        end
      end

      # A Smile Link as read from GET /v3/smile_links/{ref_id} or the listing,
      # or as returned by an update. Fields mirror the wire. The outcome counts
      # (clear, block, attention, error, successful_jobs, failed_jobs,
      # total_jobs) arrive only on listed links and are nil otherwise.
      class SmileLink
        FIELDS = %w[
          ref_id link name company_name description id_types is_single_use callback_url
          notice_privacy_policy_url logo_url redirect_url theme_color expires_at disabled_at
          partner_params user_id token_provided_fields token_provided_values created_at
          updated_at clear block attention error successful_jobs failed_jobs total_jobs
        ].freeze

        attr_reader(*FIELDS.map(&:to_sym), :raw)

        def initialize(hash)
          FIELDS.each { |field| instance_variable_set(:"@#{field}", hash[field]) }
          @raw = hash
        end

        # True while the link is disabled.
        def disabled?
          !disabled_at.nil?
        end

        def self.from(hash)
          new(hash)
        end
      end

      # Acknowledgment from POST /v3/smile_links (HTTP 201). Read the full link
      # with smile_links.get(ref_id).
      class SmileLinkCreated
        attr_reader :link, :message, :ref_id, :user_id, :raw

        def initialize(link:, message: nil, ref_id: nil, user_id: nil, raw: nil)
          @link = link
          @message = message
          @ref_id = ref_id
          @user_id = user_id
          @raw = raw
        end

        def self.from(hash)
          new(link: hash['link'], message: hash['message'], ref_id: hash['ref_id'],
              user_id: hash['user_id'], raw: hash)
        end
      end

      # One page of GET /v3/smile_links. `meta` is the pagination hash with
      # string keys: current_page, limit, total_count and total_pages.
      class SmileLinkList
        attr_reader :links, :meta, :raw

        def initialize(links:, meta:, raw: nil)
          @links = links
          @meta = meta
          @raw = raw
        end

        def self.from(hash)
          new(links: (hash['links'] || []).map { |item| SmileLink.from(item) },
              meta: hash['meta'] || {}, raw: hash)
        end
      end

      # Service responses (spec section 5.2). Nested collections are exposed as
      # plain hashes with string keys, exactly as they arrive on the wire.
      class BankCodesResponse
        attr_reader :bank_codes, :raw

        def initialize(bank_codes:, raw: nil)
          @bank_codes = bank_codes
          @raw = raw
        end

        def self.from(hash)
          new(bank_codes: hash['bank_codes'] || [], raw: hash)
        end
      end

      class SupportedIdTypesResponse
        attr_reader :id_types, :raw

        def initialize(id_types:, raw: nil)
          @id_types = id_types
          @raw = raw
        end

        def self.from(hash)
          new(id_types: hash['id_types'] || [], raw: hash)
        end
      end

      class SupportedDocumentsResponse
        attr_reader :valid_documents, :raw

        def initialize(valid_documents:, raw: nil)
          @valid_documents = valid_documents
          @raw = raw
        end

        def self.from(hash)
          new(valid_documents: hash['valid_documents'] || [], raw: hash)
        end
      end

      class IdStatusResponse
        attr_reader :last_checked, :last_check_status, :last_hour_success_rate,
                    :last_known_status, :last_check_success_rate, :raw

        def initialize(hash)
          @last_checked = hash['last_checked']
          @last_check_status = hash['last_check_status']
          @last_hour_success_rate = hash['last_hour_success_rate']
          @last_known_status = hash['last_known_status']
          @last_check_success_rate = hash['last_check_success_rate']
          @raw = hash
        end

        def self.from(hash)
          new(hash)
        end
      end

      class RateLimitResetResponse
        attr_reader :message, :status, :raw

        def initialize(hash)
          @message = hash['message']
          @status = hash['status']
          @raw = hash
        end

        def self.from(hash)
          new(hash)
        end
      end
    end
  end
end
