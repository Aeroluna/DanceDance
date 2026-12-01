local anim_root = models.model.anim_root
local root = anim_root.root

return {
  ---@type ModelPart
  root = models.model.anim_root,
  parts = {
    ["root"] = root,
    ["Head"] = root.Head,
    ["Body"] = root.Body,
    ["LeftArm"] = root.LeftArm,
    ["RightArm"] = root.RightArm,
    ["LeftLeg"] = root.LeftLeg,
    ["RightLeg"] = root.RightLeg,
  },
  directory = "DanceDance",
}
