# Gas Meter (`gas_meter`)

Read-only SmartThings Edge composite device for MQTT utility gas meters (such as `rtl_433` SCMplus decoders or pre-aggregated summary topics).

## Overview
- **Driver:** `mqtt-composite-creator.v1`
- **Profile:** `mqtt-gas-meter.v1`
- **Capabilities (`main` component):**
  - Stock: `gasMeter`, `refresh`
  - Custom: Hour Consumption, Day Consumption, Month Consumption
- **Companion Telemetry Logger:** [`mqtt-telemetry-logger`](https://github.com/tmorehouse/mqtt-telemetry-logger) publishes the pre-scaled summary topic (`home/telemetry/gas/summary`) with `hour_consumption`, `day_consumption`, and `month_consumption` rollups. If you don't use it, point **Absolute Reading Subscribe Topic** directly at a raw meter topic (such as `rtl_433`) and leave the hour/day/month subscribe topics blank.

## Preferences

| Setting | Description | Default / Example | Notes |
| :--- | :--- | :--- | :--- |
| **Subscribe Base Topic (Optional)** | Prefix for subtopics | `device/xxxxx` | Combined with each relative subtopic below |
| **Absolute Reading Subscribe Topic** | Subtopic or `//full/topic` for total meter reading | `state` / `home/telemetry/gas/summary` | Triggers `gasMeterVolume` or `gasMeter` |
| **Absolute Reading JSON Key** | JSON key (leave blank if plain value) | `reading` | Raw value is multiplied by **Absolute Scale Multiplier** |
| **Absolute Scale Multiplier** | Multiply raw reading by this factor | `1` (summary) / `0.01` (raw `rtl_433`) | Rounded to 3 decimal places |
| **Absolute Reading Unit** | Unit for main Gas Meter reading | `Cubic Meters (m3)` | Options: `Cubic Meters (m3)`, `Cubic Feet (cf)`, `Hundred Cubic Feet (ccf)`, `Kilowatt-hours (kWh)` |
| **This Hour Subscribe Topic** | Subtopic or `//full/topic` (leave blank if unsupported) | `""` | Uses **Historical Scale Multiplier** and **Historical Display Unit** |
| **This Hour JSON Key** | JSON key (leave blank if plain value) | `""` | e.g., `hour_consumption` |
| **This Day Subscribe Topic** | Subtopic or `//full/topic` (leave blank if unsupported) | `""` | Uses **Historical Scale Multiplier** and **Historical Display Unit** |
| **This Day JSON Key** | JSON key (leave blank if plain value) | `""` | e.g., `day_consumption` |
| **This Month Subscribe Topic** | Subtopic or `//full/topic` (leave blank if unsupported) | `""` | Uses **Historical Scale Multiplier** and **Historical Display Unit** |
| **This Month JSON Key** | JSON key (leave blank if plain value) | `""` | e.g., `month_consumption` |
| **Historical Scale Multiplier** | Multiply hourly, daily, and monthly values by this factor | `1` | Applied to all three custom consumption attributes |
| **Historical Display Unit** | Unit for This Hour, This Day, and This Month | `Cubic Meters (m3)` | Options: `Cubic Meters (m3)`, `Cubic Feet (ft3)`, `Cubic Yards (yd3)`, `Liters (L)`, `Gallons (gal)` |

## Example Payloads

**Summary topic via [`mqtt-telemetry-logger`](https://github.com/tmorehouse/mqtt-telemetry-logger) (`home/telemetry/gas/summary`):**
```json
{
  "name": "Natural Gas Meter",
  "meter_type": "gas",
  "reading": 7887.85,
  "unit": "m3",
  "hour_consumption": 0.0,
  "day_consumption": 0.0,
  "month_consumption": 63.45,
  "updated_at": "2026-12-20T04:36:38Z"
}
