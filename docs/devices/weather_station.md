# Weather Station (`weather_station`)

Read-only SmartThings Edge composite device for MQTT weather stations with **Outdoor** and **Indoor** sections, covering temperature, humidity, wind speed, rain/precipitation, pressure, light/lux, UV index, and battery reporting.

## Overview
- **Driver:** `mqtt-composite-creator.v1`
- **Profile:** `mqtt-weather-station.v1`
- **Outdoor Controls:** Temperature, Humidity, Wind Speed, Rain, Precipitation, Atmospheric Pressure, Illuminance, UV Index, Battery, Refresh
- **Indoor Controls:** Temperature, Humidity
- **Companions:** Works well with [`rtl_433`](https://github.com/merbanan/rtl_433), [`http-to-mqtt-poller`](https://github.com/tmorehouse/http-to-mqtt-poller), and [`mqtt-telemetry-logger`](https://github.com/tmorehouse/mqtt-telemetry-logger) (as well as other MQTT-enabled weather sources by adjusting topics and JSON keys).

## Preferences

| Setting | Description | Default / Example | Notes |
| :--- | :--- | :--- | :--- |
| **Subscribe Base Topic (Optional)** | Prefix for subtopics | `weather/xxxxx` | Combined with relative subscribe topics |
| **Outdoor Temp Subscribe Topic** | Subtopic or `//full/topic` (blank to disable) | `state` | Optional |
| **Outdoor Temp JSON Key** | JSON key (blank if plain value) | `temperature` | Dot-notation supported |
| **Temperature Unit** | Unit reported in MQTT payload | `Celsius (C)` | Options: `Celsius (C)`, `Fahrenheit (F)` |
| **Outdoor Humidity Subscribe Topic** | Subtopic or `//full/topic` (blank to disable) | `state` | Optional |
| **Outdoor Humidity JSON Key** | JSON key (blank if plain value) | `humidity` | Dot-notation supported |
| **Wind Speed Subscribe Topic** | Subtopic or `//full/topic` (blank to disable) | `state` | Optional |
| **Wind Speed JSON Key** | JSON key (blank if plain value) | `wind_speed` | Dot-notation supported |
| **Wind Speed Unit** | Unit reported in MQTT payload | `km/h` | Options: `km/h`, `mph`, `m/s` |
| **Rain Subscribe Topic** | Subtopic or `//full/topic` (blank to disable) | `state` | Optional |
| **Rain JSON Key** | JSON key (blank if plain value) | `rain` | Dot-notation supported |
| **Precipitation Subscribe Topic** | Subtopic or `//full/topic` (blank to disable) | `state` | Optional |
| **Precipitation JSON Key** | JSON key (blank if plain value) | `precipitation` | Dot-notation supported |
| **Precipitation Payload Unit** | Unit reported in incoming MQTT payload | `Millimeters (mm)` | Options: `Millimeters (mm)`, `Inches (in)` |
| **Precipitation Display Unit** | Unit displayed in SmartThings | `Millimeters (mm)` | Options: `Millimeters (mm)`, `Inches (in)` |
| **Pressure Subscribe Topic** | Subtopic or `//full/topic` (blank to disable) | `""` | Optional |
| **Pressure JSON Key** | JSON key (blank if plain value) | `""` | Dot-notation supported |
| **Pressure Unit** | Unit reported in MQTT payload | `hPa / mbar` | Options: `hPa / mbar`, `kPa`, `inHg` |
| **Light / Lux Subscribe Topic** | Subtopic or `//full/topic` (blank to disable) | `""` | Optional |
| **Light / Lux JSON Key** | JSON key (blank if plain value) | `""` | Dot-notation supported |
| **Light / Lux Unit** | Unit reported in MQTT payload | `Lux (lx)` | Options: `Lux (lx)`, `Solar Radiation (W/m2)` |
| **UV Index Subscribe Topic** | Subtopic or `//full/topic` (blank to disable) | `""` | Optional |
| **UV Index JSON Key** | JSON key (blank if plain value) | `""` | Dot-notation supported |
| **Indoor Temp Subscribe Topic** | Subtopic or `//full/topic` (blank if unsupported) | `""` | Optional |
| **Indoor Temp JSON Key** | JSON key (blank if plain value) | `""` | Dot-notation supported |
| **Indoor Humidity Subscribe Topic** | Subtopic or `//full/topic` (blank if unsupported) | `""` | Optional |
| **Indoor Humidity JSON Key** | JSON key (blank if plain value) | `""` | Dot-notation supported |
| **Battery Subscribe Topic** | Subtopic or `//full/topic` (blank to disable) | `state` | Optional |
| **Battery JSON Key** | JSON key (blank if plain value) | `battery_ok` | Dot-notation supported |
| **Battery OK Values** | Comma-separated values for healthy battery | `1,true,ok,normal` | Optional |
| **Battery Low Values** | Comma-separated values for low battery | `0,false,low` | Optional |

> _**Battery Reporting:** Accepts either a numeric battery percentage (`0`–`100`) or low/normal battery flags mapped via **Battery Low Values** and **Battery OK Values**._
