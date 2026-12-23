local capabilities = require "st.capabilities"
local util = require "util"

local handler = {}

function handler.init_defaults(device)
  if device:supports_capability_by_id("motionSensor", "main") then
    device:emit_event(capabilities.motionSensor.motion.inactive())
  elseif device:supports_capability_by_id("smokeDetector", "main") then
    device:emit_event(capabilities.smokeDetector.smoke.clear())
    if device:supports_capability_by_id("contactSensor", "alertContact") then
      device:emit_component_event(device.profile.components.alertContact, capabilities.contactSensor.contact.closed())
    end
  elseif device:supports_capability_by_id("contactSensor", "main") then
    device:emit_event(capabilities.contactSensor.contact.closed())
  elseif device:supports_capability_by_id("waterSensor", "main") then
    device:emit_event(capabilities.waterSensor.water.dry())
  end

  if device:supports_capability_by_id("tamperAlert", "main") then
    device:emit_event(capabilities.tamperAlert.tamper.clear())
  end

  local prefs = device.preferences or {}
  if device:supports_capability_by_id("temperatureMeasurement", "main") and not util.is_empty(prefs.tempSubTopic) then
    device:emit_event(capabilities.temperatureMeasurement.temperature({ value = 20, unit = "C" }))
  end
  if device:supports_capability_by_id("battery", "main") and not util.is_empty(prefs.batterySubTopic) then
    device:emit_event(capabilities.battery.battery(100))
  end
end

function handler.handle_message(device, topic, payload)
  local prefs = device.preferences or {}
  local base = prefs.subTopicBase or ""

  local function is_tamper_val(val)
    return not util.is_empty(prefs.tamperActiveValues)
      and util.matches_list(val, prefs.tamperActiveValues)
  end

  -- 1. Primary Sensor State (ignores tamper active values when sharing the same key)
  if device:supports_capability_by_id("motionSensor", "main") then
    if util.topic_matches(base, prefs.motionSubTopic, topic) then
      local val = util.extract_value(payload, prefs.motionKey)
      if val and not (prefs.tamperKey == prefs.motionKey and is_tamper_val(val)) then
        if util.matches_list(val, prefs.activeValues) then
          device:emit_event(capabilities.motionSensor.motion.active())
        elseif util.matches_list(val, prefs.inactiveValues) then
          device:emit_event(capabilities.motionSensor.motion.inactive())
        end
      end
    end
  elseif device:supports_capability_by_id("smokeDetector", "main") then
    if util.topic_matches(base, prefs.smokeSubTopic, topic) then
      local val = util.extract_value(payload, prefs.smokeKey)
      if val and not (prefs.tamperKey == prefs.smokeKey and is_tamper_val(val)) then
        if util.matches_list(val, prefs.detectedValues) then
          device:emit_event(capabilities.smokeDetector.smoke.detected())
          if device.profile.components.alertContact then
            device:emit_component_event(device.profile.components.alertContact, capabilities.contactSensor.contact.open())
          end
        elseif util.matches_list(val, prefs.clearValues) then
          device:emit_event(capabilities.smokeDetector.smoke.clear())
          if device.profile.components.alertContact then
            device:emit_component_event(device.profile.components.alertContact, capabilities.contactSensor.contact.closed())
          end
        end
      end
    end
  elseif device:supports_capability_by_id("waterSensor", "main") then
    if util.topic_matches(base, prefs.waterSubTopic, topic) then
      local val = util.extract_value(payload, prefs.waterKey)
      if val and not (prefs.tamperKey == prefs.waterKey and is_tamper_val(val)) then
        if util.matches_list(val, prefs.wetValues) then
          device:emit_event(capabilities.waterSensor.water.wet())
        elseif util.matches_list(val, prefs.dryValues) then
          device:emit_event(capabilities.waterSensor.water.dry())
        end
      end
    end
  elseif device:supports_capability_by_id("contactSensor", "main") then
    if util.topic_matches(base, prefs.contactSubTopic, topic) then
      local val = util.extract_value(payload, prefs.contactKey)
      if val and not (prefs.tamperKey == prefs.contactKey and is_tamper_val(val)) then
        if util.matches_list(val, prefs.openValues) then
          device:emit_event(capabilities.contactSensor.contact.open())
        elseif util.matches_list(val, prefs.closedValues) then
          device:emit_event(capabilities.contactSensor.contact.closed())
        end
      end
    end
  end

  -- 2. Optional Tamper Alert (blank tamperSubTopic = disabled/ignored)
  if device:supports_capability_by_id("tamperAlert", "main")
    and util.topic_matches(base, prefs.tamperSubTopic, topic)
    and not util.is_empty(prefs.tamperActiveValues)
  then
    local t_val = util.extract_value(payload, prefs.tamperKey)
    if not util.is_empty(t_val) then
      if util.matches_list(t_val, prefs.tamperActiveValues) then
        device:emit_event(capabilities.tamperAlert.tamper.detected())
      else
        device:emit_event(capabilities.tamperAlert.tamper.clear())
      end
    end
  end

  -- 3. Optional Temperature
  if util.topic_matches(base, prefs.tempSubTopic, topic) then
    local tm_raw = util.extract_value(payload, prefs.tempKey)
    local tm_c = util.to_celsius(tm_raw, prefs.tempUnit or "C")
    if tm_c then
      device:emit_event(capabilities.temperatureMeasurement.temperature({ value = tm_c, unit = "C" }))
    end
  end

  -- 4. Optional Battery (supports numeric 0-100% OR low/ok flags)
  if util.topic_matches(base, prefs.batterySubTopic, topic) then
    local bat_pct = util.parse_battery(
      util.extract_value(payload, prefs.batteryKey),
      prefs.batteryLowValues,
      prefs.batteryOkValues
    )
    if bat_pct then
      device:emit_event(capabilities.battery.battery(bat_pct))
    end
  end
end

function handler.handle_command(driver, device, command)
  -- Read-only sensor device
end

return handler
