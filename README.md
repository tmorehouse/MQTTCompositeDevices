# MQTTCompositeDevices (SmartThings Edge Driver)

> **Status: Active Development (Beta)**
> This driver is currently under active development and real-world testing. Core MQTT connectivity, multi-sensors, weather station telemetry, gas meter tracking, and security panel controls are live, while additional composite device profiles continue to be refined. Please open a GitHub Issue if you encounter any bugs or have device requests.

A modular Samsung SmartThings Edge driver that connects directly to a local MQTT broker (such as Mosquitto) and creates rich, multi-capability **Composite Devices**.

Inspired by Todd Austin's [MQTTDevices](https://github.com) Edge driver, **MQTTCompositeDevices** is designed to act as a companion driver for devices and telemetry feeds that combine multiple sensors or controls into a single SmartThings tile, eliminating the need to stitch together dozens of single-attribute virtual switches and sensors.

---

## Key Features

- **Direct Local MQTT:** Connects straight from your SmartThings Hub to your local MQTT broker over TCP with automatic reconnects (no cloud bridge required).
- **Flexible Topic Resolution:**
  - Set an optional **Subscribe Base Topic** and **Publish Base Topic** (e.g., `home/telemetry` or `qolsys/v1/iq_panel/partition`) and short subtopics (e.g., `outdoor/summary` or `0`).
  - Prefix any subtopic with `//` (e.g., `//qolsys/v1/iq_panel/panel/settings`) to override the base topic when combining data from multiple MQTT sources into a single composite device.
