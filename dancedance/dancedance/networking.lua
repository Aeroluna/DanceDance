local pingpp = require("../libs/pingpp")
local animator = require("./animator")
local config = require("./config")

---@param max any
---@return integer
local function random_int(max)
  return math.floor(math.random() * max) + 1
end

---@generic T
---@param list T[]
---@return T
local function random_from_list(list)
  return list[random_int(#list)]
end

---@param list number[]
---@return Vector3
local function list_to_vec(list)
  return vec(list[1], list[2], list[3])
end

-- all the received data
-- for hosts this is loaded from data
-- for clients this is received from pings
-- dances loaded from remote are not saved
---@type {[integer]: DataAnimation[]}
local dance_animations = {}

-- used to verify what data to play
-- may be nil
local current_uuid
local current_index

local current_start_time
local current_type
local current_animations

---@class Role
---@field name string
---@field intros integer[]
---@field animations integer[]

---@type number?
local current_role_index

---@type Role[]?
local current_roles

---@class Offset
---@field position Vector3?
---@field rotation Vector3?

---@type Offset
local offset = {}

---@param uuid integer
---@param index integer
---@param data string[]
---@return DataAnimation
local function setAnimation(uuid, index, data)
  local animations = dance_animations[uuid]
  if not animations then
    animations = {}
    dance_animations[uuid] = animations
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
---@field uuid integer
---@field start_time number
---@field type string
---@field animations DataAnimation[]
---@field index integer
---@field local_role integer?
---@field roles Role[]?
---@field matrix Matrix4?
---@field offset Offset

---@param uuid string caller uuid
---@param time number time when ping was sent
---@return State?
function vars.join(uuid, time)
  if world.avatarVars()[uuid].dancedance.target ~= avatar:getUUID() then return end
  if not animator:getPlaying() then return end

  math.randomseed(time)
  if current_type == "copy" then
    local index = random_int(#current_animations)
    return {
      uuid = current_uuid,
      start_time = current_start_time,
      type = current_type,
      animations = current_animations,
      index = index,
    }
  elseif current_type == "duet" then
    current_start_time = time
    current_type = "closed"
    local local_index = random_from_list(current_roles[current_role_index].animations)
    -- this could have more complicated logic, but for now just assume there are only 2 roles and get whatever index isnt taken
    local remote_role_index = #current_roles == 1 and 1 or (3 - current_role_index)
    local remote_index = random_from_list(current_roles[remote_role_index].animations)
    local matrix = config.root:partToWorldMatrix()
    animator:start(time)
    animator:track(matrix)
    animator:play(current_animations[local_index])
    return {
      uuid = current_uuid,
      start_time = current_start_time,
      type = current_type,
      animations = current_animations,
      index = remote_index,
      matrix = matrix,
      offset = offset,
    }
  end
end

function vars.getJoinInfo()
  local joinable = (current_type == "copy" or current_type == "duet") and animator:getPlaying()
  return joinable, joinable and current_uuid
end

avatar:store("dancedance", vars)

-- these three pings are used for animating the local character

---@param byte_array integer[]
---@return any
local function parse(byte_array)
  return parseJson(string.char(table.unpack(byte_array)))
end

---@param id string
---@param byte_array integer[]
---@return any
local function safeParse(id, byte_array)
  local ok, res = pcall(parse, byte_array)
  if ok then
    return res
  else
    -- im not sure why, but sometimes the data received can get mangled
    -- in that case, purge the pingpp cache for this callback
    pingpp:clearCache(id, byte_array)
    return nil
  end
end

---@class PingStart
---@field uuid integer
---@field index integer
---@field start_time integer
---@field type string
---@field local_role integer?
---@field roles Role[]?
---@field offset Offset?

pingpp.register("dancedance_start", function(byteArray)
  ---@type PingStart
  local data = safeParse("dancedance_data", byteArray)
  if data then
    local index = data.index
    local start_time = data.start_time
    if not host:isHost() then animator:start(start_time) end
    current_uuid = data.uuid
    current_start_time = start_time
    current_index = index
    current_type = data.type
    current_role_index = data.local_role
    current_roles = data.roles
    if data.offset then
      offset.position = list_to_vec(data.offset.position)
      offset.rotation = list_to_vec(data.offset.rotation)
    else
      offset.position = nil
      offset.rotation = nil
    end

    -- load dance from cache if available
    if dance_animations[current_uuid] and dance_animations[current_uuid][index] then
      animator:play(dance_animations[current_uuid][index])
      current_animations = dance_animations[current_uuid]
    end
  end
end, true, false) -- this ping could be large enough to require chunking

---@class PingData
---@field uuid integer
---@field index integer
---@field data string[]

pingpp.register("dancedance_data", function(byteArray)
  -- save animation to cache
  ---@type PingData
  local data = safeParse("dancedance_data", byteArray)
  if data then
    local uuid = data.uuid
    local index = data.index
    local animation = setAnimation(uuid, index, data.data)

    -- attempt to play animation if animator has already started
    if animator:getStarted() and uuid == current_uuid and index == current_index then
      animator:play(animation)
      current_animations = dance_animations[uuid]
    end
  end
end, true, true)

pingpp.register("dancedance_stop", function()
  current_uuid = nil
  current_index = nil
  animator:stop()
end, false, false)

-- this ping is used for local joining remote
pingpp.register("dancedance_join", function(byteArray)
  local input = parseJson(string.char(table.unpack(byteArray)))
  local target_vars = world.avatarVars()[input.uuid].dancedance
  if target_vars and target_vars.join then
    vars.target = input.uuid
    ---@type boolean, State
    local ok, res = pcall(target_vars.join, avatar:getUUID(), input.time)
    vars.target = nil
    if ok and res and res.uuid and res.start_time and res.type and res.animations and res.index then
      current_uuid = res.uuid
      current_start_time = res.start_time
      current_type = res.type
      current_animations = res.animations
      current_role_index = res.local_role
      current_roles = res.roles
      animator:start(res.start_time)
      if res.matrix and res.offset then
        animator:track(res.matrix, res.offset.position, res.offset.rotation)
      end
      animator:play(current_animations[res.index])
    end
  end
end, false, false)

---@class NetworkingApi
local api = {}

if not host:isHost() then return api end

---@class DanceData
---@field uuid integer
---@field name string
---@field type string
---@field roles Role[]?
---@field offset Offset?
---@field animations string[]

---@type {[string]: DanceData}
local dance_data

-- reads data from local data folder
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

        local json = parseJson(input)
        json.uuid = client:generateUUID()
        dance_data[name] = json
      else
        print("Failed to open read stream:", read_stream)
      end
    end
  end

  table.sort(dance_data)
  return dance_data
end

---@param name string
---@param role integer? index of role we want to use
---@param callback function host-only callback when animation finishes
function api:playAnim(name, role, callback)
  local data = api:readLocalData()[name]
  local dances = data.animations
  local index

  local role_index
  local roles
  if data.type == "duet" then
    -- duet types need to play an intro until a remote joins
    local picked_role_index = role or random_int(#data.roles)
    local picked_role = data.roles[picked_role_index]
    index = random_from_list(picked_role.intros)
    role_index = picked_role_index
    roles = data.roles
    if data.offset then
      offset.position = list_to_vec(data.offset.position)
      offset.rotation = list_to_vec(data.offset.rotation)
    else
      offset.position = nil
      offset.rotation = nil
    end
  else
    role_index = nil
    roles = nil
    index = random_int(#dances)
  end

  animator:startLoadingIcon()

  local start_time = world.getTime()
  local start = toJson({
    uuid = data.uuid,
    index = index,
    start_time = start_time,
    type = data.type,
    local_role = role_index,
    roles = roles,
    offset = data.offset,
  })
  pingpp.send("dancedance_start", { string.byte(start, 1, -1) }, 1, 7)
  animator:start(start_time)

  local out = toJson({
    uuid = data.uuid,
    index = index,
    data = dances,
  })
  pingpp.send("dancedance_data", { string.byte(out, 1, -1) }, 2, 7)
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
    time = world.getTime(),
  })
  pingpp.send("dancedance_join", { string.byte(out, 1, -1) }, 1, 7)
end

---@return integer
function api:getCurrentUuid()
  return current_uuid
end

return api
