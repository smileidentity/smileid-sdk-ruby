# frozen_string_literal: true

require 'spec_helper'

# Wire response models in lib/usesmileid/generated/models.rb.
RSpec.describe SmileID::Generated::Models do
  describe SmileID::Generated::Models::JobStatus do
    def status_of(value)
      described_class.from('status' => value, 'job_id' => 'job_1')
    end

    it 'is complete for each terminal decision' do
      %w[clear block attention error].each do |decision|
        status = status_of(decision)
        expect([status.complete?, status.processing?, status.not_found?]).to eq([true, false, false])
      end
    end

    it 'is not complete while processing' do
      status = status_of('processing')
      expect([status.complete?, status.processing?, status.not_found?]).to eq([false, true, false])
    end

    it 'is not complete when the job is not found' do
      status = status_of('not_found')
      expect([status.complete?, status.processing?, status.not_found?]).to eq([false, false, true])
    end

    it 'is not complete when the status is missing or empty' do
      expect(status_of(nil).complete?).to be(false)
      expect(status_of('').complete?).to be(false)
    end

    it 'keeps every wire field and the raw hash' do
      hash = { 'status' => 'clear', 'job_id' => 'job_1', 'user_id' => 'user_1', 'message' => 'done',
               'created_at' => '2026-07-07T12:34:56.000Z' }
      status = described_class.from(hash)
      expect([status.status, status.job_id, status.user_id, status.message, status.created_at, status.raw])
        .to eq(['clear', 'job_1', 'user_1', 'done', '2026-07-07T12:34:56.000Z', hash])
    end
  end

  describe SmileID::Generated::Models::AcceptedResponse do
    it 'reads every wire field and treats any casing of accepted as accepted' do
      hash = { 'status' => 'Accepted', 'message' => 'queued', 'job_id' => 'job_1',
               'user_id' => 'user_1', 'created_at' => '2026-01-01T00:00:00Z' }
      response = described_class.from(hash)
      expect([response.status, response.message, response.job_id, response.user_id,
              response.created_at, response.raw])
        .to eq(['Accepted', 'queued', 'job_1', 'user_1', '2026-01-01T00:00:00Z', hash])
      expect(response.accepted?).to be(true)
      expect(described_class.from('status' => 'accepted').accepted?).to be(true)
      expect(described_class.from('status' => 'rejected').accepted?).to be(false)
    end
  end

  describe SmileID::Generated::Models::AcceptedStatusResponse do
    it 'reads every wire field and treats any casing of accepted as accepted' do
      hash = { 'status' => 'ACCEPTED', 'message' => 'queued', 'job_id' => 'job_1', 'user_id' => 'user_1' }
      response = described_class.from(hash)
      expect([response.status, response.message, response.job_id, response.user_id, response.raw])
        .to eq(['ACCEPTED', 'queued', 'job_1', 'user_1', hash])
      expect(response.accepted?).to be(true)
      expect(described_class.from('status' => nil).accepted?).to be(false)
    end
  end

  {
    SmileID::Generated::Models::BankCodesResponse => 'bank_codes',
    SmileID::Generated::Models::SupportedIdTypesResponse => 'id_types',
    SmileID::Generated::Models::SupportedDocumentsResponse => 'valid_documents'
  }.each do |model, field|
    describe model do
      it "exposes #{field} as it arrives on the wire" do
        hash = { field => [{ 'code' => 'X' }] }
        response = model.from(hash)
        expect([response.public_send(field), response.raw]).to eq([[{ 'code' => 'X' }], hash])
      end

      it "defaults #{field} to an empty list when absent" do
        expect(model.from({}).public_send(field)).to eq([])
      end
    end
  end

  describe SmileID::Generated::Models::IdStatusResponse do
    it 'reads every wire field' do
      hash = { 'last_checked' => '2026-01-01T00:00:00Z', 'last_check_status' => 'up',
               'last_hour_success_rate' => 0.99, 'last_known_status' => 'up',
               'last_check_success_rate' => 1.0 }
      response = described_class.from(hash)
      expect([response.last_checked, response.last_check_status, response.last_hour_success_rate,
              response.last_known_status, response.last_check_success_rate, response.raw])
        .to eq(['2026-01-01T00:00:00Z', 'up', 0.99, 'up', 1.0, hash])
    end
  end

  describe SmileID::Generated::Models::RateLimitResetResponse do
    it 'reads every wire field' do
      hash = { 'message' => 'Rate limit reset successful', 'status' => 'OK' }
      response = described_class.from(hash)
      expect([response.message, response.status,
              response.raw]).to eq(['Rate limit reset successful', 'OK', hash])
    end
  end

  describe SmileID::Generated::Models::EnhancedKycResult do
    let(:body) { { 'status' => 'clear', 'job_id' => 'job_body', 'user_id' => 'user_body' } }

    it 'prefers the job and user id headers to the body' do
      result = described_class.from(body, 'smileid-job-id' => 'job_header', 'user-id' => 'user_header')
      expect([result.job_id, result.user_id]).to eq(%w[job_header user_header])
    end

    it 'falls back to the body when the headers are absent or blank' do
      expect([described_class.from(body).job_id, described_class.from(body).user_id])
        .to eq(%w[job_body user_body])
      result = described_class.from(body, 'SmileID-Job-ID' => ' ', 'User-ID' => '')
      expect([result.job_id, result.user_id]).to eq(%w[job_body user_body])
    end

    it 'gives nil ids when neither the headers nor the body have them' do
      result = described_class.from('status' => 'clear')
      expect([result.job_id, result.user_id]).to eq([nil, nil])
    end

    it 'reads the signature and timestamp from lower-case headers, nil when absent' do
      result = described_class.from(body, 'response-signature' => 'c2ln',
                                          'response-timestamp' => '2026-03-10T12:00:03.000Z')
      expect([result.response_signature, result.response_timestamp])
        .to eq(['c2ln', '2026-03-10T12:00:03.000Z'])
      expect([described_class.from(body).response_signature, described_class.from(body).response_timestamp])
        .to eq([nil, nil])
    end

    it 'parses id_fields and its address into typed models' do
      id_fields = { 'first_name' => 'Amina', 'other_names' => 'Fatou', 'last_name' => 'Clearwater',
                    'full_name' => 'Amina Fatou Clearwater', 'id_number' => '12345678901',
                    'date_of_birth' => '1990-01-01', 'gender' => 'F', 'is_deceased' => false,
                    'photo_url' => 'https://example.com/p.jpg', 'marital_status' => nil,
                    'address' => { 'address_line_1' => '1 Main St', 'locality' => 'Lagos',
                                   'country' => 'NG' } }
      result = described_class.from(body.merge('id_fields' => id_fields))
      ids = result.id_fields
      expect(ids).to be_a(SmileID::Generated::Models::EnhancedKycIdFields)
      expect([ids.first_name, ids.other_names, ids.last_name, ids.full_name, ids.id_number,
              ids.date_of_birth, ids.gender, ids.is_deceased, ids.photo_url, ids.marital_status, ids.email])
        .to eq(['Amina', 'Fatou', 'Clearwater', 'Amina Fatou Clearwater', '12345678901',
                '1990-01-01', 'F', false, 'https://example.com/p.jpg', nil, nil])
      expect(ids.address).to be_a(SmileID::Generated::Models::EnhancedKycAddress)
      expect([ids.address.address_line_1, ids.address.locality, ids.address.country, ids.address.postal_code])
        .to eq(['1 Main St', 'Lagos', 'NG', nil])
      expect(ids.raw).to eq(id_fields)
      expect(ids.address.raw).to eq(id_fields['address'])
    end

    it 'has nil id_fields when the authority returned none, and a nil address without one' do
      expect(described_class.from(body.merge('id_fields' => nil)).id_fields).to be_nil
      expect(described_class.from(body).id_fields).to be_nil
      no_address = described_class.from(body.merge('id_fields' => { 'first_name' => 'A' }))
      expect(no_address.id_fields.address).to be_nil
    end

    it 'keeps untyped body fields in raw' do
      id_info = { 'full_name' => 'Amina Fatou Clearwater', 'dob' => '1990-01-01' }
      result = described_class.from(body.merge('id_info' => id_info, 'photo' => 'base64'))
      expect([result.raw['id_info'], result.raw['photo']]).to eq([id_info, 'base64'])
    end
  end

  [SmileID::Generated::Models::BasicKycResult, SmileID::Generated::Models::EnhancedKycResult,
   SmileID::Generated::Models::OneTimeAmlResult].each do |model|
    describe model do
      it 'reads the response headers ignoring case' do
        headers = { 'SMILEID-JOB-ID' => 'job_1', 'User-Id' => 'user_1',
                    'response-signature' => 'sig', 'Response-Timestamp' => 'ts' }
        result = model.from({ 'status' => 'clear' }, headers)
        expect([result.job_id, result.user_id, result.response_signature, result.response_timestamp])
          .to eq(%w[job_1 user_1 sig ts])
      end

      it 'treats a blank job id header as absent' do
        expect(model.from({ 'status' => 'clear' }, 'SmileID-Job-ID' => '   ').job_id).to be_nil
        expect(model.from({ 'status' => 'clear' }, 'SmileID-Job-ID' => ' job_1 ').job_id).to eq('job_1')
      end

      it 'leaves the header fields nil without headers' do
        result = model.from('status' => 'clear')
        expect([result.job_id, result.user_id, result.response_signature, result.response_timestamp])
          .to eq([nil, nil, nil, nil])
      end
    end
  end
end
