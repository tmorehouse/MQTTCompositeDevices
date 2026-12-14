local capabilities = require "st.capabilities"
local util = require "util"

local handler = {}

local function topic_matches_field(base, sub_field, incoming_topic)
  local resolved = util.resolve_topic(base, sub_field)
  if resolved == "" then return false end
  return resolved == incoming_topic
end

function handler.init_defaults(device)
  local p = device.profile and device.profile.name or ""
  if p == "mqtt-motion-multi.v1" then
    device:emit_event(capabilities.motionSensor.motion.inactive())
  elseif p == "mqtt-smoke-multi.v1" then
    device:emit_event(capabilities.smokeDetector.smoke.clear())
    if device.profile.components.alertContact then
      device:emit_component_event(device.profile.components.alertContact, capabilities.contactSensor.contact.closed())
    end
  elseif p == "mqtt-contact-multi.v1" then
    device:emit_event(capabilities.contactSensor.contact.closed())
  elseif p == "mqtt-water-multi.v1" then
    device:emit_event(capabilities.waterSensor.water.dry())
  end

  local prefs = device.preferences or {}
  if prefs.tempSubTopic and prefs.tempSubTopic ~= "" then
    device:emit_event(capabilities.temperatureMeasurement.temperature({ value = 20, unit = "C" }))
  end
  if prefs.batterySubTopic and prefs.batterySubTopic ~= "" then
    device:emit_event(capabilities.battery.battery(100))
  end
end

function handler.handle_message(device, topic, payload)
  local prefs = device.preferences or {}
  local base = prefs.subTopicBase or ""

  -- 1. Primary Sensor State
  if device:supports_capability_by_id("motionSensor", "main") then
    if topic_matches_field(base, prefs.motionSubTopic, topic) then
      local val = util.extract_value(payload, prefs.motionKey)
      if val then
        if util.matches_list(val, prefs.activeValues) then
          device:emit_event(capabilities.motionSensor.motion.active())
        elseif util.matches_list(val, prefs.inactiveValues) then
          device:emit_event(capabilities.motionSensor.motion.inactive())
        end
      end
    end
  elseif device:supports_capability_by_id("smokeDetector", "main") then
    if topic_matches_field(base, prefs.smokeSubTopic, topic) then
      local val = util.extract_value(payload, prefs.smokeKey)
      if val then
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
    if topic_matches_field(base, prefs.waterSubTopic, topic) then
      local val = util.extract_value(payload, prefs.waterKey)
      if val then
        if util.matches_list(val, prefs.wetValues) then
          device:emit_event(capabilities.waterSensor.water.wet())
        elseif util.matches_list(val, prefs.dryValues) then
          device:emit_event(capabilities.waterSensor.water.dry())
        end
      end
    end
  elseif device:supports_capability_by_id("contactSensor", "main") then
    if topic_matches_field(base, prefs.contactSubTopic, topic) then
      local val = util.extract_value(payload, prefs.contactKey)
      if val then
        if util.matches_list(val, prefs.openValues) then
          device:emit_event(capabilities.contactSensor.contact.open())
        elseif util.matches_list(val, prefs.closedValues) then
          device:emit_event(capabilities.contactSensor.contact.closed())
        end
      end
    end
  end

  -- 2. Optional Temperature
  if topic_matches_field(base, prefs.tempSubTopic, topic) then
    local tm_raw = util.extract_value(payload, prefs.tempKey)
    local tm_c = util.to_celsius(tm_raw, prefs.tempUnit or "C")
    if tm_c then
      device:emit_event(capabilities.temperatureMeasurement.temperature({ value = tm_c, unit = "C" }))
    end
  end

  -- 3. Optional Battery (supports numeric 0-100% OR boolean battery_low flag)
  if topic_matches_field(base, prefs.batterySubTopic, topic) then
    local b_raw = util.extract_value(payload, prefs.batteryKey)
    if b_raw ~= nil then
      local b_num = tonumber(b_raw)
      if b_num then
        b_num = math.max(0, math.min(100, math.floor(b_num + 0.5)))
        device:emit_event(capabilities.battery.battery(b_num))
      else
        local low = util.matches_list(b_raw, "true,on,low,yes,alert,active")
        device:emit_event(capabilities.battery.battery(low and 10 or 100))
      end
    end
  end
end

function handler.handle_command(driver, device, command)
  -- Read-only sensor device
end

return handler
