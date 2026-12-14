---@type Pong
local pong = require("../libs/pong")
---@type DanceDance.AnimatorApi
local animator = require("./animator")
---@type DanceDance.DataAnimationApi
local data_animation = require("./data_animation")
---@type DanceDance.Config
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

---@param progress number
local function progress_text(progress)
  return math.round(progress * 100) .. "%"
end

-- all the received data
-- for hosts this is loaded from data
-- for clients this is received from pings
-- dances loaded from remote are not saved
---@type {[integer]: DanceDance.DataAnimation[]}
local dance_animations = {}

-- used to verify what data to play
-- may be nil
local current_uuid
local current_index

local current_start_time
local current_type
local current_animations

---@class DanceDance.Role
---@field name string
---@field intros integer[]
---@field animations integer[]

---@type number?
local current_role_index

---@type DanceDance.Role[]?
local current_roles

---@class DanceDance.Offset
---@field position Vector3?
---@field rotation Vector3?

---@type DanceDance.Offset
local offset = {}

---@param uuid integer
---@param index integer
---@param data string[]
---@param callback fun(DataAnimation)
local function setAnimation(uuid, index, data, callback)
  local animations = dance_animations[uuid]
  if not animations then
    animations = {}
    dance_animations[uuid] = animations
  end

  if not animations[index] then
    for i, value in ipairs(data) do
      data_animation.createDataAnimation(value, function(result)
        animations[i] = result
        if i == index then
          callback(result)
        end
      end)
    end
  end
end

---@class DanceDance.LoadingIcon
---@field part ModelPart
---@field text TextTask
---@field current number
---@field progress number

---@type DanceDance.LoadingIcon
local loading_icon

---@param progress number
local function setLoadingIconProgress(progress)
  if loading_icon then
    loading_icon.progress = progress
  end
end

local function updateLoadingIconText()
  if loading_icon then
    if loading_icon.progress < loading_icon.current then
      loading_icon.current = 0
    else
      loading_icon.current = math.lerp(loading_icon.current, loading_icon.progress, 0.1)
    end
    loading_icon.text:setText(":loading: " .. progress_text(loading_icon.current))
  end
end

local function createLoadingIcon()
  if not player:isLoaded() then return end
  if config.silent_progress then return end
  if not loading_icon then
    local part = models:newPart("", "Head"):setPos(vec(0, player:getBoundingBox().y * 16 + 20, 0))
    local text = part:newPart("", "Camera")
        :newText("")
        :text(":loading: 0%")
        :alignment("CENTER")
        :setScale(vec(0.75, 0.75, 0.75))
        :setOutline(true)
    loading_icon = {
      part = part,
      text = text,
      current = 0,
      progress = 0,
    }
    events.TICK:register(updateLoadingIconText)
  end
end

local function destroyLoadingIcon()
  if loading_icon then
    events.TICK:remove(updateLoadingIconText)
    loading_icon.part:remove()
    loading_icon = nil
  end
end

---@class DanceDance.ExternalVars
---@field target string?
local vars = {}

---@class DanceDance.State
---@field uuid integer
---@field start_time number
---@field type string
---@field animations DanceDance.DataAnimation[]
---@field index integer
---@field local_role integer?
---@field roles DanceDance.Role[]?
---@field matrix Matrix4?
---@field offset DanceDance.Offset

---@param uuid string caller uuid
---@param time number time when ping was sent
---@return DanceDance.State?
function vars.join(uuid, time)
  if world.avatarVars()[uuid].dancedance.target ~= avatar:getUUID() then return end
  if not animator.getPlaying() then return end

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
    animator.start(time)
    animator.track(matrix)
    animator.play(current_animations[local_index])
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
  local joinable = (current_type == "copy" or current_type == "duet") and animator.getPlaying()
  return joinable, joinable and current_uuid
end

avatar:store("dancedance", vars)

-- these three pings are used for animating the local character

---@class DanceDance.PingStart
---@field uuid integer
---@field index integer
---@field start_time integer
---@field type string
---@field local_role integer?
---@field roles DanceDance.Role[]?
---@field offset DanceDance.Offset?

