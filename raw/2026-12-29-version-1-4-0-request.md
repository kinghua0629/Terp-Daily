# v1.4.0 implementation request

> 切换到main分支，然后新开一个分支，帮我继续实现1.4.0的功能

From [Issue 18](https://github.com/kinghua0629/Terp-Daily/issues/18) (`v1.4.0 — Campus planning and personalized updates`), checked 2026-12-29:

## Getting to class
- Walking time between classes — Estimate the walk between consecutive classes with known campus buildings. Show the available gap and flag tight transfers. When a route is unavailable, show the gap alone.
- Live Activities — Show the current class, time remaining and next classroom on the Lock Screen and Dynamic Island. Let students opt in and end the activity when the schedule ends or changes.

## Staying informed
- Saved searches and keyword alerts — Save a query and filters, such as “career fair” and Fits My Schedule. Allow optional alerts for new matches on refresh. Respect notification preferences, suppress the initial backlog and deduplicate overlapping matches.
- Personalized morning brief — Combine the day’s classes, saved events, campus headlines and weather when available. Verify a weather source and keep the rest of the brief usable offline or without Apple Intelligence.

## Weather source probes (2026-12-29)

Coordinates for College Park, MD: `38.9869, -76.9426`.

1. **Open-Meteo** (`https://api.open-meteo.com/v1/forecast?latitude=38.9869&longitude=-76.9426&current=temperature_2m,weather_code&daily=temperature_2m_max,temperature_2m_min,precipitation_probability_max,weather_code&temperature_unit=fahrenheit&timezone=America/New_York&forecast_days=1`):
   - HTTP 200 in 0.34 ms server time, no API key required.
   - Returns structured current temperature, daily high/low, precipitation probability, and WMO weather codes (localized directly in English and Simplified Chinese, and mapped to SF Symbols).
   - Sample response on 2026-12-29: current 45.7 °F (WMO 1), high 46.8 °F, low 37.9 °F, precipitation probability 79% (WMO 61).

2. **National Weather Service** (`https://api.weather.gov/points/38.9869,-76.9426` → `https://api.weather.gov/gridpoints/LWX/99,76/forecast`):
   - HTTP 200 with User-Agent header, no API key required.
   - Returns English-only `shortForecast` strings in 12-hour day/night periods (e.g., `"Today": 47 F, Partly Sunny`, `"Tonight": 33 F, Light Rain Likely, 74%`).
   - Requires two-step lookup or hardcoded gridpoint and does not provide both today's high and low in a single period at all hours, nor localized weather codes.

Selected **Open-Meteo** (requesting Celsius and formatting with `Measurement<UnitTemperature>` so °F/°C matches the user's locale).
