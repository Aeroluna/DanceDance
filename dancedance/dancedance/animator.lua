---@type DanceDance.DataAnimationApi
local data_animation = require("./data_animation")
---@type DanceDance.Config
local config = require("./config")

---@class DanceDance.AnimatorApi
local api = {}

local playing = false
local started = false

---@type DanceDance.DataAnimation
local playing_animation

---@type function
local playing_callback

local synced_start_time = 0
local start_time = 0

local function popCallback()
  if playing_callback then playing_callback() end
  playing_callback = nil
end

-- https://discord.com/channels/1129805506354085959/1234218592187453452/1372450789246894100
local asin, atan2, abs = math.asin, math.atan2, math.abs
local pi = math.pi

---@param mat Matrix4|Matrix3
---@return Vector3
local function mat2eulerZYX(mat)
  ---@type number, number, number
  local x, y, z
  local query = mat.v31 -- are we in Gimbal Lock?
  if abs(query) < 0.9999 then
    y = asin(-mat.v31)
    z = atan2(mat.v21, mat.v11)
    x = atan2(mat.v32, mat.v33)
  elseif query < 0 then -- approx -1, gimbal lock
    y = pi / 2
    z = -atan2(-mat.v23, mat.v22)
    x = 0
  else -- approx 1, gimbal lock
    y = -pi / 2
    z = atan2(-mat.v23, mat.v22)
    x = 0
  end
  return vec(x, y, z):toDeg()
end

-- Extract the rotation component from a transform matrix. Also returns the scale of the matrix.
---@param mat Matrix4|Matrix3
---@return Matrix4, Vector3
local function extractRotation(mat)
  local sx = mat.c1:length()
  local sy = mat.c2:length()
  local sz = mat.c3:length()
  if #mat == 4 then mat = mat:deaugmented() end
  return (mat * matrices.scale3(sx, sy, sz):invert()):augmented(), vec(sx, sy, sz)
end

-- this should only be used with `pcall`
---@param pos Vector3
---@param rot Vector3
local function sillySetTransform(pos, rot)
  if world.getBlockState(pos):isFullCube() then return end
  ---@diagnostic disable-next-line: undefined-global
  local silly = silly
  local _x, _, _z = player:getPos():unpack()
  silly:setPos(_x, 321, _z, true)
  silly:setPos(pos.x, 321, pos.z, true)
  silly:setPos(pos.x, pos.y, pos.z, true)
  silly:setPos(pos.x, pos.y, pos.z)
  silly.setRot(rot.x, rot.y)
end

local function dimModel()
  local block_pos = (config.root:getPos() / 16):add(0, player:getBoundingBox().y / 2, 0)
  local opacity = math.clamp(((block_pos - client.getCameraPos()):length()) - 0.25, 0.05, 1)
  config.root:setOpacity(opacity)
end

---@class DanceDance.PartPosition
---@field last_pos Vector3?
---@field pos Vector3?
---@field last_rot Vector3?
---@field rot Vector3?

---@type {[string]: DanceDance.PartPosition}
local part_positions = {}
for key, _ in pairs(config.parts) do
  part_positions[key] = {}
end

---@param anim DanceDance.DataAnimation
---@param time number
---@return boolean success
local function animate(anim, time)
  time = time * anim.speed
  if anim.loop == "loop" then
    time = time % anim.length
  elseif (anim.loop ~= "hold") and time > anim.length then
    return false
  end

  for key, part in pairs(config.parts) do
    local keyframes = anim.keyframes[key]
    if keyframes then
      local pos_keyframes = keyframes.position
      local rot_keyframes = keyframes.rotation
      local part_position = part_positions[key]
      if pos_keyframes then
        part_position.last_pos = part_position.pos
        part_position.pos = data_animation.interpolate(pos_keyframes, time)
      end
      if rot_keyframes then
        part_position.last_rot = part_position.rot
        part_position.rot = data_animation.interpolate(rot_keyframes, time)
      end
    end
  end

  return true
end

local original_parent_types = {}

---@param anim DanceDance.DataAnimation
---@param state boolean
local function overrideParts(anim, state)
  for part_name, _ in pairs(anim.keyframes) do
    local model_part = config.parts[part_name]
    if model_part then
      if not original_parent_types[part_name] then
        original_parent_types[part_name] = model_part:getParentType()
      end

      if state then
        if anim.override then
          model_part:setParentType("None");
        end
      else
        if anim.override then
          model_part:setParentType(original_parent_types[part_name]);
        end

        --even if we dont override parenttypes, we still need to reset the animation on the part
        model_part:setRot(nil)
        model_part:setPos(nil)
      end
    end
  end

  if not state then
    for _, value in pairs(part_positions) do
      value.pos = nil
      value.rot = nil
      value.last_pos = nil
      value.last_rot = nil
    end
  end
end

-- positions are updated in `updateValues`, this unfortunately alway runs a tick behind but ensures it wont be choppy
---@param delta number
local function render(delta)
  for key, value in pairs(config.parts) do
    local part_position = part_positions[key]
    if part_position.last_pos then
      value:setPos(math.lerp(part_position.last_pos, part_position.pos, delta))
    end
    if part_position.last_rot then
      value:setRot(math.lerp(part_position.last_rot, part_position.rot, delta))
    end
  end
end

local function updatePositions()
  local time = (world.getTime() - start_time) / 20
  if not animate(playing_animation, time) then
    api.stop()
  end
end

-- this should always be called before play
---@param time integer
function api.start(time)
  if started then
    api.stop()
  end

  started = true
  synced_start_time = time
end

---@param matrix Matrix4
---@param posOffset Vector3?
---@param rotOffset Vector3?
function api.track(matrix, posOffset, rotOffset)
  ---@type ModelPart
  local root = config.root
  root:setParentType("World")
  local rotMat = extractRotation(matrix)
  local rot = mat2eulerZYX(rotMat)
  local pos = (matrix:apply() * 16):add(0, 0.1, 0)
  if posOffset then
    pos = pos + rotMat:apply(posOffset)
  end
  if rotOffset then
    rot = rot + rotOffset
  end
  root:setPos(pos)
  root:setRot(rot)
  local block_pos = pos / 16
  -- fixes a weird lighting bug, dont ask me why or how
  root:setLight(world.getBlockLightLevel(block_pos), world.getSkyLightLevel(block_pos))
  if host:isHost() then
    events.RENDER:register(dimModel)
    pcall(sillySetTransform, block_pos, rot)
  end
end

-- start should always be called before this
---@param animation DanceDance.DataAnimation
function api.play(animation)
  if not playing then
    playing = true
    events.RENDER:register(render)
    events.TICK:register(updatePositions)
  elseif playing_animation then
    overrideParts(playing_animation, false)
  end

  overrideParts(animation, true)
  playing_animation = animation

  if animation.sync then
    start_time = synced_start_time
  else
    start_time = world.getTime()
  end
end

function api.stop()
  started = false
  if playing then
    playing = false
    events.RENDER:remove(render)
    events.TICK:remove(updatePositions)

    if playing_animation then
      overrideParts(playing_animation, false)
      playing_animation = nil
    end
  end

  popCallback()

  local root = config.root
  root:setPos(nil)
  root:setRot(nil)
  root:setParentType("None")
  root:setLight(nil)
  if host:isHost() then
    root:setOpacity(1)
    events.RENDER:remove(dimModel)
  end
end

---@return boolean
function api.getPlaying()
  return playing
end

---@return boolean
function api.getStarted()
  return started
end

---@param callback function
function api.setCallback(callback)
  playing_callback = callback
end

return api
