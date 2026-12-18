local capabilities = require "st.capabilities"
local util = require "util"

local handler = {}

handler.capabilities = {
  [capabilities.switch.ID] = { "on", "off" },
  [capabilities.switchLevel.ID] = { "setLevel" }
}

local function is_truthy(val)
  return util.matches_list(val, "on,true,1,yes,active,open,detected")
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
  device:emit_event(capabilities.switch.switch.off())
  device:emit_event(capabilities.switchLevel.level(0))
end

function handler.handle_message(device, topic, payload)
  local prefs = device.preferences or {}
  local min_v = tonumber(prefs.minVal) or 0
  local max_v = tonumber(prefs.maxVal) or 100
  local step_v = tonumber(prefs.stepVal) or 1

  local lvl_raw = util.extract_value(payload, prefs.levelKey)
  local lvl_num = tonumber(lvl_raw)
  local snapped = nil

  if lvl_num ~= nil then
    snapped = util.clamp_step(lvl_num, min_v, max_v, step_v)
    local pct = device_to_pct(snapped, min_v, max_v)
    device:emit_event(capabilities.switchLevel.level(pct))
  end

  if prefs.powerKey and util.trim(prefs.powerKey) ~= "" then
    local p_raw = util.extract_value(payload, prefs.powerKey)
    if p_raw ~= nil then
      if is_truthy(p_raw) then
        device:emit_event(capabilities.switch.switch.on())
      else
        device:emit_event(capabilities.switch.switch.off())
      end
    end
  elseif snapped ~= nil then
    if snapped > min_v or snapped > 0 then
      device:emit_event(capabilities.switch.switch.on())
    else
      device:emit_event(capabilities.switch.switch.off())
    end
  end
end

function handler.handle_command(driver, device, command)
  local prefs = device.preferences or {}
  local base = prefs.pubTopicBase or ""
  local pub = util.resolve_topic(base, prefs.pubTopic or "")
  local power_pub = util.resolve_topic(base, prefs.powerPubTopic or "")
  local qos = tonumber(prefs.qos) or 1
  local min_v = tonumber(prefs.minVal) or 0
  local max_v = tonumber(prefs.maxVal) or 100
  local step_v = tonumber(prefs.stepVal) or 1

  local cap = command.capability
  local cmd = command.command

  if cap == "switch" then
    local is_on = (cmd == "on")
    if power_pub ~= "" then
      driver:mqtt_publish(power_pub, is_on and "ON" or "OFF", false, qos)
    elseif pub ~= "" then
      local target = is_on and max_v or min_v
      driver:mqtt_publish(pub, tostring(target), false, qos)
    end
    device:emit_event(is_on and capabilities.switch.switch.on() or capabilities.switch.switch.off())
  elseif cap == "switchLevel" and cmd == "setLevel" then
    local req_pct = command.args and command.args.level
    local snapped = pct_to_device(req_pct, min_v, max_v, step_v)
    local out_pct = device_to_pct(snapped, min_v, max_v)
    device:emit_event(capabilities.switchLevel.level(out_pct))
    if pub ~= "" then
      driver:mqtt_publish(pub, tostring(snapped), false, qos)
    end
  end
end

return handler
