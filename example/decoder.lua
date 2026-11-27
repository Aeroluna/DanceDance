if not host:isHost() then return end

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
  local tick = 0
  local main_dance = dances.dance_dare

  if main_dance.override then
    for _, part in pairs(expected_parts) do
      part:setParentType("None");
    end
  end

  events.TICK:register(function()
    for part_name, part in pairs(expected_parts) do
      local second = (tick / 20) % main_dance.length

      local rot_keyframes = main_dance.keyframes[part_name].rotation
      local rot_l, rot_r = binarySearch(second, rot_keyframes)
      local rot_current_data = rot_keyframes[rot_l].data
      local rot_next_data = rot_keyframes[rot_r].data
      local rot_current_vec = vec(rot_current_data.x, rot_current_data.y, rot_current_data.z)
      local rot_next_vec = vec(rot_next_data.x, rot_next_data.y, rot_next_data.z)
      local rot_normal_time = (second - rot_keyframes[rot_l].time) / (rot_keyframes[rot_r].time - rot_keyframes[rot_l].time)
      part:setRot(math.lerp(rot_current_vec, rot_next_vec, rot_normal_time))

      local pos_keyframes = main_dance.keyframes[part_name].position
      local pos_l, pos_r = binarySearch(second, pos_keyframes)
      local pos_current_data = pos_keyframes[pos_l].data
      local pos_next_data = pos_keyframes[pos_r].data
      local pos_current_vec = vec(pos_current_data.x, pos_current_data.y, pos_current_data.z)
      local pos_next_vec = vec(pos_next_data.x, pos_next_data.y, pos_next_data.z)
      local pos_normal_time = (second - pos_keyframes[pos_l].time) / (pos_keyframes[pos_r].time - pos_keyframes[pos_l].time)
      part:setPos(math.lerp(pos_current_vec, pos_next_vec, pos_normal_time))
    end
    tick = tick + 1
  end)
end)
