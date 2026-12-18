local capabilities = require "st.capabilities"
local util = require "util"

local fan_cap = capabilities["pizzaabout50657.fanspeed"]

local handler = {}

handler.capabilities = {
  [capabilities.switch.ID] = { "on", "off" },
  [capabilities.thermostatMode.ID] = { "setThermostatMode" },
  [capabilities.thermostatCoolingSetpoint.ID] = { "setCoolingSetpoint" },
  [capabilities.thermostatHeatingSetpoint.ID] = { "setHeatingSetpoint" },
  [fan_cap.ID] = { "setFanSpeed" }
}

local function is_truthy(val)
  return util.matches_list(val, "on,true,1,yes,active,open,detected")
end

local function topic_matches_field(base, sub_field, incoming_topic)
  local resolved = util.resolve_topic(base, sub_field)
  if resolved == "" then return false end
  return resolved == incoming_topic
end

local function from_celsius(val_c, target_unit)
  if target_unit == "F" then
    return tonumber(string.format("%.1f", (val_c * 9 / 5) + 32))
  end
  return val_c
end

function handler.configure_modes(device)
  local prefs = device.preferences or {}
  local modes
  if prefs.systemType == "ac" then
    modes = { "off", "cool", "dry", "fanonly", "auto" }
  else
    modes = { "off", "heat", "cool", "dry", "fanonly", "auto" }
  end
  device:emit_event(capabilities.thermostatMode.supportedThermostatModes(modes, { visibility = { displayed = false } }))
end

function handler.init_defaults(device)
  local prefs = device.preferences or {}
  device:emit_event(capabilities.switch.switch.off())
  device:emit_event(capabilities.thermostatMode.thermostatMode("off"))
  device:emit_event(capabilities.thermostatCoolingSetpoint.coolingSetpoint({ value = 22, unit = "C" }))
  device:emit_event(capabilities.thermostatHeatingSetpoint.heatingSetpoint({ value = 22, unit = "C" }))
  device:emit_event(capabilities.temperatureMeasurement.temperature({ value = 22, unit = "C" }))
  if prefs.humiditySubTopic and prefs.humiditySubTopic ~= "" then
    device:emit_event(capabilities.relativeHumidityMeasurement.humidity(50))
  end
  device:emit_event(fan_cap.fanSpeed("auto"))
  if device.profile.components.outdoorTemp and prefs.outdoorTempSubTopic and prefs.outdoorTempSubTopic ~= "" then
    device:emit_component_event(device.profile.components.outdoorTemp, capabilities.temperatureMeasurement.temperature({ value = 15, unit = "C" }))
  end
  for _, cid in ipairs({ "swingV", "swingH", "eco", "boost" }) do
    if device.profile.components[cid] then
      device:emit_component_event(device.profile.components[cid], capabilities.switch.switch.off())
    end
  end
  handler.configure_modes(device)
end

