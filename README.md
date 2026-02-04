# iRecycle — Forecast

A Rails application that accepts an address, retrieves weather forecast data (current temperature, high/low, 7-day extended), and displays it with 30-minute zip-based caching and a cache indicator. Built to enterprise production standards: unit tests, documentation, object decomposition, design patterns, encapsulation, and error handling.

**Stack:** Ruby 3.4.3, Rails 8.0.2, SQLite3 2.6.

**Source code:** Stored in a public GitHub repository.

1. On GitHub, go to [github.com/new](https://github.com/new). Create a new repository named `irecycle` (or your preferred name). Choose **Public**. Do not add a README, .gitignore, or license (this repo already has them).
2. Then run:

```bash
cd irecycle
git remote add origin https://github.com/mustafaamkhan344-a11y/irecycle.git
git push -u origin main
```

(If you already added `origin` earlier, skip the `git remote add` line.)

---

## Requirements

- **Ruby** ~> 3.4.3 (e.g. `rbenv install 3.4.3 && rbenv local 3.4.3`)
- **Bundler**

## Setup

```bash
cd irecycle
bundle install
rails db:prepare   # optional; no DB tables required for forecast
rails server
```

Open [http://localhost:3000](http://localhost:3000), enter an address, and submit to see the forecast.

---

## Features

- **Address input** — Free-form address (e.g. "1 Apple Park Way, Cupertino, CA" or "New York, NY"). If the full string returns no geocode result, the app retries with the segment before the first comma (e.g. "New York").
- **Forecast** — Current temperature; high/low; 7-day extended forecast. Data from [Open-Meteo](https://open-meteo.com/en/docs) (no API key).
- **Caching** — Forecasts cached for **30 minutes** keyed by **zip code** (or rounded lat/lon when no postal code). Subsequent requests for the same area use cache; the UI shows a "From cache (30 min)" badge when the result is cached.
- **Geocoding** — Address → coordinates and postal code via [Open-Meteo Geocoding API](https://open-meteo.com/en/docs/geocoding-api) (no API key). Uses Net::HTTP for reliable, testable HTTP.
- **Error handling** — Blank address, unresolvable address, and weather API failures (5xx, invalid JSON, network errors) return clear user-facing messages and appropriate HTTP status (422).

---

## Unit Tests

Tests are a first-class requirement. The suite covers controllers, services, and integration of the forecast flow.

```bash
bundle exec rspec
```

**Coverage:**

- **ForecastsController** — Index success; show with blank address (422 + flash); show with valid address (200); show when forecast fails (422 + flash).
- **ForecastFacade** — Geocoding fails → error result; geocode + cache cold → success; cache warm → cached result; WeatherService::Error → failure result with message.
- **ForecastCache** — Cache miss (yields and caches); cache hit (returns cached with `from_cache: true`).
- **GeocodeService** — Open-Meteo returns results (with postal code); no results; fallback when full address fails but first segment (before comma) succeeds.
- **WeatherService** — Success → ForecastResult with temp, high/low, daily; 5xx → raises Error with status; invalid JSON → raises Error.

All external HTTP (geocoding, weather) is stubbed with WebMock so tests are fast and deterministic.

---

## Design Patterns and Object Decomposition

- **Facade** — `ForecastFacade` is the single entry point for the controller. It orchestrates geocode → cache key → cache fetch (with optional weather fetch) and returns a result object. The controller stays thin and testable.
- **Service objects** — `GeocodeService`, `WeatherService`, and `ForecastCache` each have a single responsibility: resolve address, fetch weather, cache by key. No one class does "55 things."
- **Value objects** — `ForecastResult`, `GeocodeService::GeocodeResult`, and `ForecastFacade::Result` are immutable Data objects used for passing data between layers. Naming follows Ruby/Rails conventions (snake_case, clear intent).
- **Encapsulation** — Services expose a small public API (e.g. `GeocodeService.resolve(address)`); HTTP and parsing details are private. Cache TTL and backend can change without touching the controller or facade.

A full **object decomposition** (responsibilities, data flow, design choices) is in [docs/OBJECT_DECOMPOSITION.md](docs/OBJECT_DECOMPOSITION.md).

---

## Scalability Considerations

- **Cache store** — Development uses in-memory cache. For production, set `config.cache_store` (e.g. Redis) in `config/environments/production.rb` so multiple app processes share the same cache and TTL is respected across restarts.
- **Cache key** — Keyed by zip when available, otherwise rounded lat/lon, so one cache entry serves all requests for the same area within the TTL window. Reduces repeated calls to geocoding and weather APIs.
- **HTTP** — Geocoding and weather use Net::HTTP with timeouts (5s open, 10s read). For higher throughput, consider connection pooling or a dedicated HTTP client; the current design keeps dependencies minimal and tests simple.
- **Rate limits** — Open-Meteo is used without an API key. At higher traffic, monitor usage and consider rate limiting or a key if required by the provider.

---

## Caching Strategy

- **TTL** — 30 minutes, configurable in `config/initializers/cache_forecast.rb`.
- **Key** — `forecast:<zip_or_coord>` (e.g. `forecast:zip_95014` or `forecast:coord_37.335_-122.009`).
- **Behavior** — On cache miss, the block is run (weather fetch), result is stored, and returned. On hit, the stored result is returned with `from_cache: true` so the UI can show the "From cache" badge.
- **Real-world fit** — Same zip/area gets the same forecast for 30 minutes without hitting external APIs again.

---

## Error Handling and Reliability

- **Blank address** — Validated in the controller; 422 and flash message.
- **Unresolvable address** — GeocodeService returns `nil`; facade returns a failure result with a clear message; controller renders index with 422 and flash.
- **Weather API down or 5xx** — WeatherService raises `WeatherService::Error`; facade rescues and returns a failure result with "Weather unavailable: ..."; controller renders index with 422 and flash.
- **Invalid JSON from API** — Caught in services; logged where appropriate; user sees a generic error message. No unhandled exceptions to the user.

---

## Tech Stack

- **Rails 8.0.2** — Web app, routing, and configuration.
- **SQLite3 2.6** — Default DB (no tables used for forecast; app can run without DB for this feature).
- **Open-Meteo** — Geocoding API and Weather API (no API key).
- **Net::HTTP** — Used for both geocoding and weather so WebMock can stub requests in tests.
- **RSpec** — Unit and controller specs; WebMock for HTTP stubbing.

---

## Configuration

- **Cache TTL** — `config/initializers/cache_forecast.rb` (default 30 minutes).
- **Production cache** — Set `config.cache_store` in `config/environments/production.rb` (e.g. `:redis_cache_store`) for shared, persistent cache.

---

## Naming Conventions

- **Files and classes** — Snake_case for files (`forecast_facade.rb`), PascalCase for classes (`ForecastFacade`).
- **Methods** — Snake_case, verb-noun where appropriate (`forecast_for_address`, `resolve`, `fetch`).
- **Variables** — Snake_case (`resolved_address`, `from_cache`).
- **Constants** — SCREAMING_SNAKE_CASE (`OPEN_METEO_HOST`, `KEY_PREFIX`).

---

## Code Re-Use and Simplicity

- GeocodeService and WeatherService each use a small private `fetch_json` (Net::HTTP GET + JSON body). Duplication is minimal; extracting a shared HTTP client would be done if more API clients were added, to avoid over-engineering for two call sites.
- Shared value types (`ForecastResult`, `GeocodeResult`, `ForecastFacade::Result`) are reused across controller, facade, and services so the same shape is used everywhere.

---

## UI

- **Index** — Form with a single "Address" field and "Get forecast" button.
- **Show** — Same form plus forecast block: resolved location, current temp, condition, high/low, 7-day table, and "From cache (30 min)" badge when the result was served from cache.
- Layout is minimal and functional; no extra deployment or UI framework beyond what’s needed for the app.

---

## License

MIT.
