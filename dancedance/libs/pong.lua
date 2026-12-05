---@class Pong
local api = {}

---@type integer[]
local ids = {}

---@class Callback
---@field handler function

---@type Callback[]
local callbacks = {}

---@class ReceivedData
---@field expected_size integer
---@field found_size integer
---@field data string[]

---@type ReceivedData[]
local received = {}

local id_index = 0

---@param id string
---@param handler function
function api.subscribe(id, handler)
  id_index = id_index + 1
  ids[id] = id_index
  callbacks[id_index] = {
    handler = handler,
  }
end

---@param id integer
---@param chunk string
---@param expected_size integer?
function pings.sendTable(id, chunk, expected_size)
  if expected_size then
    received[id] = {
      expected_size = expected_size,
      found_size = 0,
      data = {}
    }
  end

  if not received[id] then
    return
  end

  local received_data = received[id]
  received_data.found_size = received_data.found_size + #chunk

  table.insert(received_data.data, chunk)

  if received_data.found_size == received_data.expected_size then
    local full = table.concat(received_data.data)
    local ok, res = pcall(parseJson, full)
    if ok then
      callbacks[id].handler(res)
    else
      print(res)
    end
    received[id] = nil
  end
end

---@param id integer
function pings.send(id)
  callbacks[id].handler()
end

if not host:isHost() then return api end

local queue = {}

local ping_cap = 32
local ping_byte_cap = 1024

local ping_count = 0
local ping_byte_count = 0

-- get how many bytes it takes to write the integer
---@param value integer
---@return integer
local function integerByteCount(value)
  -- How big is the int?
  if value >= -0x80 and value <= 0x7f then
      return 2
  end
  if value >= -0x8000 and value <= 0x7fff then
      return 3
  end
  if value >= -0x800000 and value <= 0x7fffff then
      return 4
  end
  if value >= -0x80000000 and value <= 0x7fffffff then
      return 5
  end
  return nil
end

local function sendPing()
  if #queue > 0 and ping_count < ping_cap and ping_byte_count < ping_byte_cap then
    local send = queue[1]
    ping_count = ping_count + 1

    if send.data then
      -- fill up the ping to our current budget
      local expected_size = integerByteCount(send.id) + 3 -- id + string length
      local new_ping = false
      if not send.index then
        send.index = 1
        new_ping = true
        expected_size = expected_size + integerByteCount(#send.data)
      end

      local remaining_count = #send.data - send.index + 1
      local remaining_budget = ping_byte_cap - ping_byte_count - expected_size

      local byte_count = math.min(remaining_count, remaining_budget)
      if byte_count < 1 then
        return
      end

      expected_size = expected_size + byte_count
      local chunk = string.sub(send.data, send.index, send.index + byte_count - 1)
      send.index = send.index + byte_count

      if new_ping then
        -- send the expected size with the first ping
        pings.sendTable(send.id, chunk, #send.data)
      else
        pings.sendTable(send.id, chunk)
      end

      ping_byte_count = ping_byte_count + expected_size

      if send.index >= #send.data then
        table.remove(queue, 1)
      end
    else
      -- dataless ping should take 2 byte
      if ping_byte_count + 2 <= ping_byte_cap then
        pings.send(send.id)
        ping_byte_count = ping_byte_count + 2
        table.remove(queue, 1)
      end
    end
  end
end

---@param id string
---@param data_table table
function api.invokeTable(id, data_table, pos)
  table.insert(queue, pos or #queue + 1, {
    id = ids[id],
    data = toJson(data_table),
  })
  sendPing()
end

---@param id string
function api.invoke(id, pos)
  table.insert(queue, pos or #queue + 1, {
    id = ids[id],
  })
  sendPing()
end

events.TICK:register(function()
  -- reset budget every 2 seconds
  if world.getTime() % 40 == 0 then
    ping_count = 0
    ping_byte_count = 0
  end

  sendPing()
end)

return api
