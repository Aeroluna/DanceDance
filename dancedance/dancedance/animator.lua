local config = require("./config")

---@class AnimatorApi
local api = {}

local playing = false

---@type DataAnimation
local playing_animation

local playing_anim_name
local playing_anim_index

---@type function
local playing_callback

local start_time = 0

---@param delta number
local function animate(delta)
  local time = (world.getTime(delta) - start_time) / 20
  if not playing_animation:animate(time, config.parts) then
    api:stop()
  end
end

---@param delta number
local function render(delta)
  animate(delta)
end

---@param name string
---@param index integer
function api:start(name, index, time)
  api:stop()
  playing_anim_name = name
  playing_anim_index = index
  start_time = time
end

---@param name string used to verify we are playing the correct animation
---@param index integer
---@param animation DataAnimation
function api:play(name, index, animation)
  --bail out if we try playing an animation that we dont want anymore
  if name ~= playing_anim_name or index ~= playing_anim_index then return end

  if not playing then
    playing = true
    events.RENDER:register(render)
  elseif playing_animation then
    playing_animation:overrideParts(false, config.parts)
    if playing_callback then playing_callback() end
  end

  animation:overrideParts(true, config.parts)
  playing_animation = animation
end

function api:stop()
  playing_anim_name = nil
  if playing then
    playing = false
    events.RENDER:remove(render)

    if playing_animation then
      playing_animation:overrideParts(false, config.parts)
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

---@param callback function
function api:setCallback(callback)
  playing_callback = callback
end

return api
