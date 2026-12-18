local capabilities = require "st.capabilities"
local util = require "util"

local mode_cap = capabilities["pizzaabout50657.humidifierMode"]
local slider_cap = capabilities["pizzaabout50657.clampedslider"]
local fan_cap = capabilities["pizzaabout50657.fanspeed"]
local tank_cap = capabilities["pizzaabout50657.tankEmpty"]
local status_cap = capabilities["pizzaabout50657.status"]
local display_cap = capabilities["pizzaabout50657.display"]
local sound_cap = capabilities["pizzaabout50657.sound"]
local ambient_cap = capabilities["pizzaabout50657.ambientLight"]

local handler = {}

handler.capabilities = {
  [capabilities.switch.ID] = { "on", "off" },
  [mode_cap.ID] = { "setMode" },
  [slider_cap.ID] = { "setSliderValue" },
  [fan_cap.ID] = { "setFanSpeed" },
  [display_cap.ID] = { "on", "off", "setSwitch" },
  [sound_cap.ID] = { "on", "off", "setSwitch" },
  [ambient_cap.ID] = { "setColor" }
}

local function is_truthy(val)
  return util.matches_list(val, "on,true,1,yes,active,open,detected,empty,alert,bright,dim")
end

local function topic_matches_field(base, sub_field, incoming_topic)
  local resolved = util.resolve_topic(base, sub_field)
  if resolved == "" then return false end
  return resolved == incoming_topic
end

local function parse_kv_map(csv)
  local fwd, rev = {}, {}
  if not csv or csv == "" then return fwd, rev end
  for pair in string.gmatch(csv, "[^,]+") do
    local k, v = pair:match("^%s*([^=]+)%s*=%s*(.-)%s*$")
    if k and v and k ~= "" and v ~= "" then
      local kl = k:lower()
      fwd[kl] = v
      rev[v:lower()] = kl
    end
  end
  return fwd, rev
end

local function parse_ambient_colors(csv)
  local labels, label_to_val, val_to_label = {}, {}, {}
  local src = (csv and util.trim(csv) ~= "") and csv or "Off=off,None=none,Red=red,Orange=orange,Yellow=yellow,Green=green,Cyan=cyan,Blue=blue,Purple=purple"
  for item in string.gmatch(src, "[^,]+") do
    local k, v = item:match("^%s*([^=]+)%s*=%s*(.-)%s*$")
    local label, val
    if k and v and util.trim(k) ~= "" and util.trim(v) ~= "" then
      label = util.trim(k)
      val = util.trim(v)
    else
      label = util.trim(item)
      val = label
    end
    if label ~= "" then
      table.insert(labels, label)
      label_to_val[label] = val
      val_to_label[val:lower()] = label
      val_to_label[label:lower()] = label
    end
  end
  if #labels == 0 then
    labels = { "Off" }
    label_to_val["Off"] = "off"
    val_to_label["off"] = "Off"
  end
  return labels, label_to_val, val_to_label
end

function handler.init_defaults(device)
  device:emit_event(capabilities.switch.switch.off())
  device:emit_event(capabilities.relativeHumidityMeasurement.humidity(45))
  device:emit_event(capabilities.temperatureMeasurement.temperature({ value = 20, unit = "C" }))
  device:emit_event(mode_cap.mode("auto"))
  device:emit_event(slider_cap.sliderValue(50))
  device:emit_event(fan_cap.fanSpeed("low"))
  device:emit_event(tank_cap.tankEmpty("ok"))
  device:emit_event(status_cap.status("Off"))
  device:emit_event(display_cap.switch.on())
  device:emit_event(sound_cap.switch.on())

  handler.configure_modes(device)

  local prefs = device.preferences or {}
  local labels = parse_ambient_colors(prefs.ambientColors)
  device:emit_event(ambient_cap.color(labels[1] or "Off"))
end

function handler.configure_modes(device)
  local prefs = device.preferences or {}
  local raw_fans = prefs.supportedFanSpeeds or "lowest,low,medium,high"
  local fan_list = {}
  local color_labels = parse_ambient_colors(prefs.ambientColors)

  device:emit_event(ambient_cap.supportedColors(color_labels, { visibility = { displayed = false } }))

  for item in string.gmatch(raw_fans, "[^,]+") do
    local fs = util.trim(item):lower()
    if fs ~= "" then table.insert(fan_list, fs) end
  end
  if #fan_list == 0 then fan_list = { "lowest", "low", "medium", "high" } end
  device:emit_event(fan_cap.supportedFanSpeeds(fan_list, { visibility = { displayed = false } }))
