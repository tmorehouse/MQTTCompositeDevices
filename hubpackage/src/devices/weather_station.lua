local capabilities = require "st.capabilities"
local util = require "util"
local precip_cap = capabilities["pizzaabout50657.precipitation"]

local handler = {}

local function topic_matches_field(base, sub_field, incoming_topic)
  local resolved = util.resolve_topic(base, sub_field)
  if resolved == "" then return false end
  return resolved == incoming_topic
end

local function is_configured(sub_field)
  return sub_field ~= nil and util.trim(sub_field) ~= ""
end

function handler.init_defaults(device)
  local prefs = device.preferences or {}

  if is_configured(prefs.tempSubTopic) then
    device:emit_event(capabilities.temperatureMeasurement.temperature({ value = 20, unit = "C" }))
  end
  if is_configured(prefs.humiditySubTopic) then
    device:emit_event(capabilities.relativeHumidityMeasurement.humidity(50))
  end
  if is_configured(prefs.windSubTopic) then
    device:emit_event(capabilities.windSpeed.windspeed({ value = 0, unit = "m/s" }))
  end
  if is_configured(prefs.rainSubTopic) then
    device:emit_event(capabilities.rainSensor.rain.undetected())
  end
  if is_configured(prefs.precipSubTopic) then
    device:emit_event(precip_cap.precipitation({ value = 0, unit = prefs.precipDisplayUnit or "mm" }))
  end
  if is_configured(prefs.pressureSubTopic) then
    device:emit_event(capabilities.atmosphericPressureMeasurement.atmosphericPressure({ value = 101.3, unit = "kPa" }))
  end
  if is_configured(prefs.lightSubTopic) then
    device:emit_event(capabilities.illuminanceMeasurement.illuminance(0))
  end
  if is_configured(prefs.uvSubTopic) then
    device:emit_event(capabilities.ultravioletIndex.ultravioletIndex(0))
  end
  if is_configured(prefs.batterySubTopic) then
    device:emit_event(capabilities.battery.battery(100))
  end

  if device.profile.components.indoor then
    if is_configured(prefs.indoorTempSubTopic) then
      device:emit_component_event(device.profile.components.indoor, capabilities.temperatureMeasurement.temperature({ value = 20, unit = "C" }))
    end
    if is_configured(prefs.indoorHumiditySubTopic) then
      device:emit_component_event(device.profile.components.indoor, capabilities.relativeHumidityMeasurement.humidity(50))
    end
  end
end

