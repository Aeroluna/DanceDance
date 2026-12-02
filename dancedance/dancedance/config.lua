local anim_root = models.model.anim_root
local root = anim_root.root

return {
  -- the rootiest of roots. this is the part that gets moved/locked for duet animations
  ---@type ModelPart
  root = models.model.anim_root,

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
}
