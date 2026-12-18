local Driver = require "st.driver"
local capabilities = require "st.capabilities"
local log = require "log"

local mqtt = require "mqtt"
local util = require "util"

local security_panel = require "devices.security_panel"
local multisensor = require "devices.multisensor"
local weather_station = require "devices.weather_station"
local dehumidifier = require "devices.dehumidifier"
local humidifier = require "devices.humidifier"
local ac_heatpump = require "devices.ac_heatpump"
local clamped_dimmer = require "devices.clamped_dimmer"
local gas_meter = require "devices.gas_meter"

local create_cap = capabilities["pizzaabout50657.createcomposite"]
local status_cap = capabilities["pizzaabout50657.status"]
local refresh_cap = capabilities["pizzaabout50657.refresh"]

local PROFILE_MAP = {
  security_panel = { profile = "mqtt-security-panel.v1", label = "MQTT Security Panel" },
  motion_multisensor = { profile = "mqtt-motion-multi.v1", label = "MQTT Motion Multi-Sensor" },
  smoke_multisensor = { profile = "mqtt-smoke-multi.v1", label = "MQTT Smoke Multi-Sensor" },
  contact_multisensor = { profile = "mqtt-contact-multi.v1", label = "MQTT Contact Multi-Sensor" },
  water_multisensor = { profile = "mqtt-water-multi.v1", label = "MQTT Water Multi-Sensor" },
  dehumidifier = { profile = "mqtt-dehumidifier.v1", label = "MQTT Dehumidifier" },
  humidifier = { profile = "mqtt-humidifier.v1", label = "MQTT Humidifier" },
  ac_heatpump = { profile = "mqtt-ac-heatpump.v1", label = "MQTT AC / Heat Pump" },
  weather_station = { profile = "mqtt-weather-station.v1", label = "MQTT Weather Station" },
  clamped_dimmer = { profile = "mqtt-clamped-dimmer.v1", label = "MQTT Clamped Dimmer" },
  gas_meter = { profile = "mqtt-gas-meter.v1", label = "MQTT Gas Meter" }
}

local HANDLER_BY_PROFILE = {
  ["mqtt-security-panel.v1"] = security_panel,
  ["mqtt-motion-multi.v1"] = multisensor,
  ["mqtt-smoke-multi.v1"] = multisensor,
  ["mqtt-contact-multi.v1"] = multisensor,
  ["mqtt-water-multi.v1"] = multisensor,
  ["mqtt-dehumidifier.v1"] = dehumidifier,
  ["mqtt-humidifier.v1"] = humidifier,
  ["mqtt-ac-heatpump.v1"] = ac_heatpump,
  ["mqtt-weather-station.v1"] = weather_station,
  ["mqtt-clamped-dimmer.v1"] = clamped_dimmer,
  ["mqtt-gas-meter.v1"] = gas_meter
}

local mqtt_client = nil
local registered_sock = nil
local creator_device = nil
local reconnecting = false

local function topic_matches(sub, topic)
  if sub == topic then return true end
  local pattern = "^" .. sub:gsub("([%.%+%-%^%$%(%)%%])", "%%%1")
  pattern = pattern:gsub("%%%+", "[^/]+")
  pattern = pattern:gsub("#$", ".*")
  pattern = pattern .. "$"
  return topic:match(pattern) ~= nil
end

local function get_profile_name(device)
  if device.profile and device.profile.name then
    return device.profile.name
  end
  local dni = device.device_network_id or ""
  local key = dni:match("^mqtt%-comp%-([a-z_]+)%-%d+$")
  if key and PROFILE_MAP[key] then
    return PROFILE_MAP[key].profile
  end
  return ""
end

local function get_handler(device)
  return HANDLER_BY_PROFILE[get_profile_name(device)]
end

