# frozen_string_literal: true

module SmileID
  module Generated
    # Per-operation descriptors (spec section 6). One entry per HTTP operation.
    # A generator would own this table later; the hand-written transport reads it
    # to route auth, headers, body kind, and retry behaviour.
    module Operations
      Operation = Struct.new(
        :http_method,     # :get / :post / :put
        :path,            # path template, e.g. "/v3/status/{job_id}"
        :authenticated,   # attach SmileID-Token?
        :partner_id_header, # attach SmileID-Partner-ID? The token names the partner, so no v3 operation does
        :body_kind,       # :multipart / :json / nil
        :idempotent,      # safe to auto-retry? (GETs + token only)
        :success_statuses, # statuses treated as success (not raised)
        :product,          # x-smile-token-product: the token's product claim, nil for none
        keyword_init: true
      )

      OPS = {
        enhanced_kyc: Operation.new(
          http_method: :post, path: '/v3/enhanced_kyc', authenticated: true,
          partner_id_header: false, body_kind: :multipart, idempotent: false,
          success_statuses: [202],
          product: 'enhanced_kyc'
        ),
        enhanced_kyc_sync: Operation.new(
          http_method: :post, path: '/v3/enhanced_kyc/sync', authenticated: true,
          partner_id_header: false, body_kind: :multipart, idempotent: false,
          success_statuses: [200],
          product: 'enhanced_kyc'
        ),
        basic_kyc: Operation.new(
          http_method: :post, path: '/v3/basic_kyc', authenticated: true,
          partner_id_header: false, body_kind: :multipart, idempotent: false,
          success_statuses: [202],
          product: 'basic_kyc'
        ),
        basic_kyc_sync: Operation.new(
          http_method: :post, path: '/v3/basic_kyc/sync', authenticated: true,
          partner_id_header: false, body_kind: :multipart, idempotent: false,
          success_statuses: [200],
          product: 'basic_kyc'
        ),
        document_verification: Operation.new(
          http_method: :post, path: '/v3/document_verification', authenticated: true,
          partner_id_header: false, body_kind: :multipart, idempotent: false,
          success_statuses: [202],
          product: 'document_verification'
        ),
        enhanced_document_verification: Operation.new(
          http_method: :post, path: '/v3/enhanced_document_verification', authenticated: true,
          partner_id_header: false, body_kind: :multipart, idempotent: false,
          success_statuses: [202],
          product: 'enhanced_document_verification'
        ),
        residency_document_verification: Operation.new(
          http_method: :post, path: '/v3/residency_document_verification', authenticated: true,
          partner_id_header: false, body_kind: :multipart, idempotent: false,
          success_statuses: [202],
          product: 'residency_document_verification'
        ),
        biometric_kyc: Operation.new(
          http_method: :post, path: '/v3/biometric_kyc', authenticated: true,
          partner_id_header: false, body_kind: :multipart, idempotent: false,
          success_statuses: [202],
          product: 'biometric_kyc'
        ),
        registration: Operation.new(
          http_method: :post, path: '/v3/registration', authenticated: true,
          partner_id_header: false, body_kind: :multipart, idempotent: false,
          success_statuses: [202],
          product: 'smart_selfie_registration'
        ),
        authentication: Operation.new(
          http_method: :post, path: '/v3/authentication', authenticated: true,
          partner_id_header: false, body_kind: :multipart, idempotent: false,
          success_statuses: [202],
          product: 'smart_selfie_authentication'
        ),
        compare: Operation.new(
          http_method: :post, path: '/v3/compare', authenticated: true,
          partner_id_header: false, body_kind: :multipart, idempotent: false,
          success_statuses: [202],
          product: 'smart_selfie_compare'
        ),
        one_time_aml: Operation.new(
          http_method: :post, path: '/v3/aml', authenticated: true,
          partner_id_header: false, body_kind: :multipart, idempotent: false,
          success_statuses: [202],
          product: 'one_time_aml'
        ),
        one_time_aml_sync: Operation.new(
          http_method: :post, path: '/v3/aml/sync', authenticated: true,
          partner_id_header: false, body_kind: :multipart, idempotent: false,
          success_statuses: [200],
          product: 'one_time_aml'
        ),
        aml_monitoring: Operation.new(
          http_method: :post, path: '/v3/aml/monitoring', authenticated: true,
          partner_id_header: false, body_kind: :multipart, idempotent: false,
          success_statuses: [202],
          product: 'aml'
        ),
        aml_monitoring_news: Operation.new(
          http_method: :get, path: '/v3/aml/monitoring/{job_id}/news/{reference}',
          authenticated: true, partner_id_header: false, body_kind: nil, idempotent: true,
          success_statuses: [200],
          product: 'aml'
        ),
        address_verification: Operation.new(
          http_method: :post, path: '/v3/address', authenticated: true,
          partner_id_header: false, body_kind: :multipart, idempotent: false,
          success_statuses: [202],
          product: 'address_verification'
        ),
        phone_verification: Operation.new(
          http_method: :post, path: '/v3/phone', authenticated: true,
          partner_id_header: false, body_kind: :multipart, idempotent: false,
          success_statuses: [202],
          product: 'phone_number_verification'
        ),
        create_smile_link: Operation.new(
          http_method: :post, path: '/v3/smile_links', authenticated: true,
          partner_id_header: false, body_kind: :multipart, idempotent: false,
          success_statuses: [201]
        ),
        list_smile_links: Operation.new(
          http_method: :get, path: '/v3/smile_links', authenticated: true,
          partner_id_header: false, body_kind: nil, idempotent: true,
          success_statuses: [200]
        ),
        get_smile_link: Operation.new(
          http_method: :get, path: '/v3/smile_links/{ref_id}', authenticated: true,
          partner_id_header: false, body_kind: nil, idempotent: true,
          success_statuses: [200]
        ),
        update_smile_link: Operation.new(
          http_method: :put, path: '/v3/smile_links/{ref_id}', authenticated: true,
          partner_id_header: false, body_kind: :multipart, idempotent: false,
          success_statuses: [200]
        ),
        status: Operation.new(
          http_method: :get, path: '/v3/status/{job_id}', authenticated: true,
          partner_id_header: false, body_kind: nil, idempotent: true,
          success_statuses: [200, 202, 404]
        ),
        replay: Operation.new(
          http_method: :post, path: '/v3/replay/{job_id}', authenticated: true,
          partner_id_header: false, body_kind: :multipart, idempotent: false,
          success_statuses: [202]
        ),
        report_fraud: Operation.new(
          http_method: :post, path: '/v3/users/{user_id}/report_fraud', authenticated: true,
          partner_id_header: false, body_kind: :multipart, idempotent: false,
          success_statuses: [202]
        ),
        bank_codes: Operation.new(
          http_method: :get, path: '/v3/services/bank_codes', authenticated: false,
          partner_id_header: false, body_kind: nil, idempotent: true,
          success_statuses: [200]
        ),
        supported_id_types: Operation.new(
          http_method: :get, path: '/v3/services/supported_id_types', authenticated: false,
          partner_id_header: false, body_kind: nil, idempotent: true,
          success_statuses: [200]
        ),
        supported_documents: Operation.new(
          http_method: :get, path: '/v3/services/supported_documents', authenticated: false,
          partner_id_header: false, body_kind: nil, idempotent: true,
          success_statuses: [200]
        ),
        id_status: Operation.new(
          http_method: :get, path: '/v3/services/id_status', authenticated: true,
          partner_id_header: false, body_kind: nil, idempotent: true,
          success_statuses: [200]
        ),
        reset_id_number_rate_limit: Operation.new(
          http_method: :post, path: '/v3/services/id_number_rate_limit_reset', authenticated: true,
          partner_id_header: false, body_kind: :multipart, idempotent: false,
          success_statuses: [200]
        )
      }.freeze

      def self.fetch(name)
        OPS.fetch(name)
      end
    end
  end
end