end

function handler.handle_message(device, topic, payload)
  local prefs = device.preferences or {}
  local base = prefs.subTopicBase or ""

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

  -- 2. Operating State (off, idle, humidifying)
  if topic_matches_field(base, prefs.opStateSubTopic, topic) then
    local os_raw = util.extract_value(payload, prefs.opStateKey)
    if os_raw ~= nil and os_raw ~= "" then
      local label = os_raw:sub(1, 1):upper() .. os_raw:sub(2):lower()
      device:emit_event(status_cap.status(label))
    end
  end

  -- 3. Mode (auto, manual, sleep)
  if topic_matches_field(base, prefs.modeSubTopic, topic) then
    local m_raw = util.extract_value(payload, prefs.modeKey)
    if m_raw ~= nil then
      local m_norm = util.trim(m_raw):lower()
      local _, rev = parse_kv_map(prefs.modePayloadMap)
      local mapped = rev[m_norm] or m_norm
      pcall(function() device:emit_event(mode_cap.mode(mapped)) end)
    end
  end

  -- 4. Target Humidity
  if topic_matches_field(base, prefs.targetSubTopic, topic) then
    local t_raw = util.extract_value(payload, prefs.targetKey)
    local t_num = tonumber(t_raw)
    if t_num then
      local t_min = tonumber(prefs.targetMin) or 20
      local t_max = tonumber(prefs.targetMax) or 80
      t_num = math.max(t_min, math.min(t_max, math.floor(t_num + 0.5)))
      device:emit_event(slider_cap.sliderValue(t_num))
    end
  end

  -- 5. Fan Speed
  if topic_matches_field(base, prefs.fanSubTopic, topic) then
    local f_raw = util.extract_value(payload, prefs.fanKey)
    if f_raw ~= nil then
      local f_norm = util.trim(f_raw):lower()
      local _, rev = parse_kv_map(prefs.fanPayloadMap)
      local mapped = rev[f_norm] or f_norm
      pcall(function() device:emit_event(fan_cap.fanSpeed(mapped)) end)
    end
  end

  -- 6. Current Humidity
  if topic_matches_field(base, prefs.humiditySubTopic, topic) then
    local h_raw = util.extract_value(payload, prefs.humidityKey)
    local h_num = tonumber(h_raw)
    if h_num then
      h_num = math.max(0, math.min(100, math.floor(h_num + 0.5)))
      device:emit_event(capabilities.relativeHumidityMeasurement.humidity(h_num))
    end
  end

  -- 7. Ambient Temperature
  if topic_matches_field(base, prefs.tempSubTopic, topic) then
    local tm_raw = util.extract_value(payload, prefs.tempKey)
    local tm_c = util.to_celsius(tm_raw, prefs.tempUnit or "C")
    if tm_c then
      device:emit_event(capabilities.temperatureMeasurement.temperature({ value = tm_c, unit = "C" }))
    end
  end

  -- 8. Water Tank Empty Alert
  if topic_matches_field(base, prefs.tankSubTopic, topic) then
    local tk_raw = util.extract_value(payload, prefs.tankKey)
    if tk_raw ~= nil then
      local state_val = is_truthy(tk_raw) and "alert" or "ok"
      device:emit_event(tank_cap.tankEmpty(state_val))
    end
  end

  -- 9. Display
  if topic_matches_field(base, prefs.displaySubTopic, topic) then
    local d_raw = util.extract_value(payload, prefs.displayKey)
    if d_raw ~= nil then
      if is_truthy(d_raw) then
        device:emit_event(display_cap.switch.on())
      else
        device:emit_event(display_cap.switch.off())
      end
    end
  end

  -- 10. Sound
  if topic_matches_field(base, prefs.soundSubTopic, topic) then
    local s_raw = util.extract_value(payload, prefs.soundKey)
    if s_raw ~= nil then
      if is_truthy(s_raw) then
        device:emit_event(sound_cap.switch.on())
      else
        device:emit_event(sound_cap.switch.off())
      end
    end
  end

  -- 11. Ambient Light
  if topic_matches_field(base, prefs.ambientSubTopic, topic) then
    local a_raw = util.extract_value(payload, prefs.ambientKey)
    if a_raw ~= nil and util.trim(a_raw) ~= "" then
      local trimmed = util.trim(a_raw)
      local _, _, val_to_label = parse_ambient_colors(prefs.ambientColors)
      local mapped_label = val_to_label[trimmed:lower()] or trimmed
      device:emit_event(ambient_cap.color(mapped_label))
    end
  end