pong.subscribe("dancedance_start", function(data_table)
  ---@type DanceDance.PingStart
  local ping_start = data_table
  local index = ping_start.index
  local start_time = ping_start.start_time
  if not host:isHost() then animator.start(start_time) end
  current_uuid = ping_start.uuid
  current_start_time = start_time
  current_index = index
  current_type = ping_start.type
  current_role_index = ping_start.local_role
  current_roles = ping_start.roles
  if ping_start.offset then
    offset.position = list_to_vec(ping_start.offset.position)
    offset.rotation = list_to_vec(ping_start.offset.rotation)
  else
    offset.position = nil
    offset.rotation = nil
  end

  -- load dance from cache if available
  if dance_animations[current_uuid] and dance_animations[current_uuid][index] then
    destroyLoadingIcon()
    animator.play(dance_animations[current_uuid][index])
    current_animations = dance_animations[current_uuid]
  else
    createLoadingIcon()
  end
end) -- this ping could be large enough to require chunking

---@class DanceDance.PingData
---@field uuid integer
---@field index integer
---@field data string[]

pong.subscribe("dancedance_data", function(data_table)
  -- save animation to cache
  ---@type DanceDance.PingData
  local ping_data = data_table
  local uuid = ping_data.uuid
  local index = ping_data.index
  setAnimation(uuid, index, ping_data.data, function(animation)
    -- attempt to play animation if animator has already started
    if animator.getStarted() and uuid == current_uuid and index == current_index then
      destroyLoadingIcon()
      animator.play(animation)
      current_animations = dance_animations[uuid]
    end
  end)
end, setLoadingIconProgress)

pong.subscribe("dancedance_stop", function()
  current_uuid = nil
  current_index = nil
  animator.stop()
  destroyLoadingIcon()
end)

-- this ping is used for local joining remote
pong.subscribe("dancedance_join", function(data_table)
  local target_vars = world.avatarVars()[data_table.uuid]
  if not target_vars then return end
  local dance_vars = target_vars.dancedance
  if dance_vars and dance_vars.join then
    vars.target = data_table.uuid
    ---@type boolean, DanceDance.State
    local ok, res = pcall(dance_vars.join, avatar:getUUID(), data_table.time)
    vars.target = nil
    if ok and res and res.uuid and res.start_time and res.type and res.animations and res.index then
      current_uuid = res.uuid
      current_start_time = res.start_time
      current_type = res.type
      current_animations = res.animations
      current_role_index = res.local_role
      current_roles = res.roles
      animator.start(res.start_time)
      if res.matrix and res.offset then
        animator.track(res.matrix, res.offset.position, res.offset.rotation)
      end
      animator.play(current_animations[res.index])
    end
  end
end)

---@class DanceDance.NetworkingApi
local api = {}

if not host:isHost() then return api end

---@class DanceDance.DanceData
---@field uuid integer
---@field name string
---@field type string
---@field roles DanceDance.Role[]?
---@field offset DanceDance.Offset?
---@field animations string[]

---@type {[string]: DanceDance.DanceData}
local dance_data

-- reads data from local data folder
---@return {[string]: DanceDance.DanceData}
function api.readLocalData()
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

local last_data_ping

---@param name string
---@param role integer? index of role we want to use
---@param callback function host-only callback when animation finishes
function api.playAnim(name, role, callback)
  local data = api.readLocalData()[name]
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

  createLoadingIcon()

  local start_time = world.getTime()
  local start = {
    uuid = data.uuid,
    index = index,
    start_time = start_time,
    type = data.type,
    local_role = role_index,
    roles = roles,
    offset = data.offset,
  }
  pong.invokeTable("dancedance_start", start, 1)
  animator.start(start_time)

  local out = {
    uuid = data.uuid,
    index = index,
    data = dances,
  }
  if last_data_ping then last_data_ping.cancelled = true end
  last_data_ping = pong.invokeTable("dancedance_data", out, nil, function(progress)
    host:actionbar(toJson({
      color = "#1ecafd",
      text = data.name .. ": " .. progress_text(progress),
    }))
  end)
  animator.setCallback(callback)
end

function api.stopAnim()
  animator.stop()
  pong.invoke("dancedance_stop", 1)
end

---@param uuid string
function api.joinPlayer(uuid)
  local out = {
    uuid = uuid,
    time = world.getTime(),
  }
  pong.invokeTable("dancedance_join", out)
end

---@return integer
function api.getCurrentUuid()
  return current_uuid
end

return api
