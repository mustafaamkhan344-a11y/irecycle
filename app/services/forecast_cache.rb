# frozen_string_literal: true

# Cache-aside for forecasts: keyed by zip or coord; TTL 30 min (configurable).
# fetch(key) { block }: on miss, runs block, stores result, returns it; on hit, returns stored result with from_cache: true.
# Uses Rails.cache; in production use a shared store (e.g. Redis) for multi-process consistency.
class ForecastCache
  KEY_PREFIX = "forecast"

  def self.fetch(cache_key, &block)
    new.fetch(cache_key, &block)
  end

  # Returns cached forecast with from_cache: true if key exists; otherwise yields, stores block result, returns it.
  def fetch(cache_key)
    full_key = "#{KEY_PREFIX}:#{cache_key}"
    cached = Rails.cache.read(full_key)
    if cached
      return cached.with(from_cache: true)
    end

    result = yield
    Rails.cache.write(full_key, result, expires_in: ttl)
    result
  end

  private

  def ttl
    Rails.application.config.forecast_cache_ttl
  end
end
