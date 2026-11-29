local zlib = require "./zlib"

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

---@class DataAnimation
---@field loop boolean
---@field override boolean
---@field length number
---@field speed number
---@field original_parent_types {[string]: string}
---@field animators {[string]: {[string]: Animator}}
---@field animate fun(self: self, time: number, parts: {[string]: ModelPart})
---@field overrideParts fun(self: self, state: boolean, parts: {[string]: ModelPart})

---@class Keyframe
---@field time number
---@field interpolation string
---@field data Vector3
---@field bezier_left_time Vector3?
---@field bezier_left_value Vector3?
---@field bezier_right_time Vector3?
---@field bezier_right_value Vector3?

---@class Animator
---@field keyframes Keyframe[]
---@field interpolate fun(self: self, time: number) : Vector3

---all these years later and nyri0 is still saving my ass
---@param time number
---@param list Keyframe[]
---@return integer prev_index, integer next_index
local function binarySearch(time, list)
  local l = 1;
  local r = #list;

  while l <= r do
    local m = math.floor((l + r) / 2);
    local point_time = list[m].time;

    if point_time < time then
      l = m + 1;
    else
      r = m - 1;
    end
  end

  return r, l
end

-- copied from figura
---@param points Keyframe[]
---@param a integer
---@param b integer
---@param delta number
---@return Vector3
local function catmullRom(points, a, b, delta)
  local p1 = points[a].data;
  local p2 = points[b].data;
  local p0 = a - 1 < 1 and p1 or points[a - 1].data;
  local p3 = b + 1 > #points and p2 or points[b + 1].data;

  return 0.5 *
      (2 * p1 + (-p0 + p2) * delta + (2 * p0 - 5 * p1 + 4 * p2 - p3) * delta * delta + (-p0 + 3 * p1 - 3 * p2 + p3) * delta * delta * delta);
end

-- copied from figura
---@param t number
---@param p0 number
---@param p1 number
---@param p2 number
---@param p3 number
---@return number
local function bezier(t, p0, p1, p2, p3)
  local d = 1 - t;
  return p0 * d * d * d + 3 * p1 * d * d * t + 3 * p2 * d * t * t + p3 * t * t * t;
end

-- copied from figura
---@param t number
---@param p0 number
---@param p1 number
---@param p2 number
---@param p3 number
---@return number
local function bezierDerivative(t, p0, p1, p2, p3)
  local d = 1 - t;
  return 3 * (p1 - p0) * d * d + 6 * (p2 - p1) * d * t + 3 * (p3 - p2) * t * t;
end

-- copied from figura
---@param x number
---@param p0 number
---@param p1 number
---@param p2 number
---@param p3 number
---@return number
local function bezierFindT(x, p0, p1, p2, p3)
  local tolerance = 0.0001;
  local t = 0.5;

  for _ = 1, 100 do
    local xBezier = bezier(t, p0, p1, p2, p3)
    local dxBezier = bezierDerivative(t, p0, p1, p2, p3)

    if dxBezier == 0 then
      break
    end

    local tNext = t - (xBezier - x) / dxBezier

    if math.abs(tNext - t) < tolerance then
      return tNext
    end

    t = tNext
  end

  return t
end

---this interpolates on one channel on one part
---@param keyframes Keyframe[]
---@return Animator
function Animator(keyframes)
  ---@type Animator
  local animator = {
    keyframes = keyframes,
    interpolate = function(self, time)
      local low, high = binarySearch(time, self.keyframes)

      local prev_keyframe = self.keyframes[low]
      local next_keyframe = self.keyframes[high]

      if not prev_keyframe then
        return next_keyframe.data
      end
      if not next_keyframe then
        return prev_keyframe.data
      end

      --print("low: "..low.." | high: "..high)
      local normal_time = (time - prev_keyframe.time) /
          (next_keyframe.time - prev_keyframe.time)

      local current_interpolation = prev_keyframe.interpolation;
      local next_interpolation = next_keyframe.interpolation;
      if current_interpolation == "step" then
        return normal_time < 1 and prev_keyframe.data or next_keyframe.data
      elseif current_interpolation == "linear" and
          (next_interpolation == "linear" or next_interpolation == "step") then
        return math.lerp(prev_keyframe.data, next_keyframe.data, normal_time) --[[@as Vector3]]
      elseif current_interpolation == "catmullrom" or
          next_interpolation == "catmullrom" then
        return catmullRom(self.keyframes, low, high, normal_time)
      elseif current_interpolation == "bezier" or
          next_interpolation == "bezier" then
        local p1Time = prev_keyframe.bezier_right_time or vec(0, 0, 0)
        local p2Time = next_keyframe.bezier_left_time or vec(0, 0, 0)
        local p0 = prev_keyframe.data
        local p3 = next_keyframe.data
        local p1 = (prev_keyframe.bezier_right_value or vec(0, 0, 0)) + p0
        local p2 = (next_keyframe.bezier_left_value or vec(0, 0, 0)) + p3
        return vec(
          bezier(bezierFindT(normal_time, 0, p1Time.x, 1 + p2Time.x, 1), p0.x, p1.x, p2.x, p3.x),
          bezier(bezierFindT(normal_time, 0, p1Time.y, 1 + p2Time.y, 1), p0.y, p1.y, p2.y, p3.y),
          bezier(bezierFindT(normal_time, 0, p1Time.z, 1 + p2Time.z, 1), p0.z, p1.z, p2.z, p3.z)
        )
      else
        return nil
      end
    end,
  }

  return animator
