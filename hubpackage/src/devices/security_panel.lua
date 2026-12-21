local capabilities = require "st.capabilities"
local json = require "st.json"
local util = require "util"

local status_cap = capabilities["pizzaabout50657.status"]
local bypass_cap = capabilities["pizzaabout50657.bypassOpenZones"]

local ERR_PREFIX = "\u{26A0}\u{FE0F} " -- Escaped Triangle emoji prefix for error status text

local handler = {}

handler.capabilities = {
  [capabilities.securitySystem.ID] = { "armStay", "armAway", "disarm" },
  [bypass_cap.ID] = { "on", "off", "setSwitch" }
}

local function has_text(val)
  return val ~= nil and util.trim(tostring(val)) ~= ""
end

local function is_valid_bypass_stay(prefs)
  return has_text(prefs.cmdArmStay) and has_text(prefs.cmdBypassArmStay)
end

local function is_valid_bypass_away(prefs)
  return has_text(prefs.cmdArmAway) and has_text(prefs.cmdBypassArmAway)
end

local function has_any_valid_bypass(prefs)
  return is_valid_bypass_stay(prefs) or is_valid_bypass_away(prefs)
end

local function emit_panel_state(device, sec_status, text_label)
  device:set_field("current_sec_status", sec_status)
  device:set_field("current_text_label", text_label)
  device:emit_event(capabilities.securitySystem.securitySystemStatus(sec_status, { state_change = true }))
  device:emit_event(status_cap.status(text_label))
end

local function set_bypass_state(device, is_on)
  device:set_field("bypass_open_zones", is_on and true or false)
  if is_on then
    device:emit_event(bypass_cap.switch.on({ state_change = true }))
  else
    device:emit_event(bypass_cap.switch.off({ state_change = true }))
  end
end

local function cache_zone_name(device, topic, payload)
  local prefs = device.preferences or {}
  local zone_id = util.extract_value(payload, prefs.zoneIdKey)
  if not zone_id or util.trim(zone_id) == "" then
    local base = prefs.subTopicBase or ""
    zone_id = util.extract_topic_wildcard(base, prefs.zonesSubTopic, topic)
  end
  local name = util.extract_value(payload, prefs.zoneNameKey)
  if not zone_id or not name then return end

  local id_str = util.trim(tostring(zone_id))
  local name_str = util.trim(tostring(name))
  if id_str == "" or name_str == "" then return end

  local map = device:get_field("zone_names") or {}
  if map[id_str] ~= name_str then
    map[id_str] = name_str
    device:set_field("zone_names", map, { persist = true })
  end
end


local function format_open_zones(device, payload, key_path)
  if not key_path or util.trim(key_path) == "" then return nil end

  local zones = util.extract_raw(payload, util.trim(key_path))
  if type(zones) ~= "table" or #zones == 0 then return nil end

  local map = device:get_field("zone_names") or {}
  local labels = {}

  for _, z in ipairs(zones) do
    if type(z) == "table" then
      local id = z.id or z.zone_id
      local name = z.name or (id and map[util.trim(tostring(id))])
      if name and util.trim(tostring(name)) ~= "" then
        table.insert(labels, util.trim(tostring(name)))
      elseif id then
        table.insert(labels, "Zone " .. util.trim(tostring(id)))
      end
    else
      local id_str = util.trim(tostring(z))
      table.insert(labels, map[id_str] or ("Zone " .. id_str))
    end
  end

  if #labels == 0 then return nil end
  return table.concat(labels, ", ")
end

function handler.configure_modes(device)
  local prefs = device.preferences or {}
  local cmds = {}
  if has_text(prefs.cmdArmStay) then
    table.insert(cmds, "armStay")
  end
  if has_text(prefs.cmdArmAway) then
    table.insert(cmds, "armAway")
  end
  if has_text(prefs.cmdDisarm) then
    table.insert(cmds, "disarm")
  end

  device:emit_event(
    capabilities.securitySystem.supportedSecuritySystemCommands(
      cmds, 
      { visibility = { displayed = false } }
    )
  )
  device:emit_event(
    capabilities.securitySystem.supportedSecuritySystemStatuses(
      { "armedStay", "armedAway", "disarmed" }, 
      { visibility = { displayed = false } }
    )
  )
end

