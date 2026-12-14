local capabilities = require "st.capabilities"
local util = require "util"

local mode_cap = capabilities["pizzaabout50657.modeselector"]

local handler = {}

local function emit_state(device, mode_key)
  device:set_field("current_mode", mode_key)
  if mode_key == "disarm" then
    device:emit_event(capabilities.switch.switch.off())
    device:emit_component_event(device.profile.components.armStay, capabilities.switch.switch.off())
    device:emit_component_event(device.profile.components.armAway, capabilities.switch.switch.off())
  elseif mode_key == "arm_stay" then
    device:emit_event(capabilities.switch.switch.on())
    device:emit_component_event(device.profile.components.armStay, capabilities.switch.switch.on())
    device:emit_component_event(device.profile.components.armAway, capabilities.switch.switch.off())
  elseif mode_key == "arm_away" then
    device:emit_event(capabilities.switch.switch.on())
    device:emit_component_event(device.profile.components.armStay, capabilities.switch.switch.off())
    device:emit_component_event(device.profile.components.armAway, capabilities.switch.switch.on())
  end
  device:emit_event(mode_cap.mode(mode_key))
end

function handler.init_defaults(device)
  device:emit_event(capabilities.switch.switch.off())
  device:emit_event(capabilities["pizzaabout50657.modeselector"].mode("disarm"))
  if device.profile.components.armStay then
    device:emit_component_event(device.profile.components.armStay, capabilities.switch.switch.off())
  end
  if device.profile.components.armAway then
    device:emit_component_event(device.profile.components.armAway, capabilities.switch.switch.off())
  end
end

function handler.handle_message(device, topic, payload)
  local prefs = device.preferences or {}
  local val = util.extract_value(payload, prefs.statusKey)
  if not val then return end

  if util.matches_list(val, prefs.exitDelayValues) then
    if util.matches_list(val, prefs.awayValues) then
      device:emit_event(capabilities.switch.switch.on())
      device:emit_component_event(device.profile.components.armAway, capabilities.switch.switch.on())
      device:emit_component_event(device.profile.components.armStay, capabilities.switch.switch.off())
    elseif util.matches_list(val, prefs.stayValues) then
      device:emit_event(capabilities.switch.switch.on())
      device:emit_component_event(device.profile.components.armStay, capabilities.switch.switch.on())
      device:emit_component_event(device.profile.components.armAway, capabilities.switch.switch.off())
    end
    device:set_field("current_mode", "exit_delay")
    device:emit_event(mode_cap.mode("exit_delay"))
  elseif util.matches_list(val, prefs.awayValues) then
    emit_state(device, "arm_away")
  elseif util.matches_list(val, prefs.stayValues) then
    emit_state(device, "arm_stay")
  elseif util.matches_list(val, prefs.disarmValues) then
    emit_state(device, "disarm")
  end
end

function handler.handle_command(driver, device, command)
  local prefs = device.preferences or {}
  local qos = tonumber(prefs.qos) or 1
  local pub = util.resolve_topic(prefs.pubTopicBase or "", prefs.pubTopic or "")
  local comp = command.component
  local cap = command.capability
  local cmd = command.command

  local target_payload = nil

  if cap == "switch" then
    if comp == "main" then
      if cmd == "on" then
        target_payload = util.trim(prefs.cmdArmStay)
      elseif cmd == "off" then
        target_payload = util.trim(prefs.cmdDisarm)
      end
    elseif comp == "armStay" and cmd == "on" then
      target_payload = util.trim(prefs.cmdArmStay)
    elseif comp == "armAway" and cmd == "on" then
      target_payload = util.trim(prefs.cmdArmAway)
    end
  elseif cap == "pizzaabout50657.modeselector" and cmd == "setMode" then
    local mode = command.args and command.args.value
    if mode == "arm_stay" then
      target_payload = util.trim(prefs.cmdArmStay)
    elseif mode == "arm_away" then
      target_payload = util.trim(prefs.cmdArmAway)
    elseif mode == "disarm" then
      target_payload = util.trim(prefs.cmdDisarm)
    end
  end

  if pub ~= "" and target_payload and target_payload ~= "" then
    driver:mqtt_publish(pub, target_payload, false, qos)
  else
    local cur = device:get_field("current_mode") or "disarm"
    emit_state(device, cur)
  end
end

return handler
