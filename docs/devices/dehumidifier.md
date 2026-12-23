# Dehumidifier (`dehumidifier`)

SmartThings Edge composite device for MQTT dehumidifiers, with power control, ambient temperature and humidity readings, Bucket Full and Clean Filter alerts, Target setpoint slider, Mode selector, and Fan Speed selector.

## Overview
- **Driver:** `mqtt-composite-creator.v1`
- **Profile:** `mqtt-dehumidifier.v1`
- **Capabilities (`main` component):**
  - Stock: Power, Humidity, Temperature, Mode, Refresh
  - Custom: Bucket Full, Clean Filter, Target, Fan Speed
- **Controls Displayed:** Temperature and humidity, Bucket Full, Clean Filter, Target, Mode, Fan Speed
- **Companion Bridge:** Designed for [`midea-mqtt-bridge`](https://github.com/tmorehouse/midea-mqtt-bridge) dehumidifiers, though it should work with other MQTT-exposed dehumidifiers by adjusting the topic, JSON key, and payload map settings.

## Mappings & Lists
- **Comma-separated lists** (such as **Supported Modes** and **Supported Fan Speeds**): Enter values separated by commas, such as `manual,continuous,auto` or `low,turbo`.
- **`key=value` maps** (such as **Mode Payload Map** and **Fan Payload Map**): Map SmartThings option names to the exact MQTT payloads your device expects, separated by commas (for example, `low=OFF,turbo=ON` or `Manual=manual,Continuous=continuous`).
- **When to leave maps blank:** Leave a map blank when your device already uses the same names shown in the app.

## Preferences

| Setting | Description | Default / Example | Notes |
| :--- | :--- | :--- | :--- |
| **Subscribe Base Topic (Optional)** | Prefix for subtopics (or `//full/topic` to override) | `device/xxxxx` | Combined with relative subscribe topics below |
| **Publish Base Topic (Optional)** | Prefix for command topics (or `//full/topic` to override) | `device/xxxxx` | Combined with relative publish topics below |
| **ON Command Payload** | Payload sent for ON | `ON` | Examples: `ON`, `1`, `true` |
| **OFF Command Payload** | Payload sent for OFF | `OFF` | Examples: `OFF`, `0`, `false` |
| **Temperature Unit** | Unit reported in MQTT payload | `Celsius (C)` | Options: `Celsius (C)`, `Fahrenheit (F)` |
| **Power Subscribe Topic** | Subtopic or `//full/topic` (blank to disable) | `state` | Reads power state |
| **Power JSON Key** | JSON key (leave blank if plain value) | `power` | Dot-notation supported |
| **Power Publish Topic** | Subtopic or `//full/topic` (blank to disable) | `power/set` | Sends ON/OFF command |
| **Mode Subscribe Topic** | Subtopic or `//full/topic` (blank to disable) | `state` | Reads operating mode |
| **Mode JSON Key** | JSON key (leave blank if plain value) | `mode` | Dot-notation supported |
| **Mode Publish Topic** | Subtopic or `//full/topic` (blank to disable) | `mode/set` | Sends selected mode |
| **Mode Payload Map (Optional)** | Optional `key=payload` pairs | `""` | Example: `Manual=manual,Continuous=continuous` |
| **Supported Modes** | Comma-separated mode list | `manual,continuous,auto` | Examples: `manual, continuous, auto, dry, smart` |
| **Target Subscribe Topic** | Subtopic or `//full/topic` (blank to disable) | `state` | Reads target humidity |
| **Target JSON Key** | JSON key (leave blank if plain value) | `target` | Dot-notation supported |
| **Target Publish Topic** | Subtopic or `//full/topic` (blank to disable) | `target/set` | Sends clamped target value |
| **Min Target Value** | Minimum allowed target value | `35` | Range: `0`–`100` |
| **Max Target Value** | Maximum allowed target value | `85` | Range: `0`–`100` |
| **Target Step Increment** | Step increment for target adjustments | `5` | Range: `1`–`50` |
| **Fan Speed Subscribe Topic** | Subtopic or `//full/topic` (blank to disable) | `state` | Reads fan/turbo state |
| **Fan Speed JSON Key** | JSON key (leave blank if plain value) | `turbo` | Dot-notation supported |
| **Fan Speed Publish Topic** | Subtopic or `//full/topic` (blank to disable) | `turbo/set` | Example: `turbo/set` or `fan_speed/set` |
| **Fan Payload Map (Optional)** | Optional `key=payload` pairs | `low=OFF,turbo=ON` | Maps fan/turbo states to wire payloads |
| **Supported Fan Speeds** | Comma-separated fan speed list | `low,turbo` | Examples: `auto, normal, low, medium, high, turbo, 1, 2, 3, 4` |
| **Humidity Subscribe Topic** | Subtopic or `//full/topic` (blank to disable) | `state` | Reads current humidity |
| **Humidity JSON Key** | JSON key (leave blank if plain value) | `humidity` | Dot-notation supported |
| **Temperature Subscribe Topic** | Subtopic or `//full/topic` (blank to disable) | `state` | Reads ambient temperature |
| **Temperature JSON Key** | JSON key (leave blank if plain value) | `temperature` | Dot-notation supported |
| **Tank Full Subscribe Topic** | Subtopic or `//full/topic` (blank to disable) | `state` | Reads Bucket Full alert |
| **Tank Full JSON Key** | JSON key (leave blank if plain value) | `tank_full` | Dot-notation supported |
| **Clean Filter Subscribe Topic** | Subtopic or `//full/topic` (blank to disable) | `state` | Reads Clean Filter status |
| **Clean Filter JSON Key** | JSON key (leave blank if plain value) | `filter_clean` | Dot-notation supported |
| **Publish QoS** | Quality of Service for outbound commands | `0 - At most once` | Options: `0`, `1`, `2` |

