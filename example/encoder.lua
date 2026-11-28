if not host:isHost() then return end

local encode_key = keybinds:newKeybind("Encode", "key.keyboard.keypad.1")

encode_key:setOnPress(function()
  local expected_parts = {
    ["root"] = true,
    ["Head"] = true,
    ["Body"] = true,
    ["LeftArm"] = true,
    ["RightArm"] = true,
    ["LeftLeg"] = true,
    ["RightLeg"] = true,
  }

  local dir = "dancedance"
  local encode_dir = dir .. "/encode"

  if not file:exists(encode_dir) then
    file:mkdirs(encode_dir)
  end

  for _, file_name in ipairs(file:list(encode_dir)) do
    local name, ext = file_name:match("^([^.]+)%.?(.*)")
    if ext == "bbmodel" and not file:isDirectory(encode_dir .. file_name) then
      local encode_file = encode_dir .. "\\" .. file_name
      local read_buffer = data:createBuffer(1024000)
      local read_success, read_stream = pcall(file.openReadStream, file, encode_file)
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

      local json = parseJson(input).animations

      for _, anim in pairs(json) do
        local animators = {}
        for _, animator in pairs(anim.animators) do
          if expected_parts[animator.name] and animator.keyframes then
            local channels = {}
            for _, keyframe in pairs(animator.keyframes) do
              local keyframes = channels[keyframe.channel]
              if not channels[keyframe.channel] then
                keyframes = {}
                channels[keyframe.channel] = keyframes
              end
              local data_points = keyframe.data_points[1]
              table.insert(keyframes, {
                time = keyframe.time,
                data = {
                  x = data_points.x,
                  y = data_points.y,
                  z = data_points.z,
                },
                interpolation = keyframe.interpolation,
                bezier_left_time = keyframe.bezier_left_time,
                bezier_left_value = keyframe.bezier_left_value,
                bezier_right_time = keyframe.bezier_right_time,
                bezier_right_value = keyframe.bezier_right_value,
              })
            end

            for _, keyframes in pairs(channels) do
              table.sort(keyframes, function(a, b)
                return a.time < b.time
              end)
            end

            animators[animator.name] = channels
          end
        end

        local write_buffer = data:createBuffer(1024000)
        local encoded_file = dir .. "\\" .. anim.name .. ".json"
        local write_success, write_stream = pcall(file.openWriteStream, file, encoded_file)
        if not write_success then
          print("Failed to open write stream:", write_stream)
          return
        end

        write_buffer:writeString(toJson({
          loop = anim.loop == "loop",
          override = anim.override,
          length = anim.length,
          keyframes = animators,
        }));
        write_buffer:setPosition(0)
        write_buffer:writeToStream(write_stream)
        write_buffer:close()
        write_stream:close()
      end
    end
  end
end)
