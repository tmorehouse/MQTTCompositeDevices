# Switch (`switch`)

SmartThings Edge composite device for MQTT switches, buttons, and relays. It can update its state from multiple comma-separated input values for **ON** and **OFF**, while optionally publishing a single payload when toggled ON or OFF.

## Overview
- **Driver:** `mqtt-composite-creator.v1`
- **Profile:** `mqtt-switch.v1`
- **Controls:** Switch, Refresh
- **Google Home:** Useful for exposing MQTT toggles, radio-style buttons, or read-only relays into Google Home.

## Preferences

| Setting | Description | Default / Example | Notes |
| :--- | :--- | :--- | :--- |
| **Subscribe Base Topic (Optional)** | Prefix prepended to relative subscribe subtopics | `""` | Optional |
| **Subscribe Topic** | Subtopic or `//full/topic` (e.g. `0`) | `state` | Required |
| **Status JSON Key (Optional)** | Dot-notation JSON path (leave blank if plain string) | `""` | Optional |
| **ON Values** | Comma-separated MQTT values for ON | `ON,on,1,true` | Required |
| **OFF Values** | Comma-separated MQTT values for OFF | `OFF,off,0,false` | Required |
| **Publish Base Topic (Optional)** | Prefix prepended to relative publish subtopics | `""` | Optional |
| **Publish Topic (Optional)** | Subtopic or `//full/topic` (leave blank for read-only) | `""` | Optional |
| **ON Command Payload (Optional)** | Payload published when turned ON (blank to disable) | `""` | Optional |
| **OFF Command Payload (Optional)** | Payload published when turned OFF (blank to disable) | `""` | Optional |
| **Publish QoS** | Quality of Service (`0`, `1`, or `2`) | `0 - At most once` | Required |

> _**Read-Only / One-Way Mode:** Leave **Publish Topic (Optional)** blank to use this switch strictly as a read-only indicator. You can also leave either **ON Command Payload** or **OFF Command Payload** blank to disable publishing in one direction._
