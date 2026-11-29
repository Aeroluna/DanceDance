require("./data_animation")

---@class AnimatorApi
local api = {}

local playing = false

---@type DataAnimation
local playing_animation

---@type function
local playing_callback

---@type {[string]: ModelPart}
local internal_parts = {}

local tick = 0

---@param delta number
local function animate(delta)
  local time = (tick + delta) / 20
  if not playing_animation:animate(time, internal_parts) then
    api:stop()
  end
end

local function tickIncrement()
  tick = tick + 1
end

---@param delta number
local function render(delta)
  animate(delta)
end

---@param animation DataAnimation
function api:play(animation, callback)
  if not playing then
    playing = true
    events.TICK:register(tickIncrement)
    events.RENDER:register(render)
  else
    playing_animation:overrideParts(false, internal_parts)
    playing_callback()
  end

  animation:overrideParts(true, internal_parts)
  playing_animation = animation
  playing_callback = callback
  tick = 0
end

function api:stop()
  if playing then
    playing = false
    events.TICK:remove(tickIncrement)
    events.RENDER:remove(render)

    playing_animation:overrideParts(false, internal_parts)
    playing_callback()
    playing_animation = nil
    playing_callback = nil
  end
end

---@return DataAnimation
function api:getPlayingAnim()
  return playing_animation
end

---@param parts {[string]: ModelPart}
function api:setParts(parts)
  internal_parts = parts
end

return api
