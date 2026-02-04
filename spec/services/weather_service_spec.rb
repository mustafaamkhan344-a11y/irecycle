# frozen_string_literal: true

require "rails_helper"

RSpec.describe WeatherService do
  describe ".fetch" do
    let(:latitude) { 37.3349 }
    let(:longitude) { -122.009 }
    let(:body) do
      {
        "current" => {
          "temperature_2m" => 72.5,
          "weather_code" => 0
        },
        "daily" => {
          "time" => %w[2025-02-04 2025-02-05],
          "temperature_2m_max" => [78, 76],
          "temperature_2m_min" => [55, 54],
          "weather_code" => [0, 1]
        }
      }
    end

    before do
      stub_request(:get, %r{api\.open-meteo\.com/v1/forecast})
        .to_return(status: 200, body: body.to_json, headers: { "Content-Type" => "application/json" })
    end

    it "returns a ForecastResult with current temp, high/low, and daily forecast" do
      result = described_class.fetch(latitude: latitude, longitude: longitude)

      expect(result).to be_a(ForecastResult)
      expect(result.current_temperature_f).to eq(72.5)
      expect(result.high_f).to eq(78)
      expect(result.low_f).to eq(55)
      expect(result.condition).to eq("Clear")
      expect(result.daily_forecasts.size).to eq(7)
      expect(result.from_cache).to be false
    end

    context "when API returns 5xx" do
      before do
        stub_request(:get, %r{api\.open-meteo\.com/v1/forecast})
          .to_return(status: 503, body: "Service Unavailable")
      end

      it "raises WeatherService::Error" do
        expect { described_class.fetch(latitude: latitude, longitude: longitude) }
          .to raise_error(WeatherService::Error, /503/)
      end
    end

    context "when API returns invalid JSON" do
      before do
        stub_request(:get, %r{api\.open-meteo\.com/v1/forecast})
          .to_return(status: 200, body: "not valid json", headers: { "Content-Type" => "text/plain" })
      end

      it "raises WeatherService::Error" do
        expect { described_class.fetch(latitude: latitude, longitude: longitude) }
          .to raise_error(WeatherService::Error, /request failed/)
      end
    end
  end
end