function handler.handle_message(device, topic, payload)
  local prefs = device.preferences or {}
  local base = prefs.subTopicBase or ""
  local unit = prefs.tempUnit or "C"

  -- 1. Outdoor Temperature (main)
  if topic_matches_field(base, prefs.tempSubTopic, topic) then
    local t_raw = util.extract_value(payload, prefs.tempKey)
    local t_c = util.to_celsius(t_raw, unit)
    if t_c then
      device:emit_event(capabilities.temperatureMeasurement.temperature({ value = t_c, unit = "C" }))
    end
  end

  -- 2. Outdoor Relative Humidity (main)
  if topic_matches_field(base, prefs.humiditySubTopic, topic) then
    local h_raw = util.extract_value(payload, prefs.humidityKey)
    local h_num = tonumber(h_raw)
    if h_num then
      h_num = math.max(0, math.min(100, math.floor(h_num + 0.5)))
      device:emit_event(capabilities.relativeHumidityMeasurement.humidity(h_num))
    end
  end

  -- 3. Wind Speed (SmartThings expects m/s)
  if topic_matches_field(base, prefs.windSubTopic, topic) then
    local w_raw = util.extract_value(payload, prefs.windKey)
    local w_ms = util.to_ms(w_raw, prefs.windUnit or "kmh")
    if w_ms then
      device:emit_event(capabilities.windSpeed.windspeed({ value = w_ms, unit = "m/s" }))
    end
  end

  -- 4. Rain Sensor (binary detected / undetected)
  if topic_matches_field(base, prefs.rainSubTopic, topic) then
    local r_raw = util.extract_value(payload, prefs.rainKey)
    if r_raw ~= nil then
      local r_num = tonumber(r_raw)
      local is_wet = false
      if r_num ~= nil then
        is_wet = (r_num > 0)
      else
        is_wet = util.matches_list(r_raw, "true,wet,rain,raining,detected,on,yes")
      end
      if is_wet then
        device:emit_event(capabilities.rainSensor.rain.detected())
      else
        device:emit_event(capabilities.rainSensor.rain.undetected())
      end
    end
  end

  -- 5. Numeric Precipitation (with mm <-> in conversion)
  if topic_matches_field(base, prefs.precipSubTopic, topic) then
    local pr_raw = util.extract_value(payload, prefs.precipKey)
    local pr_num = tonumber(pr_raw)
    if pr_num ~= nil then
      local src_unit = prefs.precipPayloadUnit or "mm"
      local dst_unit = prefs.precipDisplayUnit or "mm"
      if src_unit == "mm" and dst_unit == "in" then
        pr_num = tonumber(string.format("%.2f", pr_num / 25.4))
      elseif src_unit == "in" and dst_unit == "mm" then
        pr_num = tonumber(string.format("%.1f", pr_num * 25.4))
      end
      device:emit_event(precip_cap.precipitation({ value = pr_num, unit = dst_unit }))
    end
  end


  -- 6. Atmospheric Pressure (SmartThings expects kPa)
  if topic_matches_field(base, prefs.pressureSubTopic, topic) then
    local p_raw = util.extract_value(payload, prefs.pressureKey)
    local p_kpa = util.to_kpa(p_raw, prefs.pressureUnit or "hpa")
    if p_kpa then
      device:emit_event(capabilities.atmosphericPressureMeasurement.atmosphericPressure({ value = p_kpa, unit = "kPa" }))
    end
  end

  -- 7. Illuminance / Light (lux)
  if topic_matches_field(base, prefs.lightSubTopic, topic) then
    local l_raw = util.extract_value(payload, prefs.lightKey)
    local l_num = tonumber(l_raw)
    if l_num then
      if prefs.lightUnit == "wm2" then
        l_num = l_num * 120
      end
      l_num = math.max(0, math.floor(l_num + 0.5))
      device:emit_event(capabilities.illuminanceMeasurement.illuminance(l_num))
    end
  end

  -- 8. UV Index
  if topic_matches_field(base, prefs.uvSubTopic, topic) then
    local uv_raw = util.extract_value(payload, prefs.uvKey)
    local uv_num = tonumber(uv_raw)
    if uv_num then
      device:emit_event(capabilities.ultravioletIndex.ultravioletIndex(uv_num))
    end
  end

  -- 9. Indoor Temperature & Humidity (indoor component)
  if device.profile.components.indoor then
    if topic_matches_field(base, prefs.indoorTempSubTopic, topic) then
      local it_raw = util.extract_value(payload, prefs.indoorTempKey)
      local it_c = util.to_celsius(it_raw, unit)
      if it_c then
        device:emit_component_event(device.profile.components.indoor, capabilities.temperatureMeasurement.temperature({ value = it_c, unit = "C" }))
      end
    end
    if topic_matches_field(base, prefs.indoorHumiditySubTopic, topic) then
      local ih_raw = util.extract_value(payload, prefs.indoorHumidityKey)
      local ih_num = tonumber(ih_raw)
      if ih_num then
        ih_num = math.max(0, math.min(100, math.floor(ih_num + 0.5)))
        device:emit_component_event(device.profile.components.indoor, capabilities.relativeHumidityMeasurement.humidity(ih_num))
      end
    end
  end

  -- 10. Battery (supports numeric 0-100% OR boolean battery_low flag)
  if topic_matches_field(base, prefs.batterySubTopic, topic) then
    local b_raw = util.extract_value(payload, prefs.batteryKey)
    if b_raw ~= nil then
      local b_num = tonumber(b_raw)
      if b_num then
        b_num = math.max(0, math.min(100, math.floor(b_num + 0.5)))
        device:emit_event(capabilities.battery.battery(b_num))
      else
        local low = util.matches_list(b_raw, "true,on,low,yes,alert,active")
        device:emit_event(capabilities.battery.battery(low and 10 or 100))
      end
    end
  end
end

function handler.handle_command(driver, device, command)
  -- Read-only weather station
end

return handler
