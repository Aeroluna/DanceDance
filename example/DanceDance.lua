---@class Dance_Metadata
---@field anim string Path to the dance animation
---@field speed number Speed multiplier of this dance
---@field outro string? Optional outro animation to play
---@field variants Dance_Metadata[]? Optional variants to play

local oneshot = "ONE_SHOT"
local toggle = "TOGGLE"

--- @type { [string]: Dance_Metadata }
local dance_metadata = {
    ["Smug"]      = { anim = "dance_smug", action = toggle, speed = 2 },
    ["Duck"]      = { anim = "dance_duck", action = toggle, speed = 1.33333 },
    ["Rat"]       = { anim = "dance_rat", action = toggle, speed = 1.88333 },
    ["Caramella"] = { anim = "dance_caramella", action = toggle, speed = 2.75 },
    ["Competent"] = { anim = "dance_competent", action = toggle, speed = 1.10416 },
    ["Circus"]    = { anim = "dance_circus", action = toggle, speed = 2.7 },
    ["Insanity"]  = { anim = "dance_insanity", action = toggle, speed = 2.58333 },
    ["Bang Bang"] = { anim = "dance_bangbang", action = toggle, speed = 2.21667 },
    ["TV Time"]   = {
        anim = "dance_tv1",
        action = toggle,
        speed = 2.46666,
        variants = {
            { anim = "dance_tv2", speed = 2.46666 },
        },
    },
    ["Lagtrain"]  = { anim = "dance_lagtrain", outro = "dance_lagtrain_outro", action = toggle, speed = 2.45 },
    ["Dare"]      = { anim = "dance_dare", action = toggle, speed = 2.03333 },
}

-- is there a better way to do this?
--- @type { [string]: Animation }
local indexed_animations = {}
for _, animation in pairs(animations:getAnimations()) do
    indexed_animations[animation.name] = animation
end

---@class Dance
---@field name string Name to show in the action wheel
---@field animation Animation Path to the dance animation
---@field speed number Speed multiplier of this dance
---@field outro Animation? Optional outro animation to play
---@field variants Dance_Metadata[]? Optional variants to play

--- @type Dance[]
local dances = {}

for name, metadata in pairs(dance_metadata) do
    table.insert(dances, {
        name = name,
        animation = indexed_animations[metadata.anim],
        speed = metadata.speed,
        outro = metadata.outro and indexed_animations[metadata.anim] or nil,
        variants = metadata.variants,
    })
end

--- @type Dance
local current_dance

---@param index number
---@param state? boolean
function pings.animation(index, state)
    -- stop current anim and play outro if available
    if current_dance and current_dance.animation:isPlaying() then
        current_dance.animation:setPlaying(false)
        if current_dance.outro then
            current_dance.animation:play()
        end
    end

    -- start new animations
    local dance = dances[index]
    dance.animation:setSpeed(dance.speed)
    if state ~= nil then
        dance.animation:setPlaying(state)
    else
        dance.animation:play()
    end
end

if not host:isHost() then return action_wheel:newAction() end

local page = action_wheel:newPage()

---@type { page: Page?, rightClick: ActionWheelAPI.clickFunc }
local old_wheel = {}
local function back()
    action_wheel:setPage(old_wheel.page)
    action_wheel.rightClick = old_wheel.right
end

page:newAction():title("§lBack§r"):item("arrow"):color(0.8, 0.8, 0.8):onLeftClick(back)

local n_actions = 1
for i, dance in ipairs(dances) do
    n_actions = n_actions + 1

    local action = page:newAction():title(dance.name):item("armor_stand")
    action:color(0.2, 0.2, 0.2)
    --if action_type == "action" then
    --    action:onLeftClick(function() pings.animation(data.mdl, data.name) end)
    --elseif action_type == "toggle" then
    action:onToggle(function(state) pings.animation(i, state) end)
    --end
end

while n_actions % 8 ~= 0 do
    n_actions = n_actions + 1
    page:newAction():hoverColor(0, 0, 0)
end

action_wheel:setPage(page)

return action_wheel:newAction():title("Animations"):item("armor_stand"):onLeftClick(function()
    old_wheel.page = action_wheel:getCurrentPage()
    old_wheel.right = action_wheel.rightClick
    action_wheel.rightClick = back
    action_wheel:setPage(page)
end)
