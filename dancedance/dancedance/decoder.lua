if not host:isHost() then return end

local config = require("./config")

---@class DanceData
---@field name string
---@field animations string[]

---@class DecoderApi
local api = {}

---@return {[string]: DanceData}
function api:readData()
  local dances = {}

  local dir = config.directory
  for _, file_name in ipairs(file:list(dir)) do
    local name, ext = file_name:match("^([^.]+)%.?(.*)")
    if ext == "json" and not file:isDirectory(dir .. file_name) then
      local dance = dir .. "\\" .. file_name
      local read_buffer = data:createBuffer(1024000)
      local read_success, read_stream = pcall(file.openReadStream, file, dance)
      if read_success then
        read_buffer:readFromStream(read_stream)
        local read_bufferLen = read_buffer:getLength()
        read_buffer:setPosition(0)
        local input = read_buffer:readString(read_bufferLen)
        read_buffer:close()
        read_stream:close()

        dances[name] = parseJson(input)
      else
        print("Failed to open read stream:", read_stream)
      end
    end
  end

  table.sort(dances)
  return dances
end

return api
