local socket = require "cosock.socket"
local log = require "log"

local mqtt = {}
mqtt.__index = mqtt

local function encode_str(s)
  s = s or ""
  local len = #s
  return string.char(math.floor(len / 256), len % 256) .. s
end

local function encode_rem_len(len)
  local out = {}
  repeat
    local digit = len % 128
    len = math.floor(len / 128)
    if len > 0 then
      digit = digit + 128
    end
    table.insert(out, string.char(digit))
  until len == 0
  return table.concat(out)
end

function mqtt.new(opts)
  local self = setmetatable({}, mqtt)
  self.host = opts.host
  self.port = tonumber(opts.port) or 1883
  self.username = opts.username
  self.password = opts.password
  self.client_id = opts.client_id or ("st-mqtt-comp-" .. tostring(math.random(10000, 99999)))
  self.keepalive = opts.keepalive or 60
  self.on_message = opts.on_message
  self.on_disconnect = opts.on_disconnect
  self.sock = nil
  self.connected = false
  self.pkt_id = 1
  return self
end

function mqtt:next_pkt_id()
  self.pkt_id = (self.pkt_id % 65535) + 1
  return self.pkt_id
end

function mqtt:connect()
  self:close()
  local s, err = socket.tcp()
  if not s then
    return false, "socket create failed: " .. tostring(err)
  end
  s:settimeout(5)
  local ok, conn_err = s:connect(self.host, self.port)
  if not ok then
    s:close()
    return false, "tcp connect failed: " .. tostring(conn_err)
  end

  local flags = 0x02
  local payload = encode_str(self.client_id)
  if self.username and self.username ~= "" and self.username ~= "xxxxx" then
    flags = flags + 0x80
    payload = payload .. encode_str(self.username)
    if self.password and self.password ~= "" and self.password ~= "xxxxx" then
      flags = flags + 0x40
      payload = payload .. encode_str(self.password)
    end
  end

  local var_hdr = encode_str("MQTT")
    .. string.char(0x04, flags, math.floor(self.keepalive / 256), self.keepalive % 256)
  local body = var_hdr .. payload
  local pkt = string.char(0x10) .. encode_rem_len(#body) .. body

  local sent, send_err = s:send(pkt)
  if not sent then
    s:close()
    return false, "connect send failed: " .. tostring(send_err)
  end

  local hdr, recv_err = s:receive(4)
  if not hdr or #hdr < 4 then
    s:close()
    return false, "connack failed: " .. tostring(recv_err)
  end
  local pkt_type = string.byte(hdr, 1)
  local rc = string.byte(hdr, 4)
  if pkt_type ~= 0x20 or rc ~= 0 then
    s:close()
    return false, "broker rejected connect rc=" .. tostring(rc)
  end

  -- Block up to 30s waiting for incoming packets; timeout triggers keepalive PINGREQ
  s:settimeout(30)
  self.sock = s
  self.connected = true
  return true
end

function mqtt:subscribe(topic)
  if not self.connected or not self.sock or not topic or topic == "" then
    return false
  end
  local pid = self:next_pkt_id()
  local body = string.char(math.floor(pid / 256), pid % 256)
    .. encode_str(topic)
    .. string.char(0x01)
  local pkt = string.char(0x82) .. encode_rem_len(#body) .. body
  local ok = self.sock:send(pkt)
  if not ok then
    self:handle_drop("subscribe send failed")
    return false
  end
  return true
end

function mqtt:publish(topic, payload, retain, qos)
  if not self.connected or not self.sock or not topic or topic == "" then
    return false
  end
  payload = tostring(payload or "")
  qos = tonumber(qos) or 1
  if qos < 0 then qos = 0 elseif qos > 2 then qos = 2 end

  local header_byte = 0x30 + (qos * 2) + (retain and 1 or 0)
  local body = encode_str(topic)
  if qos > 0 then
    local pid = self:next_pkt_id()
    body = body .. string.char(math.floor(pid / 256), pid % 256)
  end
  body = body .. payload

  local pkt = string.char(header_byte) .. encode_rem_len(#body) .. body
  local ok = self.sock:send(pkt)
  if not ok then
    self:handle_drop("publish send failed")
    return false
  end
  return true
end

function mqtt:ping()
  if not self.connected or not self.sock then return false end
  local ok = self.sock:send(string.char(0xC0, 0x00))
  if not ok then
    self:handle_drop("ping failed")
    return false
  end
  return true
end

function mqtt:read_rem_len()
  local multiplier = 1
  local value = 0
  repeat
    local b, err = self.sock:receive(1)
    if not b then return nil, err end
    local digit = string.byte(b, 1)
    value = value + (digit % 128) * multiplier
    multiplier = multiplier * 128
  until digit < 128
  return value
end

function mqtt:poll()
  if not self.connected or not self.sock then return end
  local b1, err = self.sock:receive(1)
  if not b1 then
    if err == "timeout" then
      self:ping()
    else
      self:handle_drop("socket read error: " .. tostring(err))
    end
    return
  end
  local header = string.byte(b1, 1)
  local pkt_type = math.floor(header / 16)
  local rem_len, len_err = self:read_rem_len()
  if not rem_len then
    self:handle_drop("rem_len error: " .. tostring(len_err))
    return
  end
  local body = ""
  if rem_len > 0 then
    self.sock:settimeout(5)
    local rerr
    body, rerr = self.sock:receive(rem_len)
    self.sock:settimeout(30)
    if not body then
      self:handle_drop("body read error: " .. tostring(rerr))
      return
    end
  end

  if pkt_type == 3 and #body >= 2 then -- PUBLISH
    local qos = math.floor((header % 8) / 2)
    local tlen = string.byte(body, 1) * 256 + string.byte(body, 2)
    local topic = body:sub(3, 2 + tlen)
    local pos = 3 + tlen
    if qos > 0 then
      local pid = body:sub(pos, pos + 1)
      pos = pos + 2
      if qos == 1 then
        self.sock:send(string.char(0x40, 0x02) .. pid)
      elseif qos == 2 then
        self.sock:send(string.char(0x50, 0x02) .. pid)
      end
    end
    local payload = body:sub(pos)
    if self.on_message then
      self.on_message(topic, payload)
    end
  elseif pkt_type == 5 and #body >= 2 then
    self.sock:send(string.char(0x62, 0x02) .. body:sub(1, 2))
  elseif pkt_type == 6 and #body >= 2 then
    self.sock:send(string.char(0x70, 0x02) .. body:sub(1, 2))
  end
end

function mqtt:handle_drop(reason)
  if self.connected then
    log.warn("MQTT disconnected: " .. tostring(reason))
  end
  self:close()
  if self.on_disconnect then
    self.on_disconnect(reason)
  end
end

function mqtt:close()
  self.connected = false
  if self.sock then
    pcall(function() self.sock:close() end)
    self.sock = nil
  end
end

return mqtt
