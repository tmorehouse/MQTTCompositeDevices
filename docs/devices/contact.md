# Contact Sensor (`contact`)

Read-only SmartThings Edge composite device for MQTT contact states. It matches multiple comma-separated input values for **Open** and **Closed**, making it ideal for read-only relays, radio-style status indicators, and exposing MQTT states to Google Home.

## Overview
- **Driver:** `mqtt-composite-creator.v1`
- **Profile:** `mqtt-contact.v1`
- **Controls:** Contact Sensor, Refresh
- **Google Home:** Great for exposing read-only MQTT states (such as security panel modes or relay states) into Google Home as a contact sensor.

## Preferences

| Setting | Description | Default / Example | Notes |
| :--- | :--- | :--- | :--- |
| **Subscribe Base Topic (Optional)** | Prefix prepended to relative subscribe subtopics | `""` | Optional |
| **Subscribe Topic** | Subtopic or `//full/topic` (e.g. `0`) | `state` | Required |
| **Status JSON Key (Optional)** | Dot-notation JSON path (leave blank if plain string) | `""` | Optional |
| **Open Values** | Comma-separated MQTT values for Open | `open,alarm,detected,ON,on,1,true` | Required |
| **Closed Values** | Comma-separated MQTT values for Closed | `closed,clear,normal,OFF,off,0,false` | Required |

