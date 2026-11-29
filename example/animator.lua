require("./data_animation")

---@class AnimatorApi
local api = {}

local playing = false

---@type DataAnimation
local playing_animation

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
function api:play(animation)
  if not playing then
    playing = true
    events.TICK:register(tickIncrement)
    events.RENDER:register(render)
  end

  if playing_animation then
    playing_animation:overrideParts(false, internal_parts)
  end

  animation:overrideParts(true, internal_parts)
  playing_animation = animation
  tick = 0
end

function api:stop()
  if playing then
    playing = false
    events.TICK:remove(tickIncrement)
    events.RENDER:remove(render)

    playing_animation:overrideParts(false, internal_parts)
    playing_animation = nil
  end
end

---@param parts {[string]: ModelPart}
function api:setParts(parts)
  internal_parts = parts
end

return api
