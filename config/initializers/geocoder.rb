# frozen_string_literal: true

# Geocoder uses Nominatim (OpenStreetMap) by default — free, no API key.
# Used to resolve address to latitude, longitude, and postal code for cache key.
Geocoder.configure(
  lookup: :nominatim,
  timeout: 5,
  use_https: true,
  nominatim: { user_agent: "IrecycleForecast/1.0 (Ruby; Rails)" }
)
