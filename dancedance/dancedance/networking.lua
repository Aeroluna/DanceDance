local pingpp = require("../libs/pingpp")
local animator = require("./animator")

---@type {[string]: DataAnimation[]}
local dance_animations = {}

---@param name string
---@param index integer
---@return DataAnimation
local function setAnimation(name, index, data)
  local animations = dance_animations[name]
  if not animations then
    animations = {}
    dance_animations[name] = animations
  end

  if animations[index] then
    return animations[index]
  else
    local animation = DataAnimation(data)
    animations[index] = animation
    return animation
  end
end

---@class PingStart
---@field name string
---@field index integer
---@field start_time integer

pingpp.register("dancedance_start", function(byteArray)
  if host:isHost() then return end -- host does not use pings
  ---@type PingStart
  local data = parseJson(string.char(table.unpack(byteArray)))
  local name = data.name
  local index = data.index
  local start_time = data.start_time
  animator:start(start_time)
  if dance_animations[name] and dance_animations[name][index] then
    animator:play(dance_animations[name][index])
  end
end, false, false)

---@class PingData
---@field name string
---@field index integer
---@field data string

pingpp.register("dancedance_data", function(byteArray)
  if host:isHost() then return end -- host does not use pings
  ---@type PingData
  local data = parseJson(string.char(table.unpack(byteArray)))
  local name = data.name
  local index = data.index
  local animation = setAnimation(name, index, data.data)
  animator:play(animation)
end, true, true)

pingpp.register("dancedance_stop", function(_)
  if host:isHost() then return end -- host does not use pings
  animator:stop()
end, false, false)

pingpp.register("dancedance_join", function(byteArray)
  if host:isHost() then return end -- host does not use pings
  local uuid = string.char(table.unpack(byteArray))
  local vars = world.avatarVars()[uuid]
  animator:start(vars["dancedance_start_time"])
  animator:play(vars["dancedance_playing_animation"])
end, false, false)

---@class NetworkingApi
local api = {}

if not host:isHost() then return api end

---@class DanceData
---@field name string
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
  local dance = api:readLocalData()[name].animations[index]
  local animation = setAnimation(name, index, dance)

  local start_time = world.getTime()
  local start = toJson({
    name = name,
    index = index,
    start_time = start_time,
  })
  pingpp.send("dancedance_start", { string.byte(start, 1, -1) }, 1, 7)
  animator:start(start_time)

  local data = toJson({
    name = name,
    index = index,
    data = dance,
  })
  pingpp.send("dancedance_data", { string.byte(data, 1, -1) }, 1, 7)
  animator:play(animation)
  animator:setCallback(callback)
end

function api:stopAnim()
  animator:stop()
  pingpp.send("dancedance_stop", { 0 }, 1, 7)
end

---@param uuid string
function api:joinPlayer(uuid)
  local vars = world.avatarVars()[uuid]
  printTable(vars, 2)
  if not vars["dancedance_playing_animation"] or not vars["dancedance_start_time"] then return end
  pingpp.send("dancedance_join", { string.byte(uuid, 1, -1) }, 1, 7)
  animator:start(vars["dancedance_start_time"])
  animator:play(vars["dancedance_playing_animation"])
end

return api
