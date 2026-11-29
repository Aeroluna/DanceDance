local animator = require("./animator")

animator:setParts({
  ["root"] = models.model.root,
  ["Head"] = models.model.root.Head,
  ["Body"] = models.model.root.Body,
  ["LeftArm"] = models.model.root.LeftArm,
  ["RightArm"] = models.model.root.RightArm,
  ["LeftLeg"] = models.model.root.LeftLeg,
  ["RightLeg"] = models.model.root.RightLeg,
})

if not host:isHost() then return end

local encoder = require("./encoder")
local decoder = require("./decoder")

local dir = "dancedance"
local encode_dir = dir .. "/encode"

if not file:exists(dir) then
  file:mkdirs(dir)
end

local encode_key = keybinds:newKeybind("Encode", "key.keyboard.keypad.1")
encode_key:setOnPress(function()
  encoder:encode(encode_dir, dir)
end)

---@type {[string]: DanceData}
local dances = decoder:readData(dir)

local page = action_wheel:newPage()

---@type { page: Page?, rightClick: ActionWheelAPI.clickFunc }
local old_wheel = {}
local function back()
  action_wheel:setPage(old_wheel.page)
  action_wheel.rightClick = old_wheel.right
end

page:newAction():title("§lBack§r"):item("arrow"):onLeftClick(back)

---@type {[string]: DataAnimation}
local dance_animations = {}

local n_actions = 1
for index, dance in pairs(dances) do
  n_actions = n_actions + 1

  local action = page:newAction():title(dance.name):item("armor_stand")
  --if action_type == "action" then
  action:onLeftClick(function()
    if not dance_animations[index] then
      dance_animations[index] = DataAnimation(dance.animations[1])
    end

    animator:play(dance_animations[index])
  end)
  --elseif action_type == "toggle" then
  --action:onToggle(function(state) print(index) end)
  --end
end

while n_actions % 8 ~= 0 do
  n_actions = n_actions + 1
  page:newAction():hoverColor(0, 0, 0)
end

action_wheel:setPage(page)

return action_wheel:newAction():title("Animations"):item("armor_stand"):onLeftClick(function()
  old_wheel.page = action_wheel:getCurrentPage()
  old_wheel.right = action_wheel.rightClick
  action_wheel.rightClick = back
  action_wheel:setPage(page)
end)
