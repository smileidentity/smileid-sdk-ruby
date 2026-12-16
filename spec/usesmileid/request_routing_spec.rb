# frozen_string_literal: true

require 'spec_helper'

# Matrix item 1 (routing half): header routing per operation, wire shape per
# endpoint (spec sections 4 and 6).
RSpec.describe 'request routing' do
  let(:jwt) { make_jwt }
  let(:client) { build_client }

  before { stub_token(jwt) }

  def entry_args
    { user_details: valid_user_details, consent: valid_consent }
  end

  describe 'enhanced_kyc.verify (spec 6.1)' do
    it 'sends the golden multipart shape with user_id in the body and no User-ID or Partner-ID header' do
      captured = nil
      stub_request(:post, "#{TestHelpers::SANDBOX}/v3/enhanced_kyc")
        .to_return do |request|
          captured = request
          { status: 202, body: accepted_body, headers: { 'Content-Type' => 'application/json' } }
        end

      response = client.enhanced_kyc.verify(
        country: 'NG', id_type: 'NIN', id_number: '12345678901',
        user_id: 'user_01h8x9y2z3a4b5c6d7e8f9g0h1', **entry_args
      )

      expect(captured.headers['Smileid-Token']).to eq(jwt)
      expect(captured.headers['User-Id']).to be_nil
      expect(captured.headers['Smileid-Partner-Id']).to be_nil
      expect(captured.headers['Smileid-Source-Sdk']).to eq('ruby')
      expect(captured.headers['Smileid-Source-Sdk-Version']).to eq(SmileID::VERSION)
      expect(captured.headers['User-Agent'])
        .to eq("smileid-sdk-ruby/#{SmileID::VERSION} (ruby/#{RUBY_VERSION})")
      expect(captured.headers['Content-Type']).to start_with('multipart/form-data; boundary=')

      body = captured.body.dup.force_encoding('UTF-8')
      expect(body).to include("name=\"country\"\r\n\r\nNG\r\n")
      expect(body).to include("name=\"id_type\"\r\n\r\nNIN\r\n")
      expect(body).to include("name=\"id_number\"\r\n\r\n12345678901\r\n")
      expect(body).to include("name=\"user_id\"\r\n\r\nuser_01h8x9y2z3a4b5c6d7e8f9g0h1\r\n")
      expect(body).to include("name=\"user_details\"\r\nContent-Type: application/json\r\n\r\n" \
                              '{"given_names":"John","last_name":"Doe","email":"john@example.com"}')
      expect(body).to include("name=\"consent\"\r\nContent-Type: application/json\r\n\r\n" \
                              '{"granted":true,"granted_at":"2026-03-06T12:00:00.000Z",' \
                              '"notice_language":"EN",' \
                              '"notice_privacy_policy_url":"https://example.com/privacy"}')

      expect(response.job_id).to eq('job_01h8x9y2z3a4b5c6d7e8f9g0h1')
      expect(response.accepted?).to be(true)
    end
  end

  describe 'basic_kyc.verify' do
    it 'sends the golden multipart shape with no User-ID or Partner-ID header' do
      captured = nil
      stub_request(:post, "#{TestHelpers::SANDBOX}/v3/basic_kyc")
        .to_return do |request|
          captured = request
          { status: 202, body: accepted_body, headers: { 'Content-Type' => 'application/json' } }
        end

      response = client.basic_kyc.verify(
        country: 'NG', id_type: 'NIN', id_number: '12345678901',
        callback_url: 'https://example.com/cb', bank_code: '044', operator: 'MTN',
        partner_params: { order_id: 'ORD-1' }, metadata: [{ name: 'k', value: 'v' }],
        **entry_args
      )

      expect(captured.headers['Smileid-Token']).to eq(jwt)
      expect(captured.headers['User-Id']).to be_nil
      expect(captured.headers['Smileid-Partner-Id']).to be_nil
      expect(captured.headers['Content-Type']).to start_with('multipart/form-data; boundary=')

      body = captured.body.dup.force_encoding('UTF-8')
      expect(body).to include("name=\"country\"\r\n\r\nNG\r\n")
      expect(body).to include("name=\"id_type\"\r\n\r\nNIN\r\n")
      expect(body).to include("name=\"id_number\"\r\n\r\n12345678901\r\n")
      expect(body).to include("name=\"callback_url\"\r\n\r\nhttps://example.com/cb\r\n")
      expect(body).to include("name=\"bank_code\"\r\n\r\n044\r\n")
      expect(body).to include("name=\"operator\"\r\n\r\nMTN\r\n")
      expect(body).to include("name=\"partner_params\"\r\nContent-Type: application/json\r\n\r\n" \
                              '{"order_id":"ORD-1"}')
      expect(body).to include("name=\"metadata\"\r\nContent-Type: application/json\r\n\r\n" \
                              '[{"name":"k","value":"v"}]')
      expect(body).not_to include('name="user_id"')
      expect(body).to include("name=\"user_details\"\r\nContent-Type: application/json\r\n\r\n" \
                              '{"given_names":"John","last_name":"Doe","email":"john@example.com"}')
      expect(body).to include("name=\"consent\"\r\nContent-Type: application/json\r\n\r\n" \
                              '{"granted":true,"granted_at":"2026-03-06T12:00:00.000Z",' \
                              '"notice_language":"EN",' \
                              '"notice_privacy_policy_url":"https://example.com/privacy"}')

      expect(response.job_id).to eq('job_01h8x9y2z3a4b5c6d7e8f9g0h1')
      expect(response.accepted?).to be(true)
    end

    it 'rejects a non-https callback URL before sending' do
      expect do
        client.basic_kyc.verify(country: 'NG', id_type: 'NIN', id_number: '1',
                                callback_url: 'http://example.com/cb', **entry_args)
      end.to raise_error(SmileID::Errors::ValidationError)
    end
  end

  describe 'basic_kyc.verify_sync' do
    let(:kyc_args) { { country: 'NG', id_type: 'NIN', id_number: '12345678901', **entry_args } }
    let(:result_body) do
      JSON.generate(
        status: 'attention', message: 'Verification completed: partial match.',
        reason: nil, created_at: '2026-03-10T12:00:00.000Z',
        completed_at: '2026-03-10T12:00:04.000Z', product: 'basic_kyc',
        partner_params: { order_id: 'ORD-1' },
        match_results: { overall: 'partial_match', names: 'partial_match',
                         first_name: 'exact_match', last_name: 'partial_match',
                         other_names: 'not_provided', date_of_birth: 'not_provided',
                         gender: 'not_provided', phone_number: 'no_match',
                         secondary_id_number: 'not_provided' },
        user_provided_info: { given_names: 'John', last_name: 'Doe',
                              email: 'john@example.com', phone_number: nil,
                              id_number: '12345678901' },
        consent: { granted: true }, antifraud: nil, device_signals: nil,
        kyc_receipt: 'https://example.com/receipt'
      )
    end

    it 'sends the golden request and parses the inline result with its headers' do
      captured = nil
      stub_request(:post, "#{TestHelpers::SANDBOX}/v3/basic_kyc/sync")
        .to_return do |request|
          captured = request
          { status: 200, body: result_body,
            headers: { 'Content-Type' => 'application/json',
                       'SmileID-Job-ID' => 'job_01h8x9y2z3a4b5c6d7e8f9g0h1',
                       'User-ID' => 'user-1234', 'Response-Signature' => 'c2ln',
                       'Response-Timestamp' => '2026-03-10T12:00:04.000Z' } }
        end

      result = client.basic_kyc.verify_sync(**kyc_args, callback_url: 'https://example.com/cb')

      expect(captured.headers['Smileid-Token']).to eq(jwt)
      expect(captured.headers['User-Id']).to be_nil
      expect(captured.headers['Smileid-Partner-Id']).to be_nil
      body = captured.body.dup.force_encoding('UTF-8')
      expect(body).to include("name=\"country\"\r\n\r\nNG\r\n")
      expect(body).to include("name=\"id_number\"\r\n\r\n12345678901\r\n")
      expect(body).to include("name=\"callback_url\"\r\n\r\nhttps://example.com/cb\r\n")
      expect(result.status).to eq('attention')
      expect(result.reason).to be_nil
      expect(result.product).to eq('basic_kyc')
      expect(result.created_at).to eq('2026-03-10T12:00:00.000Z')
      expect(result.completed_at).to eq('2026-03-10T12:00:04.000Z')
      expect(result.partner_params).to eq('order_id' => 'ORD-1')
      expect(result.match_results['overall']).to eq('partial_match')
      expect(result.match_results['phone_number']).to eq('no_match')
      expect(result.user_provided_info['id_number']).to eq('12345678901')
      expect(result.consent).to eq('granted' => true)
      expect(result.antifraud).to be_nil
      expect(result.device_signals).to be_nil
      expect(result.kyc_receipt).to eq('https://example.com/receipt')
      expect(result.job_id).to eq('job_01h8x9y2z3a4b5c6d7e8f9g0h1')
      expect(result.user_id).to eq('user-1234')
      expect(result.response_signature).to eq('c2ln')
      expect(result.response_timestamp).to eq('2026-03-10T12:00:04.000Z')
      expect(result.raw['status']).to eq('attention')
    end

    it 'sends no callback_url when none is given, even with a default configured' do
      captured = nil
      stub_request(:post, "#{TestHelpers::SANDBOX}/v3/basic_kyc/sync")
        .to_return do |request|
          captured = request
          { status: 200, body: result_body, headers: { 'Content-Type' => 'application/json' } }
        end

      result = build_client(default_callback_url: 'https://example.com/default')
               .basic_kyc.verify_sync(**kyc_args)
      expect(captured.body.dup.force_encoding('UTF-8')).not_to include('name="callback_url"')
      expect(result.job_id).to be_nil
    end

    it 'parses a result with no match_results' do
      body = JSON.parse(result_body).merge('status' => 'error', 'match_results' => nil)
      stub_request(:post, "#{TestHelpers::SANDBOX}/v3/basic_kyc/sync")
        .to_return(status: 200, body: JSON.generate(body),
                   headers: { 'Content-Type' => 'application/json' })

      result = client.basic_kyc.verify_sync(**kyc_args)
      expect(result.status).to eq('error')
      expect(result.match_results).to be_nil
    end

    it 'raises an APIError for a 500 without retrying, though a 500 is retryable' do
      stub = stub_request(:post, "#{TestHelpers::SANDBOX}/v3/basic_kyc/sync")
             .to_return(status: 500,
                        body: JSON.generate(status: 'Failed', message: 'Internal error.'),
                        headers: { 'Content-Type' => 'application/json' })

      expect { client.basic_kyc.verify_sync(**kyc_args) }
        .to raise_error(SmileID::Errors::APIError) { |error| expect(error.status_code).to eq(500) }
      expect(stub).to have_been_requested.once
    end

    [408, 424].each do |code|
      it "raises a SmileIDError with status #{code} without retrying" do
        stub = stub_request(:post, "#{TestHelpers::SANDBOX}/v3/basic_kyc/sync")
               .to_return(status: code,
                          body: JSON.generate(status: 'Failed', message: 'ID authority unavailable.'),
                          headers: { 'Content-Type' => 'application/json' })

        expect { client.basic_kyc.verify_sync(**kyc_args) }
          .to raise_error(SmileID::Errors::SmileIDError) { |error|
            expect(error.status_code).to eq(code)
            expect(error.message).to eq('ID authority unavailable.')
          }
        expect(stub).to have_been_requested.once
      end
    end

    it 'gives the job id on a 408 so the outcome can be read from the status endpoint' do
      sync = stub_request(:post, "#{TestHelpers::SANDBOX}/v3/basic_kyc/sync")
             .to_return(status: 408,
                        body: JSON.generate(status: 'Request Timeout', message: 'ID authority timed out.'),
                        headers: { 'Content-Type' => 'application/json',
                                   'SmileID-Job-ID' => 'job_01h8x9y2z3a4b5c6d7e8f9g0h1' })
      status_stub = stub_request(:get, "#{TestHelpers::SANDBOX}/v3/status/job_01h8x9y2z3a4b5c6d7e8f9g0h1")
                    .to_return(status: 200,
                               body: JSON.generate(status: 'clear', message: 'Job completed',
                                                   job_id: 'job_01h8x9y2z3a4b5c6d7e8f9g0h1',
                                                   user_id: 'user-1234'),
                               headers: { 'Content-Type' => 'application/json' })

      job_id = nil
      begin
        client.basic_kyc.verify_sync(**kyc_args)
      rescue SmileID::Errors::SmileIDError => e
        expect(e.status_code).to eq(408)
        job_id = e.job_id
      end
      status = client.verifications.retrieve(job_id)

      expect(job_id).to eq('job_01h8x9y2z3a4b5c6d7e8f9g0h1')
      expect(sync).to have_been_requested.once
      expect(status_stub).to have_been_requested.once
      expect([status.status, status.complete?, status.job_id, status.user_id])
        .to eq(['clear', true, 'job_01h8x9y2z3a4b5c6d7e8f9g0h1', 'user-1234'])
    end

    it 'leaves job_id nil on a 500 without the header (no job was created)' do
      stub_request(:post, "#{TestHelpers::SANDBOX}/v3/basic_kyc/sync")
        .to_return(status: 500, body: JSON.generate(message: 'Internal server error'),
                   headers: { 'Content-Type' => 'application/json' })

      expect { client.basic_kyc.verify_sync(**kyc_args) }
        .to raise_error(SmileID::Errors::APIError) { |error| expect(error.job_id).to be_nil }
    end

    it 'rejects a non-https callback URL before sending' do
      expect { client.basic_kyc.verify_sync(**kyc_args, callback_url: 'http://example.com/cb') }
        .to raise_error(SmileID::Errors::ValidationError)
    end
  end

  describe 'enhanced_kyc.verify_sync' do
    let(:job_id) { 'job_01h8x9y2z3a4b5c6d7e8f9g0h1' }
    let(:sync_url) { "#{TestHelpers::SANDBOX}/v3/enhanced_kyc/sync" }
    let(:kyc_args) do
      { country: 'NG', id_type: 'NIN', id_number: '12345678901',
        user_details: { given_names: 'Amina Fatou', last_name: 'Clearwater',
                        email: 'amina.clearwater@example.com' },
        consent: valid_consent }
    end
    # The Clearwater persona from the submitEnhancedKycSync fixtures case.
    let(:result_body) do
      JSON.generate(
        status: 'clear', message: 'Verification successful', reason: nil,
        created_at: '2026-03-10T12:00:00.000Z', completed_at: '2026-03-10T12:00:03.000Z',
        product: 'enhanced_kyc', partner_params: { order_id: 'ORD-1' },
        id_fields: { first_name: 'Amina', last_name: 'Clearwater', id_number: '12345678901',
                     address: { 'address_line_1' => '1 Main St', country: 'NG' } },
        user_provided_info: { given_names: 'Amina Fatou', last_name: 'Clearwater',
                              email: 'amina.clearwater@example.com', id_number: '12345678901' },
        consent: { granted: true }, antifraud: nil, device_signals: nil,
        kyc_receipt: 'https://example.com/receipt', full_name: 'Amina Fatou Clearwater'
      )
    end
    let(:result_headers) do
      { 'Content-Type' => 'application/json', 'SmileID-Job-ID' => job_id,
        'User-ID' => 'user-1234', 'Response-Signature' => 'c2ln',
        'Response-Timestamp' => '2026-03-10T12:00:03.000Z' }
    end

    it 'sends the golden request and parses the inline result with its headers' do
      captured = nil
      stub_request(:post, sync_url).to_return do |request|
        captured = request
        { status: 200, body: result_body, headers: result_headers }
      end

      result = client.enhanced_kyc.verify_sync(
        **kyc_args, callback_url: 'https://example.com/cb', bank_code: '044', operator: 'MTN',
                    partner_params: { order_id: 'ORD-1' }, metadata: [{ name: 'k', value: 'v' }],
                    user_id: 'user-1234'
      )

      expect(captured.method).to eq(:post)
      expect(captured.uri.path).to eq('/v3/enhanced_kyc/sync')
      expect(captured.headers['Smileid-Token']).to eq(jwt)
      expect(captured.headers['User-Id']).to be_nil
      expect(captured.headers['Smileid-Partner-Id']).to be_nil
      expect(captured.headers['Smileid-Source-Sdk']).to eq('ruby')
      expect(captured.headers['Content-Type']).to start_with('multipart/form-data; boundary=')
      body = captured.body.dup.force_encoding('UTF-8')
      expect(body).to include("name=\"country\"\r\n\r\nNG\r\n")
      expect(body).to include("name=\"id_type\"\r\n\r\nNIN\r\n")
      expect(body).to include("name=\"id_number\"\r\n\r\n12345678901\r\n")
      expect(body).to include("name=\"callback_url\"\r\n\r\nhttps://example.com/cb\r\n")
      expect(body).to include("name=\"bank_code\"\r\n\r\n044\r\n")
      expect(body).to include("name=\"operator\"\r\n\r\nMTN\r\n")
      expect(body).to include("name=\"partner_params\"\r\nContent-Type: application/json\r\n\r\n" \
                              '{"order_id":"ORD-1"}')
      expect(body).to include("name=\"metadata\"\r\nContent-Type: application/json\r\n\r\n" \
                              '[{"name":"k","value":"v"}]')
      expect(body).to include("name=\"user_details\"\r\nContent-Type: application/json\r\n\r\n" \
                              '{"given_names":"Amina Fatou","last_name":"Clearwater",' \
                              '"email":"amina.clearwater@example.com"}')
      expect(body).to include("name=\"consent\"\r\nContent-Type: application/json\r\n\r\n" \
                              '{"granted":true,"granted_at":"2026-03-06T12:00:00.000Z",' \
                              '"notice_language":"EN",' \
                              '"notice_privacy_policy_url":"https://example.com/privacy"}')
      expect(body).to include("name=\"user_id\"\r\n\r\nuser-1234\r\n")

      expect(result).to be_a(SmileID::Generated::Models::EnhancedKycResult)
      expect(result.status).to eq('clear')
      expect(result.message).to eq('Verification successful')
      expect(result.reason).to be_nil
      expect(result.product).to eq('enhanced_kyc')
      expect(result.created_at).to eq('2026-03-10T12:00:00.000Z')
      expect(result.completed_at).to eq('2026-03-10T12:00:03.000Z')
      expect(result.partner_params).to eq('order_id' => 'ORD-1')
      expect(result.user_provided_info['last_name']).to eq('Clearwater')
      expect(result.id_fields.first_name).to eq('Amina')
      expect(result.id_fields.address.address_line_1).to eq('1 Main St')
      expect(result.consent).to eq('granted' => true)
      expect(result.antifraud).to be_nil
      expect(result.device_signals).to be_nil
      expect(result.kyc_receipt).to eq('https://example.com/receipt')
      expect(result.job_id).to eq(job_id)
      expect(result.user_id).to eq('user-1234')
      expect(result.response_signature).to eq('c2ln')
      expect(result.response_timestamp).to eq('2026-03-10T12:00:03.000Z')
      expect(result.raw['full_name']).to eq('Amina Fatou Clearwater')
    end

    it 'sends no callback_url when none is given, even with a default configured' do
      captured = nil
      stub_request(:post, sync_url).to_return do |request|
        captured = request
        { status: 200, body: result_body, headers: { 'Content-Type' => 'application/json' } }
      end

      result = build_client(default_callback_url: 'https://example.com/default')
               .enhanced_kyc.verify_sync(**kyc_args)
      body = captured.body.dup.force_encoding('UTF-8')
      expect(body).not_to include('name="callback_url"')
      expect(captured.headers['User-Id']).to be_nil
      expect(result.job_id).to be_nil
    end

    it 'raises an APIError for a 500 without retrying, though a 500 is retryable' do
      stub = stub_request(:post, sync_url)
             .to_return(status: 500,
                        body: JSON.generate(status: 'Failed', message: 'Internal error.'),
                        headers: { 'Content-Type' => 'application/json', 'SmileID-Job-ID' => job_id })

      expect { client.enhanced_kyc.verify_sync(**kyc_args) }
        .to raise_error(SmileID::Errors::APIError) { |error|
          expect([error.status_code, error.job_id]).to eq([500, job_id])
        }
      expect(stub).to have_been_requested.once
    end

    [408, 424].each do |code|
      it "raises a SmileIDError with status #{code} without retrying" do
        stub = stub_request(:post, sync_url)
               .to_return(status: code,
                          body: JSON.generate(status: 'Failed', message: 'ID authority unavailable.'),
                          headers: { 'Content-Type' => 'application/json', 'SmileID-Job-ID' => job_id })

        expect { client.enhanced_kyc.verify_sync(**kyc_args) }
          .to raise_error(SmileID::Errors::SmileIDError) { |error|
            expect([error.status_code, error.message, error.job_id])
              .to eq([code, 'ID authority unavailable.', job_id])
          }
        expect(stub).to have_been_requested.once
      end
    end

    it 'gives the job id on a 408 so the outcome can be read from the status endpoint' do
      sync = stub_request(:post, sync_url)
             .to_return(status: 408,
                        body: JSON.generate(status: 'Request Timeout', message: 'ID authority timed out.'),
                        headers: { 'Content-Type' => 'application/json', 'SmileID-Job-ID' => job_id })
      status_stub = stub_request(:get, "#{TestHelpers::SANDBOX}/v3/status/#{job_id}")
                    .to_return(status: 200,
                               body: JSON.generate(status: 'clear', message: 'Verification successful',
                                                   job_id: job_id, user_id: 'user-1234'),
                               headers: { 'Content-Type' => 'application/json' })

      error_job_id = nil
      begin
        client.enhanced_kyc.verify_sync(**kyc_args)
      rescue SmileID::Errors::SmileIDError => e
        expect(e.status_code).to eq(408)
        error_job_id = e.job_id
      end
      status = client.verifications.retrieve(error_job_id)

      expect(error_job_id).to eq(job_id)
      expect(sync).to have_been_requested.once
      expect(status_stub).to have_been_requested.once
      expect([status.status, status.complete?, status.message, status.job_id, status.user_id])
        .to eq(['clear', true, 'Verification successful', job_id, 'user-1234'])
    end

    it 'leaves job_id nil on a 500 without the header (no job was created)' do
      stub_request(:post, sync_url)
        .to_return(status: 500, body: JSON.generate(message: 'Internal server error'),
                   headers: { 'Content-Type' => 'application/json' })

      expect { client.enhanced_kyc.verify_sync(**kyc_args) }
        .to raise_error(SmileID::Errors::APIError) { |error| expect(error.job_id).to be_nil }
    end

    it 'rejects a non-https callback URL before sending' do
      expect { client.enhanced_kyc.verify_sync(**kyc_args, callback_url: 'http://example.com/cb') }
        .to raise_error(SmileID::Errors::ValidationError)
      expect(a_request(:post, sync_url)).not_to have_been_made
    end
  end

  describe 'documents.verify (spec 6.2)' do
    it 'sends user_id in the body, no User-ID or Partner-ID header, and repeated and binary parts' do
      captured = nil
      stub_request(:post, "#{TestHelpers::SANDBOX}/v3/document_verification")
        .to_return do |request|
          captured = request
          { status: 202, body: accepted_body(status: 'accepted'),
            headers: { 'Content-Type' => 'application/json' } }
        end

      client.documents.verify(
        selfie_image: 'selfie-bytes',
        liveness_images: %w[l1 l2 l3 l4 l5 l6],
        document: 'doc-bytes',
        country: 'NG',
        user_id: 'user_01h8x9y2z3a4b5c6d7e8f9g0h1', **entry_args
      )

      expect(captured.headers['Smileid-Partner-Id']).to be_nil
      expect(captured.headers['User-Id']).to be_nil
      body = captured.body.dup.force_encoding('UTF-8')
      expect(body).to include("name=\"user_id\"\r\n\r\nuser_01h8x9y2z3a4b5c6d7e8f9g0h1\r\n")
      expect(body.scan('name="liveness_images"').length).to eq(6)
      expect(body).not_to include('liveness_images[')
      expect(body).to match(%r{name="selfie_image"; filename="selfie\.jpg"\r\nContent-Type: image/jpeg})
      expect(body).to match(/name="document"; filename="document\.jpg"/)
    end
  end

  # The spec makes the selfie and liveness images optional on all three
  # document operations: the API needs them unless the token grants
  # use_enrolled_image, and decides that itself.
  describe 'documents without selfie or liveness images' do
    {
      verify: ['/v3/document_verification', {}],
      verify_enhanced: ['/v3/enhanced_document_verification', { id_type: 'PASSPORT' }],
      verify_residency: ['/v3/residency_document_verification', { visa: 'v' }]
    }.each do |method, (path, extra)|
      it "sends documents.#{method} without them" do
        captured = nil
        stub_request(:post, "#{TestHelpers::SANDBOX}#{path}")
          .to_return do |request|
            captured = request
            { status: 202, body: accepted_body(status: 'accepted'),
              headers: { 'Content-Type' => 'application/json' } }
          end

        result = client.documents.public_send(method, document: 'd', country: 'NG', **extra, **entry_args)

        body = captured.body.dup.force_encoding('UTF-8')
        expect(body).to match(/name="document"; filename="document\.jpg"/)
        expect(body).not_to include('name="selfie_image"')
        expect(body).not_to include('name="liveness_images"')
        expect(result.job_id).to eq('job_01h8x9y2z3a4b5c6d7e8f9g0h1')
      end
    end
  end

  # With the grant the API compares the document against the enrolled
  # selfie and ignores a selfie_image, so the SDK does not send one. Liveness
  # images are still sent when given, to be checked against that selfie.
  describe 'documents with use_enrolled_image' do
    {
      verify: ['document_verification', {}],
      verify_enhanced: ['enhanced_document_verification', { id_type: 'PASSPORT' }],
      verify_residency: ['residency_document_verification', { visa: 'v' }]
    }.each do |method, (product, extra)|
      it "binds the grant into the documents.#{method} token and sends no selfie_image" do
        claims = []
        stub_request(:post, "#{TestHelpers::SANDBOX}/v3/token").to_return do |request|
          claims << request.body.to_s.dup.force_encoding('UTF-8')
                           .scan(/name="([^"]+)"\r\n\r\n([^\r]*)\r\n/).to_h
          { status: 200, body: JSON.generate(token: jwt),
            headers: { 'Content-Type' => 'application/json' } }
        end
        captured = nil
        stub_request(:post, "#{TestHelpers::SANDBOX}/v3/#{product}").to_return do |request|
          captured = request
          { status: 202, body: accepted_body, headers: { 'Content-Type' => 'application/json' } }
        end

        client.documents.public_send(method, use_enrolled_image: true, user_id: 'user-1',
                                             selfie_image: 'selfie-bytes', liveness_images: %w[l1 l2],
                                             document: 'd', country: 'NG', **extra, **entry_args)

        expect(claims).to eq([{ 'user_id' => 'user-1', 'product' => product,
                                'use_enrolled_image' => 'true' }])
        expect(captured.headers).not_to have_key('User-Id')
        expect(captured.headers['Smileid-Token']).to eq(jwt)
        body = captured.body.dup.force_encoding('UTF-8')
        expect(body).to match(/name="user_id"\r\n\r\nuser-1\r\n/)
        expect(body).not_to include('name="selfie_image"')
        expect(body).not_to include('use_enrolled_image')
        expect(body.scan('name="liveness_images"').length).to eq(2)
        expect(body).to match(/name="document"; filename="document\.jpg"/)
      end

      it "requires user_id for the documents.#{method} grant before sending" do
        [nil, '', '  '].each do |user_id|
          expect do
            client.documents.public_send(method, use_enrolled_image: true, user_id: user_id,
                                                 document: 'd', country: 'NG', **extra, **entry_args)
          end.to raise_error(SmileID::Errors::ValidationError, /user_id is required when use_enrolled_image/)
        end
        expect(WebMock).not_to have_requested(:any, //)
      end

      it "rejects a non-boolean use_enrolled_image on documents.#{method} before sending" do
        ['true', 1, nil].each do |value|
          expect do
            client.documents.public_send(method, use_enrolled_image: value, user_id: 'user-1',
                                                 document: 'd', country: 'NG', **extra, **entry_args)
          end.to raise_error(SmileID::Errors::ValidationError, /use_enrolled_image must be true or false/)
        end
        expect(WebMock).not_to have_requested(:any, //)
      end
    end

    it 'sends the selfie_image and no grant without use_enrolled_image' do
      claims = []
      stub_request(:post, "#{TestHelpers::SANDBOX}/v3/token").to_return do |request|
        claims << request.body.to_s.dup.force_encoding('UTF-8')
                         .scan(/name="([^"]+)"\r\n\r\n([^\r]*)\r\n/).to_h
        { status: 200, body: JSON.generate(token: jwt), headers: { 'Content-Type' => 'application/json' } }
      end
      stub = stub_request(:post, "#{TestHelpers::SANDBOX}/v3/document_verification")
             .with { |request| request.body.to_s.include?('name="selfie_image"') }
             .to_return(status: 202, body: accepted_body, headers: { 'Content-Type' => 'application/json' })

      client.documents.verify(user_id: 'user-1', selfie_image: 's', liveness_images: %w[l1],
                              document: 'd', country: 'NG', **entry_args)

      expect(claims).to eq([{ 'user_id' => 'user-1', 'product' => 'document_verification' }])
      expect(stub).to have_been_requested.once
    end
  end

  describe 'documents.verify_enhanced (spec 6.3)' do
    it 'sends id_type and user_id in the body, and no User-ID or Partner-ID header' do
      captured = nil
      stub_request(:post, "#{TestHelpers::SANDBOX}/v3/enhanced_document_verification")
        .to_return do |request|
          captured = request
          { status: 202, body: accepted_body(status: 'accepted'),
            headers: { 'Content-Type' => 'application/json' } }
        end

      client.documents.verify_enhanced(
        id_type: 'PASSPORT', selfie_image: 's', liveness_images: %w[a b c d e f],
        document: 'd', country: 'NG', user_id: 'user-42', **entry_args
      )

      expect(captured.headers['Smileid-Partner-Id']).to be_nil
      expect(captured.headers['User-Id']).to be_nil
      body = captured.body.dup.force_encoding('UTF-8')
      expect(body).to include("name=\"id_type\"\r\n\r\nPASSPORT")
      expect(body).to include("name=\"user_id\"\r\n\r\nuser-42\r\n")
    end
  end

  describe 'documents.verify_residency' do
    it 'posts the visa as a binary part, defaulting id_type to PASSPORT, with user_id in the body' do
      captured = nil
      stub_request(:post, "#{TestHelpers::SANDBOX}/v3/residency_document_verification")
        .to_return do |request|
          captured = request
          { status: 202, body: accepted_body(status: 'accepted'),
            headers: { 'Content-Type' => 'application/json' } }
        end

      client.documents.verify_residency(
        selfie_image: 's', liveness_images: %w[a b c d e f],
        document: 'd', visa: 'v', country: 'ZA', user_id: 'user-42', **entry_args
      )

      expect(captured.headers['Smileid-Partner-Id']).to be_nil
      expect(captured.headers['User-Id']).to be_nil
      body = captured.body.dup.force_encoding('UTF-8')
      expect(body).to include("name=\"user_id\"\r\n\r\nuser-42\r\n")
      expect(body).to match(%r{name="visa"; filename="visa\.jpg"\r\nContent-Type: image/jpeg})
      expect(body).to include("name=\"id_type\"\r\n\r\nPASSPORT")
    end
  end

  describe 'biometric_kyc.verify (spec 6.4)' do
    it 'sends id fields, images and user_id in the body, and no User-ID or Partner-ID header' do
      captured = nil
      stub_request(:post, "#{TestHelpers::SANDBOX}/v3/biometric_kyc")
        .to_return do |request|
          captured = request
          { status: 202, body: accepted_body(status: 'accepted'),
            headers: { 'Content-Type' => 'application/json' } }
        end

      client.biometric_kyc.verify(
        selfie_image: 's', liveness_images: %w[a b c d e f],
        country: 'NG', id_type: 'NIN', id_number: '12345678901', user_id: 'user-42', **entry_args
      )

      expect(captured.headers['Smileid-Partner-Id']).to be_nil
      expect(captured.headers['User-Id']).to be_nil
      body = captured.body.dup.force_encoding('UTF-8')
      expect(body).to include("name=\"id_number\"\r\n\r\n12345678901")
      expect(body).to include("name=\"user_id\"\r\n\r\nuser-42\r\n")
      expect(body.scan('name="liveness_images"').length).to eq(6)
    end
  end

  describe 'biometric.enroll (spec 6.5)' do
    it 'sends user_id in the body and allow_new_enroll on the token, not the job' do
      captured = nil
      token_stub = stub_request(:post, "#{TestHelpers::SANDBOX}/v3/token")
                   .with do |request|
                     body = request.body.to_s
                     body.include?("name=\"user_id\"\r\n\r\nuser-1\r\n") &&
                       body.include?("name=\"product\"\r\n\r\nsmart_selfie_registration\r\n") &&
                       body.include?("name=\"allow_new_enroll\"\r\n\r\ntrue\r\n")
                   end
                   .to_return(status: 200, body: JSON.generate(token: jwt),
                              headers: { 'Content-Type' => 'application/json' })
      stub_request(:post, "#{TestHelpers::SANDBOX}/v3/registration")
        .to_return do |request|
          captured = request
          { status: 202, body: accepted_body, headers: { 'Content-Type' => 'application/json' } }
        end

      client.biometric.enroll(
        selfie_image: 's', liveness_images: %w[a b c d e f],
        allow_new_enroll: true, user_id: 'user-1', **entry_args
      )

      expect(token_stub).to have_been_requested
      expect(captured.headers['Smileid-Token']).to eq(jwt)
      expect(captured.headers['Smileid-Partner-Id']).to be_nil
      expect(captured.headers['User-Id']).to be_nil
      body = captured.body.dup.force_encoding('UTF-8')
      expect(body).to include("name=\"user_id\"\r\n\r\nuser-1\r\n")
      expect(body).not_to include('allow_new_enroll')
    end
  end

  describe 'biometric.authenticate (spec 6.6)' do
    it 'puts user_id in the body, not the User-ID header' do
      captured = nil
      stub_request(:post, "#{TestHelpers::SANDBOX}/v3/authentication")
        .to_return do |request|
          captured = request
          { status: 202, body: accepted_body, headers: { 'Content-Type' => 'application/json' } }
        end

      client.biometric.authenticate(
        user_id: 'user-42', selfie_image: 's', liveness_images: %w[a b c d e f], **entry_args
      )

      expect(captured.headers['User-Id']).to be_nil
      expect(captured.body.dup.force_encoding('UTF-8')).to include("name=\"user_id\"\r\n\r\nuser-42")
    end
  end

  describe 'biometric.compare (spec 6.7)' do
    it 'sends comparison image fields and optional body user_id' do
      captured = nil
      stub_request(:post, "#{TestHelpers::SANDBOX}/v3/compare")
        .to_return do |request|
          captured = request
          { status: 202, body: accepted_body, headers: { 'Content-Type' => 'application/json' } }
        end

      client.biometric.compare(
        selfie_image: 's', comparison_image: 'c', comparison_image_type: 'ID_PHOTO',
        user_id: 'user-42', **entry_args
      )

      body = captured.body.dup.force_encoding('UTF-8')
      expect(body).to include("name=\"comparison_image_type\"\r\n\r\nID_PHOTO")
      expect(body).to match(/name="comparison_image"; filename="comparison\.jpg"/)
      expect(body).to include("name=\"user_id\"\r\n\r\nuser-42")
      expect(captured.headers['User-Id']).to be_nil
    end

    it 'sends allow_new_enroll on the token, not the job' do
      captured = nil
      token_stub = stub_request(:post, "#{TestHelpers::SANDBOX}/v3/token")
                   .with do |request|
                     body = request.body.to_s
                     body.include?("name=\"product\"\r\n\r\nsmart_selfie_compare\r\n") &&
                       body.include?("name=\"allow_new_enroll\"\r\n\r\ntrue\r\n")
                   end
                   .to_return(status: 200, body: JSON.generate(token: jwt),
                              headers: { 'Content-Type' => 'application/json' })
      stub_request(:post, "#{TestHelpers::SANDBOX}/v3/compare")
        .to_return do |request|
          captured = request
          { status: 202, body: accepted_body, headers: { 'Content-Type' => 'application/json' } }
        end

      client.biometric.compare(
        selfie_image: 's', comparison_image: 'c', comparison_image_type: 'ID_PHOTO',
        allow_new_enroll: true, user_id: 'user-42', **entry_args
      )

      expect(token_stub).to have_been_requested
      expect(captured.body.dup.force_encoding('UTF-8')).not_to include('allow_new_enroll')
    end
  end

  describe 'verifications.replay (spec 6.10, multipart body)' do
    it 'sends a multipart body with a single callback_url text part' do
      captured = nil
      stub_request(:post, "#{TestHelpers::SANDBOX}/v3/replay/job_01h8x9y2z3a4b5c6d7e8f9g0h1")
        .to_return do |request|
          captured = request
          { status: 202,
            body: JSON.generate(status: 'accepted', job_id: 'job_01h8x9y2z3a4b5c6d7e8f9g0h1',
                                user_id: 'test-user', message: 'Callback replay queued successfully.'),
            headers: { 'Content-Type' => 'application/json' } }
        end

      response = client.verifications.replay(
        'job_01h8x9y2z3a4b5c6d7e8f9g0h1', callback_url: 'https://example.com/cb'
      )

      expect(captured.headers['Content-Type']).to start_with('multipart/form-data; boundary=')
      body = captured.body.dup.force_encoding('UTF-8')
      expect(body).to include('Content-Disposition: form-data; name="callback_url"' \
                              "\r\n\r\nhttps://example.com/cb\r\n")
      expect(body.scan('Content-Disposition').length).to eq(1)
      expect(response.accepted?).to be(true)
    end

    it 'sends no body and no content type when callback_url is omitted' do
      captured = nil
      stub_request(:post, "#{TestHelpers::SANDBOX}/v3/replay/job_01h8x9y2z3a4b5c6d7e8f9g0h1")
        .to_return do |request|
          captured = request
          { status: 202,
            body: JSON.generate(status: 'accepted', job_id: 'job_01h8x9y2z3a4b5c6d7e8f9g0h1',
                                user_id: 'test-user', message: 'ok'),
            headers: { 'Content-Type' => 'application/json' } }
        end

      client.verifications.replay('job_01h8x9y2z3a4b5c6d7e8f9g0h1')
      expect(captured.body.to_s).to eq('')
      expect(captured.headers['Content-Type'].to_s).not_to include('json')
      expect(captured.headers['Content-Type'].to_s).not_to include('multipart')
    end
  end

  describe 'users.report_fraud (spec 6.11)' do
    it 'sends a multipart body with user_id in the path' do
      captured = nil
      stub_request(:post, "#{TestHelpers::SANDBOX}/v3/users/user-123/report_fraud")
        .to_return do |request|
          captured = request
          { status: 202,
            body: JSON.generate(status: 'accepted', message: 'Fraud report accepted',
                                user_id: 'user-123'),
            headers: { 'Content-Type' => 'application/json' } }
        end

      response = client.users.report_fraud(
        'user-123', is_fraud: true, reason: 'FIRST_PARTY_FRAUD', reported_by: 'risk@example.com'
      )

      expect(captured.headers['Content-Type']).to start_with('multipart/form-data')
      body = captured.body.dup.force_encoding('UTF-8')
      expect(body).to include("name=\"is_fraud\"\r\n\r\ntrue")
      expect(body).to include("name=\"reason\"\r\n\r\nFIRST_PARTY_FRAUD")
      expect(body).to include("name=\"reported_by\"\r\n\r\nrisk@example.com")
      expect(response.accepted?).to be(true)
    end
  end

  describe 'services (spec 6.12-6.15)' do
    it 'passes query params on bank_codes and parses the response' do
      stub = stub_request(:get, "#{TestHelpers::SANDBOX}/v3/services/bank_codes")
             .with(query: { 'country' => 'NG' })
             .to_return(status: 200,
                        body: JSON.generate(bank_codes: [{ 'code' => '044', 'country' => 'NG',
                                                           'name' => 'Access Bank' }]),
                        headers: { 'Content-Type' => 'application/json' })

      response = client.services.bank_codes(country: 'NG')
      expect(stub).to have_been_requested
      expect(response.bank_codes.first['name']).to eq('Access Bank')
    end

    it 'requires country and id_type on id_status and sends the token' do
      stub = stub_request(:get, "#{TestHelpers::SANDBOX}/v3/services/id_status")
             .with(query: { 'country' => 'NG', 'id_type' => 'BVN' },
                   headers: { 'SmileID-Token' => jwt })
             .to_return(status: 200,
                        body: JSON.generate(last_checked: '2026-04-14T12:30:00.000Z',
                                            last_check_status: 'success',
                                            last_hour_success_rate: '95%',
                                            last_known_status: 'online',
                                            last_check_success_rate: '90%'),
                        headers: { 'Content-Type' => 'application/json' })

      response = client.services.id_status(country: 'NG', id_type: 'BVN')
      expect(stub).to have_been_requested
      expect(response.last_known_status).to eq('online')
      expect(response.last_hour_success_rate).to eq('95%')
    end

    it 'sends the sandbox-only sandbox_status query parameter when given' do
      stub = stub_request(:get, "#{TestHelpers::SANDBOX}/v3/services/id_status")
             .with(query: { 'country' => 'NG', 'id_type' => 'BVN', 'sandbox_status' => 'offline' },
                   headers: { 'SmileID-Token' => jwt })
             .to_return(status: 200,
                        body: JSON.generate(last_checked: '2026-04-14T12:30:00.000Z',
                                            last_check_status: 'failure',
                                            last_hour_success_rate: '0%',
                                            last_known_status: 'offline',
                                            last_check_success_rate: '0%'),
                        headers: { 'Content-Type' => 'application/json' })

      response = client.services.id_status(country: 'NG', id_type: 'BVN', sandbox_status: 'offline')
      expect(stub).to have_been_requested
      expect(response.last_known_status).to eq('offline')
    end

    it 'sends the golden multipart shape for reset_id_number_rate_limit with an unbound token' do
      captured = nil
      stub_request(:post, "#{TestHelpers::SANDBOX}/v3/services/id_number_rate_limit_reset")
        .to_return do |request|
          captured = request
          { status: 200,
            body: JSON.generate(message: 'Rate limit reset successful', status: 'OK'),
            headers: { 'Content-Type' => 'application/json' } }
        end

      response = client.services.reset_id_number_rate_limit(country: 'NG', id_type: 'BVN',
                                                            id_number: '00000000000')

      expect(captured.headers['Content-Type']).to start_with('multipart/form-data; boundary=')
      expect(captured.headers['Smileid-Token']).to eq(jwt)
      expect(captured.headers).not_to include('Smileid-Partner-Id')
      body = captured.body.dup.force_encoding('UTF-8')
      expect(body.scan('Content-Disposition').length).to eq(3)
      expect(body).to include("name=\"country\"\r\n\r\nNG\r\n")
      expect(body).to include("name=\"id_type\"\r\n\r\nBVN\r\n")
      expect(body).to include("name=\"id_number\"\r\n\r\n00000000000\r\n")
      expect(response.message).to eq('Rate limit reset successful')
      expect(response.status).to eq('OK')
    end

    it 'passes supported_documents query params' do
      stub = stub_request(:get, "#{TestHelpers::SANDBOX}/v3/services/supported_documents")
             .with(query: { 'continent' => 'AFRICA', 'country_code' => 'NG', 'locale' => 'en-GB' })
             .to_return(status: 200, body: JSON.generate(valid_documents: []),
                        headers: { 'Content-Type' => 'application/json' })

      client.services.supported_documents(continent: 'AFRICA', country_code: 'NG', locale: 'en-GB')
      expect(stub).to have_been_requested
    end
  end

  describe 'path parameter encoding (fleet standard)' do
    it 'keeps golden ids byte-identical on the wire' do
      stub = stub_request(:get, "#{TestHelpers::SANDBOX}/v3/status/job_01h8x9y2z3a4b5c6d7e8f9g0h1")
             .to_return(status: 200,
                        body: JSON.generate(status: 'clear', message: 'Job completed',
                                            job_id: 'job_01h8x9y2z3a4b5c6d7e8f9g0h1'),
                        headers: { 'Content-Type' => 'application/json' })

      client.verifications.retrieve('job_01h8x9y2z3a4b5c6d7e8f9g0h1')
      expect(stub).to have_been_requested
    end

    it 'encodes a hostile user_id as a single path segment' do
      encoded = 'user%2F..%2Fadmin%20x'
      stub = stub_request(:post, "#{TestHelpers::SANDBOX}/v3/users/#{encoded}/report_fraud")
             .to_return(status: 202,
                        body: JSON.generate(status: 'accepted', message: 'ok',
                                            user_id: 'user/../admin x'),
                        headers: { 'Content-Type' => 'application/json' })

      client.users.report_fraud('user/../admin x', is_fraud: false, notes: 'cleared',
                                                   reported_by: 'risk@example.com')
      expect(stub).to have_been_requested
    end
  end

  describe 'default_callback_url (spec 2.1)' do
    it 'is used when a call omits callback_url' do
      cb_client = build_client(default_callback_url: 'https://example.com/default-cb')
      captured = nil
      stub_request(:post, "#{TestHelpers::SANDBOX}/v3/enhanced_kyc")
        .to_return do |request|
          captured = request
          { status: 202, body: accepted_body, headers: { 'Content-Type' => 'application/json' } }
        end

      cb_client.enhanced_kyc.verify(country: 'NG', id_type: 'NIN', id_number: '1', **entry_args)
      expect(captured.body.dup.force_encoding('UTF-8'))
        .to include("name=\"callback_url\"\r\n\r\nhttps://example.com/default-cb")
    end
  end

  describe 'aml.submit (One-Time AML)' do
    let(:aml_args) { { countries: %w[NG KE], full_name: 'John Doe', **entry_args } }

    it 'sends countries and aliases as JSON parts and binds the token to one_time_aml' do
      captured = nil
      token_stub = stub_request(:post, "#{TestHelpers::SANDBOX}/v3/token")
                   .with { |request| request.body.include?('name="product"') }
                   .to_return(status: 200, body: JSON.generate(token: jwt),
                              headers: { 'Content-Type' => 'application/json' })
      stub_request(:post, "#{TestHelpers::SANDBOX}/v3/aml")
        .to_return do |request|
          captured = request
          { status: 202, body: accepted_body(status: 'accepted'),
            headers: { 'Content-Type' => 'application/json' } }
        end

      response = client.aml.submit(
        **aml_args, aliases: ['Johnny Doe'], birth_year: '1990', strict_match: false,
                    search_existing_user: false, callback_url: 'https://example.com/cb',
                    partner_params: { 'order_id' => 'ORD-1' }, user_id: 'user-1234'
      )

      expect(token_stub).to have_been_requested
      expect(captured.headers['Smileid-Token']).to eq(jwt)
      expect(captured.headers['User-Id']).to be_nil
      expect(captured.headers['Smileid-Partner-Id']).to be_nil
      expect(captured.headers['Content-Type']).to start_with('multipart/form-data; boundary=')
      body = captured.body.dup.force_encoding('UTF-8')
      expect(body).to include("name=\"countries\"\r\nContent-Type: application/json\r\n\r\n" \
                              "[\"NG\",\"KE\"]\r\n")
      expect(body).to include("name=\"aliases\"\r\nContent-Type: application/json\r\n\r\n" \
                              "[\"Johnny Doe\"]\r\n")
      expect(body).to include("name=\"full_name\"\r\n\r\nJohn Doe\r\n")
      expect(body).to include("name=\"birth_year\"\r\n\r\n1990\r\n")
      expect(body).to include("name=\"strict_match\"\r\n\r\nfalse\r\n")
      expect(body).to include("name=\"search_existing_user\"\r\n\r\nfalse\r\n")
      expect(body).to include("name=\"user_id\"\r\n\r\nuser-1234\r\n")
      expect(body).to include("name=\"callback_url\"\r\n\r\nhttps://example.com/cb\r\n")
      expect(body).to include("name=\"partner_params\"\r\nContent-Type: application/json\r\n\r\n" \
                              '{"order_id":"ORD-1"}')
      expect(body).to include("name=\"user_details\"\r\nContent-Type: application/json\r\n\r\n" \
                              '{"given_names":"John","last_name":"Doe","email":"john@example.com"}')
      expect(response.job_id).to eq('job_01h8x9y2z3a4b5c6d7e8f9g0h1')
      expect(response.accepted?).to be(true)
    end

    it 'falls back to the default callback URL' do
      cb_client = build_client(default_callback_url: 'https://example.com/default-cb')
      captured = nil
      stub_request(:post, "#{TestHelpers::SANDBOX}/v3/aml")
        .to_return do |request|
          captured = request
          { status: 202, body: accepted_body, headers: { 'Content-Type' => 'application/json' } }
        end

      cb_client.aml.submit(**aml_args)
      expect(captured.body.dup.force_encoding('UTF-8'))
        .to include("name=\"callback_url\"\r\n\r\nhttps://example.com/default-cb")
    end

    it 'rejects a non-https callback URL before sending' do
      expect { client.aml.submit(**aml_args, callback_url: 'http://example.com/cb') }
        .to raise_error(SmileID::Errors::ValidationError)
    end
  end

  describe 'aml.submit_sync (One-Time AML, inline result)' do
    let(:aml_args) { { countries: ['NG'], full_name: 'John Doe', **entry_args } }
    let(:result_body) do
      JSON.generate(
        status: 'attention', message: 'Screening completed: matches found.',
        reason: 'aml_match_found', created_at: '2026-07-20T12:00:00.000Z',
        completed_at: '2026-07-20T12:00:01.000Z', product: 'one_time_aml',
        partner_params: nil, kyc_receipt: 'https://example.com/receipt', strict_match: true,
        no_of_persons_found: 1, people: [{ 'name' => 'Gbenga Afolabi' }],
        user_provided_info: { given_names: 'John', last_name: 'Doe',
                              email: 'john@example.com', phone_number: nil },
        consent: { granted: true }, antifraud: nil, device_signals: nil
      )
    end

    it 'sends the idempotency key and parses the inline result with its headers' do
      captured = nil
      stub_request(:post, "#{TestHelpers::SANDBOX}/v3/aml/sync")
        .to_return do |request|
          captured = request
          { status: 200, body: result_body,
            headers: { 'Content-Type' => 'application/json',
                       'SmileID-Job-ID' => 'job_01h8x9y2z3a4b5c6d7e8f9g0h1',
                       'User-ID' => 'user-1234', 'Response-Signature' => 'c2ln',
                       'Response-Timestamp' => '2026-07-20T12:00:01.000Z' } }
        end

      result = client.aml.submit_sync(**aml_args, user_id: 'user-1234',
                                                  idempotency_key: 'kuda-onboarding-8f14e45fceea167a',
                                                  callback_url: 'https://example.com/cb')

      expect(captured.headers['Smileid-Idempotency-Key']).to eq('kuda-onboarding-8f14e45fceea167a')
      expect(captured.headers['Smileid-Token']).to eq(jwt)
      body = captured.body.dup.force_encoding('UTF-8')
      expect(body).to include("name=\"countries\"\r\nContent-Type: application/json\r\n\r\n" \
                              "[\"NG\"]\r\n")
      expect(body).to include("name=\"callback_url\"\r\n\r\nhttps://example.com/cb\r\n")
      expect(result.status).to eq('attention')
      expect(result.reason).to eq('aml_match_found')
      expect(result.no_of_persons_found).to eq(1)
      expect(result.people.first['name']).to eq('Gbenga Afolabi')
      expect(result.user_provided_info['given_names']).to eq('John')
      expect(result.job_id).to eq('job_01h8x9y2z3a4b5c6d7e8f9g0h1')
      expect(result.user_id).to eq('user-1234')
      expect(result.response_signature).to eq('c2ln')
      expect(result.response_timestamp).to eq('2026-07-20T12:00:01.000Z')
    end

    it 'sends no idempotency key or callback_url when none is given' do
      captured = nil
      stub_request(:post, "#{TestHelpers::SANDBOX}/v3/aml/sync")
        .to_return do |request|
          captured = request
          { status: 200, body: result_body, headers: { 'Content-Type' => 'application/json' } }
        end

      client.aml.submit_sync(**aml_args)
      expect(captured.headers).not_to have_key('Smileid-Idempotency-Key')
      expect(captured.body.dup.force_encoding('UTF-8')).not_to include('name="callback_url"')
    end

    it 'raises a SmileIDError with status 408 on a provider timeout, without retrying' do
      stub = stub_request(:post, "#{TestHelpers::SANDBOX}/v3/aml/sync")
             .to_return(status: 408,
                        body: JSON.generate(status: 'Request Timeout', message: 'Provider timed out.'),
                        headers: { 'Content-Type' => 'application/json' })

      expect { client.aml.submit_sync(**aml_args) }
        .to raise_error(SmileID::Errors::SmileIDError) { |error|
          expect(error.status_code).to eq(408)
          expect(error.message).to eq('Provider timed out.')
        }
      expect(stub).to have_been_requested.once
    end

    it 'gives the job id on a 408 and a 500, without retrying' do
      stub = stub_request(:post, "#{TestHelpers::SANDBOX}/v3/aml/sync")
             .to_return({ status: 408, body: JSON.generate(message: 'Provider timed out.'),
                          headers: { 'Content-Type' => 'application/json', 'SmileID-Job-ID' => 'job_408' } },
                        { status: 500, body: JSON.generate(message: 'Internal error.'),
                          headers: { 'Content-Type' => 'application/json', 'SmileID-Job-ID' => 'job_500' } })

      expect { client.aml.submit_sync(**aml_args) }
        .to raise_error(SmileID::Errors::SmileIDError) { |error|
          expect([error.status_code, error.job_id]).to eq([408, 'job_408'])
        }
      expect { client.aml.submit_sync(**aml_args) }
        .to raise_error(SmileID::Errors::APIError) { |error|
          expect([error.status_code, error.job_id]).to eq([500, 'job_500'])
        }
      expect(stub).to have_been_requested.twice
    end

    it 'rejects a non-https callback URL before sending' do
      expect { client.aml.submit_sync(**aml_args, callback_url: 'http://example.com/cb') }
        .to raise_error(SmileID::Errors::ValidationError)
    end

    ['a' * 16, "#{'A-z_0' * 25}xyz", 'onboarding-8f14e45fceea167a'].each do |key|
      it "sends the #{key.length}-character idempotency key #{key[0, 12]}..." do
        stub = stub_request(:post, "#{TestHelpers::SANDBOX}/v3/aml/sync")
               .with(headers: { 'SmileID-Idempotency-Key' => key })
               .to_return(status: 200, body: result_body, headers: { 'Content-Type' => 'application/json' })

        client.aml.submit_sync(**aml_args, idempotency_key: key)
        expect(stub).to have_been_requested.once
      end
    end

    ['a' * 15, 'a' * 129, 'onboarding 8f14e45fceea167a', 'onboarding.8f14e45fceea167a', ''].each do |key|
      it "rejects the idempotency key #{key[0, 30].inspect} (#{key.length} characters) before sending" do
        expect { client.aml.submit_sync(**aml_args, idempotency_key: key) }
          .to raise_error(SmileID::Errors::ValidationError,
                          'idempotency_key must be 16 to 128 characters of A-Z, a-z, 0-9, - and _')
        expect(WebMock).not_to have_requested(:any, //)
      end
    end
  end

  describe 'aml_monitoring.submit' do
    it 'sends the golden multipart shape and binds the token to the aml product' do
      captured = nil
      token_stub = stub_request(:post, "#{TestHelpers::SANDBOX}/v3/token")
                   .with { |request| request.body.include?("\r\n\r\naml\r\n") }
                   .to_return(status: 200, body: JSON.generate(token: jwt),
                              headers: { 'Content-Type' => 'application/json' })
      stub_request(:post, "#{TestHelpers::SANDBOX}/v3/aml/monitoring")
        .to_return do |request|
          captured = request
          { status: 202, body: accepted_body(status: 'accepted'),
            headers: { 'Content-Type' => 'application/json' } }
        end

      response = client.aml_monitoring.submit(
        countries: %w[NG GH], full_name: 'Jane Doe', aliases: ['J. Doe'],
        callback_url: 'https://example.com/cb', **entry_args
      )

      expect(token_stub).to have_been_requested
      expect(captured.headers['Smileid-Token']).to eq(jwt)
      expect(captured.headers['Smileid-Partner-Id']).to be_nil
      body = captured.body.dup.force_encoding('UTF-8')
      expect(body).to include("name=\"countries\"\r\nContent-Type: application/json\r\n\r\n" \
                              "[\"NG\",\"GH\"]\r\n")
      expect(body).to include("name=\"aliases\"\r\nContent-Type: application/json\r\n\r\n" \
                              "[\"J. Doe\"]\r\n")
      expect(body).to include("name=\"full_name\"\r\n\r\nJane Doe\r\n")
      expect(body).to include("name=\"callback_url\"\r\n\r\nhttps://example.com/cb\r\n")
      expect(body).to include("name=\"consent\"\r\nContent-Type: application/json\r\n\r\n")
      expect(response.job_id).to eq('job_01h8x9y2z3a4b5c6d7e8f9g0h1')
      expect(response.accepted?).to be(true)
    end

    it 'omits full_name when reusing an existing user' do
      captured = nil
      stub_request(:post, "#{TestHelpers::SANDBOX}/v3/aml/monitoring")
        .to_return do |request|
          captured = request
          { status: 202, body: accepted_body, headers: { 'Content-Type' => 'application/json' } }
        end

      client.aml_monitoring.submit(countries: ['NG'], search_existing_user: true, user_id: 'user-1234',
                                   callback_url: 'https://example.com/cb', **entry_args)
      body = captured.body.dup.force_encoding('UTF-8')
      expect(body).not_to include('name="full_name"')
      expect(body).to include("name=\"search_existing_user\"\r\n\r\ntrue\r\n")
      expect(body).to include("name=\"user_id\"\r\n\r\nuser-1234\r\n")
      expect(captured.headers['User-Id']).to be_nil
    end
  end

  describe 'aml_monitoring.news' do
    let(:news_body) do
      JSON.generate(
        job_id: 'a1b2c3d4e5', product: 'aml_monitoring_news', user_id: 'user_123',
        meta: { current_page: 1, limit: 25, total_count: 1 },
        news: [{ body: 'Sample adverse-media content.', published_date: '2023-01-01',
                 publisher: 'Publisher 1', publisher_country_code: 'NG',
                 title: 'Sample AML Monitoring News Item', url: 'www.example.com/article1' }]
      )
    end

    it 'routes the path and query, sends the token and parses the articles' do
      stub = stub_request(:get, "#{TestHelpers::SANDBOX}/v3/aml/monitoring/a1b2c3d4e5/news/ref%20001")
             .with(query: { 'news_category' => 'financial_crime', 'page' => '2', 'limit' => '10' },
                   headers: { 'SmileID-Token' => jwt })
             .to_return(status: 200, body: news_body, headers: { 'Content-Type' => 'application/json' })

      response = client.aml_monitoring.news('a1b2c3d4e5', 'ref 001',
                                            news_category: 'financial_crime', page: 2, limit: 10)

      expect(stub).to have_been_requested
      expect(response.job_id).to eq('a1b2c3d4e5')
      expect(response.product).to eq('aml_monitoring_news')
      expect(response.meta).to eq('current_page' => 1, 'limit' => 25, 'total_count' => 1)
      item = response.news.first
      expect(item).to be_a(SmileID::Generated::Models::AmlMonitoringNewsItem)
      expect([item.title, item.publisher, item.publisher_country_code, item.published_date, item.url])
        .to eq(['Sample AML Monitoring News Item', 'Publisher 1', 'NG', '2023-01-01',
                'www.example.com/article1'])
      expect(item.body).to eq('Sample adverse-media content.')
    end

    it 'omits page and limit when not given' do
      stub = stub_request(:get, "#{TestHelpers::SANDBOX}/v3/aml/monitoring/a1b2c3d4e5/news/ref_001")
             .with(query: { 'news_category' => 'terrorism' })
             .to_return(status: 200, body: JSON.generate(job_id: 'a1b2c3d4e5'),
                        headers: { 'Content-Type' => 'application/json' })

      response = client.aml_monitoring.news('a1b2c3d4e5', 'ref_001', news_category: 'terrorism')
      expect(stub).to have_been_requested
      expect(response.news).to eq([])
    end

    it 'rejects an unknown news category before sending' do
      expect { client.aml_monitoring.news('a1b2c3d4e5', 'ref_001', news_category: 'gossip') }
        .to raise_error(SmileID::Errors::ValidationError, /news_category must be one of/)
    end

    it 'raises NotFoundError for an unknown reference' do
      stub_request(:get, "#{TestHelpers::SANDBOX}/v3/aml/monitoring/a1b2c3d4e5/news/nope")
        .with(query: { 'news_category' => 'other' })
        .to_return(status: 404,
                   body: JSON.generate(status: 'Not Found', message: 'REF not found for this AML job'),
                   headers: { 'Content-Type' => 'application/json' })

      expect { client.aml_monitoring.news('a1b2c3d4e5', 'nope', news_category: 'other') }
        .to raise_error(SmileID::Errors::NotFoundError, 'REF not found for this AML job')
    end
  end

  describe 'base_url override (spec 2.1)' do
    it 'wins over environment' do
      override = build_client(base_url: 'https://api.smileidentity.com', environment: :sandbox)
      stub_token(host: TestHelpers::PRODUCTION)
      stub = stub_request(:get, "#{TestHelpers::PRODUCTION}/v3/status/job_01h8x9y2z3a4b5c6d7e8f9g0h1")
             .to_return(status: 200,
                        body: JSON.generate(status: 'clear', message: 'Job completed',
                                            job_id: 'job_01h8x9y2z3a4b5c6d7e8f9g0h1'),
                        headers: { 'Content-Type' => 'application/json' })

      override.verifications.retrieve('job_01h8x9y2z3a4b5c6d7e8f9g0h1')
      expect(stub).to have_been_requested
    end
  end

  # device_details (spec DeviceDetails): the end user's IP as your server saw
  # it, sent as a JSON part on every job-creating operation.
  describe 'device_details' do
    let(:device_details) { [{ name: 'ip', value: '102.89.1.10' }] }
    let(:json_part) do
      "name=\"device_details\"\r\nContent-Type: application/json\r\n\r\n" \
        '[{"name":"ip","value":"102.89.1.10"}]'
    end
    let(:images) { { selfie_image: 's', liveness_images: %w[a b c d e f] } }
    let(:kyc) { { country: 'NG', id_type: 'NIN', id_number: '12345678901' } }
    let(:cases) do
      {
        '/v3/enhanced_kyc' => ->(c, d) { c.enhanced_kyc.verify(**kyc, **entry_args, **d) },
        '/v3/basic_kyc' => ->(c, d) { c.basic_kyc.verify(**kyc, **entry_args, **d) },
        '/v3/document_verification' => lambda { |c, d|
          c.documents.verify(document: 'd', country: 'NG', **images, **entry_args, **d)
        },
        '/v3/enhanced_document_verification' => lambda { |c, d|
          c.documents.verify_enhanced(id_type: 'PASSPORT', document: 'd', country: 'NG',
                                      **images, **entry_args, **d)
        },
        '/v3/residency_document_verification' => lambda { |c, d|
          c.documents.verify_residency(document: 'd', visa: 'v', country: 'ZA', **images, **entry_args, **d)
        },
        '/v3/biometric_kyc' => ->(c, d) { c.biometric_kyc.verify(**kyc, **images, **entry_args, **d) },
        '/v3/registration' => ->(c, d) { c.biometric.enroll(**images, **entry_args, **d) },
        '/v3/authentication' => lambda { |c, d|
          c.biometric.authenticate(user_id: 'u1', **images, **entry_args, **d)
        },
        '/v3/compare' => lambda { |c, d|
          c.biometric.compare(selfie_image: 's', comparison_image: 'c',
                              comparison_image_type: 'ID_PHOTO', **entry_args, **d)
        },
        '/v3/address' => lambda { |c, d|
          c.address.verify(address: '1 Main St', country: 'NG', id_number: '123', **entry_args, **d)
        },
        '/v3/phone' => lambda { |c, d|
          c.phone.verify(country: 'NG', phone_number: '+2348012345678', **entry_args, **d)
        },
        '/v3/aml' => ->(c, d) { c.aml.submit(countries: ['NG'], full_name: 'J D', **entry_args, **d) },
        '/v3/aml/monitoring' => lambda { |c, d|
          c.aml_monitoring.submit(countries: ['NG'], full_name: 'J D', **entry_args, **d)
        }
      }
    end

    def capture_post(path)
      captured = nil
      stub_request(:post, "#{TestHelpers::SANDBOX}#{path}").to_return do |request|
        captured = request
        { status: 202, body: accepted_body(status: 'accepted'),
          headers: { 'Content-Type' => 'application/json' } }
      end
      yield
      captured.body.dup.force_encoding('UTF-8')
    end

    it 'sends device_details as a JSON part on every async operation' do
      cases.each do |path, call|
        body = capture_post(path) { call.call(client, device_details: device_details) }
        expect(body).to include(json_part), path
      end
    end

    it 'leaves device_details out when it is not given' do
      cases.each do |path, call|
        body = capture_post(path) { call.call(client, {}) }
        expect(body).not_to include('device_details'), path
      end
    end

    it 'sends device_details on the sync operations' do
      sync = {
        '/v3/enhanced_kyc/sync' => lambda { |c|
          c.enhanced_kyc.verify_sync(**kyc, **entry_args, device_details: device_details)
        },
        '/v3/basic_kyc/sync' => lambda { |c|
          c.basic_kyc.verify_sync(**kyc, **entry_args, device_details: device_details)
        },
        '/v3/aml/sync' => lambda { |c|
          c.aml.submit_sync(countries: ['NG'], full_name: 'J D', **entry_args, device_details: device_details)
        }
      }
      signals = { device_details: { ip: '102.89.1.10', ip_information: { city: 'Lagos', country: 'NG' } } }
      sync.each do |path, call|
        captured = nil
        stub_request(:post, "#{TestHelpers::SANDBOX}#{path}").to_return do |request|
          captured = request
          { status: 200, body: JSON.generate(status: 'clear', device_signals: signals),
            headers: { 'Content-Type' => 'application/json' } }
        end
        result = call.call(client)
        expect(captured.body.dup.force_encoding('UTF-8')).to include(json_part), path
        expect(result.device_signals['device_details']['ip']).to eq('102.89.1.10'), path
        expect(result.device_signals['device_details']['ip_information']['city']).to eq('Lagos'), path
      end
    end
  end
end