end

function handler.handle_command(driver, device, command)
  local prefs = device.preferences or {}
  local base = prefs.pubTopicBase or ""
  local qos = tonumber(prefs.qos) or 1

  local cap = command.capability
  local cmd = command.command

  local on_val = (prefs.onPayload and prefs.onPayload ~= "") and prefs.onPayload or "ON"
  local off_val = (prefs.offPayload and prefs.offPayload ~= "") and prefs.offPayload or "OFF"

  if cap == "switch" then
    local val = (cmd == "on") and on_val or off_val
    local pub = util.resolve_topic(base, prefs.powerPubTopic)
    if pub ~= "" then driver:mqtt_publish(pub, val, false, qos) end

  elseif cap == "pizzaabout50657.display" then
    local target_on = (cmd == "on") or (cmd == "setSwitch" and command.args and command.args.value == "on")
    local val = target_on and on_val or off_val
    local pub = util.resolve_topic(base, prefs.displayPubTopic)
    if pub ~= "" then driver:mqtt_publish(pub, val, false, qos) end

  elseif cap == "pizzaabout50657.sound" then
    local target_on = (cmd == "on") or (cmd == "setSwitch" and command.args and command.args.value == "on")
    local val = target_on and on_val or off_val
    local pub = util.resolve_topic(base, prefs.soundPubTopic)
    if pub ~= "" then driver:mqtt_publish(pub, val, false, qos) end

  elseif cap == "pizzaabout50657.humidifierMode" and cmd == "setMode" then
    local mode = command.args and command.args.value
    local pub = util.resolve_topic(base, prefs.modePubTopic)
    if mode and pub ~= "" then
      local key_norm = util.trim(tostring(mode)):lower()
      local fwd, _ = parse_kv_map(prefs.modePayloadMap)
      local out_payload = fwd[key_norm] or tostring(mode)
      driver:mqtt_publish(pub, out_payload, false, qos)
    end

  elseif cap == "pizzaabout50657.clampedslider" and cmd == "setSliderValue" then
    local raw_target = tonumber(command.args and command.args.value)
    local pub = util.resolve_topic(base, prefs.targetPubTopic)
    if raw_target then
      local t_min = tonumber(prefs.targetMin) or 20
      local t_max = tonumber(prefs.targetMax) or 80
      local clamped = math.max(t_min, math.min(t_max, math.floor(raw_target + 0.5)))
      device:emit_event(slider_cap.sliderValue(clamped))
      if pub ~= "" then
        driver:mqtt_publish(pub, tostring(clamped), false, qos)
      end
    end

  elseif cap == "pizzaabout50657.fanspeed" and cmd == "setFanSpeed" then
    local speed = command.args and command.args.value
    local pub = util.resolve_topic(base, prefs.fanPubTopic)
    if speed and pub ~= "" then
      local key_norm = util.trim(tostring(speed)):lower()
      local fwd, _ = parse_kv_map(prefs.fanPayloadMap)
      local out_payload = fwd[key_norm] or tostring(speed)
      driver:mqtt_publish(pub, out_payload, false, qos)
    end

  elseif cap == "pizzaabout50657.ambientLight" and cmd == "setColor" then
    local selected_label = command.args and command.args.value
    local pub = util.resolve_topic(base, prefs.ambientPubTopic)
    if selected_label then
      local label_trimmed = util.trim(tostring(selected_label))
      device:emit_event(ambient_cap.color(label_trimmed))
      if pub ~= "" then
        local _, label_to_val = parse_ambient_colors(prefs.ambientColors)
        local out_payload = label_to_val[label_trimmed] or label_trimmed
        driver:mqtt_publish(pub, out_payload, false, qos)
      end
    end
  end
end

return handler
