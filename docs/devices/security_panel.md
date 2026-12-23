# Security Panel (`security_panel`)

SmartThings Edge composite device for MQTT security panels (such as Qolsys IQ panels via a local MQTT bridge), with partition state, AC/battery/tamper monitoring, bypass-open-zones support, and dynamic zone-name caching for arm-failure messages.

## Overview
- **Driver:** `mqtt-composite-creator.v1`
- **Profile:** `mqtt-security-panel.v1`
- **Capabilities (`main` component):**
  - Stock: `securitySystem`, `powerSource`, `battery`, `tamperAlert`, `refresh`
  - Custom: Status, Bypass Open Zones
- **Zone Name Caching:** Subscribes to a wildcard zone topic (e.g., `zone/+`) and persists a small `zone_names` map (`zone_id` → friendly name) across restarts. When a command response reports open zones, the status message displays friendly names (falling back to `Zone <id>` if uncached).

## Preferences

| Setting | Description | Default / Example | Notes |
| :--- | :--- | :--- | :--- |
| **Subscribe Base Topic** | Prefix prepended to relative subscribe subtopics | `qolsys/v1/iq_panel` | Optional |
| **[Partition] Sub Topic** | Relative subtopic for partition state | `partition/0` | Required |
| **[Partition] Status Key** | Dot-notation JSON path for partition state | `state.status` | Leave blank if plain string |
| **[Partition] Stay Values** | Comma-separated MQTT values for Armed Stay | `arm_stay,arm_stay_exit_delay` | Required |
| **[Partition] Away Values** | Comma-separated MQTT values for Armed Away | `arm_away,arm_away_exit_delay` | Required |
| **[Partition] Exit Delay** | Comma-separated MQTT values for Exit Delay | `arm_stay_exit_delay,arm_away_exit_delay` | Optional |
| **[Partition] Disarm** | Comma-separated MQTT values for Disarmed | `disarm` | Required |
| **[Panel] Settings Topic** | Relative subtopic for AC, battery, tamper | `panel/settings` | Optional |
| **[Panel] AC Key** | Dot-notation JSON path for AC power | `ac_status` | Optional |
| **[Panel] AC Mains Values** | Comma-separated MQTT values for AC Mains power | `ON,on,mains,ac,ok,okay,1,true` | Optional |
| **[Panel] AC Fail Values** | Comma-separated MQTT values for AC power loss | `OFF,off,fail,failed,battery,loss,lost,0,false` | Optional |
| **[Panel] Battery Key** | Dot-notation JSON path for battery status | `battery_status` | Optional |
| **[Panel] Batt OK Values** | Comma-separated MQTT values for OK/Normal battery | `ok,okay,normal,good,full,1,false` | Optional |
| **[Panel] Batt Low Values** | Comma-separated MQTT values for Low/Fault battery | `low,fail,failed,fault,bad,alert,true,yes,active` | Optional |
| **[Panel] Tamper Key** | Dot-notation JSON path for tamper state | `panel_tamper_state` | Optional |
| **[Panel] Tamper Values** | Comma-separated MQTT values for Tamper Detected | `open,alarm,tamper,tampered,detected,ON,1,true` | Optional |
| **[Panel] Tamper Clear** | Comma-separated MQTT values for Tamper Clear | `closed,clear,normal,ok,okay,OFF,0,false` | Optional |
| **[Zone] Wildcard Topic** | Relative wildcard subtopic (e.g. `zone/+`) | `zone/+` | Populates persistent `zone_names` cache |
| **[Zone] Name Key** | Dot-notation JSON path for sensor name | `attributes.name` | Optional |
| **[Zone] ID Key** | JSON path for sensor ID | `id` | Blank or missing falls back to wildcard topic segment |
| **Publish Base Topic** | Prefix prepended to relative publish subtopics | `qolsys/v1/iq_panel` | Optional |
| **[Cmd] Publish Topic** | Relative subtopic for commands | `partition/0/command` | Optional |
| **[Cmd] Arm Stay Payload** | Payload published for Arm Stay | `{"command":"ARM_STAY","partition_id":"0","response_topic":"qolsys/v1/iq_panel/partition/0/response"}` | Blank to disable |
| **[Cmd] Arm Away Payload** | Payload published for Arm Away | `{"command":"ARM_AWAY","partition_id":"0","response_topic":"qolsys/v1/iq_panel/partition/0/response"}` | Blank to disable |
| **[Cmd] Bypass Stay** | Payload for Arm Stay when Bypass Open Zones is On | `{"command":"ARM_STAY","partition_id":"0","force_arm":true,"response_topic":"qolsys/v1/iq_panel/partition/0/response"}` | Optional |
| **[Cmd] Bypass Away** | Payload for Arm Away when Bypass Open Zones is On | `{"command":"ARM_AWAY","partition_id":"0","force_arm":true,"response_topic":"qolsys/v1/iq_panel/partition/0/response"}` | Optional |
| **[Cmd] Disarm Payload** | Payload published for Disarm | `""` | Blank to disable |
| **[Resp] Sub Topic** | Relative subtopic for command response | `partition/0/response` | Optional |
| **[Resp] Success Key** | Dot-notation JSON path for success flag | `success` | Optional |
| **[Resp] Success Values** | Comma-separated MQTT values indicating command success | `true,1,on,yes,ok,okay,success` | Optional |
| **[Resp] Error Key** | Dot-notation JSON path for error text | `error` | Optional |
| **[Resp] Open Zones Key** | Dot-notation JSON path for open zones | `open_zones` | Blank to disable friendly open-zone formatting |
| **Publish QoS** | Quality of Service (`0`, `1`, or `2`) | `0` | Required |

## Google Home Integrations

The SmartThings ↔ Google Home integration does **not** expose the `securitySystem` capability to Google Home. Because of this platform limitation, the Security Panel device will not appear in Google Home for status checks or voice/routine arming.

### Workarounds
- **Read-only status in Google Home:** Create a custom **MQTT Composite Contact** device subscribed to the same partition state topic (or a mirrored topic) so Google Home can read armed/disarmed state as a contact sensor.
- **Two-way control & relaying:** Create a custom **MQTT Composite Contact Switch** device synced to the relevant command/state topics, and pair it with SmartThings/Google Home routines to relay arming commands and status back and forth.
- **Examples:** *(To be added.)*
