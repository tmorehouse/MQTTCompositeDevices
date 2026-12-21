local capabilities = require "st.capabilities"
local util = require "util"

local handler = {}

handler.capabilities = {}

function handler.init_defaults(device)
  device:emit_event(capabilities.contactSensor.contact.closed())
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

  if util.matches_list(val, prefs.openValues) then
    device:emit_event(capabilities.contactSensor.contact.open())
  elseif util.matches_list(val, prefs.closedValues) then
    device:emit_event(capabilities.contactSensor.contact.closed())
  end
end

function handler.handle_command(driver, device, command)
  -- Read-only contact sensor device
end

return handler
