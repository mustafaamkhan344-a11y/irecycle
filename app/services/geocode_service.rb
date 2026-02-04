# frozen_string_literal: true

# Resolves a human-readable address to coordinates and a cache key (zip or lat,lon).
# Uses Open-Meteo Geocoding API (no API key): https://open-meteo.com/en/docs/geocoding-api
# Net::HTTP for reliable, testable HTTP; returns GeocodeResult or nil on failure.
class GeocodeService
  OPEN_METEO_GEOCODE_HOST = "geocoding-api.open-meteo.com"
  OPEN_METEO_GEOCODE_PATH = "/v1/search"

  # Immutable geocode payload. cache_key is used by ForecastCache (zip when present, else rounded lat/lon).
  class GeocodeResult < Data.define(:latitude, :longitude, :postal_code, :display_name)
    def cache_key
      return "zip_#{postal_code}" if postal_code.present?
      "coord_#{latitude.round(3)}_#{longitude.round(3)}"
    end
  end

  class Error < StandardError; end

  def self.resolve(address)
    new.resolve(address)
  end

  # Resolves address to GeocodeResult or nil. Fallback: if full address returns no results and address contains a comma, retries with segment before first comma.
  def resolve(address)
    result = resolve_via_open_meteo(address.to_s.strip)
    if result.nil? && address.to_s.include?(",")
      result = resolve_via_open_meteo(address.to_s.split(",").first.to_s.strip)
    end
    result
  end

  private

  # Calls Open-Meteo Geocoding API; parses JSON; returns GeocodeResult or nil. Logs parse/request errors; does not raise.
  def resolve_via_open_meteo(address)
    return nil if address.to_s.strip.length < 2

    name = address.strip
    path = "#{OPEN_METEO_GEOCODE_PATH}?name=#{ERB::Util.url_encode(name)}&count=5"
    raw_body = fetch_json(OPEN_METEO_GEOCODE_HOST, path)
    return nil if raw_body.blank? || !raw_body.strip.start_with?("{")

    data = JSON.parse(raw_body)
    results = data["results"]
    return nil if results.blank?

    first = results.first
    lat = first["latitude"].to_f
    lon = first["longitude"].to_f
    loc_name = first["name"].to_s
    admin1 = first["admin1"].to_s
    country = first["country"].to_s
    postcodes = first["postcodes"]
    postal = postcodes.is_a?(Array) && postcodes.any? ? postcodes.first.to_s : nil
    postal = first["postcode"].to_s.presence if postal.blank? && first.key?("postcode")

    display = [loc_name, admin1, country].reject(&:blank?).join(", ").presence || loc_name
    GeocodeResult.new(
      latitude: lat,
      longitude: lon,
      postal_code: postal.presence,
      display_name: display
    )
  rescue JSON::ParserError => e
    Rails.logger.warn("[GeocodeService] Open-Meteo parse error: #{e.message}")
    nil
  end

  # GET host/path over HTTPS; returns response body string or nil on non-2xx or network error. Used by resolve_via_open_meteo only.
  def fetch_json(host, path)
    http = Net::HTTP.new(host, 443)
    http.use_ssl = true
    http.open_timeout = 5
    http.read_timeout = 10
    request = Net::HTTP::Get.new(path)
    request["User-Agent"] = "IrecycleForecast/1.0 (Ruby; Rails)"
    response = http.request(request)
    return nil unless response.is_a?(Net::HTTPSuccess)
    response.body.to_s
  rescue StandardError => e
    Rails.logger.warn("[GeocodeService] Open-Meteo request error: #{e.message}")
    nil
  end
end
