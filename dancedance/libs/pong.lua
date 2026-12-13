--[[
=== PONG ===
What is a pong? It's another example of my terrible ability to name my projects.
Pong is yet another ping library that specializes in handling large amounts of data while staying under the ping cap

Each interval will attempt to send pings/data until it reachs the budget cap for that interval.

Additionally there is failover if the ping returns an error. This feature uses SillyPlugin to detect failed pings or simply listens for the toast sound (please Figura implement the PING_FAILED event).

To use Pong, first you must subscribe using `api.subscribe`. This must be called on the host and clients.
```
pong.subscribe("myCoolScript", function(data_table)
  printTable(data_table)
end)
```

Then you can send data by using `api.invoke`. All pings will enter a queue. The position in the queue can also be set (Defaults to end of queue if nil). This function can only be called on host.
```
pong.invokeTable("myCoolScript", { message = "Hello, World!" }, nil) -- table will be chunked if its too large
pong.invoke("myCoolScript", 1) -- sends no other data. also jumps the queue thanks to the second arg
```

Both `api.subscribe` and `api.invoke` take an optional final parameter for a `fun(number)` that is called whenever progress is updated from 0 - 1.
```
pong.subscribe("myCoolScript", handler, function(progress)
  -- invokes on client and host whenever anything is being invoked on "myCoolScript" channel
  print((math.floor(progress * 100) / 100) .. "%")
end)
```
```
pong.invoke("myCoolScript", nil, function(progress)
  -- invokes on host for exclusively this ping
  host:actionbar((math.floor(progress * 100) / 100) .. "%")
end)
```
]]

local cfg = {
  -- ideally it would be 1024 bytes or 32 pings per 20 ticks, but despite the docs saying this is possible, that hits the "ping too large warning" consistently

  -- how many ticks per reset
  ping_reset_interval = 30,

  -- max pings per reset interval
  ping_cap = 24,
  -- max bytes sent per reset interval
  ping_byte_cap = 768,
}

---@class Pong
local api = {}

---@type integer[]
local ids = {}

---@class Pong.Callback
---@field handler fun()|fun(table)
---@field progress_handler fun(number)?

---@type Pong.Callback[]
local callbacks = {}

---@class Pong.ReceivedData
---@field expected_size integer
---@field found_size integer
---@field data string[]

---@type Pong.ReceivedData[]
local received = {}

local id_index = 0

---@param id string
---@param handler fun()|fun(table)
---@param progress_handler fun(integer)?
function api.subscribe(id, handler, progress_handler)
  id_index = id_index + 1
  ids[id] = id_index
  callbacks[id_index] = {
    handler = handler,
    progress_handler = progress_handler,
  }
end

---@param id integer
---@param chunk string
---@param progress number
---@param expected_size integer?
function pings.sendTable(id, chunk, progress, expected_size)
  if expected_size then
    received[id] = {
      expected_size = expected_size,
      found_size = 0,
      data = {},
    }
  end

  if not received[id] then
    return
  end

  local received_data = received[id]
  received_data.found_size = received_data.found_size + #chunk

  table.insert(received_data.data, chunk)

  local progress_handler = callbacks[id].progress_handler
  if progress_handler then
    progress_handler(progress)
  end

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
  local progress_handler = callbacks[id].progress_handler
  if progress_handler then
    progress_handler(1)
  end
  callbacks[id].handler()
end

if not host:isHost() then return api end

---@class Pong.QueuedPing
---@field id integer
---@field finished boolean
---@field cancelled boolean
---@field data string?
---@field index integer?
---@field progress_handler fun(number)?

---@type Pong.QueuedPing[]
local queue = {}

---@type {[string]: Pong.QueuedPing}
local current = {}

local ping_count = 0
local ping_byte_count = 0

local last_sent_ping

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
  for _, send in ipairs(queue) do
    if ping_count >= cfg.ping_cap or ping_byte_count >= cfg.ping_byte_cap then
      return
    end

    -- another ping is in-progress and must finish or be cancelled before another ping can enter that channel
    if current[send.id] and current[send.id] ~= send then
      return
    end

    if send.cancelled then
        table.remove(queue, 1)
        current[send.id] = nil
    end

    if send.data then
      local total_data_size = #send.data
      -- fill up the ping to our current budget
      local expected_size = integerByteCount(send.id) + 3 + 8 -- id + string length + progress
      local new_ping = false
      if not send.index then
        send.index = 1
        new_ping = true
        expected_size = expected_size + integerByteCount(total_data_size)
      end

      local remaining_count = total_data_size - send.index + 1
      local remaining_budget = cfg.ping_byte_cap - ping_byte_count - expected_size

      local byte_count = math.min(remaining_count, remaining_budget)
      if byte_count < 1 then
        return
      end

      expected_size = expected_size + byte_count
      local chunk = string.sub(send.data, send.index, send.index + byte_count - 1)
      send.index = send.index + byte_count

      local progress = send.index / total_data_size
      if send.progress_handler then send.progress_handler(progress) end

      last_sent_ping = send
      if new_ping then
        -- send the expected size with the first ping
        pings.sendTable(send.id, chunk, progress, total_data_size)
        current[send.id] = send
      else
        pings.sendTable(send.id, chunk, progress)
      end

      ping_byte_count = ping_byte_count + expected_size
      ping_count = ping_count + 1

      if send.index >= #send.data then
        send.finished = true
        table.remove(queue, 1)
        current[send.id] = nil
      end
    else
      -- dataless ping should take 2 byte
      if ping_byte_count + 2 <= cfg.ping_byte_cap then
        last_sent_ping = send
        pings.send(send.id)
        ping_byte_count = ping_byte_count + 2
        ping_count = ping_count + 1
        send.finished = true
        table.remove(queue, 1)
      end
    end
  end
end

---@param id string
---@param data_table table
---@param pos integer?
---@param progress_handler fun(number)?
function api.invokeTable(id, data_table, pos, progress_handler)
  ---@type Pong.QueuedPing
  local ping = {
    id = ids[id],
    finished = false,
    cancelled = false,
    data = toJson(data_table),
    progress_handler = progress_handler,
  }
  table.insert(queue, pos or #queue + 1, ping)
  sendPing()
  return ping;
end

---@param id string
---@param pos integer?
function api.invoke(id, pos)
  ---@type Pong.QueuedPing
  local ping = {
    id = ids[id],
    finished = false,
    cancelled = false,
  }
  table.insert(queue, pos or #queue + 1, ping)
  sendPing()
  return ping
end

local tick = 0

events.TICK:register(function()
  tick = tick + 1
  if tick > 0 and tick % cfg.ping_reset_interval == 0 then
    ping_count = 0
    ping_byte_count = 0
  end

  sendPing()
end)

local function resetLastPing()
  if last_sent_ping then
    last_sent_ping.index = nil
    ping_count = cfg.ping_cap
    tick = -cfg.ping_reset_interval

    for i, value in ipairs(queue) do
      if value == last_sent_ping then
        return;
      end
    end

    table.insert(queue, 0, last_sent_ping)
  end
end

-- silly exclusive function for detecting bad pings
local ok = pcall(function()
  ---@diagnostic disable-next-line: undefined-field
  events.PING_FAILED:register(resetLastPing)
end)

-- if we dont have silly, just reset on any toast (it's probably the ping warning, right?)
if not ok then
  events.ON_PLAY_SOUND:register(function(sound)
    if sound == "minecraft:ui.toast.in" then
      resetLastPing()
    end
  end)
end

return api
