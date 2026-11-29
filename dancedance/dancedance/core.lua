if not host:isHost() then return end

local encoder = require("./encoder")
local ui = require("./ui")

local encode_key = keybinds:newKeybind("Encode", "key.keyboard.keypad.1")
encode_key:setOnPress(function()
  encoder:encode()
end)

local page = action_wheel:newPage()

page:setAction(-1, ui:createAction())

action_wheel:setPage(page)
