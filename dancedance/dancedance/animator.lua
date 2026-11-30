local config = require("./config")

---@class AnimatorApi
local api = {}

local playing = false
local started = false

---@type DataAnimation
local playing_animation

---@type function
local playing_callback

local synced_start_time = 0
local start_time = 0

---@param anim DataAnimation
---@param time number
---@return boolean success
local animate = function(anim, time)
  time = time * anim.speed
  if anim.loop == "loop" then
    time = time % anim.length
  elseif (anim.loop ~= "hold") and time > anim.length then
    return false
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
  local original_parent_types = anim.original_parent_types
  for part_name, _ in pairs(anim.animators) do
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
  started = true
  synced_start_time = time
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

  if animation.sync then
    start_time = synced_start_time
  else
    start_time = world.getTime()
  end
end

function api:stop()
  started = false
  if playing then
    playing = false
    events.RENDER:remove(render)

    if playing_animation then
      overrideParts(playing_animation, false)
      playing_animation = nil
    end

    if playing_callback then playing_callback() end
    playing_callback = nil
  end
end

---@return boolean
function api:getPlaying()
  return playing
end

---@return boolean
function api:getStarted()
  return started
end

---@param callback function
function api:setCallback(callback)
  playing_callback = callback
end

return api
