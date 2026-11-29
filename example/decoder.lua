if not host:isHost() then return end

local zlib = require "./zlib"

require("./data_animation")

---@param string string
---@return string
local function parseBase64(string)
	local buffer = data:createBuffer(#string)
	local ok, result = pcall(buffer.writeBase64, buffer, string)
	if not ok then return "" end
	buffer:setPosition(0)
	local out = buffer:readByteArray(buffer:available())
	buffer:close()
	return out
end

local decode_key = keybinds:newKeybind("Decode", "key.keyboard.keypad.2")

decode_key:setOnPress(function()
  local dir = "dancedance"

  if not file:exists(dir) then
    file:mkdirs(dir)
  end

  local dances = {}

  for _, file_name in ipairs(file:list(dir)) do
    local name, ext = file_name:match("^([^.]+)%.?(.*)")
    if ext == "json" and not file:isDirectory(dir .. file_name) then
      local dance = dir .. "\\" .. file_name
      local read_buffer = data:createBuffer(1024000)
      local read_success, read_stream = pcall(file.openReadStream, file, dance)
      if not read_success then
        print("Failed to open read stream:", read_stream)
        return
      end
      read_buffer:readFromStream(read_stream)
      local read_bufferLen = read_buffer:getLength()
      read_buffer:setPosition(0)
      local input = read_buffer:readString(read_bufferLen)
      read_buffer:close()
      read_stream:close()

      local json = parseJson(input)

      local animations = {}
      for _, value in pairs(json.animations) do
        local result = parseBase64(value)
        result = zlib.Deflate.Decompress(result)
        table.insert(animations, parseJson(result))
      end

      dances[name] = {
        name = json.name,
        animations = animations
      }
    end
  end

  local expected_parts = {
    ["root"] = models.model.root,
    ["Head"] = models.model.root.Head,
    ["Body"] = models.model.root.Body,
    ["LeftArm"] = models.model.root.LeftArm,
    ["RightArm"] = models.model.root.RightArm,
    ["LeftLeg"] = models.model.root.LeftLeg,
    ["RightLeg"] = models.model.root.RightLeg,
  }
  local main_dance = dances.smug.animations[1]

  if main_dance.override then
    for _, part in pairs(expected_parts) do
      part:setParentType("None");
    end
  end

  local animation = DataAnimation(true, main_dance.length, main_dance.keyframes)

  local tick = 0
  events.TICK:register(function()
    tick = tick + 1
  end)
  events.RENDER:register(function(delta, context)
    local time = (tick+delta) / 20
    time = time * 2.46
    animation:animate(time, expected_parts)
  end)
end)
