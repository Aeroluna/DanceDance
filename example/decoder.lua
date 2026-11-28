if not host:isHost() then return end

require("./data_animation")

local decode_key = keybinds:newKeybind("Decode", "key.keyboard.keypad.2")

local function binarySearch(time, list)
  local l = 0;
  local r = #list;

  while l < r - 1 do
    local m = math.floor((l + r) / 2);
    local point_time = list[m + 1].time;

    if point_time < time then
      l = m;
    else
      r = m;
    end
  end

  return l + 1, r + 1
end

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

      dances[name] = parseJson(input)
    end
  end

  local expected_parts = {
    ["Head"] = models.model.root.Head,
    ["Body"] = models.model.root.Body,
    ["LeftArm"] = models.model.root.LeftArm,
    ["RightArm"] = models.model.root.RightArm,
    ["LeftLeg"] = models.model.root.LeftLeg,
    ["RightLeg"] = models.model.root.RightLeg,
  }
  local main_dance = dances.dance_smug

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
    time = time * 2
    animation:animate(time, expected_parts)
  end)
end)
