-- Auto generated script file --

--hide vanilla model
vanilla_model.PLAYER:setVisible(false)

local player_picker = require("dancedance.player_picker")
local networking = require("dancedance.networking")
local animator = require("dancedance.animator")

local join_key = keybinds:newKeybind("Join", "key.keyboard.z")
join_key:setOnPress(function()
  if animator:getPlaying() then
    networking:stopAnim()
  else
    local target = player_picker:pick_player()
    if target then
      networking:joinPlayer(target)
    end
  end
end)
