# frozen_string_literal: true

# Forecast cache TTL: 30 minutes.
# Cache key is derived from zip (or lat,lon fallback) in ForecastCache.
Rails.application.config.forecast_cache_ttl = 30.minutes
