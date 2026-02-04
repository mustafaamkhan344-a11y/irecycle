# Object Decomposition and Design

This document describes the objects, responsibilities, data flow, design patterns, encapsulation, naming, and scalability of the iRecycle forecast application. It is intended for reviewers and maintainers who need to understand how the system is structured and why.

---

## Overview

The application has a single user flow: **address → forecast (with optional cache)**. Objects are split by responsibility: geocoding, weather fetch, caching, and orchestration. The controller stays thin; the facade is the single entry point for the forecast flow; services each do one thing.

---

## Objects and Responsibilities

### Controllers

| Object | Responsibility |
|--------|----------------|
| **ApplicationController** | Base controller; no forecast logic. |
| **ForecastsController** | Thin layer: `index` renders the address form; `show` validates the address param, calls `ForecastFacade.forecast_for_address`, sets flash and instance variables, and renders index (on error) or show (on success). No business logic. |

### Services (Single Responsibility)

| Object | Responsibility |
|--------|----------------|
| **GeocodeService** | Resolves a string address to coordinates and a cache key. Uses Open-Meteo Geocoding API (no API key) via Net::HTTP. Returns `GeocodeResult` (lat, lon, postal_code, display_name) or `nil`. Implements a fallback: if the full address returns no results and the address contains a comma, retries with the segment before the first comma (e.g. "New York" for "New York, NY"). |
| **WeatherService** | Fetches weather from Open-Meteo by lat/lon via Net::HTTP. Returns a `ForecastResult` (current temp, high/low, condition, 7-day daily array). Raises `WeatherService::Error` on non-2xx or parse errors. |
| **ForecastCache** | Caches forecast by key (zip or coord) with configurable TTL (30 min). `fetch(key) { block }`: on miss, runs block, stores result, returns it; on hit, returns stored result with `from_cache: true`. Uses `Rails.cache`. |
| **ForecastFacade** | Orchestrator (facade pattern). Single entry: `forecast_for_address(address)`. Steps: geocode → cache key → `ForecastCache.fetch(key)` (on miss: call `WeatherService`, set `resolved_location`). Returns `ForecastFacade::Result` (success?, forecast, from_cache, resolved_address, error_message). Rescues `WeatherService::Error` and returns a failure result. |

### Value Objects

| Object | Purpose |
|--------|---------|
| **ForecastResult** (Data.define) | Immutable forecast payload: current_temperature_f, high_f, low_f, condition, daily_forecasts, resolved_location, from_cache. Used by WeatherService, ForecastCache, ForecastFacade, and the view. |
| **GeocodeService::GeocodeResult** | Immutable geocode payload: latitude, longitude, postal_code, display_name. Exposes `#cache_key` (zip_&lt;postal_code&gt; or coord_&lt;lat&gt;_&lt;lon&gt;). |
| **ForecastFacade::Result** | Immutable outcome: success?, forecast, from_cache, resolved_address, error_message. Used by the controller to decide what to render and what to show in the UI. |

---

## Data Flow

1. User submits an address on the index/show form.
2. **ForecastsController#show** — Validates address; calls `ForecastFacade.forecast_for_address(address)`.
3. **ForecastFacade** — Calls `GeocodeService.resolve(address)`.
4. **GeocodeService** — Calls Open-Meteo Geocoding API; on no results and comma in address, retries with first segment. Returns GeocodeResult or nil.
5. If geocode is nil, facade returns failure result; controller renders index with 422 and flash.
6. **ForecastFacade** — Calls `ForecastCache.fetch(geocode.cache_key)` with a block.
7. **ForecastCache** — On miss: runs block (WeatherService.fetch → ForecastResult with resolved_location); writes to Rails.cache; returns result. On hit: returns cached result with `from_cache: true`.
8. **ForecastFacade** — Returns success result with forecast, from_cache, resolved_address.
9. **ForecastsController** — Sets @forecast, @from_cache, @resolved_address; renders show.

---

## Design Patterns

- **Facade** — `ForecastFacade` provides a single entry point for “forecast for address.” It hides geocode → cache → weather and error handling so the controller and tests stay simple.
- **Service objects** — `GeocodeService`, `WeatherService`, and `ForecastCache` encapsulate one concern each. They are stateless and called with explicit inputs; they return value objects or raise domain errors.
- **Value objects** — `ForecastResult`, `GeocodeResult`, and `ForecastFacade::Result` are immutable Data objects. They are easy to pass, test, and cache; no hidden mutable state.
- **Cache-aside** — `ForecastCache.fetch(key) { block }` implements cache-aside: check cache; on miss, run block, store, return; on hit, return cached. The block is only run on miss.

---

## Encapsulation

- **Controllers** — Only validate input, call the facade, and set view data. No geocoding, HTTP, or cache logic.
- **Facade** — Orchestrates services; does not parse JSON or build HTTP requests.
- **Services** — Expose a small public API (e.g. `resolve(address)`, `fetch(latitude:, longitude:)`, `fetch(key) { block }`). HTTP (Net::HTTP), URL building, and JSON parsing are private. Each service has one reason to change (e.g. GeocodeService if the geocoding API or key strategy changes).
- **Value objects** — No behavior that mutates state; only accessors and simple helpers (e.g. `GeocodeResult#cache_key`).

---

## Naming Conventions

- **Files** — Snake_case: `forecast_facade.rb`, `geocode_service.rb`.
- **Classes** — PascalCase: `ForecastFacade`, `GeocodeService`.
- **Methods** — Snake_case, verb-noun: `forecast_for_address`, `resolve`, `fetch`, `build_forecast_result`.
- **Variables** — Snake_case: `resolved_address`, `from_cache`, `geocode_result`.
- **Constants** — SCREAMING_SNAKE_CASE: `OPEN_METEO_HOST`, `KEY_PREFIX`, `OPEN_METEO_GEOCODE_PATH`.
- **Symbols** — Snake_case: `:success?`, `:from_cache`, `:resolved_address`.

---

## Scalability Considerations

- **Cache store** — Use a shared store (e.g. Redis) in production so multiple app processes share the same forecast cache and TTL is respected across restarts and deploys.
- **Cache key** — Keying by zip (or rounded lat/lon) means one cache entry per area per TTL window, reducing repeated geocoding and weather API calls as traffic grows.
- **HTTP** — Geocoding and weather use Net::HTTP with timeouts. For very high throughput, consider connection pooling or a dedicated HTTP client; the current design prioritizes simplicity and testability.
- **Rate limits** — Open-Meteo is used without an API key. At scale, monitor usage and add rate limiting or an API key if required by the provider.

---

## Design Choices (Summary)

- **Caching by zip** — Forecasts are cached for 30 minutes keyed by zip (or rounded lat/lon when no postal code). Key is zip when available, else rounded lat/lon so the same area shares a cache entry.
- **Open-Meteo only** — Geocoding and weather both use Open-Meteo (no API key). Same provider, consistent behavior, and Net::HTTP allows WebMock to stub in tests.
- **Net::HTTP** — Used for both geocoding and weather so WebMock can intercept requests in tests. No external calls in the test suite.
- **Comma fallback** — When “City, State” returns no geocode result, retrying with “City” improves success rate (e.g. “New York, NY” → “New York”) without adding a second geocoding provider.