end

---@class SerializedAnimation
---@field loop string
---@field override boolean
---@field length number,
---@field speed number,
---@field parts string[],
---@field keyframes {[string]: {[string]: SerializedKeyframe[]}},

---@class SerializedKeyframe
---@field time number
---@field interpolation string
---@field data SerializedPoint
---@field bezier_left_time number[]?
---@field bezier_left_value number[]?
---@field bezier_right_time number[]?
---@field bezier_right_value number[]?

---@class SerializedPoint
---@field x number
---@field y number
---@field z number

---@param self DataAnimation
---@param time number
---@param parts ModelPart[]
---@return boolean success
local animate = function(self, time, parts)
  time = time * self.speed
  if (not self.loop) and time > self.length then
    return false
  else
    time = time % self.length
  end

  for key, part in pairs(parts) do
    local channels = self.animators[key]
    if channels then
      local pos_animator = channels.position
      local rot_animator = channels.rotation
      if pos_animator then
        part:setPos(pos_animator:interpolate(time))
      end
      if rot_animator then
        part:setRot(rot_animator:interpolate(time))
      end
    end
  end

  return true
end

---@param self DataAnimation
---@param state boolean
---@param parts ModelPart[]
local overrideParts = function(self, state, parts)
  if not self.override then return end
  local original_parent_types = self.original_parent_types
  for part_name, _ in pairs(self.animators) do
    local model_part = parts[part_name]
    if model_part then
      if not original_parent_types[part_name] then
        original_parent_types[part_name] = model_part:getParentType()
      end

      if state then
        model_part:setParentType("None");
      else
        model_part:setRot(nil)
        model_part:setPos(nil)
        model_part:setParentType(original_parent_types[part_name]);
      end
    end
  end
end

---@param raw string Base64 encoded Deflate compressed JSON
---@return DataAnimation
function DataAnimation(raw)
  local result = parseBase64(raw)
  result = zlib.Deflate.Decompress(result)
  ---@type SerializedAnimation
  local serialized_animation = parseJson(result)

  print(serialized_animation.loop)
  ---@type DataAnimation
  local data_animation = {
    loop = serialized_animation.loop == "loop",
    override = serialized_animation.override,
    length = serialized_animation.length,
    speed = serialized_animation.speed,
    original_parent_types = {},
    animators = {},
    animate = animate,
    overrideParts = overrideParts
  }

  ---keyframe deserialization
  for part_name, channels in pairs(serialized_animation.keyframes) do
    ---@type {[string]: Animator}
    local channel_to_animator = {}
    for channel_name, keyframe_data in pairs(channels) do
      ---@type Keyframe[]
      local deserialized_keyframes = {}
      for i, value in ipairs(keyframe_data) do
        local data = value.data
        local keyframe = {
          time = value.time,
          interpolation = value.interpolation,
          data = vec(data.x, data.y, data.z),
        }

        local bezier_vecs = { "bezier_left_time", "bezier_left_value", "bezier_right_time",
          "bezier_right_value" }
        for _, bez_name in pairs(bezier_vecs) do
          if value[bez_name] then
            keyframe[bez_name] = vec(value[bez_name][1], value[bez_name][2], value[bez_name][3])
          end
        end

        deserialized_keyframes[i] = keyframe
      end

      channel_to_animator[channel_name] = Animator(deserialized_keyframes)
    end

    data_animation.animators[part_name] = channel_to_animator
  end

  return data_animation
end