local function get_device_sub_topics(device)
  local prefs = device.preferences or {}
  local base = prefs.subTopicBase or ""
  local topics = {}
  local seen = {}

  local function add_t(t)
    if t ~= "" and not t:find("xxxxx", 1, true) and not seen[t] then
      seen[t] = true
      table.insert(topics, t)
    end
  end

  if prefs.subTopic then
    add_t(util.resolve_topic(base, prefs.subTopic))
  end
  for k, v in pairs(prefs) do
    if k:match("SubTopic$") and type(v) == "string" then
      add_t(util.resolve_topic(base, v))
    end
  end
  return topics
end

local function init_defaults(device)
  local h = get_handler(device)
  if h and h.init_defaults then
    h.init_defaults(device)
  end
end

local function subscribe_all_devices(driver)
  if not mqtt_client or not mqtt_client.connected then return end
  local seen = {}
  local count = 0
  for _, dev in ipairs(driver:get_devices()) do
    if dev.device_network_id ~= "mqtt-composite-creator" then
      local dev_topics = get_device_sub_topics(dev)
      if #dev_topics > 0 then
        count = count + 1
        for _, sub in ipairs(dev_topics) do
          if not seen[sub] then
            mqtt_client:subscribe(sub)
            seen[sub] = true
          end
        end
      end
    end
  end
  if creator_device then
    creator_device:emit_event(status_cap.status(string.format("Connected (%d devices)", count)))
  end
end

local function on_mqtt_message(driver, topic, payload)
  log.info(string.format("MQTT RX [%s]: %s", tostring(topic), tostring(payload)))
  for _, dev in ipairs(driver:get_devices()) do
    if dev.device_network_id ~= "mqtt-composite-creator" then
      local matched = false
      for _, sub in ipairs(get_device_sub_topics(dev)) do
        if topic_matches(sub, topic) then
          matched = true
          break
        end
      end
      if matched then
        local h = get_handler(dev)
        if h and h.handle_message then
          local ok, err = pcall(h.handle_message, dev, topic, payload)
          if not ok then
            log.error("Handler error for " .. tostring(dev.label) .. ": " .. tostring(err))
          end
        end
      end
    end
  end
end

local function unregister_mqtt_socket(driver)
  if registered_sock then
    pcall(function() driver:unregister_channel_handler(registered_sock) end)
    registered_sock = nil
  end
end

local function schedule_reconnect(driver)
  unregister_mqtt_socket(driver)
  if reconnecting or not creator_device then return end
  reconnecting = true
  local delay = tonumber(creator_device.preferences and creator_device.preferences.reconndelay) or 15
  creator_device:emit_event(status_cap.status("Reconnecting in " .. delay .. "s..."))
  driver:call_with_delay(delay, function()
    reconnecting = false
    driver:connect_mqtt()
  end)
end

local function connect_mqtt(driver)
  if not creator_device then return end
  unregister_mqtt_socket(driver)
  local prefs = creator_device.preferences or {}
  local host = util.trim(prefs.broker)
  local port = tonumber(prefs.port) or 1883
  if host == "" or host == "192.168.1.xxx" then
    creator_device:emit_event(status_cap.status("Set Broker IP in Settings"))
    return
  end

  creator_device:emit_event(status_cap.status("Connecting to " .. host .. "..."))
  mqtt_client = mqtt.new({
    host = host,
    port = port,
    username = prefs.userid,
    password = prefs.password,
    keepalive = 60,
    on_message = function(topic, payload)
      on_mqtt_message(driver, topic, payload)
    end,
    on_disconnect = function(reason)
      schedule_reconnect(driver)
    end
  })

  local ok, err = mqtt_client:connect()
  if ok then
    registered_sock = mqtt_client.sock
    driver:register_channel_handler(registered_sock, function()
      if mqtt_client and mqtt_client.connected then
        mqtt_client:poll()
      end
    end, "mqtt_socket")
    subscribe_all_devices(driver)
  else
    log.warn("MQTT connect failed: " .. tostring(err))
    creator_device:emit_event(status_cap.status("Error: " .. tostring(err)))
    schedule_reconnect(driver)
  end
