local capabilities = require "st.capabilities"
local util = require "util"

local status_cap = capabilities["pizzaabout50657.status"]
local bypass_cap = capabilities["pizzaabout50657.bypassOpenZones"]

local handler = {}

handler.capabilities = {
  [capabilities.securitySystem.ID] = { "armStay", "armAway", "disarm" },
  [bypass_cap.ID] = { "on", "off", "setSwitch" }
}

local function topic_matches_field(base, sub_field, incoming_topic)
  local resolved = util.resolve_topic(base, sub_field)
  if resolved == "" then return false end
  return resolved == incoming_topic
end

local function emit_panel_state(device, sec_status, text_label)
  device:set_field("current_sec_status", sec_status)
  device:set_field("current_text_label", text_label)
  device:emit_event(capabilities.securitySystem.securitySystemStatus(sec_status))
  device:emit_event(status_cap.status(text_label))
end

local function set_bypass_state(device, is_on)
  device:set_field("bypass_open_zones", is_on and true or false)
  if is_on then
    device:emit_event(bypass_cap.switch.on())
  else
    device:emit_event(bypass_cap.switch.off())
  end
end

function handler.configure_modes(device)
  local prefs = device.preferences or {}
  local cmds = {}
  if (prefs.cmdArmStay and util.trim(prefs.cmdArmStay) ~= "") or (prefs.cmdBypassArmStay and util.trim(prefs.cmdBypassArmStay) ~= "") then
    table.insert(cmds, "armStay")
  end
  if (prefs.cmdArmAway and util.trim(prefs.cmdArmAway) ~= "") or (prefs.cmdBypassArmAway and util.trim(prefs.cmdBypassArmAway) ~= "") then
    table.insert(cmds, "armAway")
  end
  if prefs.cmdDisarm and util.trim(prefs.cmdDisarm) ~= "" then
    table.insert(cmds, "disarm")
  end
  if #cmds == 0 then
    cmds = { "armStay", "armAway" }
  end
  device:emit_event(capabilities.securitySystem.supportedSecuritySystemCommands(cmds, { visibility = { displayed = false } }))
  device:emit_event(capabilities.securitySystem.supportedSecuritySystemStatuses({ "armedStay", "armedAway", "disarmed" }, { visibility = { displayed = false } }))
end

function handler.init_defaults(device)
  handler.configure_modes(device)
  emit_panel_state(device, "disarmed", "Disarmed")
  set_bypass_state(device, false)
  device:emit_event(capabilities.securitySystem.alarm("none"))
  device:emit_event(capabilities.powerSource.powerSource.mains())
  device:emit_event(capabilities.battery.battery(100))
  device:emit_event(capabilities.tamperAlert.tamper.clear())
end

