local json = require "st.json"

local util = {}

function util.trim(s)
  if type(s) ~= "string" then return tostring(s or "") end
  return s:match("^%s*(.-)%s*$")
end

function util.resolve_topic(base, sub)
  local s = util.trim(sub)
  if s == "" then return "" end
  if s:sub(1, 2) == "//" then
    return s:sub(3)
  end
  local b = util.trim(base):gsub("/+$", "")
  if b == "" then
    return s:gsub("^/+", "")
  end
  return b .. "/" .. s:gsub("^/+", "")
end

function util.topic_matches(base, sub_field, incoming_topic)
  local resolved = util.resolve_topic(base, sub_field)
  if resolved == "" or not incoming_topic or incoming_topic == "" then return false end
  if resolved == incoming_topic then return true end
  if not resolved:find("[+#]") then return false end

  -- Escape Lua magic characters, then translate MQTT wildcards
  local pattern = resolved:gsub("([%^%$%(%)%%%.%[%]%*%-%?])", "%%%1")
  pattern = pattern:gsub("%+", "[^/]+")
  pattern = pattern:gsub("/#", ".*")
  pattern = pattern:gsub("#", ".*")
  return incoming_topic:match("^" .. pattern .. "$") ~= nil
end

function util.extract_topic_wildcard(base, sub_field, incoming_topic)
  local resolved = util.resolve_topic(base, sub_field)
  if resolved == "" or not incoming_topic or incoming_topic == "" then return nil end
  if not resolved:find("[+#]") then return nil end

  -- Escape Lua magic characters, then capture MQTT wildcards
  local pattern = resolved:gsub("([%^%$%(%)%%%.%[%]%*%-%?])", "%%%1")
  pattern = pattern:gsub("%+", "([^/]+)")
  pattern = pattern:gsub("/#", "(.*)")
  pattern = pattern:gsub("#", "(.*)")
  local match = incoming_topic:match("^" .. pattern .. "$")
  if match then
    return match:gsub("^/", "")
  end
  return nil
end

function util.extract_value(payload, key_path)
  local raw = util.trim(payload)
  if not key_path or util.trim(key_path) == "" then
    return raw
  end
  if raw:sub(1, 1) ~= "{" then
    return raw
  end
  local ok, data = pcall(json.decode, raw)
  if not ok or type(data) ~= "table" then
    return nil
  end
  local cur = data
  for part in string.gmatch(key_path, "[^.]+") do
    if type(cur) ~= "table" then return nil end
    cur = cur[part]
  end
  if cur == nil then return nil end
  if type(cur) == "boolean" then
    return cur and "true" or "false"
  end
  return tostring(cur)
end

function util.extract_raw(payload, key_path)
  local raw = util.trim(payload)
  if raw:sub(1, 1) ~= "{" then
    return nil
  end
  local ok, data = pcall(json.decode, raw)
  if not ok or type(data) ~= "table" then
    return nil
  end
  if not key_path or util.trim(key_path) == "" then
    return data
  end
  local cur = data
  for part in string.gmatch(key_path, "[^.]+") do
    if type(cur) ~= "table" then return nil end
    cur = cur[part]
  end
  return cur
end

function util.matches_list(val, csv_list)
  if val == nil or not csv_list or csv_list == "" then return false end
  local target = util.trim(tostring(val)):lower()
  for item in string.gmatch(csv_list, "[^,]+") do
    if util.trim(item):lower() == target then
      return true
    end
  end
  return false
end

function util.clamp_step(val, min_v, max_v, step_v)
  local num = tonumber(val)
  if not num then return min_v end
  step_v = math.max(1, tonumber(step_v) or 1)
  min_v = tonumber(min_v) or 0
  max_v = tonumber(max_v) or 100
  if num <= min_v then return min_v end
  if num >= max_v then return max_v end
  local steps = math.floor((num - min_v + (step_v / 2)) / step_v)
  local snapped = min_v + (steps * step_v)
  if snapped > max_v then snapped = max_v end
  if snapped < min_v then snapped = min_v end
  return snapped
end

function util.to_celsius(val, unit)
  local num = tonumber(val)
  if not num then return nil end
  if unit == "F" then
    return tonumber(string.format("%.1f", (num - 32) * 5 / 9))
  end
  return num
end

function util.to_kpa(val, unit)
  local num = tonumber(val)
  if not num then return nil end
  if unit == "hpa" then return tonumber(string.format("%.2f", num * 0.1)) end
  if unit == "inhg" then return tonumber(string.format("%.2f", num * 3.38639)) end
  return num
end

function util.to_ms(val, unit)
  local num = tonumber(val)
  if not num then return nil end
  if unit == "kmh" then return tonumber(string.format("%.2f", num / 3.6)) end
  if unit == "mph" then return tonumber(string.format("%.2f", num * 0.44704)) end
  return num
end

return util
