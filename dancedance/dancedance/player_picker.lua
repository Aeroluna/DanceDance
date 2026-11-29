---copied from animation_mirror

---@class playerPickerApi
local api = {}

---@return string
function api.pick_player()
  if not host:isHost() then
    return nil
  end
  if not player:isLoaded() then
    return nil
  end
  local start_pos = player:getPos()
  start_pos.y = start_pos.y + player:getEyeHeight()
  local end_pos = start_pos + player:getLookDir() * host:getReachDistance()
  local entity, _ = raycast:entity(start_pos, end_pos, function(entity)
    return entity ~= player
  end)
  if entity == nil then
    return nil
  end
  if not entity:isPlayer() then
    return nil
  end
  local uuid = entity:getUUID()
  return uuid
end

return api
