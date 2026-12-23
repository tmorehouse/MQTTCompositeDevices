local capabilities = require "st.capabilities"
local util = require "util"

local target_cap = capabilities["pizzaabout50657.target"]
local mode_cap = capabilities.mode
local fan_cap = capabilities["pizzaabout50657.fanspeed"]
local bucket_cap = capabilities["pizzaabout50657.bucketFull"]
local filter_cap = capabilities["pizzaabout50657.cleanFilter"]

local DEFAULT_MODES = "manual,continuous,auto"

local handler = {}

handler.capabilities = {
  [capabilities.switch.ID] = { "on", "off" },
  [target_cap.ID] = { "setTargetValue" },
  [mode_cap.ID] = { "setMode" },
  [fan_cap.ID] = { "setFanSpeed" }
}

local function get_mode_map(prefs)
  local fallback = not util.is_empty(prefs.supportedModes) and prefs.supportedModes or DEFAULT_MODES
  return util.resolve_kv_map(prefs, "modePayloadMap", fallback)
end

function handler.init_defaults(device)
  device:emit_event(capabilities.switch.switch.off())
  device:emit_event(capabilities.relativeHumidityMeasurement.humidity(50))
  device:emit_event(capabilities.temperatureMeasurement.temperature({ value = 20, unit = "C" }))
  device:set_field("cur_target", 50)
  device:emit_event(target_cap.targetValue(50))
  device:emit_event(bucket_cap.bucketFull("ok"))
  device:emit_event(filter_cap.filterClean("ok"))
  handler.configure_modes(device)
end

function handler.configure_modes(device)
  local prefs = device.preferences or {}

  local _, _, mode_list = get_mode_map(prefs)
  if #mode_list > 0 then
    device:emit_event(mode_cap.supportedModes(mode_list, { visibility = { displayed = false } }))
  end

  local raw_fans = prefs.supportedFanSpeeds or "low,turbo"
  local fan_list = {}
  for item in string.gmatch(raw_fans, "[^,]+") do
    local fs = util.trim(item):lower()
    if fs ~= "" then table.insert(fan_list, fs) end
  end
  if #fan_list == 0 then fan_list = { "low", "turbo" } end
  device:emit_event(fan_cap.supportedFanSpeeds(fan_list, { visibility = { displayed = false } }))
end

function handler.handle_message(device, topic, payload)
  local prefs = device.preferences or {}
  local base = prefs.subTopicBase or ""

  -- 1. Power
  if util.topic_matches(base, prefs.powerSubTopic, topic) then
    local p_raw = util.extract_value(payload, prefs.powerKey)
    if p_raw ~= nil then
      if util.is_truthy(p_raw) then
        device:emit_event(capabilities.switch.switch.on())
      else
        device:emit_event(capabilities.switch.switch.off())
      end
    end
  end

  -- 2. Current Humidity
  if util.topic_matches(base, prefs.humiditySubTopic, topic) then
    local h_raw = util.extract_value(payload, prefs.humidityKey)
    local h_num = tonumber(h_raw)
    if h_num then
      h_num = math.max(0, math.min(100, math.floor(h_num + 0.5)))
      device:emit_event(capabilities.relativeHumidityMeasurement.humidity(h_num))
    end
  end

  -- 3. Ambient Temperature
  if util.topic_matches(base, prefs.tempSubTopic, topic) then
    local tm_raw = util.extract_value(payload, prefs.tempKey)
    local tm_c = util.to_celsius(tm_raw, prefs.tempUnit or "C")
    if tm_c then
      device:emit_event(capabilities.temperatureMeasurement.temperature({ value = tm_c, unit = "C" }))
    end
  end

  -- 4. Target Humidity (clamped & stepped)
  if util.topic_matches(base, prefs.targetSubTopic, topic) then
    local t_raw = util.extract_value(payload, prefs.targetKey)
    if t_raw ~= nil and tonumber(t_raw) then
      local snapped = util.clamp_step(t_raw, prefs.minTarget or 35, prefs.maxTarget or 85, prefs.stepTarget or 5)
      device:set_field("cur_target", snapped)
      device:emit_event(target_cap.targetValue(snapped))
    end
  end

  -- 5. Operating Mode
  if util.topic_matches(base, prefs.modeSubTopic, topic) then
    local m_raw = util.extract_value(payload, prefs.modeKey)
    if m_raw ~= nil then
      local m_trimmed = util.trim(tostring(m_raw))
      local _, rev = get_mode_map(prefs)
      local mapped = rev[m_trimmed:lower()] or m_trimmed
      pcall(function() device:emit_event(mode_cap.mode(mapped)) end)
    end
  end

  -- 6. Fan Speed
  if util.topic_matches(base, prefs.fanSubTopic, topic) then
    local f_raw = util.extract_value(payload, prefs.fanKey)
    if f_raw ~= nil then
      local f_norm = util.trim(tostring(f_raw)):lower()
      local _, rev = util.parse_kv_map(prefs.fanPayloadMap)
      local mapped = rev[f_norm] or f_norm
      pcall(function() device:emit_event(fan_cap.fanSpeed(mapped)) end)
    end
  end

  -- 7. Water Bucket Full Status
  if util.topic_matches(base, prefs.tankSubTopic, topic) then
    local tk_raw = util.extract_value(payload, prefs.tankKey)
    if tk_raw ~= nil then
      local state_val = util.is_truthy(tk_raw) and "alert" or "ok"
      device:emit_event(bucket_cap.bucketFull(state_val))
    end
  end

  -- 8. Clean Filter Status
  if util.topic_matches(base, prefs.filterSubTopic, topic) then
    local fl_raw = util.extract_value(payload, prefs.filterKey)
    if fl_raw ~= nil then
      local state_val = util.is_truthy(fl_raw) and "alert" or "ok"
      device:emit_event(filter_cap.filterClean(state_val))
    end
  end