function handler.init_defaults(device)
  handler.configure_modes(device)

  set_bypass_state(device, false)
  if device:get_latest_state("main", capabilities.securitySystem.ID, "securitySystemStatus") == nil then
    emit_panel_state(device, "disarmed", "Disarmed")
  end
  if device:get_latest_state("main", capabilities.securitySystem.ID, "sensorStatus") == nil then
    device:emit_event(capabilities.securitySystem.sensorStatus({
      value = "ready",
      data = { openSensors = {} }
    }))
  end
  if device:get_latest_state("main", capabilities.powerSource.ID, "powerSource") == nil then
    device:emit_event(capabilities.powerSource.powerSource.unknown())
  end
  if device:get_latest_state("main", capabilities.battery.ID, "battery") == nil then
    device:emit_event(capabilities.battery.battery(100))
  end
  if device:get_latest_state("main", capabilities.tamperAlert.ID, "tamper") == nil then
    device:emit_event(capabilities.tamperAlert.tamper.clear())
  end
end

function handler.handle_message(device, topic, payload)
  local prefs = device.preferences or {}
  local base = prefs.subTopicBase or ""

  -- 1. Partition Topic (arming status)
  if util.topic_matches(base, prefs.subTopic, topic) then
    local val = util.extract_value(payload, prefs.statusKey)
    if val and val ~= "" then
      local is_delay = util.matches_list(val, prefs.exitDelayValues)
      if util.matches_list(val, prefs.awayValues) then
        emit_panel_state(device, "armedAway", is_delay and "Exit Delay (Away)" or "Armed Away")
        set_bypass_state(device, false)
      elseif util.matches_list(val, prefs.stayValues) then
        emit_panel_state(device, "armedStay", is_delay and "Exit Delay (Stay)" or "Armed Stay")
        set_bypass_state(device, false)
      elseif is_delay then
        local cur = device:get_field("current_sec_status") or "disarmed"
        emit_panel_state(device, cur, "Exit Delay")
      elseif util.matches_list(val, prefs.disarmValues) then
        emit_panel_state(device, "disarmed", "Disarmed")
        set_bypass_state(device, false)
      else
        local pretty = val:gsub("_", " ")
        pretty = pretty:sub(1, 1):upper() .. pretty:sub(2)
        device:emit_event(status_cap.status(pretty))
      end
    end
  end

  -- 2. Panel Settings Topic (AC mains, battery, tamper)
  if util.topic_matches(base, prefs.settingsSubTopic, topic) then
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

  -- 3. Command Response Topic
  if util.topic_matches(base, prefs.responseSubTopic, topic) then
    local succ_raw = util.extract_value(payload, prefs.responseSuccessKey)
    set_bypass_state(device, false)
    if succ_raw ~= nil and util.trim(succ_raw) ~= "" then
      if not util.matches_list(succ_raw, prefs.responseSuccessValues) then
        local cur_sec = device:get_field("current_sec_status") or "disarmed"
        local err_raw = util.extract_value(payload, prefs.responseErrorKey)
        local err_text = (err_raw and util.trim(err_raw) ~= "") and util.trim(err_raw) or "Command Failed"

        local zones_text = format_open_zones(device, payload, prefs.responseOpenZonesKey)
        if zones_text then
          err_text = ERR_PREFIX .. "Open: " .. zones_text
        else
          err_text = ERR_PREFIX .. err_text
        end
        emit_panel_state(device, cur_sec, err_text)
      end
    end
  end
        
  -- 4. Zones Wildcard Topic (zone_names hash cache from retained MQTT messages)
  if prefs.zonesSubTopic and util.trim(prefs.zonesSubTopic) ~= "" then
    if util.topic_matches(base, prefs.zonesSubTopic, topic) then
      cache_zone_name(device, topic, payload)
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
    local is_disarmed = (device:get_field("current_sec_status") or "disarmed") == "disarmed"
    if target_on and is_disarmed and has_any_valid_bypass(prefs) then
      set_bypass_state(device, true)
    else
      set_bypass_state(device, false)
    end
    return
  end

  if cap ~= "securitySystem" then
    return
  end

  local bypass_active = (device:get_field("bypass_open_zones") == true)
  local target_payload = nil

  if cmd == "armStay" then
    if bypass_active then
      if is_valid_bypass_stay(prefs) then
        target_payload = util.trim(prefs.cmdBypassArmStay)
      end
    elseif has_text(prefs.cmdArmStay) then
      target_payload = util.trim(prefs.cmdArmStay)
    end
  elseif cmd == "armAway" then
    if bypass_active then
      if is_valid_bypass_away(prefs) then
        target_payload = util.trim(prefs.cmdBypassArmAway)
      end
    elseif has_text(prefs.cmdArmAway) then
      target_payload = util.trim(prefs.cmdArmAway)
    end
  elseif cmd == "disarm" then
    if has_text(prefs.cmdDisarm) then
      target_payload = util.trim(prefs.cmdDisarm)
    end
  end

  if bypass_active then
    set_bypass_state(device, false)
  end

  if pub ~= "" and target_payload and target_payload ~= "" then
    driver:mqtt_publish(pub, target_payload, false, qos)
  end
end

return handler
