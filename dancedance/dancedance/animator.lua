local config = require("./config")

---@class AnimatorApi
local api = {}

local playing = false

---@type DataAnimation
local playing_animation

---@type function
local playing_callback

local start_time = 0

---@param anim DataAnimation
---@param time number
---@return boolean success
local animate = function(anim, time)
  time = time * anim.speed
  if (not anim.loop) and time > anim.length then
    return false
  else
    time = time % anim.length
  end

  for key, part in pairs(config.parts) do
    local channels = anim.animators[key]
    if channels then
      local pos_animator = channels.position
      local rot_animator = channels.rotation
      if pos_animator then
        part:setPos(pos_animator:interpolate(time))
      end
      if rot_animator then
        part:setRot(rot_animator:interpolate(time))
      end
    end
  end

  return true
end

---@param anim DataAnimation
---@param state boolean
local overrideParts = function(anim, state)
  if not anim.override then return end
  local original_parent_types = anim.original_parent_types
  for part_name, _ in pairs(anim.animators) do
    local model_part = config.parts[part_name]
    if model_part then
      if not original_parent_types[part_name] then
        original_parent_types[part_name] = model_part:getParentType()
      end

      if state then
        model_part:setParentType("None");
      else
        model_part:setRot(nil)
        model_part:setPos(nil)
        model_part:setParentType(original_parent_types[part_name]);
      end
    end
  end
end

---@param delta number
local function render(delta)
  local time = (world.getTime(delta) - start_time) / 20
  if not animate(playing_animation, time) then
    api:stop()
  end
end

function api:start(time)
  api:stop()
  start_time = time
  avatar:store("dancedance_start_time", start_time)
end

---@param animation DataAnimation
function api:play(animation)
  if not playing then
    playing = true
    events.RENDER:register(render)
  elseif playing_animation then
    overrideParts(playing_animation, false)
    if playing_callback then playing_callback() end
  end

  overrideParts(animation, true)
  playing_animation = animation
  avatar:store("dancedance_playing_animation", animation)
end

function api:stop()
  avatar:store("dancedance_start_time", nil)
  if playing then
    playing = false
    events.RENDER:remove(render)

    if playing_animation then
      overrideParts(playing_animation, false)
      playing_animation = nil
      avatar:store("dancedance_playing_animation", nil)
    end

    if playing_callback then playing_callback() end
    playing_callback = nil
  end
end

---@return boolean
function api:getPlaying()
  return playing
end

---@param callback function
function api:setCallback(callback)
  playing_callback = callback
end

return api
