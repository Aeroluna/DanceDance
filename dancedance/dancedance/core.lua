if not host:isHost() then return end

local ui = require("./ui")

local page = action_wheel:newPage()

page:setAction(-1, ui:createAction())

action_wheel:setPage(page)
