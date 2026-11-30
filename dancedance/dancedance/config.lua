return {
  ---@type ModelPart
  root = models.model.root,
  parts = {
    ["Head"] = models.model.root.Head,
    ["Body"] = models.model.root.Body,
    ["LeftArm"] = models.model.root.LeftArm,
    ["RightArm"] = models.model.root.RightArm,
    ["LeftLeg"] = models.model.root.LeftLeg,
    ["RightLeg"] = models.model.root.RightLeg,
  },
  directory = "DanceDance",
}