- **Nested JSON & Plain-Text Support:** Extract nested JSON fields using dot notation (e.g., `state.status` or `current.pressure_msl`), or leave the JSON key blank for plain-text payloads.
- **Built-in Unit Conversions & Math Scaling:**
  - **Temperature:** Automatic `°F` / `°C` conversion.
  - **Atmospheric Pressure:** Automatic `hPa` / `mbar`, `kPa`, and `inHg` conversion.
  - **Wind Speed:** Automatic `km/h`, `mph`, and `m/s` conversion.
  - **Rain & Precipitation:** Binary rain detection (`Detected` / `Not detected`) paired with independent numeric precipitation accumulation (`mm` or `in` with automatic unit conversion).
  - **Gas Meter:** Configurable scale multipliers (e.g., `0.01` for raw hundredths-of-a-unit meter pulses or `1` for pre-scaled readings) across `m³`, `kWh`, `cf`, `ccf`, `ft³`, `yd³`, `L`, and `gal`.
  - **Illuminance / Solar Radiation:** Supports direct `lux` readings or automatic `W/m²` to `lux` conversion (`1 W/m² = 120 lux`) for solar irradiance feeds such as [Open-Meteo](https://open-meteo.com/en/docs).

---

## Supported Composite Devices

| Device Type | Profile | Capabilities & Components | Typical Use Cases |
| :--- | :--- | :--- | :--- |
| **[Security Panel](docs/devices/security_panel.md)** | `mqtt-security-panel.v1` | Native `securitySystem` (`Arm Stay`, `Arm Away`, optional `Disarm`, `Alarm State`), **Status** (including Exit Delay & command failure feedback), **Bypass Open Zones** (human-confirmed override toggle that auto-clears after sending), **Power Source** (`Mains`/`Battery`), **Battery**, **Tamper Alert**, and configurable **Command Response Topic** handling | Modeled after Qolsys IQ Panels ([`QolsysController`](https://github.com/EHylands/QolsysController/)) with out-of-the-box defaults, while remaining system-agnostic and configurable for most MQTT-exposed alarm panels (DSC, Honeywell/Envisalink, custom bridges) |
| **[Contact Sensor](docs/devices/contact.md)** | `mqtt-contact.v1` | Contact (`open`/`closed`), Refresh | Read-only relays, radio-style status indicators, Google Home state exposure |
| **[Switch](docs/devices/switch.md)** | `mqtt-switch.v1` | Switch (`on`/`off`), Refresh | Multi-value state matching with optional ON/OFF command publishing, Google Home toggles |
| **[Motion Multi-Sensor](docs/devices/motion_multisensor.md)** | `mqtt-motion-multi.v1` | Motion, Tamper Alert, Temperature, Battery, Refresh | PowerG sensors (DSC, Visonic, Qolsys), security PIRs, Zigbee/433MHz motion sensors |
| **[Contact / Glass Multi-Sensor](docs/devices/contact_multisensor.md)** | `mqtt-contact-multi.v1` | Contact (`open`/`closed`), Tamper Alert, Temperature, Battery, Refresh | PowerG door/window and glass-break sensors, Zigbee/433MHz contact sensors |
| **[Water / Leak Multi-Sensor](docs/devices/water_multisensor.md)** | `mqtt-water-multi.v1` | Water (`wet`/`dry`), Tamper Alert, Temperature, Battery, Refresh | PowerG flood/temperature sensors, leak probes, sump sensors |
| **[Smoke Multi-Sensor](docs/devices/smoke_multisensor.md)** | `mqtt-smoke-multi.v1` | Smoke (`detected`/`clear`), Tamper Alert, Temperature, Battery, Refresh, plus **Alert Contact** child component | PowerG smoke/heat detectors, Zigbee/433MHz smoke sensors; voice-assistant routine trigger support |
| **[Dehumidifier](docs/devices/dehumidifier.md)** | `mqtt-dehumidifier.v1` | Power, Mode, Target Humidity, Current Humidity, Ambient Temp, Fan Speed, **Bucket Full**, **Clean Filter** | Smart dehumidifiers, Midea/OEM appliances, ESPHome appliances |
| **[Humidifier](docs/devices/humidifier.md)** | `mqtt-humidifier.v1` | Power, Mode (`Auto`, `Manual`, `Sleep`), Target Humidity (clamped), Current Humidity, Ambient Temp, Fan Speed (`Lowest`–`Turbo`), **Tank Empty**, **Status**, **Display**, **Sound**, **Ambient Light** (`Label=Value` color presets) | Smart humidifiers, Midea/OEM appliances, ESPHome humidifiers |
| **AC / Heat Pump** | `mqtt-ac-heatpump.v1` | Power, Thermostat Mode, Heating/Cooling Setpoints, Indoor Temp & Humidity, Fan Speed, **Outdoor Temp**, **Vertical/Horizontal Swing**, **Eco**, **Boost** | Mini-splits, central heat pumps |
| **[Weather Station](docs/devices/weather_station.md)** | `mqtt-weather-station.v1` | **Outdoor** (Temp, Humidity, Wind Speed, Rain Sensor, Precipitation `mm`/`in`, Pressure, Lux, UV, Battery) + **Indoor** (Temp, Humidity) | [`rtl_433`](https://github.com/merbanan/rtl_433) weather stations, `http-to-mqtt-poller`, `mqtt-telemetry-logger`, Open-Meteo |
| **[Gas Meter](docs/devices/gas_meter.md)** | `mqtt-gas-meter.v1` | **Gas Meter** (Absolute Reading in `m³`/`kWh`/`cf`/`ccf`), **This Hour**, **This Day**, **This Month** (`m³`/`ft³`/`yd³`/`L`/`gal`) | [`rtl_433`](https://github.com/merbanan/rtl_433) SCM/ERT utility meters, database rollups |
| **Clamped Dimmer / Slider** | `mqtt-clamped-dimmer.v1` | Switch, Dimmer Level (`0-100%`) with configurable min/max clamping | Fans, blinds, variable-speed controllers |

---

## Installation & Setup

### 1. Enroll & Install the Driver
1. Open the **[MQTT Composite Devices Channel Invitation](https://bestow-regional.api.smartthings.com/invite/RPMxkyAALYjm)** and sign in with your Samsung/SmartThings account.
2. Select your SmartThings Hub, click **Enroll**, then click **Available Drivers** and install **MQTT Composite Devices V1.0**.
3. Open the SmartThings mobile app and tap **+ -> Add device -> Scan nearby**.
4. Open the newly discovered **MQTT Composite Creator** device.

### 2. Configure Your MQTT Broker
Open **MQTT Composite Creator -> ⋮ -> Settings** and enter:
- **Broker IP / Hostname:** Local IP address or hostname of your MQTT broker (e.g., `192.168.1.50`).
- **Broker Port:** Default `1883`.
- **Broker Username / Password:** Optional (leave `xxxxx` if anonymous).
- **Reconnect Delay (sec):** Default `15`.

Once connected, the status card displays **`Connected (0 devices)`**.

### 3. Create & Configure Composite Devices
1. On **MQTT Composite Creator**, tap **Create Composite Device** and select the desired device type.
2. Open the newly spawned device, tap **⋮ -> Settings**, and enter your MQTT topics, JSON keys, and payload mappings.
3. Pull down to refresh on the device screen (or wait for the next MQTT publish) to populate live values.

---

## SmartThings & Google Home Compatibility Notes

When linking SmartThings to **Google Home**, Google's cloud-to-cloud integration applies several platform-level behaviors:

- **Security Panel:** Native `securitySystem` (`Armed Stay`, `Armed Away`, `Disarmed`) is supported in the SmartThings app and SmartThings Routines (with **Disarm** disabled by default unless a Disarm payload is configured in Settings), but is **not** exposed directly to Google Home due to a SmartThings/Google Home integration limitation. To relay security panel states or trigger arming/disarming from Google Home, pair it with the **[Contact Sensor](docs/devices/contact.md)** and/or **[Switch](docs/devices/switch.md)** composite devices via SmartThings Routines. **Bypass Open Zones**, **Power Source**, **Battery**, **Tamper Alert**, and **Command Response** error reporting remain exclusive to the SmartThings app and SmartThings Routines.
- **Multi-Sensors (`Motion`, `Contact`, `Water`):**
  - **Motion Multi-Sensor:** Visually shows a static **active** icon on the tile in the Google Home app, though **Google Home Household/Personal Routines** and **voice queries** (*"Hey Google, is there motion in the hallway?"*) usually reflect the live state. If you need reliable visual updates or routine triggers in Google Home, use a **[Contact / Glass Multi-Sensor](docs/devices/contact_multisensor.md)** instead.
  - **Contact / Glass Multi-Sensor:** Visually updates its tile state in the Google Home app (though viaula updates can be slow), and works reliably with voice queries and routines.
  - **Water / Leak Multi-Sensor:** Displays a static icon on the main Google Home tile, while voice queries and routines respond to live state changes.
- **Smoke Multi-Sensor (`Alert Contact`):** Google Home and Alexa have historically blocked native `smokeDetector` events from triggering routines. This driver mirrors smoke alerts onto a secondary **Alert Contact** component (`open` = smoke detected, `closed` = clear) so you can trigger voice-assistant routines reliably.
- **Weather Station:** Google Home imports **Outdoor** and **Indoor** temperature and humidity for voice queries, while **Wind Speed**, **Rain Sensor**, **Precipitation**, **Pressure**, **Illuminance**, and **UV Index** remain exclusive to the SmartThings app and SmartThings Routines.
- **Wind Speed Units:** SmartThings' standard `windSpeed` capability only supports `m/s` or `mph`. Incoming `km/h`, `mph`, or `m/s` payloads are automatically converted to `m/s` for SmartThings compatibility.
- **Gas Meter:** SmartThings' Google Home integration does not import `gasMeter` or custom consumption attributes (`This Hour`, `This Day`, `This Month`); use SmartThings Routines and History graphs for utility monitoring and alerts.
- **Humidifier & Dehumidifier:** Google Home imports **Power** (`On`/`Off`) and **Ambient Temperature** (`°C`/`°F`), while **Target Humidity**, **Current Humidity**, **Mode**, **Fan Speed**, and device-specific alerts/controls (**Tank Empty**, **Bucket Full**, **Clean Filter**, **Display**, **Sound**, and **Ambient Light**) remain exclusive to the SmartThings app and SmartThings Routines.

---

## Companion Projects & Telemetry Sources

Looking to feed local appliance or sensor telemetry into **MQTTCompositeDevices**? Check out these companion tools:

- **[midea-mqtt-bridge](https://github.com/tmorehouse/midea-mqtt-bridge):** A lightweight, modular Python daemon that bridges Midea (and Midea OEM brands such as MrCool, Danby, Frigidaire, Toshiba, Comfee, and Carrier) local LAN appliances to an MQTT broker.
- **[http-to-mqtt-poller](https://github.com/tmorehouse/http-to-mqtt-poller):** A lightweight Python tool that polls JSON endpoints and publishes the exact responses to MQTT.
- **[mqtt-telemetry-logger](https://github.com/tmorehouse/mqtt-telemetry-logger):** An MQTT-to-SQLite telemetry ingestion, rollup aggregation, MQTT summary publishing, and Google Sheets export pipeline designed for Linux / Raspberry Pi hosts.
- **[rtl_433](https://github.com/merbanan/rtl_433):** Software-defined radio decoder for 433/915 MHz weather stations and utility meters.
- **[QolsysController](https://github.com/EHylands/QolsysController/):** MQTT bridge for Qolsys IQ security panels and zones.

## Credits & License

- Inspired by Todd Austin's [MQTTDevices](https://github.com/toddaustin07/MQTTDevices) SmartThings Edge driver.
- Licensed under the [Apache License 2.0](LICENSE).
