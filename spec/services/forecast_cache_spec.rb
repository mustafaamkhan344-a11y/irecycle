# frozen_string_literal: true

require "rails_helper"

RSpec.describe ForecastCache do
  let(:cache_key) { "zip_95014" }
  let(:forecast) do
    ForecastResult.new(
      current_temperature_f: 70,
      high_f: 75,
      low_f: 55,
      condition: "Clear",
      daily_forecasts: [],
      resolved_location: nil,
      from_cache: false
    )
  end

  before { Rails.cache.clear }

  describe ".fetch" do
    it "yields and caches when key is missing" do
      expect(Rails.cache.read("forecast:#{cache_key}")).to be_nil

      result = described_class.fetch(cache_key) { forecast }

      expect(result.from_cache).to be false
      expect(Rails.cache.read("forecast:#{cache_key}")).to be_present
    end

    it "returns cached value with from_cache true when key exists" do
      Rails.cache.write("forecast:#{cache_key}", forecast, expires_in: 30.minutes)

      result = described_class.fetch(cache_key) { raise "should not yield" }

      expect(result.from_cache).to be true
      expect(result.current_temperature_f).to eq(70)
    end
  end
end