function handler.handle_message(device, topic, payload)
  local prefs = device.preferences or {}
  local base = prefs.subTopicBase or ""
  local unit = prefs.tempUnit or "C"

  -- 1. Power
  if topic_matches_field(base, prefs.powerSubTopic, topic) then
    local p_raw = util.extract_value(payload, prefs.powerKey)
    if p_raw ~= nil then
      if is_truthy(p_raw) then
        device:emit_event(capabilities.switch.switch.on())
      else
        device:emit_event(capabilities.switch.switch.off())
      end
    end
  end

  -- 2. Thermostat Mode
  if topic_matches_field(base, prefs.modeSubTopic, topic) then
    local m_raw = util.extract_value(payload, prefs.modeKey)
    if m_raw then
      local m_norm = util.trim(m_raw):lower()
      if m_norm == "fan_only" or m_norm == "fan" then m_norm = "fanonly" end
      pcall(function() device:emit_event(capabilities.thermostatMode.thermostatMode(m_norm)) end)
    end
  end

  -- 3. Target Setpoint (mirrored to both cooling & heating setpoints)
  if topic_matches_field(base, prefs.targetSubTopic, topic) then
    local t_raw = util.extract_value(payload, prefs.targetKey)
    local t_c = util.to_celsius(t_raw, unit)
    if t_c then
      device:emit_event(capabilities.thermostatCoolingSetpoint.coolingSetpoint({ value = t_c, unit = "C" }))
      device:emit_event(capabilities.thermostatHeatingSetpoint.heatingSetpoint({ value = t_c, unit = "C" }))
    end
  end

  -- 4. Indoor Ambient Temperature (main)
  if topic_matches_field(base, prefs.tempSubTopic, topic) then
    local in_raw = util.extract_value(payload, prefs.tempKey)
    local in_c = util.to_celsius(in_raw, unit)
    if in_c then
      device:emit_event(capabilities.temperatureMeasurement.temperature({ value = in_c, unit = "C" }))
    end
  end

  -- 5. Indoor Humidity (main)
  if topic_matches_field(base, prefs.humiditySubTopic, topic) then
    local h_raw = util.extract_value(payload, prefs.humidityKey)
    local h_num = tonumber(h_raw)
    if h_num then
      h_num = math.max(0, math.min(100, math.floor(h_num + 0.5)))
      device:emit_event(capabilities.relativeHumidityMeasurement.humidity(h_num))
    end
  end

  -- 6. Outdoor Temperature (child component)
  if topic_matches_field(base, prefs.outdoorTempSubTopic, topic) and device.profile.components.outdoorTemp then
    local out_raw = util.extract_value(payload, prefs.outdoorTempKey)
    local out_c = util.to_celsius(out_raw, unit)
    if out_c then
      device:emit_component_event(device.profile.components.outdoorTemp, capabilities.temperatureMeasurement.temperature({ value = out_c, unit = "C" }))
    end
  end

  -- 7. Fan Speed
  if topic_matches_field(base, prefs.fanSubTopic, topic) then
    local f_raw = util.extract_value(payload, prefs.fanKey)
    if f_raw then
      local f_norm = util.trim(f_raw):lower()
      pcall(function() device:emit_event(fan_cap.fanSpeed(f_norm)) end)
    end
  end

  -- 8. Child Switches (swingV, swingH, eco, boost)
  local child_map = {
    swingV = { sub = prefs.swingVSubTopic, key = prefs.swingVKey },
    swingH = { sub = prefs.swingHSubTopic, key = prefs.swingHKey },
    eco = { sub = prefs.ecoSubTopic, key = prefs.ecoKey },
    boost = { sub = prefs.boostSubTopic, key = prefs.boostKey }
  }
  for comp_id, spec in pairs(child_map) do
    if topic_matches_field(base, spec.sub, topic) and device.profile.components[comp_id] then
      local raw = util.extract_value(payload, spec.key)
      if raw ~= nil then
        if is_truthy(raw) then
          device:emit_component_event(device.profile.components[comp_id], capabilities.switch.switch.on())
        else
          device:emit_component_event(device.profile.components[comp_id], capabilities.switch.switch.off())
        end
      end
    end
  end
end

function handler.handle_command(driver, device, command)
  local prefs = device.preferences or {}
  local base = prefs.pubTopicBase or ""
  local qos = tonumber(prefs.qos) or 1
  local unit = prefs.tempUnit or "C"

  local comp = command.component
  local cap = command.capability
  local cmd = command.command

  local on_val = (prefs.onPayload and prefs.onPayload ~= "") and prefs.onPayload or "ON"
  local off_val = (prefs.offPayload and prefs.offPayload ~= "") and prefs.offPayload or "OFF"

  if cap == "switch" then
    local val = (cmd == "on") and on_val or off_val
    local sub_field = nil
    if comp == "main" then sub_field = prefs.powerPubTopic
    elseif comp == "swingV" then sub_field = prefs.swingVPubTopic
    elseif comp == "swingH" then sub_field = prefs.swingHPubTopic
    elseif comp == "eco" then sub_field = prefs.ecoPubTopic
    elseif comp == "boost" then sub_field = prefs.boostPubTopic
    end
    local pub = util.resolve_topic(base, sub_field)
    if pub ~= "" then driver:mqtt_publish(pub, val, false, qos) end
  elseif cap == "thermostatMode" and cmd == "setThermostatMode" then
    local mode = command.args and command.args.mode
    local pub = util.resolve_topic(base, prefs.modePubTopic)
    if mode and pub ~= "" then
      local mqtt_mode = (mode == "fanonly") and "fan_only" or mode
      driver:mqtt_publish(pub, mqtt_mode, false, qos)
    end
  elseif (cap == "thermostatCoolingSetpoint" and cmd == "setCoolingSetpoint")
      or (cap == "thermostatHeatingSetpoint" and cmd == "setHeatingSetpoint") then
    local sp_c = command.args and command.args.setpoint
    local pub = util.resolve_topic(base, prefs.targetPubTopic)
    if sp_c and pub ~= "" then
      local out_val = from_celsius(tonumber(sp_c), unit)
      driver:mqtt_publish(pub, tostring(out_val), false, qos)
    end
  elseif cap == "pizzaabout50657.fanspeed" and cmd == "setFanSpeed" then
    local speed = command.args and command.args.value
    local pub = util.resolve_topic(base, prefs.fanPubTopic)
    if speed and pub ~= "" then driver:mqtt_publish(pub, tostring(speed), false, qos) end
  end
end

return handler
