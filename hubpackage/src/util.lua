local json = require "st.json"

local util = {}

function util.trim(s)
  if type(s) ~= "string" then return tostring(s or "") end
  return s:match("^%s*(.-)%s*$")
end

function util.is_empty(s)
  return s == nil or util.trim(tostring(s)) == ""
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
  if resolved == "" or util.is_empty(incoming_topic) then return false end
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
  if resolved == "" or util.is_empty(incoming_topic) then return nil end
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
  if util.is_empty(key_path) then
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
  if util.is_empty(key_path) then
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
  if val == nil or util.is_empty(csv_list) then return false end
  local target = util.trim(tostring(val)):lower()
  for item in string.gmatch(csv_list, "[^,]+") do
    if util.trim(item):lower() == target then
      return true
    end
  end
  return false
end

function util.is_truthy(val, extra_csv)
  local list = "on,true,1,yes,active,open,detected"
  if not util.is_empty(extra_csv) then
    list = list .. "," .. extra_csv
  end
  return util.matches_list(val, list)
end

function util.parse_csv_list(csv, opts)
  opts = opts or {}
  local out, seen = {}, {}
  if util.is_empty(csv) then return out end

  for item in string.gmatch(tostring(csv), "[^,]+") do
    local trimmed = util.trim(item)
    if trimmed ~= "" then
      local dedupe_key = opts.dedupe and trimmed:lower() or nil
      if not dedupe_key or not seen[dedupe_key] then
        if dedupe_key then seen[dedupe_key] = true end
        local value = opts.lowercase and trimmed:lower() or trimmed
        table.insert(out, value)
      end
    end
  end

  return out
end

function util.parse_kv_map(csv)
  local fwd, rev, order = {}, {}, {}
  local seen_k = {}
  if util.is_empty(csv) then return fwd, rev, order end

  for part in string.gmatch(tostring(csv), "[^,]+") do
    local entry = util.trim(part)
    if entry ~= "" then
      local k, v
      local eq = entry:find("=", 1, true)
      if eq then
        k = util.trim(entry:sub(1, eq - 1))
        v = util.trim(entry:sub(eq + 1))
        if k ~= "" and v == "" then
          v = k
        end
      else
        k = entry
        v = entry
      end

      if k ~= "" then
        local kl = k:lower()
        if not seen_k[kl] then
          seen_k[kl] = true
          table.insert(order, k)

          if v ~= "" then
            fwd[kl] = v
            local vl = v:lower()
            if rev[vl] == nil then
              rev[vl] = k
            end
          end
        end
      end
    end
  end

  return fwd, rev, order
end

function util.resolve_kv_map(prefs, map_key, fallback_csv)
  prefs = prefs or {}
  local fwd, rev, order = util.parse_kv_map(prefs[map_key])
  if #order > 0 then
    return fwd, rev, order
  end

  local fallback_order = util.parse_csv_list(fallback_csv, { dedupe = true })
  return fwd, rev, fallback_order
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

function util.parse_battery(raw, low_list, ok_list)
  if util.is_empty(raw) then return nil end

  if not util.is_empty(ok_list) and util.matches_list(raw, ok_list) then
    return 100
  end

  if not util.is_empty(low_list) and util.matches_list(raw, low_list) then
    return 10
  end

  local num = tonumber(raw)
  if num then
    return math.max(0, math.min(100, math.floor(num + 0.5)))
  end

  return nil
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