end

local function mqtt_publish(driver, topic, payload, retain, qos)
  if mqtt_client and mqtt_client.connected then
    log.info(string.format("MQTT TX [%s] (QoS %s): %s", tostring(topic), tostring(qos or 1), tostring(payload)))
    return mqtt_client:publish(topic, payload, retain, qos)
  end
  log.warn("Cannot publish, MQTT not connected")
  return false
end

local function discovery_handler(driver, opts, should_continue)
  log.info("Creating MQTT Composite Creator device")
  driver:try_create_device({
    type = "LAN",
    device_network_id = "mqtt-composite-creator",
    label = "MQTT Composite Creator",
    profile = "mqtt-composite-creator.v1",
    manufacturer = "Community",
    model = "MQTT Composite Bridge",
    vendor_provided_label = "MQTT Composite Creator"
  })
end

local function device_added(driver, device)
  device:online()
  if device.device_network_id == "mqtt-composite-creator" then
    creator_device = device
    device:emit_event(create_cap.createDevice("select"))
    device:emit_event(status_cap.status("Configure Broker IP in Settings"))
    driver:connect_mqtt()
  else
    init_defaults(device)
    subscribe_all_devices(driver)
  end
end

local function device_init(driver, device)
  device:online()
  if device.device_network_id == "mqtt-composite-creator" then
    creator_device = device
    device:emit_event(create_cap.createDevice("select"))
    driver:connect_mqtt()
  else
    init_defaults(device)
  end
end

local function device_info_changed(driver, device, event, args)
  if device.device_network_id == "mqtt-composite-creator" then
    driver:connect_mqtt()
  else
    local h = get_handler(device)
    if h and h.configure_modes then
      h.configure_modes(device)
    end
    subscribe_all_devices(driver)
  end
end

local function device_removed(driver, device)
  if device.device_network_id == "mqtt-composite-creator" then
    unregister_mqtt_socket(driver)
    creator_device = nil
    if mqtt_client then mqtt_client:close() end
  else
    subscribe_all_devices(driver)
  end
end

local function handle_create_device(driver, device, command)
  local choice = command.args and command.args.value
  if choice then
    device:emit_event(create_cap.createDevice(choice))
  end
  driver:call_with_delay(1, function()
    device:emit_event(create_cap.createDevice("select"))
  end)
  local spec = PROFILE_MAP[choice]
  if not spec then return end

  local dni = string.format("mqtt-comp-%s-%d", choice, os.time())
  log.info("Spawning composite device: " .. spec.label .. " (" .. dni .. ")")
  driver:try_create_device({
    type = "LAN",
    device_network_id = dni,
    label = spec.label,
    profile = spec.profile,
    manufacturer = "Community",
    model = spec.label,
    vendor_provided_label = spec.label
  })
end

local function handle_refresh(driver, device, command)
  if device.device_network_id == "mqtt-composite-creator" then
    driver:connect_mqtt()
  else
    local h = get_handler(device)
    if h and h.configure_modes then
      h.configure_modes(device)
    end
    subscribe_all_devices(driver)
    device:try_update_metadata({ profile = get_profile_name(device) })

    if h and h.refresh then
      h.refresh(device)
    elseif device.state_cache and device.state_cache.main then
      for cap_id, attrs in pairs(device.state_cache.main) do
        local cap = capabilities[cap_id]
        if cap then
          for attr_name, state in pairs(attrs) do
            if cap[attr_name] and state and state.value ~= nil then
              if state.unit then
                device:emit_event(cap[attr_name]({ value = state.value, unit = state.unit }, { state_change = true }))
              else
                device:emit_event(cap[attr_name](state.value, { state_change = true }))
              end
              return
            end
          end
        end
      end
    end
  end
end

