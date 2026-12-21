local capabilities = require "st.capabilities"
local util = require "util"
local log = require "log"

local hour_cap = capabilities["pizzaabout50657.hourConsumption"]
local day_cap = capabilities["pizzaabout50657.dayConsumption"]
local month_cap = capabilities["pizzaabout50657.monthConsumption"]

local handler = {}

local function scale_value(raw, scale_str)
  local num = tonumber(raw)
  if not num then return nil end
  local mult = tonumber(scale_str) or 1
  return tonumber(string.format("%.3f", num * mult))
end

local function emit_abs_reading(device, val, abs_unit)
  if abs_unit == "kWh" then
    device:emit_event(capabilities.gasMeter.gasMeter({ value = val, unit = "kWh" }))
  elseif abs_unit == "cf" or abs_unit == "ccf" then
    device:emit_event(capabilities.gasMeter.gasMeterVolume({ value = val, unit = abs_unit }))
  else
    device:emit_event(capabilities.gasMeter.gasMeterVolume({ value = val, unit = "m^3" }))
  end
end

function handler.init_defaults(device)
  local prefs = device.preferences or {}
  local abs_unit = prefs.absUnit or "m3"
  local hist_unit = prefs.histUnit or "m3"

  if device:get_latest_state("main", "gasMeter", "gasMeterVolume") == nil
    and device:get_latest_state("main", "gasMeter", "gasMeter") == nil then
    emit_abs_reading(device, 0, abs_unit)
  end

  if prefs.hourSubTopic and prefs.hourSubTopic ~= ""
    and device:get_latest_state("main", "pizzaabout50657.hourConsumption", "hourConsumption") == nil then
    device:emit_event(hour_cap.hourConsumption({ value = 0, unit = hist_unit }))
  end
  if prefs.daySubTopic and prefs.daySubTopic ~= ""
    and device:get_latest_state("main", "pizzaabout50657.dayConsumption", "dayConsumption") == nil then
    device:emit_event(day_cap.dayConsumption({ value = 0, unit = hist_unit }))
  end
  if prefs.monthSubTopic and prefs.monthSubTopic ~= ""
    and device:get_latest_state("main", "pizzaabout50657.monthConsumption", "monthConsumption") == nil then
    device:emit_event(month_cap.monthConsumption({ value = 0, unit = hist_unit }))
  end
end

function handler.handle_message(device, topic, payload)
  local prefs = device.preferences or {}
  local base = prefs.subTopicBase or ""
  local abs_unit = prefs.absUnit or "m3"
  local hist_unit = prefs.histUnit or "m3"
  local hist_scale = prefs.histScale

-- 1. Overall Absolute Meter Reading (main)
  if util.topic_matches(base, prefs.absSubTopic, topic) then
    local raw = util.extract_value(payload, prefs.absKey)
    local val = scale_value(raw, prefs.absScale)
    if val ~= nil then
      emit_abs_reading(device, val, abs_unit)
    end
  end

  -- 2. This Hour Consumption (main)
  if util.topic_matches(base, prefs.hourSubTopic, topic) then
    local raw = util.extract_value(payload, prefs.hourKey)
    local val = scale_value(raw, hist_scale)
    if val ~= nil then
      device:emit_event(hour_cap.hourConsumption({ value = val, unit = hist_unit }))
    end
  end

  -- 3. This Day Consumption (main)
  if util.topic_matches(base, prefs.daySubTopic, topic) then
    local raw = util.extract_value(payload, prefs.dayKey)
    local val = scale_value(raw, hist_scale)
    if val ~= nil then
      device:emit_event(day_cap.dayConsumption({ value = val, unit = hist_unit }))
    end
  end

  -- 4. This Month Consumption (main)
  if util.topic_matches(base, prefs.monthSubTopic, topic) then
    local raw = util.extract_value(payload, prefs.monthKey)
    local val = scale_value(raw, hist_scale)
    if val ~= nil then
      device:emit_event(month_cap.monthConsumption({ value = val, unit = hist_unit }))
    end
  end
end

function handler.handle_command(driver, device, command)
  -- Read-only utility meter device
end

return handler
