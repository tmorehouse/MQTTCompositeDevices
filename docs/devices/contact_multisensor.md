# Contact Multi-Sensor (`contact_multisensor`)

Read-only SmartThings Edge composite device for MQTT contact/break sensors with optional tamper, temperature, and battery reporting.

## Overview
- **Driver:** `mqtt-composite-creator.v1`
- **Profile:** `mqtt-contact-multi.v1`
- **Controls:** Contact Sensor, Tamper Alert, Temperature, Battery, Refresh
- **Companion Bridge:** Designed around [`QolsysController`](https://github.com/EHylands/QolsysController) zone topics, though it should work with other MQTT-enabled security system sensors by adjusting the topic and JSON key settings.

## Preferences

| Setting | Description | Default / Example | Notes |
| :--- | :--- | :--- | :--- |
| **Subscribe Base Topic (Optional)** | Prefix for subtopics | `qolsys/v1/iq_panel/zone` | Combined with relative subscribe topics |
| **Contact / Break Subscribe Topic** | Subtopic or `//full/topic` for sensor state | `xxxxx` | Example: `1` |
| **Contact / Break JSON Key** | JSON key (blank if plain value) | `state.status` | Dot-notation supported |
| **Open / Triggered Values** | Comma-separated MQTT values | `open,alarm,detected,ON,1,true` | Required |
| **Closed / Normal Values** | Comma-separated MQTT values | `closed,clear,normal,OFF,0,false` | Required |
| **Tamper Subscribe Topic** | Subtopic or `//full/topic` (blank if unsupported) | `""` | Optional |
| **Tamper JSON Key** | JSON key for tamper state (blank if plain value) | `state.status` | Dot-notation supported |
| **Tamper Active Values** | Comma-separated values for tamper detected | `tampered,tamper` | Any other value clears |
| **Temperature Subscribe Topic** | Subtopic or `//full/topic` (blank if unsupported) | `""` | Optional |
| **Temperature JSON Key** | JSON key (blank if plain value) | `attributes.powerg_temperature` | Dot-notation supported |
| **Temperature Unit** | Unit reported in MQTT payload | `Fahrenheit (F)` | Options: `Celsius (C)`, `Fahrenheit (F)` |
| **Battery Subscribe Topic** | Subtopic or `//full/topic` (blank if unsupported) | `""` | Optional |
| **Battery JSON Key** | JSON key for battery level (0–100) or low flag | `state.battery_low` | Blank if plain value |
| **Battery Low Values** | Comma-separated low-battery values (non-numeric) | `true,on,low,alert` | Optional |
| **Battery OK Values** | Comma-separated OK/normal battery values | `false,off` | Optional |

> _**Battery Reporting:** Accepts either a numeric battery percentage (`0`–`100`) or low/normal battery flags mapped via **Battery Low Values** and **Battery OK Values**._