end

function handler.handle_command(driver, device, command)
  local prefs = device.preferences or {}
  local base = prefs.pubTopicBase or ""
  local qos = tonumber(prefs.qos) or 1

  local cap = command.capability
  local cmd = command.command

  local on_val = not util.is_empty(prefs.onPayload) and prefs.onPayload or "ON"
  local off_val = not util.is_empty(prefs.offPayload) and prefs.offPayload or "OFF"

  if cap == "switch" then
    local val = (cmd == "on") and on_val or off_val
    local pub = util.resolve_topic(base, prefs.powerPubTopic)
    if pub ~= "" then driver:mqtt_publish(pub, val, false, qos) end
  elseif cap == "pizzaabout50657.target" and cmd == "setTargetValue" then
    local raw_val = tonumber(command.args and command.args.value)
    local min_v = tonumber(prefs.minTarget) or 35
    local max_v = tonumber(prefs.maxTarget) or 85
    local step_v = math.max(1, tonumber(prefs.stepTarget) or 5)
    local snapped = util.clamp_step(raw_val, min_v, max_v, step_v)
    device:set_field("cur_target", snapped)
    device:emit_event(target_cap.targetValue(snapped))
    local pub = util.resolve_topic(base, prefs.targetPubTopic)
    if pub ~= "" then driver:mqtt_publish(pub, tostring(snapped), false, qos) end
  elseif cap == mode_cap.ID and cmd == "setMode" then
    local mode_val = command.args and command.args.mode
    local pub = util.resolve_topic(base, prefs.modePubTopic)
    if mode_val ~= nil and pub ~= "" then
      local mode_str = util.trim(tostring(mode_val))
      local fwd = get_mode_map(prefs)
      local out_payload = fwd[mode_str:lower()] or mode_str
      driver:mqtt_publish(pub, out_payload, false, qos)
    end
  elseif cap == "pizzaabout50657.fanspeed" and cmd == "setFanSpeed" then
    local speed = command.args and command.args.value
    local pub = util.resolve_topic(base, prefs.fanPubTopic)
    if speed and pub ~= "" then
      local key_norm = util.trim(tostring(speed)):lower()
      local fwd, _ = util.parse_kv_map(prefs.fanPayloadMap)
      local out_payload = fwd[key_norm] or tostring(speed)
      driver:mqtt_publish(pub, out_payload, false, qos)
    end
  end
end

return handler
