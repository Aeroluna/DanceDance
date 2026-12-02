-- Auto generated script file --

--hide vanilla model
vanilla_model.PLAYER:setVisible(false)

if not host:isHost() then return end

local ui = require("dancedance.ui")

local page = action_wheel:newPage()
page:setAction(-1, ui:createAction())
action_wheel:setPage(page)