function handler.handle_message(device, topic, payload)
  local prefs = device.preferences or {}
  local base = prefs.subTopicBase or ""

  -- 1. Partition Topic (arming status + alarm_state)
  if topic_matches_field(base, prefs.subTopic, topic) then
    local val = util.extract_value(payload, prefs.statusKey)
    if val and val ~= "" then
      local is_delay = util.matches_list(val, prefs.exitDelayValues)
      if util.matches_list(val, prefs.awayValues) then
        emit_panel_state(device, "armedAway", is_delay and "Exit Delay (Away)" or "Armed Away")
      elseif util.matches_list(val, prefs.stayValues) then
        emit_panel_state(device, "armedStay", is_delay and "Exit Delay (Stay)" or "Armed Stay")
      elseif is_delay then
        local cur = device:get_field("current_sec_status") or "disarmed"
        emit_panel_state(device, cur, "Exit Delay")
      elseif util.matches_list(val, prefs.disarmValues) then
        emit_panel_state(device, "disarmed", "Disarmed")
      else
        local pretty = val:gsub("_", " ")
        pretty = pretty:sub(1, 1):upper() .. pretty:sub(2)
        device:emit_event(status_cap.status(pretty))
      end
    end

    local alarm_raw = util.extract_value(payload, prefs.alarmKey)
    if alarm_raw ~= nil and util.trim(alarm_raw) ~= "" then
      local a_norm = util.trim(alarm_raw):lower()
      if a_norm == "none" or a_norm == "clear" or a_norm == "false" or a_norm == "0" then
        device:emit_event(capabilities.securitySystem.alarm("none"))
      else
        device:emit_event(capabilities.securitySystem.alarm(util.trim(alarm_raw)))
      end
    end
  end

  -- 2. Panel Settings Topic (AC mains, battery, tamper)
  if topic_matches_field(base, prefs.settingsSubTopic, topic) then
    local ac_raw = util.extract_value(payload, prefs.acKey)
    if ac_raw ~= nil and util.trim(ac_raw) ~= "" then
      if util.matches_list(ac_raw, prefs.acMainsValues) then
        device:emit_event(capabilities.powerSource.powerSource.mains())
      elseif util.matches_list(ac_raw, prefs.acFailValues) then
        device:emit_event(capabilities.powerSource.powerSource.battery())
      end
    end

    local bat_raw = util.extract_value(payload, prefs.batteryKey)
    if bat_raw ~= nil and util.trim(bat_raw) ~= "" then
      local num = tonumber(bat_raw)
      if num then
        num = math.max(0, math.min(100, math.floor(num + 0.5)))
        device:emit_event(capabilities.battery.battery(num))
      elseif util.matches_list(bat_raw, prefs.batteryOkValues) then
        device:emit_event(capabilities.battery.battery(100))
      elseif util.matches_list(bat_raw, prefs.batteryLowValues) then
        device:emit_event(capabilities.battery.battery(10))
      end
    end

    local tamp_raw = util.extract_value(payload, prefs.tamperKey)
    if tamp_raw ~= nil and util.trim(tamp_raw) ~= "" then
      if util.matches_list(tamp_raw, prefs.tamperDetectedValues) then
        device:emit_event(capabilities.tamperAlert.tamper.detected())
      elseif util.matches_list(tamp_raw, prefs.tamperClearValues) then
        device:emit_event(capabilities.tamperAlert.tamper.clear())
      end
    end
  end

  if topic_matches_field(base, prefs.responseSubTopic, topic) then
    local succ_raw = util.extract_value(payload, prefs.responseSuccessKey)
    if succ_raw ~= nil and util.trim(succ_raw) ~= "" then
      if not util.matches_list(succ_raw, prefs.responseSuccessValues) then
        local cur_sec = device:get_field("current_sec_status") or "disarmed"
        local err_raw = util.extract_value(payload, prefs.responseErrorKey)
        local err_text = (err_raw and util.trim(err_raw) ~= "") and util.trim(err_raw) or "Command Failed"
        emit_panel_state(device, cur_sec, err_text)
      end
    end
  end
end

function handler.handle_command(driver, device, command)
  local prefs = device.preferences or {}
  local qos = tonumber(prefs.qos) or 0
  local pub = util.resolve_topic(prefs.pubTopicBase or "", prefs.pubTopic or "")
  local cap = command.capability
  local cmd = command.command

  if cap == bypass_cap.ID then
    local target_on = (cmd == "on") or (cmd == "setSwitch" and command.args and command.args.value == "on")
    set_bypass_state(device, target_on)
    return
  end

  local target_payload = nil
  local used_bypass = false

  if cap == "securitySystem" then
    local bypass_active = (device:get_field("bypass_open_zones") == true)
    if cmd == "armStay" then
      if bypass_active and prefs.cmdBypassArmStay and util.trim(prefs.cmdBypassArmStay) ~= "" then
        target_payload = util.trim(prefs.cmdBypassArmStay)
        used_bypass = true
      else
        target_payload = util.trim(prefs.cmdArmStay)
      end
    elseif cmd == "armAway" then
      if bypass_active and prefs.cmdBypassArmAway and util.trim(prefs.cmdBypassArmAway) ~= "" then
        target_payload = util.trim(prefs.cmdBypassArmAway)
        used_bypass = true
      else
        target_payload = util.trim(prefs.cmdArmAway)
      end
    elseif cmd == "disarm" then
      target_payload = util.trim(prefs.cmdDisarm)
    end
  end

  if pub ~= "" and target_payload and target_payload ~= "" then
    driver:mqtt_publish(pub, target_payload, false, qos)
    if used_bypass then
      set_bypass_state(device, false)
    end
  else
    local cur_sec = device:get_field("current_sec_status") or "disarmed"
    local cur_txt = device:get_field("current_text_label") or "Disarmed"
    emit_panel_state(device, cur_sec, cur_txt)
  end
end

return handler
