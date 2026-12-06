--!nocheck
local GameName = "Anime Champions X [NEW]"
local HUB_NAME = "BrN Hub"
local DISCORD_LINK = "https://discord.gg/q7sQ33AHH2"

local SCRIPT_URL = "https://raw.githubusercontent.com/Seoul-Hub/Scripts/refs/heads/main/AnimeChampionsXAdmin.lua"

-- Add all your Lobby and Dungeon Place IDs to this list
local ALLOWED_PLACES = {
    [78266264678775] = true, --Anime Champions X
    [79755351995296] = true, --Boss Place
}

if not ALLOWED_PLACES[game.PlaceId] then
    game:GetService("StarterGui"):SetCore("SendNotification", {
        Title = HUB_NAME .. " - Error",
        Text = "Unauthorized Place ID: " .. tostring(game.PlaceId),
        Duration = 7,
    })
    return
end

local Rayfield = (loadstring :: any)(game:HttpGet("https://sirius.menu/rayfield"))()

----------------------------------------------------------------
-- Services
----------------------------------------------------------------
local VirtualUser = game:GetService("VirtualUser")
local VirtualInputManager = game:GetService("VirtualInputManager")
local TeleportService = game:GetService("TeleportService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local HttpService = game:GetService("HttpService")
local Terrain = workspace:FindFirstChildOfClass("Terrain")

local LocalPlayer = Players.LocalPlayer

----------------------------------------------------------------
-- State
----------------------------------------------------------------
local State: { [string]: any } = {
    Running = true,
    Connections = {},

    -- Player
    WalkSpeed = 30,
    SpeedEnabled = false,
    InfiniteJump = false,

    -- Auto Farm
    AutoFarm = false,
    NeedTravel = false,
    BossMap = "",

    -- Auto Boss / Raid
    AutoBoss = false,
    AutoRepeat = false,
    RaidId = "",
    RaidMapId = "",
    RaidTier = 1,
    AutoRaid = false,
    AutoRetry = false,
    AutoNextTier = false,
    RaidCompleted = false,

    -- Summon
    SummonBanner = "",
    SummonAmount = 10,
    AutoSummon = false,

    -- Auto Rejoin
    AutoRejoin = false,
    Rejoining = false,
    Queued = false,
    WarnedUrl = false,

    -- Graphics
    AntiLag = false,

    -- Menu / Config
    ToggleKey = Enum.KeyCode.K,
    ConfigName = "",
    SelectedConfig = "",
}

local Flagged = {}
local function registerFlag(flag, api)
    if flag and flag ~= "" then
        Flagged[flag] = api
    end
end

----------------------------------------------------------------
-- Helpers
----------------------------------------------------------------
local function getHumanoid()
    local char = LocalPlayer.Character
    return char and char:FindFirstChildOfClass("Humanoid")
end

-- Stores the game's original WalkSpeed per humanoid (weak keys = auto cleanup on respawn)
local OriginalSpeeds = setmetatable({}, { __mode = "k" })

local function saveOriginal(hum)
    if hum and OriginalSpeeds[hum] == nil then
        OriginalSpeeds[hum] = hum.WalkSpeed
    end
end

local function restoreOriginal()
    local hum = getHumanoid()
    if hum and OriginalSpeeds[hum] ~= nil then
        hum.WalkSpeed = OriginalSpeeds[hum]
        OriginalSpeeds[hum] = nil
    end
end

-- Dropdown (Multi) values can arrive as strings or as tables
local function normalizeList(option)
    local out = {}
    if type(option) == "string" then
        if option ~= "" then table.insert(out, option) end
    elseif type(option) == "table" then
        for _, v in ipairs(option) do
            if type(v) == "string" then
                if v ~= "" then table.insert(out, v) end
            elseif type(v) == "table" then
                local s = v.Title or v.Name or v.Value
                if type(s) == "string" and s ~= "" then table.insert(out, s) end
            end
        end
    end
    return out
end

local function notify(title, content, duration)
    Rayfield:Notify({
        Title = title or HUB_NAME,
        Content = tostring(content or ""),
        Duration = duration or 3,
        Image = 4483362458,
    })
end

-- Connects to ReplicatedStorage.Network.<name>.OnClientEvent (waits for it to exist)
local function connectNetworkEvent(name, handler)
    task.spawn(function()
        local ok, remote = pcall(function()
            local net = ReplicatedStorage:WaitForChild("Network", 15)
            return net and net:WaitForChild(name, 15)
        end)
        if ok and remote then
            table.insert(State.Connections, (remote :: RemoteEvent).OnClientEvent:Connect(handler))
        else
            warn("[" .. HUB_NAME .. "] Network event not found: " .. name)
        end
    end)
end

local function getNetworkRemote(name)
    local net = ReplicatedStorage:FindFirstChild("Network")
    if not net then return nil end
    return net:FindFirstChild(name) or net:FindFirstChild(name, true)
end

-- Waits (retries) until a remote exists in ReplicatedStorage.Network
local function waitNetworkRemote(name, timeout)
    local deadline = tick() + (timeout or 10)
    while State.Running do
        local remote = getNetworkRemote(name)
        if remote then return remote end
        if tick() >= deadline then break end
        task.wait(0.5)
    end
    return nil
end

-- Re-runs this script after the next teleport (queued only once per run)
local function queueReload()
    if State.Queued then return end

    local env = (getgenv and getgenv()) or (_G :: any)
    local queue = queue_on_teleport or (env.syn and env.syn.queue_on_teleport) or (env.fluxus and env.fluxus.queue_on_teleport)
    if not queue then return end

    if SCRIPT_URL == "YOUR_SCRIPT_RAW_URL" then
        if not State.WarnedUrl then
            State.WarnedUrl = true
            warn("[" .. HUB_NAME .. "] SCRIPT_URL is not set, the hub will not reload itself after teleporting.")
        end
        return
    end

    State.Queued = true
    queue(("loadstring(game:HttpGet(%q))()"):format(SCRIPT_URL))
end

-- Position of a Part / Model / Attachment / Folder (nil if it has none)
local function getInstancePos(inst)
    if not inst then return nil end
    if inst:IsA("BasePart") then return inst.Position end
    if inst:IsA("Model") then
        local ok, pivot = pcall(function() return inst:GetPivot() end)
        return ok and pivot.Position or nil
    end
    if inst:IsA("Attachment") then return inst.WorldPosition end
    local part = inst:FindFirstChildWhichIsA("BasePart", true)
    return part and part.Position or nil
end

----------------------------------------------------------------
-- Rayfield Default Theme & Window
----------------------------------------------------------------
local Window = Rayfield:CreateWindow({
    Name = GameName,
    Icon = 0,
    LoadingTitle = HUB_NAME,
    LoadingSubtitle = "Default Theme Edition",
    ShowText = HUB_NAME,
    Theme = "Default",
    ToggleUIKeybind = "K",
    DisableRayfieldPrompts = false,
    DisableBuildWarnings = false,
    ConfigurationSaving = {
        Enabled = true,
        FolderName = "BrN Hub",
        FileName = "Config",
    },
    Discord = {
        Enabled = false,
        Invite = DISCORD_LINK,
        RememberJoins = true,
    },
    KeySystem = false,
})

local RestoreAllGraphics = function() end

local function cleanupHub()
    State.Running = false
    State.SpeedEnabled = false
    State.AutoRejoin = false
    State.AutoFarm = false
    State.AutoBoss = false
    State.AutoRaid = false
    State.AutoSummon = false
    State.Fight = nil
    restoreOriginal()
    RestoreAllGraphics()
    for _, c in ipairs(State.Connections) do
        pcall(function() c:Disconnect() end)
    end
    table.clear(State.Connections)
    notify(HUB_NAME, "Join my discord server to get more scripts", 3)
end

----------------------------------------------------------------
-- Home tab
----------------------------------------------------------------
local Home = Window:CreateTab("Home", 0)

Home:CreateSection("Welcome")

Home:CreateParagraph({
    Title = HUB_NAME,
    Content = "Welcome to " .. HUB_NAME .. " for " .. GameName .. ".\nA clean, lightweight script with auto farm, auto boss, player tools, FPS boost and a config system.",
})

Home:CreateParagraph({
    Title = "Features",
    Content = "• Auto Farm (pack / army based: one teleport + one engage per pack)\n• Auto Boss (priority: Enemy Tools > Regular Enemies > Boss 2 > Main Boss)\n• Custom Walk Speed\n• Infinite Jump\n• Anti AFK (always on)\n• Auto Rejoin\n• Boost FPS / Low Graphics\n• Save, load and auto-load configs",
})

Home:CreateParagraph({
    Title = "Tips",
    Content = "Press K to hide or show the menu (you can change this in Misc). Closing the hub restores your graphics and walk speed to normal.",
})

Home:CreateSection("Community")

Home:CreateButton({
    Name = "Join our Discord",
    Callback = function()
        if DISCORD_LINK == "" then
            notify("Discord", "Discord link is not set.", 3)
            return
        end
        local clip = setclipboard or (toclipboard :: any)
        if clip then
            clip(DISCORD_LINK)
            notify("Discord Copied!", "Invite link copied to your clipboard.", 3)
        else
            notify("Not supported", "Your executor can't copy to the clipboard. Link: " .. DISCORD_LINK, 6)
        end
    end,
})

----------------------------------------------------------------
-- Enemy database
----------------------------------------------------------------
local MAP_DATA = {
    { id = "alien", display = "Blue Planet", enemies = {
        { "alien_recruit", "Alien Recruit" },
        { "alien1", "Alien Gunner" },
        { "alien2", "Alien Warrior" },
        { "alien3", "Alien Brute" },
    } },
    { id = "pirate", display = "Pirate Town", enemies = {
        { "marine_grunt", "Marine Grunt" },
        { "marine_medic", "Marine Medic" },
        { "marine_rifleman", "Marine Rifleman" },
        { "marine_cannoneer", "Marine Cannoneer" },
        { "marine_officer", "Marine Officer" },
    } },
    { id = "ninja", display = "Land of Ninjas", enemies = {
        { "fire_kunoichi", "Fire Kunoichi" },
        { "fire_shinobi", "Fire Shinobi" },
        { "fire_jonin", "Fire Jonin" },
        { "lightning_kunoichi", "Lightning Kunoichi" },
        { "lightning_shinobi", "Lightning Shinobi" },
        { "lightning_jonin", "Lightning Jonin" },
        { "nature_kunoichi", "Sand Kunoichi" },
        { "nature_shinobi", "Sand Shinobi" },
        { "nature_jonin", "Sand Jonin" },
        { "water_kunoichi", "Water Kunoichi" },
        { "water_shinobi", "Water Shinobi" },
        { "water_jonin", "Water Jonin" },
    } },
    { id = "city", display = "Curse City", enemies = {
        { "bound_spirit", "Bound Spirit" },
        { "cursed_spirit", "Cursed Spirit" },
        { "vessel", "Vessel" },
        { "weeping_bud", "Weeping Bud" },
        { "malformed_curse", "Malformed Curse" },
        { "spirit_user", "Spirit User" },
        { "veil_vessel_1", "Veil Vessel 1" },
        { "veil_vessel_2", "Veil Vessel 2" },
        { "veil_vessel_3", "Veil Vessel 3" },
    } },
    { id = "ant", display = "Ant Invasion", enemies = {
        { "worker_ant", "Worker Ant" },
        { "queen_ant", "Ant Queen" },
        { "spitter_ant", "Ant Spitter" },
        { "soldier_ant", "Soldier Ant" },
        { "spitter_ant_awakened", "Ant Spitter (Awakened)" },
        { "soldier_ant_awakened", "Soldier Ant (Awakened)" },
        { "guard_ant", "Royal Guard" },
    } },
}

-- Strong enemies: a pack that contains one of these (unselected) is skipped entirely
local STRONG = {
    alien3 = true, marine_medic = true,
    fire_jonin = true, lightning_jonin = true, nature_jonin = true, water_jonin = true,
    malformed_curse = true, spitter_ant_awakened = true, soldier_ant_awakened = true, guard_ant = true,
}

local KILL_TIMEOUT = 90
local KILL_GRACE = 0.15
local DROP_TIMEOUT = 20

local EnemyById, EnemyMap, MapById, DisplayToId = {}, {}, {}, {}
for _, map in ipairs(MAP_DATA) do
    MapById[map.id] = map
    for _, e in ipairs(map.enemies) do
        EnemyById[e[1]] = e[2]
        EnemyMap[e[1]] = map.id
        DisplayToId[e[2]] = e[1]
    end
end

State.CurrentMap = nil
State.SelectedIds = {}
State.Blacklist = {}
State.PackBlacklist = {}

local Enemies: { [any]: string } = {}
local EnemyDropdown: any
local EnemyStatusParagraph: any

local function getRoot()
    local char = LocalPlayer.Character
    return char and char:FindFirstChild("HumanoidRootPart")
end

local function isAlive(model)
    if not model or not model.Parent then return false end
    local hum = model:FindFirstChildOfClass("Humanoid")
    if hum and hum.Health <= 0 then return false end
    return true
end

----------------------------------------------------------------
-- Dropdown helpers
----------------------------------------------------------------
local function currentEnemyOptions()
    local out = {}
    local map = State.BossMap and State.BossMap ~= "" and MapById[State.BossMap]
    if map then
        for _, e in ipairs(map.enemies) do table.insert(out, e[2]) end
    end
    return out
end

local function selectedDisplayList()
    local out = {}
    for _, m in ipairs(MAP_DATA) do
        for _, e in ipairs(m.enemies) do
            if State.SelectedIds[e[1]] then table.insert(out, e[2]) end
        end
    end
    return out
end

local function describeEnemies()
    local mapName = (State.BossMap and State.BossMap ~= "" and MapById[State.BossMap]) and MapById[State.BossMap].display or "None"
    local sel = selectedDisplayList()
    return ("Map: %s\nSelected Enemies: %s"):format(mapName, #sel > 0 and table.concat(sel, ", ") or "None")
end

local function updateDesc()
    pcall(function()
        if EnemyStatusParagraph and EnemyStatusParagraph.Set then
            EnemyStatusParagraph:Set({
                Title = "Selected Target Status",
                Content = describeEnemies(),
            })
        end
    end)
end

local function setEnemySelection(list)
    State.SelectedIds = {}
    for _, display in ipairs(list) do
        local id = DisplayToId[display]
        if id then
            State.SelectedIds[id] = true
        end
    end
    updateDesc()
end

local function refreshDropdown()
    local values = currentEnemyOptions()
    pcall(function()
        if EnemyDropdown and EnemyDropdown.Refresh then
            EnemyDropdown:Refresh(values)
        end
    end)
    local valid = {}
    for _, v in ipairs(values) do valid[DisplayToId[v]] = true end
    for id in pairs(State.SelectedIds) do
        if not valid[id] then
            State.SelectedIds[id] = nil
        end
    end
    local currentSel = selectedDisplayList()
    pcall(function()
        if EnemyDropdown and EnemyDropdown.Set then
            EnemyDropdown:Set(currentSel)
        end
    end)
    updateDesc()
end

----------------------------------------------------------------
-- Enemy tracking
----------------------------------------------------------------
local ID_ATTRS = { "EnemyId", "EnemyID", "Id", "ID", "Type", "Name" }
local PRIORITY_CONTAINERS = { "Enemies", "Enemy", "Mobs", "Monsters", "NPCs", "Entities", "Packs" }
local CACHE_FILE = HUB_NAME .. "/lastmap.txt"

local NameCache: { [string]: any } = {}
local MapCounts: { [string]: number } = {}

local function idFromName(n)
    local cached = NameCache[n]
    if cached ~= nil then return cached end
    local id = EnemyById[n] and n or false
    if not id then
        local best: string? = nil
        for eid in pairs(EnemyById) do
            if n:sub(1, #eid) == eid and (not best or #eid > #best) then best = eid end
        end
        id = best or false
    end
    NameCache[n] = id
    return id
end

local function resolveEnemyId(model)
    local id = idFromName(model.Name:lower())
    if id then return id end
    local attrs = model:GetAttributes()
    if next(attrs) then
        for _, a in ipairs(ID_ATTRS) do
            local v = attrs[a]
            if type(v) == "string" and EnemyById[v:lower()] then return v:lower() end
        end
    end
    return nil
end

local function saveMapCache(mapId)
    local env = (getgenv and getgenv()) or (_G :: any)
    env.BrNLastMap = mapId
    pcall(function()
        if writefile then writefile(CACHE_FILE, mapId) end
    end)
end

local function loadMapCache()
    local env = (getgenv and getgenv()) or (_G :: any)
    local m = env.BrNLastMap
    if not m then
        pcall(function()
            if isfile and isfile(CACHE_FILE) and readfile then m = readfile(CACHE_FILE) end
        end)
    end
    return MapById[m or ""] and m or nil
end

local function setMap(mapId, source)
    if mapId == State.CurrentMap then return end
    State.CurrentMap = mapId
    if source ~= "cache" then saveMapCache(mapId) end
end

local function tryRegister(inst)
    local cls = inst.ClassName
    if cls ~= "Model" and cls ~= "Actor" then return end
    if Enemies[inst] then return end
    local id = resolveEnemyId(inst)
    if not id then return end
    if Players:GetPlayerFromCharacter(inst) then return end

    Enemies[inst] = id
    local m = EnemyMap[id]
    MapCounts[m] = (MapCounts[m] or 0) + 1

    if m ~= State.CurrentMap and MapCounts[m] > (MapCounts[State.CurrentMap] or 0) then
        setMap(m, "enemy detection")
    end
end

local function unregister(inst)
    local id = Enemies[inst]
    if not id then return end

    Enemies[inst] = nil
    State.Blacklist[inst] = nil
    local m = EnemyMap[id]
    MapCounts[m] = math.max((MapCounts[m] or 1) - 1, 0)
end

local function startEnemyTracking()
    table.insert(State.Connections, workspace.DescendantAdded:Connect(tryRegister))
    table.insert(State.Connections, workspace.DescendantRemoving:Connect(unregister))

    local cached = loadMapCache()
    if cached then
        setMap(cached, "cache")
    end

    task.spawn(function()
        for _, name in ipairs(PRIORITY_CONTAINERS) do
            local c = workspace:FindFirstChild(name)
            if c then
                for _, inst in ipairs(c:GetDescendants()) do tryRegister(inst) end
            end
        end

        for _, child in ipairs(workspace:GetChildren()) do
            tryRegister(child)
            for _, inst in ipairs(child:GetChildren()) do tryRegister(inst) end
        end

        local t0 = os.clock()
        for _, inst in ipairs(workspace:GetDescendants()) do
            tryRegister(inst)
            if os.clock() - t0 > 0.004 then
                task.wait()
                t0 = os.clock()
                if not State.Running then return end
            end
        end
    end)
end

----------------------------------------------------------------
-- Engage method
----------------------------------------------------------------
local Mods: { [string]: any } = { Ready = false }
local safeRequire = (require :: any)

local function loadMods(timeout)
    if Mods.Ready then return true end
    timeout = timeout or 3
    local ok, err = pcall(function()
        local shared = ReplicatedStorage:WaitForChild("Shared", timeout)
        local client = ReplicatedStorage:WaitForChild("Client", timeout)
        assert(shared and client, "Shared / Client not found")

        local world = shared:WaitForChild("ecs", timeout):WaitForChild("world", timeout)
        local comps = shared:WaitForChild("Components", timeout)
        local packs = shared:WaitForChild("combat", timeout):WaitForChild("Packs", timeout)
        local repl  = client:WaitForChild("replicator", timeout)

        local World      = safeRequire(world)
        local Components = safeRequire(comps)
        local Packs      = safeRequire(packs)
        local Replicator = safeRequire(repl)

        local C = Components
        local query = World:query(C.CharacterModel):with(C.Targetable, C.Team):without(C.Sealed):cached()
        assert(query ~= nil, "query is nil")

        Mods.World, Mods.Components, Mods.Packs, Mods.Replicator, Mods.Query = World, Components, Packs, Replicator, query
    end)
    Mods.Ready = ok and Mods.Query ~= nil
    if not ok then Mods.lastErr = tostring(err) end
    return Mods.Ready
end

loadMods(3)
if not Mods.Ready then
    task.spawn(function()
        while State.Running and not Mods.Ready do
            loadMods(5)
            if not Mods.Ready then task.wait(2) end
        end
    end)
end

local function entityOfModel(model)
    if not (Mods.Ready or loadMods(1)) then return nil end
    local ok, result = pcall(function()
        for entity, m in Mods.Query do
            if m == model then
                return entity
            end
        end
        for entity, m in Mods.Query do
            if typeof(m) == "Instance" and (m:IsDescendantOf(model) or model:IsDescendantOf(m)) then
                return entity
            end
        end
        return nil
    end)
    return ok and result or nil
end

local function engagePack(pack)
    if not pack then return false end

    local remote = waitNetworkRemote("EngagePack", 3)
    if not remote then
        return false
    end

    local id
    for _ = 1, 4 do
        local ok, result = pcall(function() return Mods.Replicator:get_server_entity(pack) end)
        if ok and result then
            id = result
            break
        end
        task.wait(0.01)
    end
    if not id then
        return false
    end

    if remote:IsA("RemoteFunction") then
        task.spawn(function() pcall(function() remote:InvokeServer(id) end) end)
    else
        (remote :: RemoteEvent):FireServer(id)
    end
    return true
end

local function firePrompts(model)
    local fired = false
    for _, d in ipairs(model:GetDescendants()) do
        if d:IsA("ClickDetector") and fireclickdetector then
            pcall(fireclickdetector, d)
            fired = true
        elseif d:IsA("ProximityPrompt") and fireproximityprompt then
            pcall(fireproximityprompt, d)
            fired = true
        end
    end
    return fired
end

local function attackEnemy(model)
    local entity = entityOfModel(model)
    if entity then
        local okPack, pack = pcall(function() return Mods.Packs.packOf(entity) end)
        if okPack and pack and engagePack(pack) then
            return true
        end
        if engagePack(entity) then
            return true
        end
    end
    return firePrompts(model)
end

local ENGAGE_RETRY_TIME = 12
local REENGAGE_INTERVAL = 1
local TELEPORT_SLEEP = 0
local ENGAGE_SLEEP = 0

----------------------------------------------------------------
-- Packs / Armies
----------------------------------------------------------------
local function buildEntityMap()
    local map = {}
    if not (Mods.Ready or loadMods(1)) then return map end
    pcall(function()
        for entity, m in Mods.Query do
            if typeof(m) == "Instance" then map[m] = entity end
        end
    end)
    return map
end

local EntityCache = setmetatable({}, { __mode = "k" })
local function resolveEntity(model, emap)
    local e = emap[model]
    if e then return e end
    local cached = EntityCache[model]
    if cached then return cached end
    for m, entity in pairs(emap) do
        local ok, rel = pcall(function() return m:IsDescendantOf(model) or model:IsDescendantOf(m) end)
        if ok and rel then
            EntityCache[model] = entity
            return entity
        end
    end
    return nil
end

local function blacklistPack(group, seconds)
    State.PackBlacklist[group.key] = tick() + seconds
    for _, m in ipairs(group.members) do
        State.Blacklist[m.model] = tick() + seconds
    end
end

local function safePackOf(entity)
    if not (entity and Mods.Ready) then return nil end
    local ok, pack = pcall(function() return Mods.Packs.packOf(entity) end)
    if ok and pack then return pack end
    return nil
end

local function groupPacks(items, fromPos)
    local emap = buildEntityMap()
    local byKey, list = {}, {}

    for _, it in ipairs(items) do
        local pack = safePackOf(resolveEntity(it.model, emap))
        local key = pack or it.model
        local g = byKey[key]
        if not g then
            g = { key = key, pack = pack, members = {} }
            byKey[key] = g
            table.insert(list, g)
        end
        table.insert(g.members, it)

        local d = (it.pos - fromPos).Magnitude
        if not g.dist or d < g.dist then
            g.dist = d
            g.nearest = it
        end
    end
    return list
end

local function anyAlive(members)
    for _, m in ipairs(members) do
        if isAlive(m.model) then return true end
    end
    return false
end

local function packBlocked(key, now)
    local exp = State.PackBlacklist[key]
    return exp ~= nil and now < exp
end

local function cleanPackBlacklist(now)
    for k, exp in pairs(State.PackBlacklist) do
        if now >= exp then State.PackBlacklist[k] = nil end
    end
end

local function teleportToPack(hrp, group)
    local model = group.nearest.model
    local okPivot, pivot = pcall(function() return model:GetPivot() end)
    hrp.CFrame = okPivot and pivot or CFrame.new(group.nearest.pos)
end

local function engageGroup(group)
    if group.pack and engagePack(group.pack) then
        return true
    end
    for _, m in ipairs(group.members) do
        if isAlive(m.model) and attackEnemy(m.model) then
            return true
        end
    end
    return false
end

local function engageGroupWithRetry(group, timeout)
    local deadline = tick() + (timeout or ENGAGE_RETRY_TIME)
    repeat
        if not State.Running or not anyAlive(group.members) then return false end
        if engageGroup(group) then return true end
        task.wait(0.01)
    until tick() >= deadline
    return false
end

local function engagePackGroup(group)
    task.wait(ENGAGE_SLEEP)
    return engageGroupWithRetry(group, ENGAGE_RETRY_TIME)
end

----------------------------------------------------------------
-- Auto Farm state machine
----------------------------------------------------------------
State.KillAt = 0
State.KillCount = 0
connectNetworkEvent("KillXP_Gained", function()
    State.KillAt = tick()
    State.KillCount += 1
end)

local FarmStateName: string? = nil
local function setFarmState(name)
    if FarmStateName == name then return end
    FarmStateName = name
    print("[" .. HUB_NAME .. "] " .. name)
end

local function buildFarmPacks(fromPos)
    local now = tick()
    cleanPackBlacklist(now)

    local items = {}
    for model, id in pairs(Enemies) do
        local exp = State.Blacklist[model]
        if isAlive(model) and not (exp and now < exp) then
            local pos = getInstancePos(model)
            if pos then
                table.insert(items, { model = model, id = id, pos = pos, name = EnemyById[id] })
            end
        end
    end
    if #items == 0 then return {} end

    local valid = {}
    for _, g in ipairs(groupPacks(items, fromPos)) do
        if not packBlocked(g.key, now) then
            local hasSelected, strongName = false, nil
            for _, m in ipairs(g.members) do
                if State.SelectedIds[m.id] then
                    hasSelected = true
                elseif STRONG[m.id] then
                    strongName = strongName or m.name
                end
            end

            if hasSelected then
                if not strongName then
                    table.insert(valid, g)
                end
            end
        end
    end

    table.sort(valid, function(a, b) return a.dist < b.dist end)
    return valid
end

----------------------------------------------------------------
-- Drops
----------------------------------------------------------------
local DROP_NAME = "ImageDrop"
local DROP_APPEAR = 0
local DROP_SETTLE = 0
local DROP_STUCK = 6

local Drops: { [any]: boolean } = {}
local DropCount = 0
local DropIgnored = setmetatable({}, { __mode = "k" })

local function addDrop(inst)
    if inst.Name ~= DROP_NAME or Drops[inst] then return end
    if not (inst:IsA("Model") or inst:IsA("BasePart")) then return end
    Drops[inst] = true
    DropCount += 1
end

local function removeDrop(inst)
    if not Drops[inst] then return end
    Drops[inst] = nil
    DropCount -= 1
end

table.insert(State.Connections, workspace.DescendantAdded:Connect(addDrop))
table.insert(State.Connections, workspace.DescendantRemoving:Connect(removeDrop))
for _, inst in ipairs(workspace:GetChildren()) do addDrop(inst) end

local function dropPos(drop)
    local anchor = drop:FindFirstChild("Anchor")
    if anchor and anchor:IsA("BasePart") then return anchor.Position end
    return getInstancePos(drop)
end

local function nearestDrop(fromPos)
    local best, bestDist
    for drop in pairs(Drops) do
        if drop.Parent and not DropIgnored[drop] then
            local p = dropPos(drop)
            if p then
                local d = (p - fromPos).Magnitude
                if not bestDist or d < bestDist then best, bestDist = drop, d end
            end
        end
    end
    return best, bestDist
end

local function activeDropCount()
    local n = 0
    for drop in pairs(Drops) do
        if drop.Parent and not DropIgnored[drop] then n += 1 end
    end
    return n
end

State.AutoCollectDrop = false
State.FarmBusy = false

task.spawn(function()
    local current, currentAt, lastTp = nil, 0, 0
    while State.Running do
        task.wait()

        if not State.AutoCollectDrop or State.FarmBusy then
            current = nil
        else
            local hrp = getRoot()
            if hrp then
                if current and not Drops[current] then
                    current = nil
                end

                if not current then
                    local drop = nearestDrop(hrp.Position)
                    if drop then
                        current, currentAt, lastTp = drop, tick(), 0
                        setFarmState("Collecting drops")
                    end
                end

                if current then
                    if tick() - currentAt > DROP_STUCK then
                        DropIgnored[current] = true
                        current = nil
                    elseif tick() - lastTp >= 0.1 then
                        local p = dropPos(current)
                        if p and (p - hrp.Position).Magnitude > 8 then
                            lastTp = tick()
                            hrp.CFrame = CFrame.new(p + Vector3.new(0, 3, 0))
                        end
                    end
                end
            end
        end
    end
end)

local function waitForDropsCleared()
    setFarmState("Collecting drops")
    local appear = tick() + DROP_APPEAR
    while State.Running and State.AutoFarm and State.AutoCollectDrop and activeDropCount() == 0 and tick() < appear do
        task.wait()
    end

    local deadline = tick() + DROP_TIMEOUT
    local emptySince
    while State.Running and State.AutoFarm and State.AutoCollectDrop and tick() < deadline do
        if activeDropCount() == 0 then
            emptySince = emptySince or tick()
            if tick() - emptySince >= DROP_SETTLE then
                return
            end
        else
            emptySince = nil
        end
        task.wait()
    end
end

local function farmStep()
    local hrp = getRoot()
    if not hrp then return end

    if next(State.SelectedIds) == nil then
        setFarmState("Idle - no enemies selected")
        task.wait(0.15)
        return
    end

    local packs = buildFarmPacks(hrp.Position)
    if #packs == 0 then
        setFarmState("Finding target: no valid pack is available.")
        task.wait(0.15)
        return
    end

    local group = packs[1]
    State.FarmBusy = true

    setFarmState("Teleporting to target")
    teleportToPack(hrp, group)
    task.wait(TELEPORT_SLEEP)
    if not anyAlive(group.members) then return end

    setFarmState("Attacking")
    if not engagePackGroup(group) then
        setFarmState("Engage failed, finding next target")
        blacklistPack(group, 10)
        return
    end

    local total = #group.members
    local deadline = tick() + KILL_TIMEOUT
    local lastAttack = tick()
    local killsAtStart = State.KillCount

    local function packDone()
        local kills = State.KillCount - killsAtStart
        if kills >= total or not anyAlive(group.members) then return true end
        return kills >= 1 and tick() - State.KillAt >= KILL_GRACE
    end

    while State.Running and State.AutoFarm and tick() < deadline and not packDone() do
        if tick() - lastAttack >= REENGAGE_INTERVAL then
            lastAttack = tick()
            engageGroup(group)
        end
        task.wait()
    end
    if not (State.Running and State.AutoFarm) then return end

    if not packDone() then
        setFarmState("Kill timeout, finding next target")
        blacklistPack(group, 10)
        return
    end

    blacklistPack(group, 3)
    setFarmState("Target defeated")

    State.FarmBusy = false
    if State.AutoCollectDrop then waitForDropsCleared() end
end

local OVERWORLD_PLACE = 78266264678775
local TRAVEL_LOAD_WAIT = 2

local function travelToSelectedMap()
    local id = State.BossMap
    State.NeedTravel = false
    if id == "" or not MapById[id] then return end
    if game.PlaceId ~= OVERWORLD_PLACE then return end

    State.FarmBusy = true
    setFarmState("Traveling to map")
    local remote = waitNetworkRemote("Overworld_Travel", 5)
    if not remote then
        State.FarmBusy = false
        return
    end

    pcall(function()
        if remote:IsA("RemoteFunction") then
            return remote:InvokeServer(id)
        end
        (remote :: RemoteEvent):FireServer(id)
        return nil
    end)
    task.wait(TRAVEL_LOAD_WAIT)
    State.FarmBusy = false
end

task.spawn(function()
    while State.Running do
        task.wait()
        if State.AutoFarm and not State.AutoBoss and not State.AutoRaid then
            if State.NeedTravel then
                local ok, err = pcall(travelToSelectedMap)
                State.FarmBusy = false
                if not ok then warn("[" .. HUB_NAME .. "] Travel error: " .. tostring(err)) end
            else
                local ok, err = pcall(farmStep)
                State.FarmBusy = false
                if not ok then
                    warn("[" .. HUB_NAME .. "] AutoFarm error: " .. tostring(err))
                    task.wait(1)
                end
            end
        end
    end
end)

----------------------------------------------------------------
-- Auto Boss
----------------------------------------------------------------
local BOSS_LOBBY_PLACE = 78266264678775
local BOSS_FIGHT_PLACE = 79755351995296

local BOSS_PRIORITY = { tool = 1, boss2 = 3, egg = 4, boss = 5 }
local REGULAR_ENEMY_PRIORITY = 2
local BossIgnoreNames = { ant_egg_sac = true }

local BOSS_MAPS = {
    { id = "alien", display = "Blue Planet", targets = {
        { "alien_boss", "Galactic Emperor", "boss" },
    } },
    { id = "pirate", display = "Pirate Town", targets = {
        { "marine_captain", "Marine Captain", "boss" },
        { "marine_lieutenant", "Marine Lieutenant", "boss2" },
        { "marine_phone", "Marine Phone", "tool" },
    } },
    { id = "ninja", display = "Land of Ninjas", targets = {
        { "snake_ninja", "Snake Ninja", "boss" },
        { "fire_coffin", "Fire Coffin", "tool" },
        { "lightning_coffin", "Lightning Coffin", "tool" },
        { "nature_coffin", "Sand Coffin", "tool" },
        { "water_coffin", "Water Coffin", "tool" },
    } },
    { id = "city", display = "Curse City", targets = {
        { "curse_king", "Curse King", "boss" },
    } },
    { id = "ant", display = "Ant Invasion", targets = {
        { "king_ant", "Ant King", "boss" },
        { "ant_egg", "Ant Egg", "egg" },
        { "ant_egg_sac", "Ant Egg", "ignore" },
    } },
}

local BossMapById, BossInfo = {}, {}
for _, m in ipairs(BOSS_MAPS) do
    BossMapById[m.id] = m
    for _, t in ipairs(m.targets) do
        if t[3] == "ignore" then
            BossIgnoreNames[t[1]] = true
        else
            BossInfo[t[1]] = { map = m.id, name = t[1], display = t[2], kind = t[3], prio = BOSS_PRIORITY[t[3]] }
        end
    end
end

State.BossMap = ""
State.BossComplete = false

local GATE_COOLDOWN = 12
local BOSS_REENGAGE = 1
local BOSS_TIMEOUT = 900
local INTRO_FALLBACK = 1
local CHEST_WAIT = 10
local CHEST_GRACE = 6
local OPEN_RETRY = 3
local OPEN_MAX_TRIES = 3
local CLICK_INTERVAL = 0.4
local CLICK_MAX = 1
local POPUP_DELAY = 0.5
local RETURN_INTERVAL = 6
local RETURN_MAX = 4
local CLICK_FALLBACK = Vector2.new(0.5, 0.92)

local Boss: { [string]: any } = {}
local BossModels: { [any]: any } = {}
local BossIntroAt = 0

local function resetBoss()
    Boss.stage = "idle"
    Boss.enterAt = 0
    Boss.start = 0
    Boss.target = nil
    Boss.hadTarget = false
    Boss.noTargetAt = nil
    Boss.bossSeenAt = nil
    Boss.victory = false
    Boss.defeat = false
    Boss.chestStart = 0
    Boss.openAt, Boss.openTries = 0, 0
    Boss.rewardShown, Boss.rewardAt, Boss.clicks, Boss.lastClick = false, 0, 0, 0
    Boss.notified = false
    Boss.returns, Boss.lastReturn = 0, 0
    State.BossComplete = false
    State.FarmBusy = false
end
resetBoss()

local function registerBossModel(inst)
    if inst.ClassName ~= "Model" or BossModels[inst] then return end
    local info = BossInfo[inst.Name]
    if not info then return end
    BossModels[inst] = info
end

local function unregisterBossModel(inst)
    local info = BossModels[inst]
    if not info then return end
    BossModels[inst] = nil
    State.Blacklist[inst] = nil
end

table.insert(State.Connections, workspace.DescendantAdded:Connect(registerBossModel))
table.insert(State.Connections, workspace.DescendantRemoving:Connect(unregisterBossModel))

task.spawn(function()
    for _, child in ipairs(workspace:GetChildren()) do
        registerBossModel(child)
        for _, inst in ipairs(child:GetChildren()) do registerBossModel(inst) end
    end
    local t0 = os.clock()
    for _, inst in ipairs(workspace:GetDescendants()) do
        registerBossModel(inst)
        if os.clock() - t0 > 0.004 then
            task.wait()
            t0 = os.clock()
            if not State.Running then return end
        end
    end
end)

local function mapAllowed(mapId)
    local sel = (State.AutoRaid and State.RaidMapId ~= "") and State.RaidMapId or State.BossMap
    if sel == "" or not BossMapById[sel] or #BossMapById[sel].targets == 0 then return true end
    return mapId == sel
end

local function pickBossPack(fromPos)
    local now = tick()
    cleanPackBlacklist(now)

    local items, seen = {}, {}
    local function add(model, prio, name)
        if BossIgnoreNames[model.Name] then return end
        local bexp = State.Blacklist[model]
        if seen[model] or not isAlive(model) or (bexp and tick() < bexp) then return end
        local pos = getInstancePos(model)
        if not pos then return end
        seen[model] = true
        table.insert(items, { model = model, pos = pos, prio = prio, name = name })
    end

    for model, info in pairs(BossModels) do
        if mapAllowed(info.map) then add(model, info.prio, info.display) end
    end
    for model, id in pairs(Enemies) do
        if mapAllowed(EnemyMap[id]) then add(model, REGULAR_ENEMY_PRIORITY, EnemyById[id]) end
    end
    if #items == 0 then return nil end

    local best
    for _, g in ipairs(groupPacks(items, fromPos)) do
        if not packBlocked(g.key, now) then
            for _, m in ipairs(g.members) do
                if not g.prio or m.prio < g.prio then
                    g.prio = m.prio
                    g.name = m.name
                end
            end
            if #g.members > 1 then g.name = g.name .. " +" .. (#g.members - 1) end

            if not best or g.prio < best.prio or (g.prio == best.prio and g.dist < best.dist) then
                best = g
            end
        end
    end
    return best
end

local function hasIntro(value, depth)
    if type(value) == "string" then
        return value:lower():find("enemyspawnintro", 1, true) ~= nil
    elseif type(value) == "table" and depth < 3 then
        for k, v in pairs(value) do
            if hasIntro(k, depth + 1) or hasIntro(v, depth + 1) then return true end
        end
    end
    return false
end

connectNetworkEvent("PlayEffect", function(...)
    if not State.AutoBoss then return end
    local args = table.pack(...)
    for i = 1, args.n do
        if hasIntro(args[i], 0) then
            BossIntroAt = tick()
            return
        end
    end
end)

connectNetworkEvent("MatchResults_OutcomeBanner", function(outcome)
    if not State.AutoBoss then return end
    local o = tostring(outcome):lower()
    if o == "victory" then
        Boss.victory = true
    elseif o:find("defeat") or o:find("lose") or o:find("fail") then
        Boss.defeat = true
    end
end)

connectNetworkEvent("ResourcesGet_Show", function()
    if not State.AutoBoss then return end
    if Boss.stage == "opening" or Boss.stage == "chest" then
        Boss.rewardShown = true
        Boss.rewardAt = tick()
        Boss.clicks, Boss.lastClick = 0, 0
    end
end)

connectNetworkEvent("MatchResults_Open", function()
    if not State.AutoBoss then return end
    if Boss.stage == "idle" and game.PlaceId ~= BOSS_FIGHT_PLACE then return end
    State.BossComplete = true
end)

local UUID_PATTERN = "^%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x$"
local function isUuid(s)
    return type(s) == "string" and s:match(UUID_PATTERN) ~= nil
end

local SeenIds = {}
local SnifferStarted = false

local function scanForIds(value, src, depth, path)
    if type(value) == "string" then
        if isUuid(value) then
            for _, s in ipairs(SeenIds) do
                if s.id == value and s.src == src and s.path == path then
                    s.at = tick()
                    s.count += 1
                    return
                end
            end
            table.insert(SeenIds, { id = value, src = src, path = path, at = tick(), count = 1 })
            if #SeenIds > 60 then table.remove(SeenIds, 1) end
        end
    elseif type(value) == "table" and depth < 4 then
        for k, v in pairs(value) do
            scanForIds(k, src, depth + 1, path .. ".<key>")
            scanForIds(v, src, depth + 1, path .. "." .. tostring(k))
        end
    end
end

local function startSniffer()
    if SnifferStarted then return end
    SnifferStarted = true
    task.spawn(function()
        local net = ReplicatedStorage:WaitForChild("Network", 15)
        if not net then return end

        local function hook(remote)
            if not remote:IsA("RemoteEvent") then return end
            table.insert(State.Connections, remote.OnClientEvent:Connect(function(...)
                if not (State.Running and (State.AutoBoss or State.AutoRaid)) then return end
                if remote.Name == "AwardDrops" or remote.Name == "PlayEffect" then return end
                local args = table.pack(...)
                for i = 1, args.n do
                    scanForIds(args[i], remote.Name, 0, "arg" .. i)
                end
            end))
        end

        for _, remote in ipairs(net:GetChildren()) do hook(remote) end
        table.insert(State.Connections, net.ChildAdded:Connect(hook))
    end)
end

local function chestIdsFromEcs()
    local ids = {}
    if not Mods.Ready then return ids end
    for name, comp in pairs(Mods.Components) do
        if type(name) == "string" and name:lower():find("chest") then
            pcall(function()
                for entity in Mods.World:query(comp) do
                    local ok, id = pcall(function() return Mods.Replicator:get_server_entity(entity) end)
                    if ok and id then table.insert(ids, id) end
                end
            end)
        end
    end
    return ids
end

local function findChest()
    local maps = workspace:FindFirstChild("Maps")
    local primary = maps and maps:FindFirstChild("primary")
    if not primary then return nil end
    local direct = primary:FindFirstChild("World1Chest", true)
    if direct then return direct end
    for _, child in ipairs(primary:GetChildren()) do
        if child.Name:match("^World%d+Chest$") then return child end
    end
    return nil
end

local function chestCandidates(chest)
    local out, seen = {}, {}
    local function add(id, src)
        local key = tostring(id)
        if id ~= nil and not seen[key] then
            seen[key] = true
            table.insert(out, { id = id, src = src })
        end
    end

    local function inspect(inst)
        for k, v in pairs(inst:GetAttributes()) do
            if isUuid(v) then add(v, "attribute " .. inst.Name .. "." .. k) end
        end
        if isUuid(inst.Name) then add(inst.Name, "instance name") end
        if inst:IsA("StringValue") and isUuid(inst.Value) then add(inst.Value, "StringValue " .. inst.Name) end
    end
    if chest then
        pcall(function()
            inspect(chest)
            for _, d in ipairs(chest:GetDescendants()) do inspect(d) end
        end)
    end

    local fresh = {}
    for _, s in ipairs(SeenIds) do table.insert(fresh, s) end
    table.sort(fresh, function(a, b) return a.at > b.at end)
    for _, s in ipairs(fresh) do
        if s.src:lower():find("chest") and tick() - s.at < 600 then add(s.id, "event " .. s.src .. " " .. s.path) end
    end
    for _, s in ipairs(fresh) do
        if s.src:find("^MatchResults") and tick() - s.at < 600 then add(s.id, "event " .. s.src .. " " .. s.path) end
    end
    for _, id in ipairs(chestIdsFromEcs()) do add(id, "ecs chest entity") end
    return out
end

local function openChest(chest, attempt)
    local remote = getNetworkRemote("OpenChest")
    if not remote then
        return false
    end

    local cands = chestCandidates(chest)
    if #cands == 0 then
        return chest and firePrompts(chest) or false
    end

    local pick = cands[((attempt - 1) % #cands) + 1]
    pcall(function() (remote :: RemoteEvent):FireServer(pick.id) end)
    return true
end

local function findTapElement()
    local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
    if not pg then return nil end
    for _, d in ipairs(pg:GetDescendants()) do
        if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Visible and d.AbsoluteSize.X > 0 then
            local t = tostring((d :: TextLabel).Text):lower()
            if t:find("tap") or t:find("click") or t:find("continue") then
                local shown, p = true, d.Parent
                while p and p ~= pg do
                    if (p:IsA("GuiObject") and not p.Visible) or (p:IsA("LayerCollector") and not p.Enabled) then
                        shown = false
                        break
                    end
                    p = p.Parent
                end
                if shown then return d end
            end
        end
    end
    return nil
end

local function clickAnywhere()
    local x, y
    local el = findTapElement()
    if el then
        local guiEl = el :: GuiObject
        local inset = GuiService:GetGuiInset()
        x = guiEl.AbsolutePosition.X + guiEl.AbsoluteSize.X / 2
        y = guiEl.AbsolutePosition.Y + guiEl.AbsoluteSize.Y / 2 + inset.Y
        if el:IsA("TextButton") and firesignal then
            pcall(function() firesignal(el.MouseButton1Click) end)
            pcall(function() firesignal(el.Activated) end)
        end
    else
        local cam = workspace.CurrentCamera
        local size = cam and cam.ViewportSize or Vector2.new(800, 600)
        x, y = size.X * CLICK_FALLBACK.X, size.Y * CLICK_FALLBACK.Y
    end
    pcall(function()
        VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 1)
        task.wait(0.05)
        VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 1)
    end)
    pcall(function()
        VirtualInputManager:SendTouchEvent(1, 0, x, y)
        task.wait(0.05)
        VirtualInputManager:SendTouchEvent(1, 2, x, y)
    end)
end

local WORLD_MISMATCH_TEXT = "isn't in this world"
local function containsMismatch(v, depth)
    if type(v) == "string" then
        return v:find(WORLD_MISMATCH_TEXT, 1, true) ~= nil
    elseif type(v) == "table" and depth < 3 then
        if v.template == "{name} isn't in this world" then return true end
        for _, x in pairs(v) do
            if containsMismatch(x, depth + 1) then return true end
        end
    end
    return false
end

local function isWorldMismatch(ok, res, info)
    if ok then
        return res == false and containsMismatch(info, 0)
    end
    return containsMismatch(res, 0)
end

local function enterBossGate(mapId)
    queueReload()
    task.spawn(function()
        local remote = waitNetworkRemote("ChallengeBoss", 10)
        if not remote then
            Boss.enterAt = 0
            return
        end

        local function callGate()
            local ok, a, b
            if remote:IsA("RemoteFunction") then
                ok, a, b = pcall(function() return remote:InvokeServer(mapId) end)
            else
                ok, a, b = pcall(function() (remote :: RemoteEvent):FireServer(mapId) end)
            end
            return ok, a, b
        end

        local ok, res, info = callGate()

        if isWorldMismatch(ok, res, info) then
            local travel = waitNetworkRemote("Overworld_Travel", 5)
            if not travel then
                Boss.enterAt = tick() - GATE_COOLDOWN + 3
                return
            end
            pcall(function()
                if travel:IsA("RemoteFunction") then
                    return travel:InvokeServer(mapId)
                end
                (travel :: RemoteEvent):FireServer(mapId)
                return nil
            end)
            task.wait(1.5)

            ok, res, info = callGate()
        end

        if ok then
            if res == false then
                Boss.enterAt = tick() - GATE_COOLDOWN + 3
            end
        else
            Boss.enterAt = tick() - GATE_COOLDOWN + 3
        end
    end)
end

local function finishBoss(failed)
    Boss.stage = "completed"
    State.FarmBusy = false
    Boss.target = nil
    if not Boss.notified then
        Boss.notified = true
        notify("Auto Boss", failed and "Boss run ended without a clear result." or "Boss completed!", 3)
    end
end

local function bossStep()
    local now = tick()
    local hrp = getRoot()

    if Boss.stage == "idle" then
        if game.PlaceId == BOSS_LOBBY_PLACE then
            if State.BossMap == "" then return end
            local m = BossMapById[State.BossMap]
            if not m or #m.targets == 0 then return end
            if now - Boss.enterAt < GATE_COOLDOWN then return end
            Boss.enterAt = now
            enterBossGate(State.BossMap)
        elseif game.PlaceId == BOSS_FIGHT_PLACE then
            if not hrp then return end
            if Boss.victory then
                Boss.stage = "chest"
                Boss.chestStart = now
                return
            end
            local t = pickBossPack(hrp.Position)
            if t then
                Boss.stage = "fighting"
                Boss.start = now
                State.BossComplete = false
            end
        end
        return
    end

    if Boss.stage == "fighting" then
        State.FarmBusy = true

        if Boss.victory then
            Boss.stage = "chest"
            Boss.chestStart = now
            State.FarmBusy = false
            return
        end
        if Boss.defeat then finishBoss(true) return end
        if now - Boss.start > BOSS_TIMEOUT then
            finishBoss(true)
            return
        end
        if not hrp then return end

        local t = pickBossPack(hrp.Position)
        if not t then
            Boss.target = nil
            if Boss.hadTarget then
                Boss.noTargetAt = Boss.noTargetAt or now
                if now - Boss.noTargetAt >= 8 then
                    Boss.stage = "chest"
                    Boss.chestStart = now
                    State.FarmBusy = false
                end
            end
            return
        end
        Boss.noTargetAt = nil

        local cur = Boss.target
        if cur and anyAlive(cur.members) and cur.prio <= t.prio then
            if now - cur.lastAttack >= BOSS_REENGAGE then
                cur.lastAttack = now
                engageGroup(cur)
            end
            return
        end

        if t.prio == BOSS_PRIORITY.boss and BossIntroAt < Boss.start - 10 then
            Boss.bossSeenAt = Boss.bossSeenAt or now
            if now - Boss.bossSeenAt < INTRO_FALLBACK then return end
        end

        teleportToPack(hrp, t)
        task.wait(TELEPORT_SLEEP)
        if not anyAlive(t.members) then return end

        if engageGroupWithRetry(t, ENGAGE_RETRY_TIME) then
            Boss.hadTarget = true
            t.lastAttack = tick()
            Boss.target = t
        else
            blacklistPack(t, 10)
        end
        return
    end

    if Boss.stage == "chest" then
        local chest = findChest()
        if not chest then
            if now - Boss.chestStart >= CHEST_GRACE and #chestCandidates(nil) > 0 then
                Boss.chest = nil
                Boss.stage = "opening"
                Boss.openAt, Boss.openTries = 0, 0
                return
            end
            if now - Boss.chestStart > CHEST_WAIT then
                finishBoss(true)
            end
            return
        end

        if hrp then pcall(function() (hrp :: BasePart).CFrame = chest:GetPivot() end) end
        Boss.chest = chest
        Boss.stage = "opening"
        Boss.openAt, Boss.openTries = 0, 0
        return
    end

    if Boss.stage == "opening" then
        if State.BossComplete then finishBoss(false) return end

        if Boss.rewardShown then
            if now - Boss.rewardAt >= POPUP_DELAY and now - Boss.lastClick >= CLICK_INTERVAL then
                Boss.lastClick = now
                Boss.clicks += 1
                clickAnywhere()
            end
            if Boss.clicks >= CLICK_MAX then finishBoss(false) end
            return
        end

        if now - Boss.openAt < OPEN_RETRY then return end
        if Boss.openTries >= OPEN_MAX_TRIES then
            finishBoss(true)
            return
        end
        Boss.openTries += 1
        Boss.openAt = now
        openChest(Boss.chest, Boss.openTries)
        return
    end

    if Boss.stage == "completed" then
        if State.AutoRepeat and game.PlaceId == BOSS_FIGHT_PLACE then
            if Boss.returns < RETURN_MAX and now - Boss.lastReturn >= RETURN_INTERVAL then
                Boss.returns += 1
                Boss.lastReturn = now
                queueReload()
                task.spawn(function()
                    pcall(function()
                        TeleportService:Teleport(BOSS_LOBBY_PLACE, LocalPlayer)
                    end)
                end)
            end
        end
        return
    end
end

task.spawn(function()
    while State.Running do
        task.wait(0.1)
        if State.AutoBoss and not State.AutoRaid then
            local ok, err = pcall(bossStep)
            if not ok then warn("[" .. HUB_NAME .. "] AutoBoss error: " .. tostring(err)) end
        end
    end
end)

----------------------------------------------------------------
-- Auto tab
----------------------------------------------------------------
local AutoTab = Window:CreateTab("Auto", 0)
AutoTab:CreateSection("Auto Farm")

local MapOptions, MapIdByDisplay = {}, {}
for _, m in ipairs(MAP_DATA) do
    table.insert(MapOptions, m.display)
    MapIdByDisplay[m.display] = m.id
end

local function describeSelectedMap()
    local m = State.BossMap ~= "" and MapById[State.BossMap]
    return "Selected Map : " .. (m and m.display or "None")
end

local MapStatusParagraph = AutoTab:CreateParagraph({
    Title = "Map Selection",
    Content = describeSelectedMap(),
})

EnemyStatusParagraph = AutoTab:CreateParagraph({
    Title = "Selected Target Status",
    Content = describeEnemies(),
})

local MapDropdown = AutoTab:CreateDropdown({
    Name = "Select Map",
    Options = MapOptions,
    CurrentOption = {},
    MultipleOptions = false,
    Flag = "BossMapDropdown",
    Callback = function(option)
        local display = normalizeList(option)[1]
        State.BossMap = display and MapIdByDisplay[display] or ""
        pcall(function()
            MapStatusParagraph:Set({
                Title = "Map Selection",
                Content = describeSelectedMap(),
            })
        end)

        refreshDropdown()

        if State.AutoFarm and State.BossMap ~= "" then
            State.NeedTravel = true
        end
    end,
})

registerFlag("BossMapDropdown", {
    Set = function(v)
        local list = normalizeList(v)
        pcall(function() MapDropdown:Set(list) end)
        local display = list[1]
        State.BossMap = display and MapIdByDisplay[display] or ""
        pcall(function()
            MapStatusParagraph:Set({
                Title = "Map Selection",
                Content = describeSelectedMap(),
            })
        end)
        refreshDropdown()
        if State.AutoFarm and State.BossMap ~= "" then
            State.NeedTravel = true
        end
    end,
    Get = function()
        local m = State.BossMap ~= "" and MapById[State.BossMap]
        return m and { m.display } or {}
    end,
})

EnemyDropdown = AutoTab:CreateDropdown({
    Name = "Select Enemies",
    Options = currentEnemyOptions(),
    CurrentOption = {},
    MultipleOptions = true,
    Flag = "TargetEnemiesDropdown",
    Callback = function(option)
        setEnemySelection(normalizeList(option))
    end,
})

registerFlag("TargetEnemiesDropdown", {
    Set = function(v)
        local list = normalizeList(v)
        pcall(function() EnemyDropdown:Set(list) end)
        setEnemySelection(list)
    end,
    Get = function()
        return selectedDisplayList()
    end,
})

startEnemyTracking()

local AutoFarmToggle = AutoTab:CreateToggle({
    Name = "Auto Farm",
    CurrentValue = false,
    Flag = "AutoFarmToggle",
    Callback = function(state)
        State.AutoFarm = state
        FarmStateName = nil
        if state then
            if State.BossMap == "" then
                State.NeedTravel = false
                notify("Auto Farm", "Select a map first.", 3)
            else
                State.NeedTravel = true
            end
        else
            State.NeedTravel = false
        end
    end,
})
registerFlag("AutoFarmToggle", {
    Set = function(v)
        State.AutoFarm = v == true
        pcall(function() AutoFarmToggle:Set(State.AutoFarm) end)
    end,
    Get = function() return State.AutoFarm end,
})

local AutoDropToggle = AutoTab:CreateToggle({
    Name = "Auto Collect Drop",
    CurrentValue = false,
    Flag = "AutoCollectDropToggle",
    Callback = function(state)
        State.AutoCollectDrop = state
    end,
})
registerFlag("AutoCollectDropToggle", {
    Set = function(v)
        State.AutoCollectDrop = v == true
        pcall(function() AutoDropToggle:Set(State.AutoCollectDrop) end)
    end,
    Get = function() return State.AutoCollectDrop end,
})

AutoTab:CreateSection("Auto Boss")

local AutoBossToggle = AutoTab:CreateToggle({
    Name = "Auto Boss",
    CurrentValue = false,
    Flag = "AutoBossToggle",
    Callback = function(state)
        State.AutoBoss = state
        resetBoss()
        if state then
            startSniffer()
            if State.BossMap == "" then
                notify("Auto Boss", "Select a map first.", 3)
            elseif not BossMapById[State.BossMap] or #BossMapById[State.BossMap].targets == 0 then
                notify("Auto Boss", "This map has no boss yet.", 3)
            end
            if State.AutoFarm then
                notify("Auto Boss", "Auto Farm is paused while Auto Boss is on.", 3)
            end
        end
    end,
})
registerFlag("AutoBossToggle", {
    Set = function(v)
        State.AutoBoss = v == true
        resetBoss()
        pcall(function() AutoBossToggle:Set(State.AutoBoss) end)
    end,
    Get = function() return State.AutoBoss end,
})

local AutoRepeatToggle = AutoTab:CreateToggle({
    Name = "Auto Repeat",
    CurrentValue = false,
    Flag = "AutoRepeatToggle",
    Callback = function(state)
        State.AutoRepeat = state
    end,
})
registerFlag("AutoRepeatToggle", {
    Set = function(v)
        State.AutoRepeat = v == true
        pcall(function() AutoRepeatToggle:Set(State.AutoRepeat) end)
    end,
    Get = function() return State.AutoRepeat end,
})

----------------------------------------------------------------
-- Raid tab
----------------------------------------------------------------
do
    local RAID_DATA = {
        { id = "marines",    display = "Marines",    mapId = "pirate" },
        { id = "fire_clan",  display = "Fire Clan",  mapId = "ninja"  },
        { id = "curse_city", display = "Curse City", mapId = "city"   },
        { id = "ant_hive",   display = "Ant Hive",   mapId = "ant"    },
    }
    local RaidById: { [string]: any } = {}
    local RaidIdByDisplay: { [string]: string } = {}
    local RaidOptions: { string } = {}
    for _, r in ipairs(RAID_DATA) do
        RaidById[r.id] = r
        RaidIdByDisplay[r.display] = r.id
        table.insert(RaidOptions, r.display)
    end

    local CARD_PRIORITY_12 = {
        "overload", "killer_instinct", "elemental_fury", "quickcast", "finisher", "hold_the_line",
        "behind_the_shield", "double_dose", "second_wind", "triage", "mend", "no_respite", "grievous_wounds",
    }
    local CARD_PRIORITY_3 = { "giant_slayer", "showdown" }
    local SUPPORTED_CARDS: { [string]: boolean } = {}
    for _, id in ipairs({
        "giant_slayer", "showdown", "overload", "killer_instinct", "elemental_fury", "quickcast", "finisher",
        "hold_the_line", "behind_the_shield", "double_dose", "second_wind", "triage", "mend", "no_respite",
        "grievous_wounds",
    }) do SUPPORTED_CARDS[id] = true end

    State.RaidId = ""
    State.RaidMapId = ""
    State.RaidTier = 1
    State.AutoRaid = false
    State.AutoRetry = false
    State.AutoNextTier = false
    State.RaidCompleted = false

    local R: { [string]: any } = {}
    local function resetRun()
        R.stage = nil
        R.target = nil
        R.hadTarget = false
        R.noTargetAt = nil
        R.victory = false
        R.voted = false
        R.voteAt = 0
        R.lastReady = 0
        R.lastLobby = 0
        R.lastVote = 0
        R.votes = 0
        R.gone = nil
        R.rewardAt = R.rewardAt or 0
        R.claiming = false
        State.RaidCompleted = false
    end
    resetRun()

    local function describeRaid()
        local r = RaidById[State.RaidId]
        return "Selected Raid Map: " .. (r and r.display or "None")
    end

    local function describeTier()
        return "Selected Tier: " .. tostring(State.RaidTier)
    end

    local function getPlayerGui()
        return LocalPlayer:FindFirstChildOfClass("PlayerGui")
    end

    local function findPath(root, ...)
        local cur = root
        for _, name in ipairs({ ... }) do
            if not cur then return nil end
            cur = cur:FindFirstChild(name)
        end
        return cur
    end

    local function isShown(obj)
        local p = obj
        while p and p:IsA("Instance") do
            if p:IsA("GuiObject") and not p.Visible then return false end
            if p:IsA("LayerCollector") then return p.Enabled end
            p = p.Parent
        end
        return true
    end

    local function getPrimaryMap()
        local maps = workspace:FindFirstChild("Maps")
        return maps and maps:FindFirstChild("primary")
    end

    local function fireNetwork(name, ...)
        local remote = waitNetworkRemote(name, 5)
        if not remote then
            warn("[" .. HUB_NAME .. "] Remote not found: " .. name)
            return false
        end
        local args = table.pack(...)
        if remote:IsA("RemoteFunction") then
            task.spawn(function() pcall(function() remote:InvokeServer(table.unpack(args, 1, args.n)) end) end)
        else
            (remote :: RemoteEvent):FireServer(table.unpack(args, 1, args.n))
        end
        return true
    end

    local function createLobby()
        if State.RaidId == "" then
            notify("Raid", "Select a raid first.", 3)
            return false
        end
        return fireNetwork("Lobby_SetChosenChallenge", State.RaidId, State.RaidTier)
    end

    local function enterRaid()
        return fireNetwork("Lobby_SetReady", true, 1)
    end

    local function getStage()
        local pg = getPlayerGui()
        local lbl = findPath(pg, "HUD", "StageGameplayHUD", "Content", "Header", "StageLabel")
        if not (lbl and lbl:IsA("TextLabel")) then return nil end
        local l = (lbl :: TextLabel).Text:lower()
        if l:find("boss", 1, true) then return "boss" end
        local n = l:match("stage%s*(%d+)")
        return n and tonumber(n) or nil
    end

    local function getCardsFolder()
        return findPath(getPlayerGui(), "RaidIntermission", "RaidIntermission", "Vote", "Overlay", "Cards")
    end

    local function readIntermission()
        local cards = getCardsFolder()
        if not cards or not isShown(cards) then return false, {} end
        local available, anyVoters = {}, false
        for _, card in ipairs(cards:GetChildren()) do
            if card:IsA("GuiObject") and SUPPORTED_CARDS[card.Name] then
                available[card.Name] = true
                local voters = findPath(card, "Deal", "Fade", "ClipFrame", "Content", "Press", "Button", "Face", "Voters")
                if voters and voters:IsA("GuiObject") and (voters :: GuiObject).Visible then anyVoters = true end
            end
        end
        return next(available) ~= nil or anyVoters, available
    end

    local function pickCard(available, stage)
        local lists = {}
        if stage == 3 then table.insert(lists, CARD_PRIORITY_3) end
        table.insert(lists, CARD_PRIORITY_12)
        for _, list in ipairs(lists) do
            for _, id in ipairs(list) do
                if available[id] then return id end
            end
        end
        return next(available)
    end

    local function nextStageReady()
        local lbl = findPath(getPlayerGui(), "RaidIntermission", "RaidIntermission", "NextStage", "Action", "Ready", "Button", "ContentFrame", "Label")
        return lbl ~= nil
            and lbl:IsA("TextLabel")
            and isShown(lbl)
            and (lbl :: TextLabel).Text:lower():find("next stage", 1, true) ~= nil
    end

    local function parseNumber(label)
        if not (label and label:IsA("TextLabel")) then return nil end
        local digits = (label :: TextLabel).Text:gsub("[^%d]", "")
        return tonumber(digits)
    end

    local function getRaidKeys()
        local pg = getPlayerGui()
        local a = parseNumber(findPath(pg, "RaidSelect", "RaidSelect", "Window", "HeaderRight", "Keys", "RaidKeys", "Content", "Balance", "Amount"))

        local cards = findPath(pg, "Store", "StoreWindow", "Window", "Content", "StoreList", "Scroller", "Content", "Cards")
        local b
        if cards then
            local keyCard = cards:FindFirstChild("raid_keys") or cards:FindFirstChild("raid_keysHoldings")
            b = parseNumber(keyCard and keyCard:FindFirstChild("Amount", true))
        end

        if a and b then return math.max(a, b) end
        return a or b
    end

    local function combat(hrp)
        local now = tick()
        local t = pickBossPack(hrp.Position)
        if not t then
            R.target = nil
            State.FarmBusy = false
            return false
        end

        local cur = R.target
        if cur and anyAlive(cur.members) and cur.prio <= t.prio then
            State.FarmBusy = true
            if now - cur.lastAttack >= BOSS_REENGAGE then
                cur.lastAttack = now
                engageGroup(cur)
            end
            return true
        end

        if cur and State.AutoCollectDrop then
            R.target = nil
            State.FarmBusy = false
            local limit = tick() + 6
            while State.Running and State.AutoRaid and tick() < limit and activeDropCount() > 0 do
                task.wait(0.1)
            end
        end

        State.FarmBusy = true
        teleportToPack(hrp, t)
        task.wait(TELEPORT_SLEEP)
        if not anyAlive(t.members) then return true end

        if engageGroupWithRetry(t, ENGAGE_RETRY_TIME) then
            t.lastAttack = tick()
            R.target = t
            R.hadTarget = true
        else
            blacklistPack(t, 10)
        end
        return true
    end

    connectNetworkEvent("ResourcesGet_Show", function()
        if State.AutoRaid then R.rewardAt = tick() end
    end)

    connectNetworkEvent("MatchResults_OutcomeBanner", function(outcome)
        if not State.AutoRaid then return end
        if tostring(outcome):lower() == "victory" then R.victory = true end
    end)

    local function findNamedChest(name)
        local primary = getPrimaryMap()
        return primary and primary:FindFirstChild(name, true)
    end

    local function waitForChest(name, timeout)
        local deadline = tick() + timeout
        while State.Running and State.AutoRaid and tick() < deadline do
            local chest = findNamedChest(name)
            if chest then return chest end
            task.wait(0.25)
        end
        return nil
    end

    local function claimChest(chest)
        local hrp = getRoot()
        if hrp then pcall(function() (hrp :: BasePart).CFrame = chest:GetPivot() end) end
        task.wait(0.3)

        for attempt = 1, 3 do
            if not (State.Running and State.AutoRaid) then return false end
            local before = R.rewardAt
            openChest(chest, attempt)

            local t0 = tick()
            while tick() - t0 < 3 and R.rewardAt == before and State.Running and State.AutoRaid do
                task.wait(0.1)
            end
            if R.rewardAt ~= before then
                task.wait(0.5)
                clickAnywhere()
                return true
            end
        end
        return false
    end

    local function claimRewards()
        R.claiming = true
        State.FarmBusy = true

        local std = waitForChest("World1Chest", 10)
        if std then claimChest(std) end

        task.wait(1.5)
        local keys = getRaidKeys()
        if keys == nil then
            warn("[" .. HUB_NAME .. "] Could not read Raid Keys, skipping World1ChestRare.")
            keys = 0
        end

        if keys > 0 then
            local rare = waitForChest("World1ChestRare", 4)
            if rare then claimChest(rare) end
        end

        State.FarmBusy = false
        R.claiming = false
        R.target = nil
        R.votes = 0
        R.lastVote = 0
        State.RaidCompleted = true
    end

    local function handleVote(now, primary)
        if now - R.lastVote >= 4 and (State.AutoRetry or State.AutoNextTier) and R.votes < 25 then
            R.lastVote = now
            R.votes += 1
            if State.AutoNextTier then
                fireNetwork("MatchResults_SetVote", "next", 2)
            elseif State.AutoRetry then
                fireNetwork("MatchResults_SetVote", "retry", 1)
            end
        end

        if R.votes >= 1 and not primary then
            R.gone = R.gone or now
            if now - R.gone > 3 then resetRun() end
        else
            R.gone = nil
        end
    end

    local function raidStep()
        local now = tick()
        local primary = getPrimaryMap()

        if State.RaidCompleted then
            handleVote(now, primary)
            return
        end
        if R.claiming then return end

        if not primary then
            R.stage, R.target, R.hadTarget, R.victory, R.voted = nil, nil, false, false, false
            State.FarmBusy = false
            if now - R.lastLobby >= 10 then
                R.lastLobby = now
                if createLobby() then
                    task.wait(1)
                    enterRaid()
                end
            end
            return
        end

        local stage = getStage()
        if stage ~= nil then
            if stage ~= R.stage then R.target, R.hadTarget, R.noTargetAt = nil, false, nil end
            R.stage = stage
        end
        stage = R.stage

        local active, available = readIntermission()
        local nextReady = nextStageReady()
        if active or nextReady then
            State.FarmBusy = true
            if active and not R.voted then
                local card = pickCard(available, stage)
                if card then
                    R.voted = true
                    R.voteAt = now
                    fireNetwork("Raid_VoteCard", card)
                end
            elseif nextReady and now - R.lastReady >= 2 then
                R.lastReady = now
                fireNetwork("Raid_ReadyNextStage")
            end
            return
        end
        R.voted = false

        local hrp = getRoot()
        if not hrp then return end

        if stage == "boss" then
            if R.victory then
                claimRewards()
                return
            end
            local fighting = combat(hrp)
            if fighting then
                R.noTargetAt = nil
            elseif R.hadTarget then
                R.noTargetAt = R.noTargetAt or now
                if now - R.noTargetAt >= 8 then
                    claimRewards()
                end
            end
            return
        end

        R.victory = false
        combat(hrp)
    end

    task.spawn(function()
        while State.Running do
            task.wait(0.2)
            if State.AutoRaid and not State.AutoBoss then
                local ok, err = pcall(raidStep)
                if not ok then
                    State.FarmBusy = false
                    R.claiming = false
                    warn("[" .. HUB_NAME .. "] AutoRaid error: " .. tostring(err))
                    task.wait(1)
                end
            end
        end
    end)

    ------------------------------------------------------------
    -- Raid UI
    ------------------------------------------------------------
    local RaidTab = Window:CreateTab("Raid", 0)
    RaidTab:CreateSection("Raid")

    local RaidStatusParagraph = RaidTab:CreateParagraph({
        Title = "Raid Configuration",
        Content = describeRaid() .. "\n" .. describeTier(),
    })

    local function syncRaidInfo()
        pcall(function()
            RaidStatusParagraph:Set({
                Title = "Raid Configuration",
                Content = describeRaid() .. "\n" .. describeTier(),
            })
        end)
    end

    local RaidDropdown = RaidTab:CreateDropdown({
        Name = "Select Raid",
        Options = RaidOptions,
        CurrentOption = {},
        MultipleOptions = false,
        Flag = "TargetRaidDropdown",
        Callback = function(option)
            local display = normalizeList(option)[1]
            State.RaidId = display and RaidIdByDisplay[display] or ""
            local r = RaidById[State.RaidId]
            State.RaidMapId = r and r.mapId or ""
            syncRaidInfo()
        end,
    })

    registerFlag("TargetRaidDropdown", {
        Set = function(v)
            local list = normalizeList(v)
            pcall(function() RaidDropdown:Set(list) end)
            local display = list[1]
            State.RaidId = display and RaidIdByDisplay[display] or ""
            local r = RaidById[State.RaidId]
            State.RaidMapId = r and r.mapId or ""
            syncRaidInfo()
        end,
        Get = function()
            local r = RaidById[State.RaidId]
            return r and { r.display } or {}
        end,
    })

    local TierSlider = RaidTab:CreateSlider({
        Name = "Custom Tier",
        Range = { 1, 10 },
        Increment = 1,
        Suffix = "Tier",
        CurrentValue = 1,
        Flag = "RaidTierSlider",
        Callback = function(value)
            local n = tonumber(value)
            if n then
                State.RaidTier = math.clamp(math.floor(n), 1, 10)
                syncRaidInfo()
            end
        end,
    })

    registerFlag("RaidTierSlider", {
        Set = function(v)
            local n = tonumber(v)
            if n then
                State.RaidTier = math.clamp(math.floor(n), 1, 10)
                pcall(function() TierSlider:Set(State.RaidTier) end)
                syncRaidInfo()
            end
        end,
        Get = function() return State.RaidTier end,
    })

    RaidTab:CreateSection("Auto Raid")

    RaidTab:CreateButton({
        Name = "Create Lobby",
        Callback = function()
            createLobby()
        end,
    })

    local RetryToggle: any
    local NextToggle: any

    local SoloRaidToggle = RaidTab:CreateToggle({
        Name = "Auto Solo Raid",
        CurrentValue = false,
        Flag = "AutoSoloRaidToggle",
        Callback = function(state)
            State.AutoRaid = state
            resetRun()
            State.FarmBusy = false
            if state then
                startSniffer()
                if State.RaidId == "" then
                    notify("Auto Solo Raid", "Select a raid first.", 3)
                end
                if State.AutoBoss then
                    notify("Auto Solo Raid", "Turn Auto Boss off, it blocks Auto Solo Raid.", 4)
                end
            end
        end,
    })
    registerFlag("AutoSoloRaidToggle", {
        Set = function(v)
            State.AutoRaid = v == true
            resetRun()
            State.FarmBusy = false
            pcall(function() SoloRaidToggle:Set(State.AutoRaid) end)
        end,
        Get = function() return State.AutoRaid end,
    })

    RetryToggle = RaidTab:CreateToggle({
        Name = "Auto Retry",
        CurrentValue = false,
        Flag = "AutoRetryToggle",
        Callback = function(state)
            State.AutoRetry = state
            if state and State.AutoNextTier then
                State.AutoNextTier = false
                pcall(function() NextToggle:Set(false) end)
            end
        end,
    })
    registerFlag("AutoRetryToggle", {
        Set = function(v)
            State.AutoRetry = v == true
            pcall(function() RetryToggle:Set(State.AutoRetry) end)
        end,
        Get = function() return State.AutoRetry end,
    })

    NextToggle = RaidTab:CreateToggle({
        Name = "Auto Next Tier",
        CurrentValue = false,
        Flag = "AutoNextTierToggle",
        Callback = function(state)
            State.AutoNextTier = state
            if state and State.AutoRetry then
                State.AutoRetry = false
                pcall(function() RetryToggle:Set(false) end)
            end
        end,
    })
    registerFlag("AutoNextTierToggle", {
        Set = function(v)
            State.AutoNextTier = v == true
            pcall(function() NextToggle:Set(State.AutoNextTier) end)
        end,
        Get = function() return State.AutoNextTier end,
    })
end

----------------------------------------------------------------
-- Summon tab
----------------------------------------------------------------
local SUMMON_DELAY = 1.5

local BannerOrder = { "alien", "pirate", "ninja", "city", "ant" }
local BannerDisplay: { [string]: string } = {
    alien  = "Blue Planet",
    pirate = "Pirate Town",
    ninja  = "Land of Ninjas",
    city   = "Cursed City",
    ant    = "Ant",
}
local BannerOptions: { string } = {}
local BannerIdByDisplay: { [string]: string } = {}
for _, id in ipairs(BannerOrder) do
    table.insert(BannerOptions, BannerDisplay[id])
    BannerIdByDisplay[BannerDisplay[id]] = id
end

State.SummonBanner = ""
State.SummonAmount = 10
State.AutoSummon = false

local Summon = Window:CreateTab("Summon", 0)

Summon:CreateSection("Banner")

local BannerStatusParagraph = Summon:CreateParagraph({
    Title = "Selected Banner",
    Content = "Selected: None",
})

local BannerDropdown = Summon:CreateDropdown({
    Name = "Select Banner",
    Options = BannerOptions,
    CurrentOption = {},
    MultipleOptions = false,
    Flag = "SummonBannerDropdown",
    Callback = function(option)
        local display = normalizeList(option)[1]
        State.SummonBanner = display and BannerIdByDisplay[display] or ""
        pcall(function()
            BannerStatusParagraph:Set({
                Title = "Selected Banner",
                Content = "Selected: " .. (display or "None"),
            })
        end)
    end,
})

registerFlag("SummonBannerDropdown", {
    Set = function(v)
        local list = normalizeList(v)
        pcall(function() BannerDropdown:Set(list) end)
        local display = list[1]
        State.SummonBanner = display and BannerIdByDisplay[display] or ""
        pcall(function()
            BannerStatusParagraph:Set({
                Title = "Selected Banner",
                Content = "Selected: " .. (display or "None"),
            })
        end)
    end,
    Get = function()
        local display = State.SummonBanner ~= "" and BannerDisplay[State.SummonBanner]
        return display and { display } or {}
    end,
})

local SummonAmountSlider = Summon:CreateSlider({
    Name = "Custom How Many",
    Range = { 1, 10 },
    Increment = 1,
    Suffix = "Pulls",
    CurrentValue = 10,
    Flag = "SummonAmountSlider",
    Callback = function(value)
        local n = tonumber(value)
        if n then
            State.SummonAmount = math.clamp(math.floor(n), 1, 10)
        end
    end,
})

registerFlag("SummonAmountSlider", {
    Set = function(v)
        local n = tonumber(v)
        if n then
            State.SummonAmount = math.clamp(math.floor(n), 1, 10)
            pcall(function() SummonAmountSlider:Set(State.SummonAmount) end)
        end
    end,
    Get = function() return State.SummonAmount end,
})

Summon:CreateSection("Auto Summon")

local AutoSummonToggle = Summon:CreateToggle({
    Name = "Auto Summon",
    CurrentValue = false,
    Flag = "AutoSummonToggle",
    Callback = function(state)
        State.AutoSummon = state
        if state and State.SummonBanner == "" then
            notify("Auto Summon", "Select a banner first.", 3)
        end
    end,
})
registerFlag("AutoSummonToggle", {
    Set = function(v)
        State.AutoSummon = v == true
        pcall(function() AutoSummonToggle:Set(State.AutoSummon) end)
    end,
    Get = function() return State.AutoSummon end,
})

task.spawn(function()
    while State.Running do
        task.wait(0.25)

        if State.AutoSummon and State.SummonBanner ~= "" then
            local remote = waitNetworkRemote("PullFromBanner", 5)
            if remote then
                local banner, amount = State.SummonBanner, State.SummonAmount
                local ok, err
                if remote:IsA("RemoteFunction") then
                    ok, err = pcall(function() return remote:InvokeServer(banner, amount, nil) end)
                else
                    ok, err = pcall(function() (remote :: RemoteEvent):FireServer(banner, amount, nil) end)
                end

                if ok then
                    task.wait(SUMMON_DELAY)
                else
                    warn("[" .. HUB_NAME .. "] PullFromBanner failed: " .. tostring(err))
                    task.wait(3)
                end
            end
        end
    end
end)

----------------------------------------------------------------
-- Player tab
----------------------------------------------------------------
local Player = Window:CreateTab("Player", 0)

Player:CreateSection("Movement")

local WalkSpeedInput = Player:CreateInput({
    Name = "Custom Walk Speed",
    CurrentValue = "30",
    PlaceholderText = "Enter Speed...",
    RemoveTextAfterFocusLost = false,
    Flag = "CustomWalkSpeed",
    Callback = function(input)
        local parsed = tonumber(input)
        if parsed then
            State.WalkSpeed = parsed
        end
    end,
})
registerFlag("CustomWalkSpeed", {
    Set = function(v)
        local str = tostring(v or "30")
        pcall(function() WalkSpeedInput:Set(str) end)
        local parsed = tonumber(str)
        if parsed then State.WalkSpeed = parsed end
    end,
    Get = function() return tostring(State.WalkSpeed) end,
})

local WalkSpeedToggle = Player:CreateToggle({
    Name = "Walk Speed",
    CurrentValue = false,
    Flag = "WalkSpeedToggle",
    Callback = function(state)
        State.SpeedEnabled = state
        if state then
            saveOriginal(getHumanoid())
        else
            restoreOriginal()
        end
    end,
})
registerFlag("WalkSpeedToggle", {
    Set = function(v)
        State.SpeedEnabled = v == true
        pcall(function() WalkSpeedToggle:Set(State.SpeedEnabled) end)
        if State.SpeedEnabled then
            saveOriginal(getHumanoid())
        else
            restoreOriginal()
        end
    end,
    Get = function() return State.SpeedEnabled end,
})

task.spawn(function()
    while State.Running and task.wait(0.1) do
        if State.SpeedEnabled then
            local hum = getHumanoid()
            if hum then
                saveOriginal(hum)
                if hum.WalkSpeed ~= State.WalkSpeed then
                    hum.WalkSpeed = State.WalkSpeed
                end
            end
        end
    end
end)

Player:CreateSection("Ability")

local InfJumpToggle = Player:CreateToggle({
    Name = "Infinite Jump",
    CurrentValue = false,
    Flag = "InfiniteJumpToggle",
    Callback = function(state)
        State.InfiniteJump = state
    end,
})
registerFlag("InfiniteJumpToggle", {
    Set = function(v)
        State.InfiniteJump = v == true
        pcall(function() InfJumpToggle:Set(State.InfiniteJump) end)
    end,
    Get = function() return State.InfiniteJump end,
})

table.insert(State.Connections, UserInputService.InputBegan:Connect(function(input, processed)
    if processed then return end

    if State.InfiniteJump and input.KeyCode == Enum.KeyCode.Space then
        local hum = getHumanoid()
        if hum then
            hum:ChangeState(Enum.HumanoidStateType.Jumping)
        end
    end
end))

----------------------------------------------------------------
-- Misc tab
----------------------------------------------------------------
local Misc = Window:CreateTab("Misc", 0)
Misc:CreateSection("Miscellaneous")

local MenuKeybind = Misc:CreateKeybind({
    Name = "Hide / Show Menu",
    CurrentKeybind = "K",
    HoldToInteract = false,
    Flag = "MenuToggleKeybind",
    Callback = function(v)
        State.ToggleKey = v
        pcall(function()
            if Window and (Window :: any).SetToggleKeybind then
                (Window :: any):SetToggleKeybind(v)
            end
        end)
    end,
})
registerFlag("MenuToggleKeybind", {
    Set = function(v)
        local keyName = typeof(v) == "EnumItem" and v.Name or tostring(v or "K")
        State.ToggleKey = keyName
        pcall(function() MenuKeybind:Set(keyName) end)
    end,
    Get = function()
        return typeof(State.ToggleKey) == "EnumItem" and State.ToggleKey.Name or tostring(State.ToggleKey)
    end,
})

table.insert(State.Connections, LocalPlayer.Idled:Connect(function()
    pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:Button2Down(Vector2.new(0, 0), (workspace.CurrentCamera :: Camera).CFrame)
        task.wait(0.1)
        VirtualUser:Button2Up(Vector2.new(0, 0), (workspace.CurrentCamera :: Camera).CFrame)
    end)
end))

local RejoinToggle = Misc:CreateToggle({
    Name = "Rejoin",
    CurrentValue = State.AutoRejoin,
    Flag = "AutoRejoinToggle",
    Callback = function(state)
        State.AutoRejoin = state
    end,
})
registerFlag("AutoRejoinToggle", {
    Set = function(v)
        State.AutoRejoin = v == true
        pcall(function() RejoinToggle:Set(State.AutoRejoin) end)
    end,
    Get = function() return State.AutoRejoin end,
})

local function rejoin()
    if not State.Running or State.Rejoining or not State.AutoRejoin then return end
    State.Rejoining = true

    queueReload()

    task.wait(2)

    local ok = pcall(function()
        TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
    end)
    if not ok then
        pcall(function()
            TeleportService:Teleport(game.PlaceId, LocalPlayer)
        end)
    end

    task.wait(15)
    State.Rejoining = false
end

local function hasErrorPrompt()
    local ok, result = pcall(function()
        local gui = CoreGui:FindFirstChild("RobloxPromptGui")
        local overlay = gui and gui:FindFirstChild("promptOverlay")
        return overlay ~= nil and overlay:FindFirstChild("ErrorPrompt") ~= nil
    end)
    return ok and result
end

task.spawn(function()
    local ok, overlay = pcall(function()
        return CoreGui:WaitForChild("RobloxPromptGui", 10):WaitForChild("promptOverlay", 10)
    end)
    if ok and overlay then
        table.insert(State.Connections, overlay.ChildAdded:Connect(function(child)
            if child.Name == "ErrorPrompt" then
                rejoin()
            end
        end))
    end
end)

table.insert(State.Connections, GuiService.ErrorMessageChanged:Connect(function(msg)
    if msg and msg ~= "" then
        rejoin()
    end
end))

task.spawn(function()
    while State.Running and task.wait(1) do
        if State.AutoRejoin and not State.Rejoining and hasErrorPrompt() then
            rejoin()
        end
    end
end)

table.insert(State.Connections, TeleportService.TeleportInitFailed:Connect(function()
    rejoin()
end))

-- Anti Lag
local SavedProps = setmetatable({}, { __mode = "k" })
local SavedGlobals: { [string]: any } = {}

local function setProp(inst, prop, value)
    pcall(function()
        local props = SavedProps[inst]
        if not props then
            props = {}
            SavedProps[inst] = props
        end
        if props[prop] == nil then
            props[prop] = (inst :: any)[prop]
        end
        (inst :: any)[prop] = value
    end)
end

local function antiLagInstance(inst)
    if inst:IsA("BasePart") and not inst:IsA("Terrain") then
        setProp(inst, "Material", Enum.Material.Plastic)
        setProp(inst, "Reflectance", 0)
        setProp(inst, "CastShadow", false)
    elseif inst:IsA("Decal") or inst:IsA("Texture") then
        setProp(inst, "Transparency", 1)
    elseif inst:IsA("ParticleEmitter") or inst:IsA("Trail") or inst:IsA("Beam")
        or inst:IsA("Smoke") or inst:IsA("Fire") or inst:IsA("Sparkles") then
        setProp(inst, "Enabled", false)
    elseif inst:IsA("Explosion") then
        setProp(inst, "BlastPressure", 1)
        setProp(inst, "BlastRadius", 1)
    elseif inst:IsA("PostEffect") then
        setProp(inst, "Enabled", false)
    elseif inst:IsA("Atmosphere") then
        setProp(inst, "Density", 0)
    end
end

local function applyGlobals()
    pcall(function()
        SavedGlobals.GlobalShadows = Lighting.GlobalShadows
        SavedGlobals.FogEnd = Lighting.FogEnd
        SavedGlobals.Quality = settings().Rendering.QualityLevel

        Lighting.GlobalShadows = false
        Lighting.FogEnd = 9e9
        settings().Rendering.QualityLevel = Enum.QualityLevel.Level01

        if Terrain then
            SavedGlobals.WaveSize = Terrain.WaterWaveSize
            SavedGlobals.WaveSpeed = Terrain.WaterWaveSpeed
            SavedGlobals.WaterReflectance = Terrain.WaterReflectance
            SavedGlobals.WaterTransparency = Terrain.WaterTransparency

            Terrain.WaterWaveSize = 0
            Terrain.WaterWaveSpeed = 0
            Terrain.WaterReflectance = 0
            Terrain.WaterTransparency = 0
        end
    end)
end

local function restoreGlobals()
    pcall(function()
        if SavedGlobals.GlobalShadows ~= nil then Lighting.GlobalShadows = SavedGlobals.GlobalShadows end
        if SavedGlobals.FogEnd ~= nil then Lighting.FogEnd = SavedGlobals.FogEnd end
        if SavedGlobals.Quality ~= nil then settings().Rendering.QualityLevel = SavedGlobals.Quality end
        if Terrain and SavedGlobals.WaveSize ~= nil then
            Terrain.WaterWaveSize = SavedGlobals.WaveSize
            Terrain.WaterWaveSpeed = SavedGlobals.WaveSpeed
            Terrain.WaterReflectance = SavedGlobals.WaterReflectance
            Terrain.WaterTransparency = SavedGlobals.WaterTransparency
        end
        table.clear(SavedGlobals)
    end)
end

local function restoreAntiLag()
    for inst, props in pairs(SavedProps) do
        for prop, value in pairs(props) do
            pcall(function() (inst :: any)[prop] = value end)
        end
    end
    table.clear(SavedProps)
    restoreGlobals()
end

local function setAntiLag(on)
    if State.AntiLag == on then return end
    State.AntiLag = on

    if not on then
        restoreAntiLag()
        return
    end

    applyGlobals()

    task.spawn(function()
        local count = 0
        for _, root in ipairs({ workspace, Lighting }) do
            for _, inst in ipairs(root:GetDescendants()) do
                if not State.AntiLag or not State.Running then return end
                antiLagInstance(inst)
                count += 1
                if count % 400 == 0 then task.wait() end
            end
        end
    end)
end

table.insert(State.Connections, workspace.DescendantAdded:Connect(function(inst)
    if State.AntiLag then
        antiLagInstance(inst)
    end
end))

RestoreAllGraphics = function()
    State.AntiLag = false
    restoreAntiLag()
end

local BoostFpsToggle = Misc:CreateToggle({
    Name = "Boost FPS",
    CurrentValue = false,
    Flag = "AntiLagToggle",
    Callback = function(state)
        setAntiLag(state)
    end,
})
registerFlag("AntiLagToggle", {
    Set = function(v)
        State.AntiLag = v == true
        pcall(function() BoostFpsToggle:Set(State.AntiLag) end)
        setAntiLag(State.AntiLag)
    end,
    Get = function() return State.AntiLag end,
})

Misc:CreateButton({
    Name = "Unload Hub",
    Callback = function()
        cleanupHub()
        pcall(function()
            Rayfield:Destroy()
        end)
    end,
})

----------------------------------------------------------------
-- Config
----------------------------------------------------------------
Misc:CreateSection("Config")

local BasePath = HUB_NAME .. "/config/"
local AutoLoadPath = BasePath .. "autoload.txt"

local function ensureDir(path)
    if not makefolder then return end
    local parts = string.split(path, "/")
    local cur = ""
    for _, part in ipairs(parts) do
        if part ~= "" then
            cur = cur == "" and part or (cur .. "/" .. part)
            if not (isfolder and isfolder(cur)) then
                pcall(makefolder, cur)
            end
        end
    end
end

ensureDir(BasePath)

local function GetConfig()
    local files = {}
    if listfiles then
        for _, file in ipairs(listfiles(BasePath)) do
            local name = file:match("[/\\]([^/\\]+)$") or file
            if name:match("%.json$") then
                table.insert(files, (name:gsub("%.json$", "")))
            end
        end
    end
    return files
end

local ConfigManager: { [string]: any } = {}
function ConfigManager:CreateConfig(name)
    local filePath = BasePath .. tostring(name) .. ".json"
    return {
        Save = function()
            if not writefile then return end
            ensureDir(BasePath)
            local payload: { [string]: any } = {}
            for flag, api in pairs(Flagged) do
                if api.Get then
                    payload[flag] = api.Get()
                end
            end
            writefile(filePath, HttpService:JSONEncode(payload))
        end,
        Load = function()
            if not (isfile and isfile(filePath) and readfile) then
                error("Config file not found: " .. tostring(name))
            end
            local decoded = HttpService:JSONDecode(readfile(filePath))
            if type(decoded) ~= "table" then return end

            if decoded.BossMapDropdown and Flagged.BossMapDropdown and Flagged.BossMapDropdown.Set then
                Flagged.BossMapDropdown.Set(decoded.BossMapDropdown)
                task.wait(0.05)
            end

            for flag, val in pairs(decoded) do
                if flag ~= "BossMapDropdown" then
                    local api = Flagged[flag]
                    if api and api.Set then
                        pcall(function() api.Set(val) end)
                    end
                end
            end
        end,
        Delete = function()
            if delfile and isfile and isfile(filePath) then
                pcall(delfile, filePath)
            end
        end,
    }
end

Misc:CreateInput({
    Name = "Config Name",
    CurrentValue = "",
    PlaceholderText = "Config Name...",
    RemoveTextAfterFocusLost = false,
    Callback = function(input)
        State.ConfigName = input
    end,
})

local ConfigSelect = Misc:CreateDropdown({
    Name = "Select Config",
    Options = GetConfig(),
    CurrentOption = {},
    MultipleOptions = false,
    Callback = function(option)
        State.SelectedConfig = normalizeList(option)[1] or ""
    end,
})

local function refreshConfigs()
    pcall(function()
        if ConfigSelect and ConfigSelect.Refresh then
            ConfigSelect:Refresh(GetConfig())
        end
    end)
end

Misc:CreateButton({
    Name = "Save Config",
    Callback = function()
        local nameToSave = (State.ConfigName ~= "" and State.ConfigName) or State.SelectedConfig
        if nameToSave and nameToSave ~= "" then
            local currentConfig = ConfigManager:CreateConfig(nameToSave)
            currentConfig:Save()
            refreshConfigs()
            notify("Config Saved", "Updated: " .. nameToSave, 3)
        else
            notify("Error", "Please enter or select a config name.", 3)
        end
    end,
})

Misc:CreateButton({
    Name = "Load Config",
    Callback = function()
        if not State.SelectedConfig or State.SelectedConfig == "" then
            notify("Error", "You must select a config first!", 3)
            return
        end

        local currentConfig = ConfigManager:CreateConfig(State.SelectedConfig)
        currentConfig:Load()
        notify("Loaded", "Config loaded: " .. State.SelectedConfig, 3)
    end,
})

Misc:CreateButton({
    Name = "Set Auto Load",
    Callback = function()
        if not State.SelectedConfig or State.SelectedConfig == "" then
            notify("Error", "You must select a config first!", 3)
            return
        end

        if writefile then
            ensureDir(BasePath)
            writefile(AutoLoadPath, State.SelectedConfig)
            notify("Auto Load Set", "'" .. State.SelectedConfig .. "' will load on startup.", 3)
        end
    end,
})

Misc:CreateButton({
    Name = "Delete Config",
    Callback = function()
        if not State.SelectedConfig or State.SelectedConfig == "" then
            notify("Error", "You must select a config first!", 3)
            return
        end

        local currentConfig = ConfigManager:CreateConfig(State.SelectedConfig)
        currentConfig:Delete()

        if isfile and isfile(AutoLoadPath) and readfile and readfile(AutoLoadPath) == State.SelectedConfig then
            delfile(AutoLoadPath)
        end

        notify("Deleted", "Removed configuration file.", 3)

        State.SelectedConfig = ""
        refreshConfigs()
        pcall(function()
            if ConfigSelect and ConfigSelect.Set then
                ConfigSelect:Set({})
            end
        end)
    end,
})

task.spawn(function()
    if isfile and isfile(AutoLoadPath) and readfile then
        local autoConfigName = readfile(AutoLoadPath)
        if autoConfigName and autoConfigName ~= "" then
            local currentConfig = ConfigManager:CreateConfig(autoConfigName)
            local success = pcall(function() currentConfig:Load() end)

            if success then
                State.SelectedConfig = autoConfigName
                notify("Auto-Loaded", "Automatically loaded config: " .. autoConfigName, 3)
            end
        end
    end
end)
