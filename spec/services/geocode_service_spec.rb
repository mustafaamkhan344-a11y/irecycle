# frozen_string_literal: true

require "rails_helper"

RSpec.describe GeocodeService do
  describe ".resolve" do
    let(:address) { "Cupertino, CA 95014" }

    context "when Open-Meteo geocoding returns results" do
      let(:open_meteo_response) do
        {
          "results" => [
            {
              "name" => "Cupertino",
              "latitude" => 37.323,
              "longitude" => -122.0322,
              "country" => "United States",
              "admin1" => "California",
              "postcodes" => ["95014"]
            }
          ]
        }.to_json
      end

      before do
        stub_request(:get, %r{geocoding-api\.open-meteo\.com/v1/search})
          .with(query: hash_including("name" => address))
          .to_return(status: 200, body: open_meteo_response, headers: { "Content-Type" => "application/json" })
      end

      it "returns a GeocodeResult with cache_key from postal code" do
        result = described_class.resolve(address)

        expect(result).to be_a(GeocodeService::GeocodeResult)
        expect(result.latitude).to eq(37.323)
        expect(result.longitude).to eq(-122.0322)
        expect(result.postal_code).to eq("95014")
        expect(result.cache_key).to eq("zip_95014")
        expect(result.display_name).to include("Cupertino")
      end
    end

    context "when Open-Meteo returns no results" do
      before do
        stub_request(:get, %r{geocoding-api\.open-meteo\.com}).to_return(status: 200, body: { "results" => [] }.to_json)
      end

      it "returns nil" do
        expect(described_class.resolve(address)).to be_nil
      end
    end

    context "when full address returns no results but first segment (before comma) returns results" do
      let(:open_meteo_response) do
        {
          "results" => [
            {
              "name" => "New York",
              "latitude" => 40.71427,
              "longitude" => -74.00597,
              "country" => "United States",
              "admin1" => "New York",
              "postcodes" => ["10001"]
            }
          ]
        }.to_json
      end

      before do
        stub_request(:get, %r{geocoding-api\.open-meteo\.com/v1/search})
          .with(query: hash_including("name" => "New York, NY"))
          .to_return(status: 200, body: { "results" => [] }.to_json)
        stub_request(:get, %r{geocoding-api\.open-meteo\.com/v1/search})
          .with(query: hash_including("name" => "New York"))
          .to_return(status: 200, body: open_meteo_response, headers: { "Content-Type" => "application/json" })
      end

      it "returns GeocodeResult from first segment fallback" do
        result = described_class.resolve("New York, NY")

        expect(result).to be_a(GeocodeService::GeocodeResult)
        expect(result.display_name).to include("New York")
        expect(result.latitude).to eq(40.71427)
        expect(result.cache_key).to eq("zip_10001")
      end
    end
  end
end
