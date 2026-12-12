--[[
=== DanceDance v0.0.1 ===
Github: https://github.com/Aeroluna/DanceDance
]]

if not host:isHost() then return {} end

---@type AnimatorApi
local animator = require("./animator")
---@type NetworkingApi
local networking = require("./networking")

local last_action

local function getNextScrollOption(hovered, titles, dir) -- by Eiden__ (modified)
  return (hovered + -dir - 1) % #titles + 1
end

local function getScrollTitle(selected, hovered, titles, main_title) -- by Eiden__ (modified)
  local tbl = {}
  tbl[#tbl + 1] = { text = main_title, color = "#FFFFFF" }
  for index, title in ipairs(titles) do
    local color = selected == index and "#F3C738" or "#797979"
    if index == hovered then
      tbl[#tbl + 1] = { text = "\n> " .. title, color = color }
    else
      tbl[#tbl + 1] = { text = "\n  " .. title, color = color }
    end
  end
  return toJson(tbl)
end

local selected = {}

---@class UI
local api = {}

function api.createAction()
  ---@type {[string]: DanceData}
  local dances = networking.readLocalData()

  local page = action_wheel:newPage()

  ---@type { page: Page?, rightClick: ActionWheelAPI.clickFunc }
  local old_wheel = {}
  local function back()
    action_wheel:setPage(old_wheel.page)
    action_wheel.rightClick = old_wheel.right
  end

  page:newAction():title("Back"):item("arrow"):setOnLeftClick(back)

  local n_actions = 1
  for name, dance in pairs(dances) do
    n_actions = n_actions + 1

    local action = page:newAction():setItem("armor_stand")
    if dance.roles and #dance.roles > 1 then
      local selection = {
        hovered = 1,
      }

      local names = {}
      for i, value in ipairs(dance.roles) do
        names[i] = value.name or i
      end

      local function update()
        action:setTitle(getScrollTitle(selection.selected, selection.hovered, names, dance.name))
      end

      selection.update = update
      selected[action] = selection

      update()

      action:setOnScroll(function(dir)
        selection.hovered = getNextScrollOption(selection.hovered, names, dir)
        update()
      end)
    else
      action:setTitle(dance.name)
    end

    local function callback()
      action:setToggled(false)
      if selected[action] then
        selected[action].selected = nil
        selected[action].update()
      end
    end

    action:setOnLeftClick(function()
      if animator.getStarted() and last_action == action then
        networking.stopAnim()
      else
        if selected[action] then
          local selected_index = selected[action].hovered
          selected[action].selected = selected_index
          selected[action].update()
          networking.playAnim(name, selected_index, callback)
        else
          networking.playAnim(name, 1, callback)
        end

        action:setToggled(true)
        last_action = action
      end
    end)
  end

  -- thank you auto animations
  while n_actions % 8 ~= 0 do
    n_actions = n_actions + 1
    page:newAction():hoverColor(0, 0, 0)
  end

  return action_wheel:newAction():title("Dances"):item("armor_stand"):onLeftClick(function()
    old_wheel.page = action_wheel:getCurrentPage()
    old_wheel.right = action_wheel.rightClick
    action_wheel.rightClick = back
    action_wheel:setPage(page)
  end)
end

return api
