# frozen_string_literal: true

# Fetches weather from Open-Meteo (no API key). Returns a ForecastResult or raises WeatherService::Error.
# Uses Net::HTTP so WebMock can stub in tests. See: https://open-meteo.com/en/docs
class WeatherService
  OPEN_METEO_HOST = "api.open-meteo.com"
  OPEN_METEO_PATH = "/v1/forecast"

  class Error < StandardError; end

  def self.fetch(latitude:, longitude:)
    new.fetch(latitude: latitude, longitude: longitude)
  end

  # Fetches forecast for lat/lon; returns ForecastResult. Raises Error on non-2xx or JSON parse failure.
  def fetch(latitude:, longitude:)
    params = {
      latitude: latitude,
      longitude: longitude,
      current: "temperature_2m,weather_code",
      daily: "temperature_2m_max,temperature_2m_min,weather_code",
      temperature_unit: "fahrenheit",
      timezone: "auto",
      forecast_days: 7
    }
    path = "#{OPEN_METEO_PATH}?#{params.to_query}"
    raw_body = fetch_json(OPEN_METEO_HOST, path)
    body = JSON.parse(raw_body)
    build_forecast_result(body, from_cache: false)
  rescue JSON::ParserError => e
    raise Error, "Weather request failed: #{e.message}"
  end

  # GET host/path over HTTPS; returns body string on 2xx, raises Error with response code on non-2xx or network error.
  def fetch_json(host, path)
    http = Net::HTTP.new(host, 443)
    http.use_ssl = true
    http.open_timeout = 5
    http.read_timeout = 10
    request = Net::HTTP::Get.new(path)
    request["User-Agent"] = "IrecycleForecast/1.0 (Ruby; Rails)"
    response = http.request(request)
    raise Error, "Weather API returned #{response.code}" unless response.is_a?(Net::HTTPSuccess)
    response.body.to_s
  rescue Error
    raise
  rescue StandardError => e
    raise Error, "Weather request failed: #{e.message}"
  end

  private

  # Builds ForecastResult from Open-Meteo API response hash. Extracts current temp, high/low, condition, 7-day daily array.
  def build_forecast_result(body, from_cache:)
    current = body.dig("current") || {}
    daily = body.dig("daily") || {}
    temp = current["temperature_2m"]
    code = current["weather_code"]
    high = daily.dig("temperature_2m_max", 0)
    low = daily.dig("temperature_2m_min", 0)
    days = (0...7).map do |i|
      {
        date: daily.dig("time", i),
        high_f: daily.dig("temperature_2m_max", i),
        low_f: daily.dig("temperature_2m_min", i),
        weather_code: daily.dig("weather_code", i)
      }
    end.compact

    ForecastResult.new(
      current_temperature_f: temp,
      high_f: high,
      low_f: low,
      condition: condition_from_code(code),
      daily_forecasts: days,
      resolved_location: nil,
      from_cache: from_cache
    )
  end

  # Maps WMO weather_code to human-readable condition. See: https://open-meteo.com/en/docs#api_form
  def condition_from_code(code)
    return "Unknown" if code.blank?
    case code
    when 0 then "Clear"
    when 1, 2, 3 then "Partly cloudy"
    when 45, 48 then "Foggy"
    when 51..67, 80..82 then "Rain"
    when 71..77, 85, 86 then "Snow"
    when 95..99 then "Thunderstorm"
    else "Variable"
    end
  end
end
