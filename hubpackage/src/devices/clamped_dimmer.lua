local capabilities = require "st.capabilities"
local util = require "util"

local handler = {}

handler.capabilities = {
  [capabilities.switch.ID] = { "on", "off" },
  [capabilities.switchLevel.ID] = { "setLevel" }
}

local function emit_switch_state(device, state)
  device:set_field("current_switch_state", state)
  if state == "on" then
    device:emit_event(capabilities.switch.switch.on())
  else
    device:emit_event(capabilities.switch.switch.off())
  end
end

local function emit_level_state(device, pct)
  device:set_field("current_level", pct)
  device:emit_event(capabilities.switchLevel.level(pct))
end

local function has_value(val)
  return val ~= nil and util.trim(tostring(val)) ~= ""
end

local function pct_to_device(pct, min_v, max_v, step_v)
  pct = math.max(0, math.min(100, tonumber(pct) or 0))
  min_v = tonumber(min_v) or 0
  max_v = tonumber(max_v) or 100
  step_v = math.max(1, tonumber(step_v) or 1)
  if max_v <= min_v then return min_v end

  local raw
  if min_v >= 0 and max_v <= 100 then
    raw = pct
  else
    raw = min_v + ((pct / 100) * (max_v - min_v))
  end
  return util.clamp_step(raw, min_v, max_v, step_v)
end

local function device_to_pct(dev_val, min_v, max_v)
  local num = tonumber(dev_val) or 0
  min_v = tonumber(min_v) or 0
  max_v = tonumber(max_v) or 100
  if max_v <= min_v then return 0 end

  if min_v >= 0 and max_v <= 100 then
    return math.max(0, math.min(100, math.floor(num + 0.5)))
  end
  local pct = ((num - min_v) / (max_v - min_v)) * 100
  return math.max(0, math.min(100, math.floor(pct + 0.5)))
end

function handler.init_defaults(device)
  emit_switch_state(device, "off")
  emit_level_state(device, 0)
end

function handler.handle_message(device, topic, payload)
  local prefs = device.preferences or {}
  local base = prefs.subTopicBase or ""

  if not util.topic_matches(base, prefs.subTopic, topic) then
    return
  end

  local min_v = tonumber(prefs.minVal) or 0
  local max_v = tonumber(prefs.maxVal) or 100
  local step_v = tonumber(prefs.stepVal) or 1

  local lvl_raw = util.extract_value(payload, prefs.levelKey)
  local lvl_num = tonumber(lvl_raw)
  local snapped = nil

  if lvl_num ~= nil then
    snapped = util.clamp_step(lvl_num, min_v, max_v, step_v)
    local pct = device_to_pct(snapped, min_v, max_v)
    emit_level_state(device, pct)
  end

  local use_power_key = has_value(prefs.powerKey) and (has_value(prefs.onValues) or has_value(prefs.offValues))
  if use_power_key then
    local p_raw = util.extract_value(payload, prefs.powerKey)
    if has_value(p_raw) then
      if has_value(prefs.onValues) and util.matches_list(p_raw, prefs.onValues) then
        emit_switch_state(device, "on")
      elseif has_value(prefs.offValues) and util.matches_list(p_raw, prefs.offValues) then
        emit_switch_state(device, "off")
      end
    end
  elseif snapped ~= nil then
    if snapped > min_v or snapped > 0 then
      emit_switch_state(device, "on")
    else
      emit_switch_state(device, "off")
    end
  end
end

function handler.handle_command(driver, device, command)
  local prefs = device.preferences or {}
  local qos = tonumber(prefs.qos) or 0
  local base = prefs.pubTopicBase or ""
  local pub = util.resolve_topic(base, prefs.pubTopic or "")
  local power_pub = util.resolve_topic(base, prefs.powerPubTopic or "")
  local min_v = tonumber(prefs.minVal) or 0
  local max_v = tonumber(prefs.maxVal) or 100
  local step_v = tonumber(prefs.stepVal) or 1

  local cap = command.capability
  local cmd = command.command

  if cap == "switch" then
    local target_payload = nil
    if cmd == "on" then
      target_payload = util.trim(prefs.cmdOn or "")
    elseif cmd == "off" then
      target_payload = util.trim(prefs.cmdOff or "")
    end

    if power_pub ~= "" and target_payload and target_payload ~= "" then
      driver:mqtt_publish(power_pub, target_payload, false, qos)
    elseif pub ~= "" then
      local target = (cmd == "on") and max_v or min_v
      driver:mqtt_publish(pub, tostring(target), false, qos)
    else
      local cur = device:get_field("current_switch_state") or "off"
      emit_switch_state(device, cur)
    end
  elseif cap == "switchLevel" and cmd == "setLevel" then
    local req_pct = command.args and command.args.level
    local snapped = pct_to_device(req_pct, min_v, max_v, step_v)
    if pub ~= "" then
      driver:mqtt_publish(pub, tostring(snapped), false, qos)
    else
      local cur_lvl = device:get_field("current_level") or 0
      emit_level_state(device, cur_lvl)
    end
  end
end

return handler
