local capabilities = require "st.capabilities"
local util = require "util"

local handler = {}

handler.capabilities = {
  [capabilities.switch.ID] = { "on", "off" }
}

local function emit_switch_state(device, state)
  device:set_field("current_switch_state", state)
  if state == "on" then
    device:emit_event(capabilities.switch.switch.on())
  else
    device:emit_event(capabilities.switch.switch.off())
  end
end

function handler.init_defaults(device)
  emit_switch_state(device, "off")
end

function handler.handle_message(device, topic, payload)
  local prefs = device.preferences or {}
  local base = prefs.subTopicBase or ""

  if not util.topic_matches(base, prefs.subTopic, topic) then
    return
  end

  local val = util.extract_value(payload, prefs.statusKey)
  if not val or val == "" then
    return
  end

  if util.matches_list(val, prefs.onValues) then
    emit_switch_state(device, "on")
  elseif util.matches_list(val, prefs.offValues) then
    emit_switch_state(device, "off")
  end
end

function handler.handle_command(driver, device, command)
  local prefs = device.preferences or {}
  local qos = tonumber(prefs.qos) or 0
  local pub = util.resolve_topic(prefs.pubTopicBase or "", prefs.pubTopic or "")
  local cmd = command.command

  local target_payload = nil
  if cmd == "on" then
    target_payload = util.trim(prefs.cmdOn or "")
  elseif cmd == "off" then
    target_payload = util.trim(prefs.cmdOff or "")
  end

  if pub ~= "" and target_payload and target_payload ~= "" then
    driver:mqtt_publish(pub, target_payload, false, qos)
  else
    -- Read-only or disabled command: snap back to last confirmed MQTT state
    local cur = device:get_field("current_switch_state") or "off"
    emit_switch_state(device, cur)
  end
end

return handler
