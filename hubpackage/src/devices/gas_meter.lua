local capabilities = require "st.capabilities"
local util = require "util"

local consumption_cap = capabilities["pizzaabout50657.gasConsumption"]

local handler = {}

local function topic_matches_field(base, sub_field, incoming_topic)
  local resolved = util.resolve_topic(base, sub_field)
  if resolved == "" then return false end
  return resolved == incoming_topic
end

local function scale_value(raw, scale_str)
  local num = tonumber(raw)
  if not num then return nil end
  local mult = tonumber(scale_str) or 1
  return tonumber(string.format("%.3f", num * mult))
end

function handler.init_defaults(device)
  local prefs = device.preferences or {}
  local abs_unit = prefs.absUnit or "m3"
  local rollup_unit = prefs.rollupUnit or "m3"

  device:emit_event(capabilities.gasMeter.gasMeter({ value = 0, unit = abs_unit }))

  if prefs.hourSubTopic and prefs.hourSubTopic ~= "" and device.profile.components.currentHour then
    device:emit_component_event(device.profile.components.currentHour, consumption_cap.consumption({ value = 0, unit = rollup_unit }))
  end
  if prefs.daySubTopic and prefs.daySubTopic ~= "" and device.profile.components.currentDay then
    device:emit_component_event(device.profile.components.currentDay, consumption_cap.consumption({ value = 0, unit = rollup_unit }))
  end
end

function handler.handle_message(device, topic, payload)
  local prefs = device.preferences or {}
  local base = prefs.subTopicBase or ""
  local abs_unit = prefs.absUnit or "m3"
  local rollup_unit = prefs.rollupUnit or "m3"

  -- 1. Overall Absolute Meter Reading (main)
  if topic_matches_field(base, prefs.absSubTopic, topic) then
    local raw = util.extract_value(payload, prefs.absKey)
    local val = scale_value(raw, prefs.absScale)
    if val ~= nil then
      device:emit_event(capabilities.gasMeter.gasMeter({ value = val, unit = abs_unit }))
    end
  end

  -- 2. Current Hour Consumption (currentHour)
  if topic_matches_field(base, prefs.hourSubTopic, topic) and device.profile.components.currentHour then
    local raw = util.extract_value(payload, prefs.hourKey)
    local val = scale_value(raw, prefs.hourScale)
    if val ~= nil then
      device:emit_component_event(device.profile.components.currentHour, consumption_cap.consumption({ value = val, unit = rollup_unit }))
    end
  end

  -- 3. Current Day Consumption (currentDay)
  if topic_matches_field(base, prefs.daySubTopic, topic) and device.profile.components.currentDay then
    local raw = util.extract_value(payload, prefs.dayKey)
    local val = scale_value(raw, prefs.dayScale)
    if val ~= nil then
      device:emit_component_event(device.profile.components.currentDay, consumption_cap.consumption({ value = val, unit = rollup_unit }))
    end
  end
end

function handler.handle_command(driver, device, command)
  -- Read-only utility meter device
end

return handler
