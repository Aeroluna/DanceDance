local pingpp = require("../libs/pingpp")
local animator = require("./animator")

---all the received data
---for hosts this is loaded from data
---for clients this is received from pings
---dances loaded from remote are not saved
---@type {[string]: DataAnimation[]}
local dance_animations = {}

local current_start_time
local current_join_type
local current_animations

---@param name string
---@param index integer
---@param data string[]
---@return DataAnimation
local function setAnimation(name, index, data)
  local animations = dance_animations[name]
  if not animations then
    animations = {}
    dance_animations[name] = animations
  end

  if not animations[index] then
    for i, value in ipairs(data) do
      animations[i] = DataAnimation(value)
    end
  end

  return animations[index]
end

---@class DanceDanceExternalVars
---@field target string?

---@type DanceDanceExternalVars
local vars = {}

---@class State
---@field start_time number
---@field join_type string
---@field animations DataAnimation[]
---@field index integer

---@param uuid string
---@param random number
---@return State?
function vars.join(uuid, random)
  if world.avatarVars()[uuid].dancedance.target ~= avatar:getUUID() then return end
  if not animator:getPlaying() then return end

  if current_join_type == "copy" then
    local index = math.floor(random * #current_animations) + 1
    return {
      start_time = current_start_time,
      join_type = current_join_type,
      animations = current_animations,
      index = index,
    }
  end
end

avatar:store("dancedance", vars)

--- these three pings are used for animating the local character

---@class PingStart
---@field name string
---@field index integer
---@field start_time integer
---@field join_type string

pingpp.register("dancedance_start", function(byteArray)
  if host:isHost() then return end -- host does not use this ping
  ---@type PingStart
  local data = parseJson(string.char(table.unpack(byteArray)))
  local name = data.name
  local index = data.index
  local start_time = data.start_time
  animator:start(start_time)
  current_start_time = start_time
  current_join_type = data.join_type
  if dance_animations[name] and dance_animations[name][index] then
    animator:play(dance_animations[name][index])
    current_animations = dance_animations[name]
  end
end, false, false)

---@class PingData
---@field name string
---@field index integer
---@field data string[]

pingpp.register("dancedance_data", function(byteArray)
  if host:isHost() then return end -- host does not use this ping
  ---@type PingData
  local data = parseJson(string.char(table.unpack(byteArray)))
  local name = data.name
  local index = data.index
  local animation = setAnimation(name, index, data.data)
  animator:play(animation)
  current_animations = dance_animations[name]
end, true, true)

pingpp.register("dancedance_stop", function(_)
  if host:isHost() then return end -- host does not use this ping
  animator:stop()
end, false, false)

-- this ping is used for local joining remote

pingpp.register("dancedance_join", function(byteArray)
  local input = parseJson(string.char(table.unpack(byteArray)))
  local target_vars = world.avatarVars()[input.uuid].dancedance
  if target_vars and target_vars.join then
    vars.target = input.uuid
    ---@type boolean, State
    local ok, res = pcall(target_vars.join, avatar:getUUID(), input.random)
    vars.target = nil
    if ok and res and res.start_time and res.join_type and res.animations and res.index then
      current_start_time = res.start_time
      current_join_type = res.join_type
      current_animations = res.animations
      animator:start(res.start_time)
      animator:play(current_animations[res.index])
    end
  end
end, false, false)

---@class NetworkingApi
local api = {}

if not host:isHost() then return api end

---@class DanceData
---@field name string
---@field join string
---@field split string
---@field animations string[]

local config = require("./config")

---@type {[string]: DanceData}
local dance_data

---reads data from local data folder
---@return {[string]: DanceData}
function api:readLocalData()
  if dance_data then
    return dance_data
  end

  dance_data = {}
  local dir = config.directory
  if not file:exists(dir) then
    file:mkdirs(dir)
  end

  for _, file_name in ipairs(file:list(dir)) do
    local name, ext = file_name:match("^([^.]+)%.?(.*)")
    if ext == "json" and not file:isDirectory(dir .. file_name) then
      local dance = dir .. "\\" .. file_name
      local read_buffer = data:createBuffer()
      local read_success, read_stream = pcall(file.openReadStream, file, dance)
      if read_success then
        read_buffer:readFromStream(read_stream)
        local read_bufferLen = read_buffer:getLength()
        read_buffer:setPosition(0)
        local input = read_buffer:readString(read_bufferLen)
        read_buffer:close()
        read_stream:close()

        dance_data[name] = parseJson(input)
      else
        print("Failed to open read stream:", read_stream)
      end
    end
  end

  table.sort(dance_data)
  return dance_data
end

---@param name string
---@param index integer
---@param callback function host-only callback when animation finishes
function api:playAnim(name, index, callback)
  local data = api:readLocalData()[name]
  local dances = data.animations
  local animation = setAnimation(name, index, dances)

  local start_time = world.getTime()
  local start = toJson({
    name = name,
    index = index,
    start_time = start_time,
    join_type = data.join,
  })
  pingpp.send("dancedance_start", { string.byte(start, 1, -1) }, 1, 7)
  animator:start(start_time)
  current_start_time = start_time
  current_join_type = data.join

  local out = toJson({
    name = name,
    index = index,
    data = dances,
  })
  pingpp.send("dancedance_data", { string.byte(out, 1, -1) }, 1, 7)
  animator:play(animation)
  current_animations = dance_animations[name]
  animator:setCallback(callback)
end

function api:stopAnim()
  animator:stop()
  pingpp.send("dancedance_stop", { 0 }, 1, 7)
end

---@param uuid string
function api:joinPlayer(uuid)
  local out = toJson({
    uuid = uuid,
    random = math.random(), ---randomization is done before the ping to ensure all clients get the same random number
  })
  pingpp.send("dancedance_join", { string.byte(out, 1, -1) }, 1, 7)
end

return api
