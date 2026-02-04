# frozen_string_literal: true

# Facade that orchestrates: address → geocode → cache (by zip) → weather → response.
# Single entry point for the controller; keeps controller thin and testable.
# Returns a Result value object (success?, forecast, from_cache, resolved_address, error_message).
# Rescues WeatherService::Error and returns a failure result so the controller never sees exceptions.
class ForecastFacade
  # Immutable outcome of forecast_for_address. success? true => forecast and resolved_address set; false => error_message set.
  Result = Data.define(:success?, :forecast, :from_cache, :resolved_address, :error_message)

  def self.forecast_for_address(address)
    new.forecast_for_address(address)
  end

  # Resolves address to a forecast (from cache or weather API). Returns Result; never raises to caller.
  def forecast_for_address(address)
    geocode = GeocodeService.resolve(address)
    unless geocode
      return Result.new(
        success?: false,
        forecast: nil,
        from_cache: false,
        resolved_address: nil,
        error_message: "Could not resolve address. Please check the address and try again."
      )
    end

    forecast = ForecastCache.fetch(geocode.cache_key) do
      raw = WeatherService.fetch(latitude: geocode.latitude, longitude: geocode.longitude)
      raw.with(resolved_location: geocode.display_name)
    end

    Result.new(
      success?: true,
      forecast: forecast,
      from_cache: forecast.from_cache,
      resolved_address: geocode.display_name,
      error_message: nil
    )
  rescue WeatherService::Error => e
    Result.new(
      success?: false,
      forecast: nil,
      from_cache: false,
      resolved_address: geocode&.display_name,
      error_message: "Weather unavailable: #{e.message}"
    )
  end
end
