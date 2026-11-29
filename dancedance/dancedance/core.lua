if not host:isHost() then return end

local encoder = require("./encoder")
local ui = require("./ui")

local dir = "dancedance"
local encode_dir = dir .. "/encode"

if not file:exists(dir) then
  file:mkdirs(dir)
end

local encode_key = keybinds:newKeybind("Encode", "key.keyboard.keypad.1")
encode_key:setOnPress(function()
  encoder:encode(encode_dir, dir)
end)


local page = action_wheel:newPage()

page:setAction(-1, ui:createAction())

action_wheel:setPage(page)
