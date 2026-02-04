# frozen_string_literal: true

require "rails_helper"

RSpec.describe ForecastFacade do
  let(:address) { "1 Apple Park Way, Cupertino, CA" }
  let(:geocode_result) do
    GeocodeService::GeocodeResult.new(
      latitude: 37.3349,
      longitude: -122.0090,
      postal_code: "95014",
      display_name: "Apple Park, Cupertino, CA, USA"
    )
  end

  describe ".forecast_for_address" do
    context "when geocoding fails" do
      before do
        allow(GeocodeService).to receive(:resolve).with(address).and_return(nil)
      end

      it "returns an unsuccessful result with an error message" do
        result = described_class.forecast_for_address(address)

        expect(result.success?).to be false
        expect(result.forecast).to be_nil
        expect(result.error_message).to include("Could not resolve address")
      end
    end

    context "when geocoding succeeds and cache is cold" do
      before do
        allow(GeocodeService).to receive(:resolve).with(address).and_return(geocode_result)
        allow(ForecastCache).to receive(:fetch).with("zip_95014").and_yield
        allow(WeatherService).to receive(:fetch).with(latitude: 37.3349, longitude: -122.009).and_return(
          ForecastResult.new(
            current_temperature_f: 72,
            high_f: 78,
            low_f: 58,
            condition: "Clear",
            daily_forecasts: [],
            resolved_location: nil,
            from_cache: false
          )
        )
      end

      it "returns a successful result with forecast and from_cache false" do
        result = described_class.forecast_for_address(address)

        expect(result.success?).to be true
        expect(result.forecast.current_temperature_f).to eq(72)
        expect(result.from_cache).to be false
        expect(result.resolved_address).to eq("Apple Park, Cupertino, CA, USA")
      end
    end

    context "when cache is warm" do
      let(:cached_forecast) do
        ForecastResult.new(
          current_temperature_f: 72,
          high_f: 78,
          low_f: 58,
          condition: "Clear",
          daily_forecasts: [],
          resolved_location: "Apple Park",
          from_cache: true
        )
      end

      before do
        allow(GeocodeService).to receive(:resolve).with(address).and_return(geocode_result)
        allow(ForecastCache).to receive(:fetch).with("zip_95014").and_return(cached_forecast)
      end

      it "returns the cached forecast with from_cache true" do
        result = described_class.forecast_for_address(address)

        expect(result.success?).to be true
        expect(result.forecast).to eq(cached_forecast)
        expect(result.from_cache).to be true
      end
    end

    context "when weather API raises WeatherService::Error" do
      before do
        allow(GeocodeService).to receive(:resolve).with(address).and_return(geocode_result)
        allow(ForecastCache).to receive(:fetch).with("zip_95014").and_yield
        allow(WeatherService).to receive(:fetch).with(latitude: 37.3349, longitude: -122.009)
          .and_raise(WeatherService::Error.new("Weather API returned 503"))
      end

      it "returns an unsuccessful result with weather error message" do
        result = described_class.forecast_for_address(address)

        expect(result.success?).to be false
        expect(result.forecast).to be_nil
        expect(result.error_message).to include("Weather unavailable")
        expect(result.error_message).to include("503")
      end
    end
  end
end
