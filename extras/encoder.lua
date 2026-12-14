--[[
This file is for encoding .bbmodel files into compressed .json files
Clients definitely should not have this and unless you are making animations, you shouldnt have it either

Example usage:
```
  local encode_key = keybinds:newKeybind("Encode", "key.keyboard.keypad.1")
  encode_key:setOnPress(function()
    encoder.encode()
  end)
```

This will look for files ending in `.json` in your `data/DanceDance/encode` directory.
There should be a corresponding `.bbmodel` file for each json.
```
cool_dances.json
cool_dances.bbmodel
```

The `.json` file should be structured as following:
```
[
  {
    "name": "Groove", // will only show up in the action wheel
    "type": "duet", // valid types are `copy` and `duet`. defaults to `copy`
    "roles": [ // only used for `duet`
      {
        "name": "Kronk", // will only show up in the action wheel
        "intros": [2], // the indices of animations to use while waiting for someone to join
        "animations": [4] // the indices of animations to use for the main content
      },
      {
        "name": "Ms. Birdwell",
        "intros": [1],
        "animations": [3]
      }
    ],
    "offset": { // only used for `duet`. the position and rotation offset of the joining party
      "position": [0, 0, -30],
      "rotation": [0, 180, 0]
    },
    "animations": [ // `copy` will select a random animation from this list. `duet` must refer to these animations from `roles`
      {
        "path": "dance_groove_intro",
        "speed": 2.08333333333
      },
      {
        "path": "dance_groove_intro2", // the name of the animation in BlockBench
        "speed": 2.08333333333, // a speed multiplier for the animation
        "sync": true, // if set to true, it will attempt to sync up this animation across all players, but may cut off the beginning while the pings load. false will simply play the animation as soon as possible
        "parts": { // a part map for remapping any parts
          "root2": "root", // this will remap a part named `root2` in BlockBench to a part named `root` in-game
          "Head2": "Head",
          "Body2": "Body",
          "LeftArm2": "LeftArm",
          "RightArm2": "RightArm",
          "LeftLeg2": "LeftLeg",
          "RightLeg2": "RightLeg"
        }
      },
      {
        "path": "dance_groove",
        "speed": 2.08333333333
      },
      {
        "path": "dance_groove2",
        "speed": 2.08333333333
      }
    ]
  }
]
```

--]]

if not host:isHost() then return end

local lualzw = require("../libs/lualzw")
local config = require("./config")

---@class DanceDance.Manifest
---@field name string
---@field type string?
---@field roles DanceDance.ManifestRole[]?
---@field offset DanceDance.ManifestOffset?
---@field animations DanceDance.ManifestAnimation[]

---@class DanceDance.ManifestAnimation
---@field path string
---@field speed number
---@field sync boolean
---@field parts {[string]: string}

---@class DanceDance.ManifestRole
---@field name string
---@field intros integer[]
---@field animations integer[]

---@class DanceDance.ManifestOffset
---@field position number[]
---@field rotation number[]

---@param path string
---@return DanceDance.Manifest[]
local function getManifest(path)
  local encode_file = path
  local read_buffer = data:createBuffer()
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

---@class DanceDance.BBModelAnimation
---@field name string
---@field loop string
---@field override boolean
---@field length number
---@field animators {[string]: DanceDance.BBModelAnimator}

---@class DanceDance.BBModelAnimator
---@field name string
---@field keyframes DanceDance.BBModelKeyframe[]

---@class DanceDance.BBModelKeyframe
---@field channel string
---@field time number
---@field data_points DanceDance.BBModelDataPoint[]
---@field interpolation string
---@field bezier_left_time number[]
---@field bezier_left_value number[]
---@field bezier_right_time number[]
---@field bezier_right_value number[]

---@class DanceDance.BBModelDataPoint
---@field x number
---@field y number
---@field z number

---@param path string
---@return DanceDance.BBModelAnimation[]
local function getModel(path)
  local read_buffer = data:createBuffer()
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

---@class DanceDance.EncoderApi
local api = {}

function api.encode()
  local target_dir = config.directory
  local encode_dir = target_dir .. "/encode"
  if not file:exists(encode_dir) then
    file:mkdirs(encode_dir)
  end

  for _, file_name in ipairs(file:list(encode_dir)) do
    local name, ext = file_name:match("^([^.]+)%.?(.*)")
    if ext == "json" and not file:isDirectory(encode_dir .. file_name) then
      local manifests = getManifest(encode_dir .. "\\" .. file_name)

      local json = getModel(encode_dir .. "\\" .. name .. ".bbmodel")

      --index by name to prevent multiple enumeration
      ---@type {[string]: DanceDance.BBModelAnimation}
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
            local parts = {}
            local part_map = manifest_animation.parts
            for _, animator in pairs(animation.animators) do
              if animator.keyframes then
                --remap parts if part map is included
                local part_name
                if part_map then
                  if part_map[animator.name] then
                    part_name = part_map[animator.name]
                  else
                    goto continue
                  end
                else
                  part_name = animator.name
                end

                table.insert(parts, part_name)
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

                animators[part_name] = channels
              end
              ::continue::
            end

            --cant use 'or' here because of boolean stuff
            --imagine if lua had '??' for null checking
            local sync = true
            if manifest_animation.sync ~= nil then
              sync = manifest_animation.sync
            end

            local result = toJson({
              loop = animation.loop,
              override = animation.override,
              length = animation.length,
              speed = manifest_animation.speed or 1,
              parts = parts,
              sync = sync,
              keyframes = animators,
            })
            result = lualzw.compress(result)
            table.insert(encoded_animations, toBase64(result))
          end
        end

        local write_buffer = data:createBuffer()
        local output_file = string.lower(manifest.name):gsub("[%p%c%s]", "") .. ".json"
        local encoded_file = target_dir .. "\\" .. output_file
        local write_success, write_stream = pcall(file.openWriteStream, file, encoded_file)
        if not write_success then
          print("Failed to open write stream:", write_stream)
          return
        end

        write_buffer:writeString(toJson({
          name = manifest.name,
          type = manifest.type or "copy",
          roles = manifest.roles,
          offset = manifest.offset,
          animations = encoded_animations,
        }))
        write_buffer:setPosition(0)
        write_buffer:writeToStream(write_stream)
        write_buffer:close()
        write_stream:close()
        print("Output to " .. output_file)
      end
    end
  end
end

return api
