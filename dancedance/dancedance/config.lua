--[[
=== DanceDance v1.0 ===
Github: https://github.com/Aeroluna/DanceDance
]]

---@class Config
---@field root ModelPart
---@field parts {[string]: ModelPart}
---@field directory string
---@field join_keybind Keybind
---@field silent_progress boolean

local anim_root = models.model.dancedance_root
local root = anim_root.root

---@type Config
local config = {
  -- the rootiest of roots. this is the part that gets moved/locked for duet animations
  ---@type ModelPart
  root = anim_root,

  -- a map of part names in the animations to your actual modelparts
  parts = {
    ["root"] = root,
    ["Head"] = root.Head,
    ["Body"] = root.Body,
    ["LeftArm"] = root.LeftArm,
    ["RightArm"] = root.RightArm,
    ["LeftLeg"] = root.LeftLeg,
    ["RightLeg"] = root.RightLeg,
  },

  -- where dances are stored
  directory = "DanceDance",

  -- the keybind used to join another persons dance, or stop your current dance
  join_keybind = keybinds:newKeybind("Join Dance", "key.keyboard.g"),

  -- if enabled, dont show the big loading icon over your head while loading
  silent_progress = false
}

return config
