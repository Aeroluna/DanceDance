--[[
=== DanceDance v0.0.2 ===
Github: https://github.com/Aeroluna/DanceDance
]]

---@type DanceDance.UIApi
local ui = require("./ui")
---@type DanceDance.AnimatorApi
local animator = require("./animator")

---@class DanceDance
local api = {}

-- can return Action or auria.wheel.action
---@return any
function api.createAction()
  return ui.createAction()
end

-- Return whether or not a dance is currently playing
---@return boolean
function api.getPlaying()
  return animator.getPlaying()
end

return api
