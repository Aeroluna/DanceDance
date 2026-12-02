local anim_root = models.model.anim_root
local root = anim_root.root

return {
  ---@type ModelPart
  root = models.model.anim_root, -- the rootiest of roots. this is the part that gets moved/locked for duet animations
  parts = {                      -- a map of part names in the animations to your actual modelparts
    ["root"] = root,
    ["Head"] = root.Head,
    ["Body"] = root.Body,
    ["LeftArm"] = root.LeftArm,
    ["RightArm"] = root.RightArm,
    ["LeftLeg"] = root.LeftLeg,
    ["RightLeg"] = root.RightLeg,
  },
  directory = "DanceDance",                                          -- where dances are stored
  join_keybind = keybinds:newKeybind("Join Dance", "key.keyboard.g"), -- the keybind used to join another persons dance, or stop your current dance
}
