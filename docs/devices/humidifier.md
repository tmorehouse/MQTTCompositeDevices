# Humidifier (`humidifier`)

SmartThings Edge composite device for MQTT humidifiers, with power control, ambient temperature and humidity readings, Tank Empty alert, Status, Mode selector, Target humidity slider, Fan Speed selector, Display and Sound toggles, and Ambient Light selector.

## Overview
- **Driver:** `mqtt-composite-creator.v1`
- **Profile:** `mqtt-humidifier.v1`
- **Capabilities (`main` component):**
  - Stock: Power, Humidity, Temperature, Mode, Refresh
  - Custom: Tank Empty, Status, Target, Fan Speed, Display, Sound, Ambient Light
- **Controls Displayed:** Temperature and humidity, Tank Empty, Status, Mode, Target, Fan Speed, Display, Sound, Ambient Light
- **Companion Bridge:** Designed for [`midea-mqtt-bridge`](https://github.com/tmorehouse/midea-mqtt-bridge) humidifiers, though it should work with other MQTT-exposed humidifiers by adjusting the topic, JSON key, and payload map settings.

## Mappings & Lists
- **Comma-separated lists** (such as **Supported Fan Speeds**): Enter values separated by commas, such as `lowest,low,medium,high`.
- **`key=value` maps** (such as **Mode Payload Map** and **Fan Payload Map**): Map SmartThings option names to the exact MQTT payloads your device expects, separated by commas (for example, `Auto=auto,Manual=manual,Sleep=sleep` or `1=lowest,2=low,3=medium,4=high`).
- **Color lists** (**Ambient Light Colors**): Enter comma-separated labels or `Label=Value` pairs (for example, `Off=off,Red=red,Blue=blue`) to control the choices shown in **Ambient Light**.
- **When to leave maps blank:** Leave a map blank when your device already uses the same names shown in the app.

## Preferences

| Setting | Description | Default / Example | Notes |
| :--- | :--- | :--- | :--- |
| **Subscribe Base Topic (Optional)** | Prefix for subtopics | `device/xxxxx` | Supports `//full/topic` overrides per field |
| **Publish Base Topic (Optional)** | Prefix for command topics | `device/xxxxx` | Supports `//full/topic` overrides per field |
| **ON Command Payload** | Payload sent for ON | `ON` | Examples: `ON`, `1`, `true` |
| **OFF Command Payload** | Payload sent for OFF | `OFF` | Examples: `OFF`, `0`, `false` |
| **Temperature Unit** | Unit reported in MQTT payload | `Celsius (C)` | Options: `Celsius (C)`, `Fahrenheit (F)` |
| **Power Subscribe Topic** | Subtopic or `//full/topic` (blank to disable) | `state` | Reads power state |
| **Power JSON Key** | JSON key (leave blank if plain value) | `power` | Dot-notation supported |
| **Power Publish Topic** | Subtopic or `//full/topic` (blank to disable) | `power/set` | Sends ON/OFF command |
| **Mode Subscribe Topic** | Subtopic or `//full/topic` (blank to disable) | `state` | Reads operating mode |
| **Mode JSON Key** | JSON key (leave blank if plain value) | `mode` | Dot-notation supported |
| **Mode Publish Topic** | Subtopic or `//full/topic` (blank to disable) | `mode/set` | Example: `mode/set` |
| **Mode Payload Map (Optional)** | Optional `key=payload` pairs | `""` | Example: `Auto=auto,Manual=manual,Sleep=sleep` |
| **Target Humidity Subscribe Topic** | Subtopic or `//full/topic` (blank to disable) | `state` | Reads Target humidity |
| **Target Humidity JSON Key** | JSON key (leave blank if plain value) | `target` | Dot-notation supported |
| **Target Humidity Publish Topic** | Subtopic or `//full/topic` (blank to disable) | `target/set` | Example: `target/set` |
| **Target Humidity Min (%)** | Minimum allowed target humidity | `20` | Range: `0`–`100` |
| **Target Humidity Max (%)** | Maximum allowed target humidity | `80` | Range: `0`–`100` |
| **Target Humidity Step (%)** | Slider step increment | `1` | Range: `1`–`25` |
| **Fan Speed Subscribe Topic** | Subtopic or `//full/topic` (blank to disable) | `state` | Reads Fan Speed |
| **Fan Speed JSON Key** | JSON key (leave blank if plain value) | `fan_speed` | Dot-notation supported |
| **Fan Speed Publish Topic** | Subtopic or `//full/topic` (blank to disable) | `fan/set` | Example: `fan/set` |
| **Fan Payload Map (Optional)** | Optional `key=payload` pairs | `""` | Example: `1=lowest,2=low,3=medium,4=high` |
| **Supported Fan Speeds** | Comma-separated fan speed list | `lowest,low,medium,high` | Examples: `lowest, low, medium, high, auto, off` |
| **Humidity Subscribe Topic** | Subtopic or `//full/topic` (blank to disable) | `state` | Reads current humidity |
| **Humidity JSON Key** | JSON key (leave blank if plain value) | `humidity` | Dot-notation supported |
| **Temperature Subscribe Topic** | Subtopic or `//full/topic` (blank to disable) | `state` | Reads ambient temperature |
| **Temperature JSON Key** | JSON key (leave blank if plain value) | `temperature` | Dot-notation supported |
| **Operating State Subscribe Topic** | Subtopic or `//full/topic` (blank to disable) | `state` | Reads Status (`off`, `idle`, `humidifying`) |
| **Operating State JSON Key** | JSON key (blank to disable) | `operating_state` | Dot-notation supported |
| **Water Tank Alert Subscribe Topic** | Subtopic or `//full/topic` (blank to disable) | `state` | Reads Tank Empty alert |
| **Water Tank Alert JSON Key** | JSON key (blank to disable) | `tank_empty` | Dot-notation supported |
| **Display Subscribe Topic** | Subtopic or `//full/topic` (blank to disable) | `state` | Reads Display state |
| **Display JSON Key** | JSON key (leave blank if plain value) | `display` | Dot-notation supported |
| **Display Publish Topic** | Subtopic or `//full/topic` (blank to disable) | `display/set` | Sends Display command |
| **Sound Subscribe Topic** | Subtopic or `//full/topic` (blank to disable) | `state` | Reads Sound state |
| **Sound JSON Key** | JSON key (leave blank if plain value) | `sound` | Dot-notation supported |
| **Sound Publish Topic** | Subtopic or `//full/topic` (blank to disable) | `sound/set` | Sends Sound command |
| **Ambient Light Subscribe Topic** | Subtopic or `//full/topic` for Ambient Light state | `""` | Blank to disable |
| **Ambient Light Publish Topic** | Subtopic or `//full/topic` for Ambient Light commands | `""` | Leave blank if your bridge/model is read-only |
| **Ambient Light JSON Key (Optional)** | JSON path (leave blank for plain text) | `""` | Dot-notation supported |
| **Ambient Light Colors** | Comma-separated `Label` or `Label=Value` pairs | `Off=off,None=none,Red=red,Orange=orange,Yellow=yellow,Green=green,Cyan=cyan,Blue=blue,Purple=purple` | Controls color labels shown in the device |
| **Publish QoS** | Quality of Service for outbound commands | `0 - At most once` | Options: `0`, `1`, `2` |