local function generic_command_handler(driver, device, command)
  if device.device_network_id == "mqtt-composite-creator" then return end
  local h = get_handler(device)
  if h and h.handle_command then
    local ok, err = pcall(h.handle_command, driver, device, command)
    if not ok then
      log.error("Command error for " .. tostring(device.label) .. ": " .. tostring(err))
    end
  end
end

local cap_handlers = {
  [create_cap.ID] = {
    setCreateDevice = handle_create_device
  },
  [refresh_cap.ID] = {
    refresh = handle_refresh
  },
  [capabilities.refresh.ID] = {
    refresh = handle_refresh
  }
}

for _, mod in pairs(HANDLER_BY_PROFILE) do
  if mod.capabilities then
    for cap_id, cmds in pairs(mod.capabilities) do
      cap_handlers[cap_id] = cap_handlers[cap_id] or {}
      for _, cmd_name in ipairs(cmds) do
        cap_handlers[cap_id][cmd_name] = generic_command_handler
      end
    end
  end
end

local driver = Driver("mqtt-composite-devices", {
  discovery = discovery_handler,
  lifecycle_handlers = {
    added = device_added,
    init = device_init,
    infoChanged = device_info_changed,
    removed = device_removed
  },
  capability_handlers = cap_handlers
})

--local driver = Driver("mqtt-composite-devices", {
--  discovery = discovery_handler,
--  lifecycle_handlers = {
--    added = device_added,
--    init = device_init,
--    infoChanged = device_info_changed,
--    removed = device_removed
--  },
--  capability_handlers = {
--    [create_cap.ID] = {
--      setCreateDevice = handle_create_device
--    },
--    [refresh_cap.ID] = {
--      refresh = handle_refresh
--    },
--    [capabilities.refresh.ID] = {
--      refresh = handle_refresh
--    },
--    [capabilities.switch.ID] = {
--      on = generic_command_handler,
--      off = generic_command_handler
--    },
--    [capabilities.securitySystem.ID] = {
--      armStay = generic_command_handler,
--      armAway = generic_command_handler,
--      disarm = generic_command_handler
--    },
--    [capabilities.switchLevel.ID] = {
--      setLevel = generic_command_handler
--    },
--    [capabilities.thermostatMode.ID] = {
--      setThermostatMode = generic_command_handler
--    },
--    [capabilities.thermostatCoolingSetpoint.ID] = {
--      setCoolingSetpoint = generic_command_handler
--    },
--    [capabilities.thermostatHeatingSetpoint.ID] = {
--      setHeatingSetpoint = generic_command_handler
--    },
--    [capabilities["pizzaabout50657.target"].ID] = {
--      setTargetValue = generic_command_handler
--    },
--    [capabilities["pizzaabout50657.clampedslider"].ID] = {
--      setSliderValue = generic_command_handler
--    },
--    [capabilities["pizzaabout50657.modeselector"].ID] = {
--      setMode = generic_command_handler
--    },
--    [capabilities["pizzaabout50657.dehumidifierMode"].ID] = {
--      setMode = generic_command_handler
--    },
--    [capabilities["pizzaabout50657.humidifierMode"].ID] = {
--      setMode = generic_command_handler
--    },
--    [capabilities["pizzaabout50657.display"].ID] = {
--      on = generic_command_handler,
--      off = generic_command_handler,
--      setSwitch = generic_command_handler
--    },
--    [capabilities["pizzaabout50657.sound"].ID] = {
--      on = generic_command_handler,
--      off = generic_command_handler,
--      setSwitch = generic_command_handler
--    },
--    [capabilities["pizzaabout50657.ambientLight"].ID] = {
--      setColor = generic_command_handler
--    },
--    [capabilities["pizzaabout50657.fanspeed"].ID] = {
--      setFanSpeed = generic_command_handler
--    }
--  }
--})

driver.connect_mqtt = connect_mqtt
driver.mqtt_publish = mqtt_publish

driver:call_on_schedule(30, function()
  if mqtt_client and mqtt_client.connected then
    mqtt_client:ping()
  end
end, "mqtt_keepalive")

driver:run()
