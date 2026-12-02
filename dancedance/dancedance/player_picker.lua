-- kinda copied from animation mirror by Tameno
if not host:isHost() then return end

local networking = require("./networking")
local animator = require("./animator")
local config = require("./config")

local players = world.getPlayers()

---@type {[string]: JoinText}
local texts = {}

local next_player
local valid_players = {}

events.TICK:register(function()
  next_player = next(players, next_player)
  local current_player = players[next_player]
  if current_player then
    if current_player == player then return end
    -- iterate through one player per tick
    local target_vars = current_player:getVariable("dancedance")
    if target_vars and target_vars.getJoinInfo then
      local ok, joinable, uuid = pcall(target_vars.getJoinInfo)
      if ok and joinable and uuid ~= networking:getCurrentUuid() then
        if not texts[current_player] then
          texts[current_player] = JoinText(current_player)
        end

        valid_players[current_player] = true
      end
    end
  else
    -- dispose of any orphaned texts after iterating
    for key, value in pairs(texts) do
      if not valid_players[key] then
        value:dispose()
        texts[key] = nil
      end
    end
    for key, _ in pairs(valid_players) do
      valid_players[key] = nil
    end
  end
end)

---@class JoinText
---@field entity Entity
---@field part ModelPart
---@field dispose function

-- creates a part with text in world space that tracks on to eligible players
---@param entity Entity
---@return JoinText
function JoinText(entity)
  local part = models:newPart("", "World")
  part:newPart("", "Camera")
      :newText("")
      :text(":help:\n↓")
      :alignment("CENTER")
      :setScale(vec(0.75, 0.75, 0.75))
      :setOutline(true)

  ---@param delta number
  local render = function(delta)
    part:setPos(entity:getPos(delta) * 16 + vec(0, entity:getBoundingBox().y * 16 + 20, 0))
  end

  events.WORLD_RENDER:register(render)

  local dispose = function()
    events.WORLD_RENDER:remove(render)
    part:remove()
  end

  return {
    dispose = dispose,
  }
end

local function pick_player()
  if not player:isLoaded() then
    return nil
  end

  local start_pos = player:getPos()
  start_pos.y = start_pos.y + player:getEyeHeight()
  local end_pos = start_pos + player:getLookDir() * host:getReachDistance()
  local entity, _ = raycast:entity(start_pos, end_pos, function(entity)
    return entity ~= player
  end)

  if not entity or not entity:isPlayer() then
    return nil
  end

  return entity:getUUID()
end

config.join_keybind:setOnPress(function()
  if animator:getPlaying() then
    networking:stopAnim()
  else
    local target = pick_player()
    if target then
      networking:joinPlayer(target)
    end
  end
end)
