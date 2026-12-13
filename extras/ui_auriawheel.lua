--[[
Example usage:
```
local auria_wheel = require("auria_wheel.main")
local dancedance = require("dancedance.main")

local page = auria_wheel.newPage()
table.insert(page.actions, dancedance.createAction())
auria_wheel:setPage(page)
```
]]--

if not host:isHost() then return {} end

---@type auria.wheel
local auria_wheel = require("../auria_wheel.main")
---@type DanceDance.AnimatorApi
local animator = require("./animator")
---@type DanceDance.NetworkingApi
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

---@class DanceDance.UIApi
local api = {}

function api.createAction()
  ---@type {[string]: DanceDance.DanceData}
  local dances = networking.readLocalData()

  local page = auria_wheel:newPage()
  page:setGroupSize(8)

  local n_actions = 1
  for name, dance in pairs(dances) do
    n_actions = n_actions + 1

    local action = page:newToggle():setIconItem("armor_stand")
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

      action:onScroll(function(dir)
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

    action:onPress(function()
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

  return auria_wheel.actions:newAction():setTitle("Dances"):setIconItem("armor_stand"):setPage(page)
end

return api
