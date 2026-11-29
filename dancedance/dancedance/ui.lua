if not host:isHost() then return {} end

local animator = require("./animator")
local networking = require("./networking")

local last_action

---@class UI
local api = {}

function api:createAction()
  ---@type {[string]: DanceData}
  local dances = networking:readLocalData()

  local page = action_wheel:newPage()

  ---@type { page: Page?, rightClick: ActionWheelAPI.clickFunc }
  local old_wheel = {}
  local function back()
    action_wheel:setPage(old_wheel.page)
    action_wheel.rightClick = old_wheel.right
  end

  page:newAction():title("Back"):item("arrow"):onLeftClick(back)

  local n_actions = 1
  for name, dance in pairs(dances) do
    n_actions = n_actions + 1

    local action = page:newAction():title(dance.name):item("armor_stand")

    local callback = function()
      action:setToggled(false)
    end

    action:onLeftClick(function()
      if animator:getPlaying() and last_action == action  then
        networking:stopAnim()
      else
        networking:playAnim(name, 1, callback)
        action:setToggled(true)
        last_action = action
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
