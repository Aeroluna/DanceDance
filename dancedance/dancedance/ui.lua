if not host:isHost() then return {} end

local animator = require("./animator")
local decoder = require("./decoder")

---@class UI
local api = {}

function api:createAction()
  ---@type {[string]: DanceData}
  local dances = decoder:readData()

  local page = action_wheel:newPage()

  ---@type { page: Page?, rightClick: ActionWheelAPI.clickFunc }
  local old_wheel = {}
  local function back()
    action_wheel:setPage(old_wheel.page)
    action_wheel.rightClick = old_wheel.right
  end

  page:newAction():title("Back"):item("arrow"):onLeftClick(back)

  ---@type {[string]: DataAnimation}
  local dance_animations = {}

  local n_actions = 1
  for index, dance in pairs(dances) do
    n_actions = n_actions + 1

    local action = page:newAction():title(dance.name):item("armor_stand")

    local callback = function()
      action:setToggled(false)
    end

    action:onLeftClick(function()
      local anim = dance_animations[index]
      if not anim then
        anim = DataAnimation(dance.animations[1])
        dance_animations[index] = anim
      end

      if animator:getPlayingAnim() ~= anim then
        animator:play(dance_animations[index], callback)
        action:setToggled(true)
      else
        animator:stop()
      end
    end)
  end

  while n_actions % 8 ~= 0 do
    n_actions = n_actions + 1
    page:newAction():hoverColor(0, 0, 0)
  end

  return action_wheel:newAction():title("Animations"):item("armor_stand"):onLeftClick(function()
    old_wheel.page = action_wheel:getCurrentPage()
    old_wheel.right = action_wheel.rightClick
    action_wheel.rightClick = back
    action_wheel:setPage(page)
  end)
end

return api
