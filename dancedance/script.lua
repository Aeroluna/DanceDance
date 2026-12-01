-- Auto generated script file --

--hide vanilla model
vanilla_model.PLAYER:setVisible(false)

local encoder = require("dancedance.encoder")
local player_picker = require("dancedance.player_picker")
local networking = require("dancedance.networking")
local animator = require("dancedance.animator")

local encode_key = keybinds:newKeybind("Encode", "key.keyboard.keypad.1")
encode_key:setOnPress(function()
  encoder:encode()
end)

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

keybinds:newKeybind("lock", "key.keyboard.v"):setOnPress(function()
  host:setUnlockCursor(not host:isCursorUnlocked())
end)
