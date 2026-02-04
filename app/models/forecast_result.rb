# frozen_string_literal: true

# Immutable value object for forecast data passed from WeatherService/ForecastCache to the view.
# Attributes: current_temperature_f, high_f, low_f, condition, daily_forecasts (array of hashes), resolved_location, from_cache.
ForecastResult = Data.define(
  :current_temperature_f,
  :high_f,
  :low_f,
  :condition,
  :daily_forecasts,
  :resolved_location,
  :from_cache
) do
  def self.empty
    new(
      current_temperature_f: nil,
      high_f: nil,
      low_f: nil,
      condition: nil,
      daily_forecasts: [],
      resolved_location: nil,
      from_cache: false
    )
  end
end
