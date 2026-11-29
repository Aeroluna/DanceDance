if not host:isHost() then return end

local zlib = require "./zlib"

local encode_key = keybinds:newKeybind("Encode", "key.keyboard.keypad.1")

---@class Manifest
---@field name string
---@field animations ManifestAnimation[]

---@class ManifestAnimation
---@field path string

---@param path string
---@return Manifest[]
local function getManifest(path)
  local encode_file = path
  local read_buffer = data:createBuffer(1024000)
  local read_success, read_stream = pcall(file.openReadStream, file, encode_file)
  if not read_success then
    print("Failed to open read stream:", read_stream)
    return nil
  end
  read_buffer:readFromStream(read_stream)
  local read_bufferLen = read_buffer:getLength()
  read_buffer:setPosition(0)
  local input = read_buffer:readString(read_bufferLen)
  read_buffer:close()
  read_stream:close()

  return parseJson(input)
end

---@class BBModelAnimation
---@field name string
---@field loop string
---@field override boolean
---@field length number
---@field animators {[string]: BBModelAnimator}

---@class BBModelAnimator
---@field name string
---@field keyframes BBModelKeyframe[]

---@class BBModelKeyframe
---@field channel string
---@field time number
---@field data_points BBModelDataPoint[]
---@field interpolation string
---@field bezier_left_time number[]
---@field bezier_left_value number[]
---@field bezier_right_time number[]
---@field bezier_right_value number[]

---@class BBModelDataPoint
---@field x number
---@field y number
---@field z number

---@param path string
---@return BBModelAnimation[]
local function getModel(path)
  local read_buffer = data:createBuffer(1024000)
  local read_success, read_stream = pcall(file.openReadStream, file, path)
  if not read_success then
    print("Failed to open read stream:", read_stream)
    return nil
  end
  read_buffer:readFromStream(read_stream)
  local read_bufferLen = read_buffer:getLength()
  read_buffer:setPosition(0)
  local input = read_buffer:readString(read_bufferLen)
  read_buffer:close()
  read_stream:close()

  return parseJson(input).animations
end

---@param string string
---@return string
local function toBase64(string)
  local buffer = data:createBuffer(#string)
  local ok, result = pcall(buffer.writeByteArray, buffer, string)
  if not ok then return "" end
  buffer:setPosition(0)
  local out = buffer:readBase64(buffer:available())
  buffer:close()
  return out
end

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
    if ext == "json" and not file:isDirectory(encode_dir .. file_name) then
      local manifests = getManifest(encode_dir .. "\\" .. file_name)

      local json = getModel(encode_dir .. "\\" .. name .. ".bbmodel")

      --index by name to prevent multiple enumeration
      local animations = {}
      for _, anim in pairs(json) do
        animations[anim.name] = anim
      end

      for _, manifest in pairs(manifests) do
        local encoded_animations = {}
        for _, manifest_animation in pairs(manifest.animations) do
          local animation = animations[manifest_animation.path]
          if animation then
            local animators = {}
            for _, animator in pairs(animation.animators) do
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

            local result = toJson({
              loop = animation.loop == "loop",
              override = animation.override,
              length = animation.length,
              keyframes = animators,
            })
            result = zlib.Deflate.Compress(result)
            table.insert(encoded_animations, toBase64(result))
          end
        end

        local write_buffer = data:createBuffer(1024000)
        local encoded_file = dir ..
        "\\" .. string.lower(manifest.name):gsub("[%p%c%s]", "") .. ".json"
        local write_success, write_stream = pcall(file.openWriteStream, file, encoded_file)
        if not write_success then
          print("Failed to open write stream:", write_stream)
          return
        end

        write_buffer:writeString(toJson({
          name = manifest.name,
          animations = encoded_animations
        }))
        write_buffer:setPosition(0)
        write_buffer:writeToStream(write_stream)
        write_buffer:close()
        write_stream:close()
      end
    end
  end
end)
