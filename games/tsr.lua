-- BrN Hub | Tap Simulator (Rayfield UI)
local BrN_Tap_Ver = "1.2.0"

local rootEnv = (getgenv and getgenv()) or _G
if type(rootEnv.BrN_TAP_UNLOAD) == "function" then pcall(rootEnv.BrN_TAP_UNLOAD) end

local cloneref = cloneref or function(o) return o end
local setthreadidentity = setthreadidentity or (syn and syn.set_thread_identity) or function() end

local PlrSvc = cloneref(game:GetService("Players"))
local RunLoop = cloneref(game:GetService("RunService"))
local InputSvc = cloneref(game:GetService("UserInputService"))
local VirtUser = cloneref(game:GetService("VirtualUser"))
local RepSvc = cloneref(game:GetService("ReplicatedStorage"))
local Wk = cloneref(game:GetService("Workspace"))
local TpSvc = cloneref(game:GetService("TeleportService"))
local HttpSvc = cloneref(game:GetService("HttpService"))

local Me = PlrSvc.LocalPlayer
while not Me do
	PlrSvc:GetPropertyChangedSignal("LocalPlayer"):Wait()
	Me = PlrSvc.LocalPlayer
end

local Opts = {
	AutoTap = false, AutoHatch = false, AutoRebirth = false, AutoEquip = false,
	AntiAFK = true, WalkSpeed = 16, JumpPower = 50,
	InfJump = false, Noclip = false, Fly = false, FlySpeed = 50,
	TapDelay = 0.11, SelectedEgg = "Basic", HatchMode = "Best egg I can afford",
	HatchTeleport = true, DeleteAbove = 0,
	GoldenAuto = false, GoldenMinChance = 70, GoldenTeleport = true,
	WebhookEnabled = false,
	WebhookURL = type(rootEnv.BrN_TAP_WEBHOOK_URL) == "string" and rootEnv.BrN_TAP_WEBHOOK_URL or "",
	WebhookInterval = 60, WebhookLabel = "", SecretAnnounce = true,
	DeleteRarity = { Common = true },
	TrashKeepSpecial = true, TrashAuto = false, TrashThreshold = 140,
}

local function getRarityList()
	local node = RepSvc:FindFirstChild("Shared")
	node = node and node:FindFirstChild("Pets")
	node = node and node:FindFirstChild("HatchRulesConfig")
	local okRules, rules = pcall(function() return node and require(node) end)
	local ranks = okRules and type(rules) == "table" and type(rules.RarityRank) == "table" and rules.RarityRank
	local out = {}
	if ranks then
		for name, rank in pairs(ranks) do
			if type(name) == "string" and type(rank) == "number" and not name:find("Secret", 1, true) then
				out[#out + 1] = name
			end
		end
		table.sort(out, function(a, b) return ranks[a] < ranks[b] end)
	end
	if #out == 0 then out = { "Common", "Rare", "Epic", "Legendary", "Mythical", "Godly" } end
	return out
end

local Tune = {
	RebirthGap = 1.5, EquipGap = 3, IdleGap = 0.2,
	HatchTimeout = 12, StandRange = 9, StreamWait = 8, InvokeTimeout = 8,
	StreamRequest = 10, StreamCap = 4, DeleteGap = 1.05, AFKInterval = 20,
	WebhookMinInterval = 30, WebhookMaxInterval = 600, WebhookFirstDelay = 5,
	WebhookJitter = 6, WebhookRetryFloor = 2, WebhookPostGap = 1.1,
	EmbedColor = 5763719, SecretColor = 10181046,
	StoreDir = "BrNHub_TapSim", SpotFile = "BrNHub_TapSim/egg-spots.json",
}

local Mods = {}
local RemoteCache = {}
local Remotes = {}
local TapApi = nil
local DataCtl = nil
local Eggs = {}
local Spots = {}
local LifeConns = {}
local Running = true
local NoclipParts = {}
local FlyRig = { bv = nil, bg = nil, hrp = nil }
local Stats = { hatches = 0, pets = 0, started = os.clock(), recentHatch = {}, recentPets = {} }
local HookState = { hooked = false, nextSend = 0, busy = false, retryUntil = 0, gapUntil = 0 }
local HatchState = { seq = 7000000, waiting = nil, current = nil, refused = {}, tooFar = 0, failCount = 0, active = false, busy = false, note = "Auto hatch is off.", noOctoUntil = 0 }
local SecretState = { known = {}, queue = {} }
local RebirthState = { last = 0 }
local GoldenState = { busy = false, waiting = nil, seq = 0, failUntil = 0, hooked = false, force = false, warn = nil, want = false, machine = nil, pos = nil, note = "Auto Golden Machine is off." }
local TapSeq = tonumber(rootEnv.BrN_TAP_SEQUENCE) or 0
local MinTapGap = 0.1
local DelCache = {}
local TrashConfirm = 0
local Rayfield

local function pushNotice(title, content, duration)
	if Rayfield and Rayfield.Notify then
		pcall(function()
			Rayfield:Notify({
				Title = title or "BrN Hub",
				Content = content or "",
				Duration = duration or 3
			})
		end)
	end
end

local function holdConn(c)
	LifeConns[#LifeConns + 1] = c
	return c
end

local function getHRP()
	local c = Me.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

local function getHum()
	local c = Me.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

local function getMod(path)
	local cached = Mods[path]
	if cached ~= nil then return cached or nil end
	local node = RepSvc
	for name in string.gmatch(path, "[^%.]+") do
		node = node:FindFirstChild(name)
		if not node then Mods[path] = false; return nil end
	end
	local ok, module = pcall(require, node)
	Mods[path] = (ok and type(module) == "table") and module or false
	return Mods[path] or nil
end

local function getData()
	if DataCtl == nil then
		DataCtl = getMod("Controllers.Core.DataController") or false
	end
	if not DataCtl then return nil end
	local ok, replica = pcall(function()
		if DataCtl.GetReplica then return DataCtl:GetReplica() end
		if DataCtl.Get then return DataCtl:Get() end
		return nil
	end)
	if ok and type(replica) == "table" then return replica.Data end
	return nil
end

local function getWorldKey(data)
	local cfg = getMod("Shared.Progression.WorldConfig")
	if cfg and data and type(cfg.Get) == "function" then
		local ok, world = pcall(cfg.Get, data)
		if ok and type(world) == "table" and type(world.Key) == "string" then return world.Key end
	end
	local prog = data and data.Progression
	return (type(prog) == "table" and type(prog.World) == "string" and prog.World) or "Main"
end

local function getEggWorld(egg)
	local info = Eggs[egg]
	local cfg = getMod("Shared.Progression.WorldConfig")
	local launch = getMod("Shared.Pets.LaunchEggConfig")
	local def = launch and launch[egg]
	if cfg and def and type(cfg.ForEgg) == "function" then
		local ok, world = pcall(cfg.ForEgg, def)
		if ok and type(world) == "table" and type(world.Key) == "string" then return world.Key end
	end
	return info and info.world or "Main"
end

local function isWorldUnlocked(data, world)
	if world == nil or world == "Main" then return true end
	local prog = data and data.Progression
	local worlds = type(prog) == "table" and prog.UnlockedWorlds
	return type(worlds) == "table" and worlds[world] == true
end

local function isIslandUnlocked(data, island)
	if island == nil or island == "" then return true end
	local cfg = getMod("Shared.Progression.IslandConfig")
	local islands = cfg and type(cfg.Islands) == "table" and cfg.Islands
	if islands and islands[island] == nil then return true end
	local prog = data and data.Progression
	local unlocked = type(prog) == "table" and prog.UnlockedIslands
	return type(unlocked) == "table" and unlocked[island] == true
end

local function getCoins(data, world)
	local cfg = getMod("Shared.Progression.WorldConfig")
	if cfg and data and type(cfg.GetCoins) == "function" then
		local okWorld, worldObj = pcall(cfg.GetByKey, world or getWorldKey(data))
		if okWorld and type(worldObj) == "table" then
			local ok, coins = pcall(cfg.GetCoins, data, worldObj)
			if ok and type(coins) == "number" then return coins end
		end
	end
	local cur = data and data.Currencies
	if type(cur) ~= "table" then return 0 end
	world = world or getWorldKey(data)
	return tonumber(cur[world == "TimeRift" and "RiftCoins" or "Coins"]) or 0
end

local function getCoinName(world)
	local cfg = getMod("Shared.Progression.WorldConfig")
	if cfg and type(cfg.GetByKey) == "function" then
		local ok, worldObj = pcall(cfg.GetByKey, world or "Main")
		if ok and type(worldObj) == "table" and type(worldObj.CoinName) == "string" then
			return worldObj.CoinName
		end
	end
	return world == "TimeRift" and "Rift Coins" or "Coins"
end

local function getRemote(service, name)
	local key = service .. "/" .. name
	local cached = RemoteCache[key]
	if cached and cached.Parent then return cached end
	local services = RepSvc:FindFirstChild("RemoteServices")
	local svc = services and services:FindFirstChild(service)
	if not svc then return nil end
	local re, rf = svc:FindFirstChild("RE"), svc:FindFirstChild("RF")
	local node = (re and re:FindFirstChild(name)) or (rf and rf:FindFirstChild(name))
	RemoteCache[key] = node
	return node
end

local function fireSvc(service, name, payload)
	local remote = getRemote(service, name)
	if not remote then return false end
	return pcall(function() remote:FireServer(payload) end)
end

local function invokeSvc(service, name, payload)
	local remote = getRemote(service, name)
	if not remote then return false, "no remote" end
	local done, result = false, nil
	task.spawn(function()
		local ok, value = pcall(function() return remote:InvokeServer(payload) end)
		result = ok and value or nil
		done = true
	end)
	local deadline = os.clock() + Tune.InvokeTimeout
	while not done and os.clock() < deadline do task.wait(0.03) end
	if not done then return false, "timeout" end
	return true, result
end

local function ensureWorld(world)
	local data = getData()
	if getWorldKey(data) == world then return true end
	if not isWorldUnlocked(data, world) then return false end
	local service = world == "TimeRift" and "TimeRiftIslandService" or "IslandService"
	local ok, result = invokeSvc(service, "Travel", { Source = "Menu", Island = "Spawn" })
	local success = ok and type(result) == "table" and result.Success == true
	if success then
		local deadline = os.clock() + 3
		while getWorldKey(getData()) ~= world and os.clock() < deadline do
			task.wait(0.05)
		end
	end
	return success
end

local function streamAround(position, seconds)
	if not Wk.StreamingEnabled then return end
	local done = false
	task.spawn(function()
		pcall(function()
			Me:RequestStreamAroundAsync(position, seconds or 5)
		end)
		done = true
	end)
	local deadline = os.clock() + math.min(seconds or 5, Tune.StreamCap)
	while not done and os.clock() < deadline do task.wait(0.05) end
end

local function resolveTapApi()
	if TapApi then return true end
	local mod = getMod("Controllers.Game.TapController")
	if type(mod) == "table" and type(mod.Tap) == "function" then TapApi = mod; return true end
	return false
end

local function findRemotes()
	Remotes.Hatch = getRemote("EggService", "EggHatchRequested")
	Remotes.HatchResult = getRemote("EggService", "EggHatchResult")
	Remotes.Rebirth = getRemote("RebirthService", "RebirthRequested")
	Remotes.Equip = getRemote("PetService", "PetActionRequested")
	Remotes.Tap = getRemote("TapService", "TapRequested")
	Remotes.Golden = getRemote("MachineService", "MachineCraftRequested")
	Remotes.GoldenResult = getRemote("MachineService", "MachineCraftResult")
	return Remotes.Hatch ~= nil
end

local function loadTuneConfig()
	local cfg = getMod("Shared.Core.GameConfig")
	local interval = cfg and tonumber(cfg.ManualTapInterval)
	if interval and interval > 0 then MinTapGap = interval end
end

local function ensureDir(path)
	if type(makefolder) ~= "function" or type(isfolder) ~= "function" then return false end
	local built = ""
	for part in string.gmatch(path, "[^/]+") do
		built = built == "" and part or (built .. "/" .. part)
		if not isfolder(built) then pcall(makefolder, built) end
	end
	return true
end

local function readJsonFile(path)
	if type(isfile) ~= "function" or type(readfile) ~= "function" then return nil end
	local ok, data = pcall(function()
		if not isfile(path) then return nil end
		return HttpSvc:JSONDecode(readfile(path))
	end)
	if ok and type(data) == "table" then return data end
	return nil
end

local function writeJsonFile(path, data)
	if type(writefile) ~= "function" then return false end
	ensureDir(Tune.StoreDir)
	return pcall(function() writefile(path, HttpSvc:JSONEncode(data)) end)
end

local function loadEggsData()
	local cfg = getMod("Shared.Pets.LaunchEggConfig")
	if type(cfg) ~= "table" then return false end
	Eggs = {}
	for name, def in pairs(cfg) do
		local usable = type(name) == "string"
			and type(def) == "table"
			and def.Retired ~= true
			and type(def.Price) == "number"
			and def.Price > 0
		if usable then
			Eggs[name] = {
				price = def.Price,
				zone = type(def.Zone) == "string" and def.Zone or nil,
				island = type(def.Island) == "string" and def.Island or nil,
				world = type(def.World) == "string" and def.World or "Main",
				limited = def.Limited == true,
				isolated = def.Isolated == true,
				showcaseOnly = def.ShowcaseOnly == true,
				godlyDisabled = def.GodlyDisabled == true,
				endsAt = tonumber(def.EndsAt),
				pets = type(def.Pets) == "table" and def.Pets or {},
				secrets = type(def.Secrets) == "table" and def.Secrets or {},
			}
		end
	end
	return next(Eggs) ~= nil
end

local KnownSpots = {
	Basic = Vector3.new(-0.2, -509.2, -1841.3),
	Spotted = Vector3.new(-13.7, -509.2, -1828.7),
	Spiked = Vector3.new(-22.9, -511.4, -1725.3),
	Sky = Vector3.new(-88.3, -47.5, -1904.1),
	Nimbus = Vector3.new(-96.6, -47.8, -1891.4),
	Pumpkin = Vector3.new(-134.9, 884.7, -1725.6),
	Forest = Vector3.new(-297, 1228, 267),
	Mushroom = Vector3.new(-5.9, 2031.9, -1924.8),
	Mycelium = Vector3.new(-21.2, 2031.8, -1932.0),
	Snowman = Vector3.new(-258, 2547, 345),
	Cactus = Vector3.new(-202.5, 3631.9, -1862.8),
	Crystal = Vector3.new(-52.9, 5438.2, -1991.6),
	Geode = Vector3.new(-67.7, 5438.2, -1986.9),
	Void = Vector3.new(-203.6, 7675.9, -1885.1),
	Heaven = Vector3.new(-8.4, 15351.9, -2108.0),
	Volcanic = Vector3.new(-2.4, 11072.6, -1913.2),
	Draconic = Vector3.new(8.9, 11072.5, -1905.3),
	Grove = Vector3.new(194.9, 507.0, 6987.0),
	Rift = Vector3.new(218.2, 507.1, 6987.0),
	Jurassic = Vector3.new(926.0, 900.2, 6986.0),
	Glacier = Vector3.new(1609.7, 1371.6, 6772.1),
	Permafrost = Vector3.new(1628.6, 1371.5, 6775.5),
	Medieval = Vector3.new(2515.5, 1950.1, 6854.7),
	Royal = Vector3.new(2503.8, 1950.1, 6852.9),
	["Glitched Egg"] = Vector3.new(2480.7, 1938.3, 7278.9),
}

local function loadSpotsData()
	Spots = {}
	for name, spot in pairs(KnownSpots) do Spots[name] = spot end
	local saved = readJsonFile(Tune.SpotFile)
	for name, raw in pairs(saved or {}) do
		if type(name) == "string" and type(raw) == "table" then
			local x, y, z = tonumber(raw[1]), tonumber(raw[2]), tonumber(raw[3])
			if x and y and z then Spots[name] = Vector3.new(x, y, z) end
		end
	end
end

local function saveSpotsData()
	local out = {}
	for name, spot in pairs(Spots) do
		out[name] = { math.floor(spot.X * 10) / 10, math.floor(spot.Y * 10) / 10, math.floor(spot.Z * 10) / 10 }
	end
	writeJsonFile(Tune.SpotFile, out)
end

local function eggModelOf(egg)
	local folder = Wk:FindFirstChild("Eggs")
	return folder and folder:FindFirstChild(egg)
end

local function eggCenterPos(model)
	local part = model and model:FindFirstChild("Egg")
	if part and part:IsA("BasePart") then return part.Position end
	if model then
		local ok, pivot = pcall(model.GetPivot, model)
		if ok then return pivot.Position end
	end
	return nil
end

local function eggWorldPos(egg)
	local model = eggModelOf(egg)
	if model then
		local ok, pivot = pcall(model.GetPivot, model)
		if ok then
			local position = pivot.Position
			local known = Spots[egg]
			if not known or (known - position).Magnitude > 5 then
				Spots[egg] = position
				saveSpotsData()
			end
			return position
		end
	end
	return Spots[egg]
end

local function unitEggPrice(data, egg)
	local info = Eggs[egg]
	if not info then return math.huge end
	local pricing = getMod("Shared.Pets.EggPricing")
	if pricing and type(pricing.GetUnitPrice) == "function" then
		local ok, value = pcall(pricing.GetUnitPrice, data, egg, info.price)
		if ok and type(value) == "number" then return value end
	end
	return info.price
end

local function totalEggPrice(data, egg, count)
	local info = Eggs[egg]
	if not info then return math.huge end
	local pricing = getMod("Shared.Pets.EggPricing")
	if pricing and type(pricing.GetTotal) == "function" then
		local ok, value = pcall(pricing.GetTotal, data, egg, info.price, count)
		if ok and type(value) == "number" then return value end
	end
	return info.price * count
end

local function hasOctoHatch(data)
	local perks = getMod("Shared.Monetization.GamepassPerks")
	if perks and type(perks.Has) == "function" then
		local ok, has = pcall(perks.Has, data, "x8Egg")
		if ok and has == true then return true end
	end
	local boosts = getMod("Shared.Items.BoostFormula")
	if boosts and type(boosts.HasType) == "function" then
		local ok, has = pcall(boosts.HasType, data, "OctoHatch")
		if ok and has == true then return true end
	end
	return false
end

local function hatchRollCount(data, egg)
	local info = Eggs[egg]
	if not info then return nil end
	local world = getEggWorld(egg)
	local coins = getCoins(data, world)
	if hasOctoHatch(data) and os.clock() >= HatchState.noOctoUntil and totalEggPrice(data, egg, 8) <= coins then return 8 end
	if totalEggPrice(data, egg, 3) <= coins then return 3 end
	if unitEggPrice(data, egg) <= coins then return 1 end
	return nil
end

local function isEggHatchable(data, egg)
	local info = Eggs[egg]
	if not info or not data then return false end
	if info.showcaseOnly then return false end
	if info.endsAt and info.endsAt > 0 and info.endsAt <= Wk:GetServerTimeNow() then return false end
	if not isWorldUnlocked(data, getEggWorld(egg)) then return false end
	if not isIslandUnlocked(data, info.island) then return false end
	if not eggWorldPos(egg) then return false end
	local eggs = type(data.Eggs) == "table" and data.Eggs.Unlocked
	return type(eggs) == "table" and eggs[egg] == true
end

local function listEggChoices()
	local data = getData()
	local names = {}
	for egg in pairs(Eggs) do
		if not data or isEggHatchable(data, egg) then names[#names + 1] = egg end
	end
	table.sort(names, function(a, b)
		local wa, wb = getEggWorld(a) == "TimeRift", getEggWorld(b) == "TimeRift"
		if wa ~= wb then return wa end
		return Eggs[a].price > Eggs[b].price
	end)
	return names
end

local function eggsSortedByPrice(data, world)
	local list = {}
	for egg in pairs(Eggs) do
		if isEggHatchable(data, egg)
			and getEggWorld(egg) == world
			and os.clock() >= (HatchState.refused[egg] or 0) then
			list[#list + 1] = egg
		end
	end
	table.sort(list, function(a, b) return Eggs[a].price > Eggs[b].price end)
	return list
end

local function pickHatchEgg(data)
	if Opts.HatchMode == "Chosen egg" then
		local egg = Opts.SelectedEgg
		if egg and Eggs[egg] and isEggHatchable(data, egg) then return egg end
		return nil
	end
	local world = getWorldKey(data)
	local coins = getCoins(data, world)
	local current = HatchState.current
	local stay = current and Eggs[current]
		and getEggWorld(current) == world
		and isEggHatchable(data, current) and hatchRollCount(data, current) ~= nil
		and os.clock() >= (HatchState.refused[current] or 0)
	for _, egg in ipairs(eggsSortedByPrice(data, world)) do
		if stay and egg == current then return current end
		local count = hatchRollCount(data, egg)
		if count then
			local better = stay and Eggs[egg].price > Eggs[current].price
			if not better or coins >= totalEggPrice(data, egg, count) * 5 then
				return egg
			end
		end
	end
	return stay and current or nil
end

local function standRadiusOf(model)
	local center = eggCenterPos(model)
	if not center then return 0 end
	local radius = 0
	for _, child in ipairs(model:GetChildren()) do
		if child:IsA("BasePart") then
			local cf, size = child.CFrame, child.Size
			local half = size * 0.5
			local dx = math.abs(cf.XVector.X) * half.X + math.abs(cf.YVector.X) * half.Y + math.abs(cf.ZVector.X) * half.Z
			local dz = math.abs(cf.XVector.Z) * half.X + math.abs(cf.YVector.Z) * half.Y + math.abs(cf.ZVector.Z) * half.Z
			local off = cf.Position - center
			radius = math.max(radius, math.abs(off.X) + dx, math.abs(off.Z) + dz)
		end
	end
	return radius
end

local function nearEggSpot(egg)
	local model, hrp = eggModelOf(egg), getHRP()
	local center = model and eggCenterPos(model)
	if not (hrp and center) then return false end
	local dist = (hrp.Position - center).Magnitude
	if dist > 12 then return false end
	return dist <= standRadiusOf(model) + 5
end

local function computeStandCFrame(model, center)
	local radius = standRadiusOf(model)
	local ignore = { model }
	for _, player in ipairs(PlrSvc:GetPlayers()) do
		if player.Character then ignore[#ignore + 1] = player.Character end
	end
	for _, name in ipairs({ "GoldPets", "RainbowPets", "Pets", "PlayerPets" }) do
		local folder = Wk:FindFirstChild(name)
		if folder then ignore[#ignore + 1] = folder end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local ring = radius + 2
	for step = 0, 7 do
		local angle = step * math.pi / 4
		local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * ring
		local hit = Wk:Raycast(center + offset + Vector3.new(0, 6, 0), Vector3.new(0, -30, 0), params)
		if hit and hit.Instance.CanCollide and hit.Normal.Y > 0.6 then
			local spot = hit.Position + Vector3.new(0, 3, 0)
			if (spot - center).Magnitude <= radius + 5 then
				return CFrame.lookAt(spot, Vector3.new(center.X, spot.Y, center.Z))
			end
		end
	end
	return CFrame.new(center + Vector3.new(0, 4, ring))
end

local function travelToEgg(egg)
	local target, hrp = eggWorldPos(egg), getHRP()
	if not target or not hrp then return false, "no position" end
	local world = getEggWorld(egg)
	local arrived = false
	local ok = pcall(function()
		if getWorldKey(getData()) ~= world then
			ensureWorld(world)
			task.wait(0.25)
		end
		streamAround(target, Tune.StreamRequest)
		hrp = getHRP()
		if not hrp then return end
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.CFrame = CFrame.new(target + Vector3.new(0, 6, 0))
		local model
		local deadline = os.clock() + Tune.StreamWait
		while Running and os.clock() < deadline do
			model = eggModelOf(egg)
			if model and model:FindFirstChild("Egg") then break end
			task.wait(0.2)
		end
		local center = model and eggCenterPos(model)
		hrp = getHRP()
		if center and hrp then
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.CFrame = computeStandCFrame(model, center)
			task.wait(0.3)
			arrived = true
		end
	end)
	if not ok then return false, "move failed" end
	if not arrived then return false, "egg did not load" end
	return true
end

local function collectSecrets(data)
	local out = {}
	local pets = data and type(data.Pets) == "table" and data.Pets.Owned
	for id, pet in pairs(type(pets) == "table" and pets or {}) do
		if type(pet) == "table" and type(pet.Rarity) == "string"
			and string.find(string.lower(pet.Rarity), "secret", 1, true) then
			out[tostring(id)] = pet
		end
	end
	return out
end

local function petDisplayName(pet)
	local parts = {}
	if type(pet.Tier) == "string" and pet.Tier ~= "" and pet.Tier ~= "Normal" then parts[#parts + 1] = pet.Tier end
	parts[#parts + 1] = tostring(pet.Name or "a pet")
	return table.concat(parts, " ")
end

local function queueNewSecrets()
	task.wait(0.5)
	local data = getData()
	if not data then return end
	local current = collectSecrets(data)
	for id, pet in pairs(current) do
		if not SecretState.known[id] then
			SecretState.queue[#SecretState.queue + 1] = pet
		end
	end
	SecretState.known = current
end

local function recordHatchStats(payload)
	local got = tonumber(payload.Rolls)
	if not got then
		got = type(payload.Pets) == "table" and #payload.Pets or 1
	end
	if got < 1 then got = 1 end
	local now = os.clock()
	Stats.hatches += 1
	Stats.recentHatch[#Stats.recentHatch + 1] = now
	Stats.pets += got
	for _ = 1, got do
		Stats.recentPets[#Stats.recentPets + 1] = now
	end
	return got
end

local function bindHatchListener()
	if HookState.hooked then return end
	local remote = Remotes.HatchResult
	if not remote then return end
	local ok, connection = pcall(function()
		return remote.OnClientEvent:Connect(function(payload)
			if type(payload) ~= "table" then return end
			local waiting = HatchState.waiting
			if waiting and (payload.Seq == waiting.seq or (payload.Seq == nil and payload.Egg == waiting.egg)) then
				waiting.result = payload
			end
			if payload.Success then
				local got = recordHatchStats(payload)
				HatchState.note = string.format("Hatched %s x%d.", tostring(payload.Egg or HatchState.current or "egg"), got)
				task.spawn(queueNewSecrets)
			end
		end)
	end)
	if ok and connection then
		holdConn(connection)
		HookState.hooked = true
	end
end

local function sendHatchBatch(egg, count)
	HatchState.seq += 1
	local slot = { seq = HatchState.seq, egg = egg, result = nil }
	HatchState.waiting = slot
	fireSvc("EggService", "EggHatchRequested", { Egg = egg, Count = count, Auto = true, Seq = slot.seq })
	local deadline = os.clock() + Tune.HatchTimeout
	while Running and not slot.result and os.clock() < deadline do task.wait(0.03) end
	if HatchState.waiting == slot then HatchState.waiting = nil end
	HatchState.active = true
	return slot.result
end

local function stopHatchSession()
	if HatchState.active then
		HatchState.active = false
		fireSvc("EggService", "StopOfflineHatch")
	end
end

local function syncAutoDelete(egg)
	local threshold = tonumber(Opts.DeleteAbove) or 0
	local info = Eggs[egg]
	if threshold <= 0 or not info or DelCache[egg] == threshold then return end
	local rules = getMod("Shared.Pets.HatchRulesConfig")
	local entries = {}
	local rulesKey = rules and type(rules.AutoDeleteKey) == "function" and rules.AutoDeleteKey
	for name, chance in pairs(info.pets) do
		if tonumber(chance) and chance >= threshold then
			entries[#entries + 1] = rulesKey and rulesKey(name, "Normal") or name
		end
	end
	table.sort(entries)
	fireSvc("EggService", "AutoDeleteRequested", { Egg = egg, Entries = entries })
	DelCache[egg] = threshold
end

local function rebirthButtonCount(data)
	local cfg = getMod("Shared.Progression.RebirthButtonConfig")
	local world = getWorldKey(data)
	if cfg and type(cfg.GetUnlockedCount) == "function" then
		local upgrades = data and data.Upgrades
		local owned = world == "TimeRift"
			and tonumber(type(upgrades) == "table" and upgrades.RiftRebirthButtons)
			or tonumber(type(upgrades) == "table" and upgrades.RebirthButtons)
		if owned then
			local ok, count = pcall(cfg.GetUnlockedCount, owned, world)
			if ok and type(count) == "number" and count > 0 then return count end
		end
	end
	return 1
end

local function rebirthPackAmount(index)
	local cfg = getMod("Shared.Progression.RebirthConfig")
	if cfg and type(cfg.GetAmountFromIndex) == "function" then
		local ok, amount = pcall(cfg.GetAmountFromIndex, index)
		if ok and type(amount) == "number" then return amount end
	end
	return 5 ^ (index - 1)
end

local function rebirthPackPrice(data, index)
	local cfg = getMod("Shared.Progression.RebirthConfig")
	if not (cfg and type(cfg.GetPrice) == "function") then return nil end
	local world = getWorldKey(data)
	local rebirths
	local wc = getMod("Shared.Progression.WorldConfig")
	if wc and type(wc.GetRebirths) == "function" and type(wc.GetByKey) == "function" then
		local okWorld, worldObj = pcall(wc.GetByKey, world)
		if okWorld and type(worldObj) == "table" then
			local ok, value = pcall(wc.GetRebirths, data, worldObj)
			if ok and type(value) == "number" then rebirths = value end
		end
	end
	if not rebirths then
		local stats = data and data.Statistics
		rebirths = tonumber(type(stats) == "table" and stats.Rebirths) or 0
	end
	local key = world ~= "Main" and world or nil
	local ok, price = pcall(cfg.GetPrice, rebirthPackAmount(index), rebirths, nil, key)
	if ok and type(price) == "number" then return price end
	return nil
end

local function bestRebirthPack(data)
	local coins = getCoins(data)
	for index = rebirthButtonCount(data), 1, -1 do
		local price = rebirthPackPrice(data, index)
		if price and price <= coins then return index end
	end
	return nil
end

local function hasAutoRebirth(data)
	local formula = getMod("Shared.Progression.SkillTreeFormula")
	if formula and type(formula.HasAutoRebirth) == "function" then
		local ok, has = pcall(formula.HasAutoRebirth, data)
		return ok and has == true
	end
	return false
end

local function triggerRebirth(data)
	local index = bestRebirthPack(data)
	if not index then return false end
	RebirthState.last = os.clock()
	local payload = hasAutoRebirth(data) and { Auto = true, Index = index } or { Index = index }
	return fireSvc("RebirthService", "RebirthRequested", payload)
end

local function applyMovementStats()
	local hum = getHum()
	if not hum then return end
	if Opts.WalkSpeed ~= 16 then hum.WalkSpeed = Opts.WalkSpeed end
	if Opts.JumpPower ~= 50 then
		hum.UseJumpPower = true
		hum.JumpPower = Opts.JumpPower
	end
end

local function clearNoclip()
	for part in pairs(NoclipParts) do
		if part.Parent then part.CanCollide = true end
	end
	NoclipParts = {}
end

local function stopFlight()
	if FlyRig.bv then FlyRig.bv:Destroy() end
	if FlyRig.bg then FlyRig.bg:Destroy() end
	FlyRig.bv, FlyRig.bg, FlyRig.hrp = nil, nil, nil
	local hum = getHum()
	if hum then hum.PlatformStand = false end
end

local function resolveHttpFn()
	local fn = rootEnv.http_request or rootEnv.request
	if type(fn) == "function" then return fn end
	local syn = rootEnv.syn
	if type(syn) == "table" and type(syn.request) == "function" then return syn.request end
	local http = rootEnv.http
	if type(http) == "table" and type(http.request) == "function" then return http.request end
	return nil
end

local function isValidWebhookUrl(url)
	if type(url) ~= "string" then return false end
	return string.find(url, "^https://discord%.com/api/webhooks/") ~= nil
		or string.find(url, "^https://discordapp%.com/api/webhooks/") ~= nil
end

local function formatUptime()
	local total = math.floor(os.clock() - Stats.started)
	local hours = math.floor(total / 3600)
	local minutes = math.floor((total % 3600) / 60)
	local seconds = total % 60
	if hours > 0 then return string.format("%dh %dm", hours, minutes) end
	if minutes > 0 then return string.format("%dm %ds", minutes, seconds) end
	return string.format("%ds", seconds)
end

local function accountLabelText()
	local label = Opts.WebhookLabel
	if type(label) == "string" and label ~= "" then
		return label .. " (" .. Me.Name .. ")"
	end
	return Me.Name
end

local function rollingMinuteRate(list)
	local cutoff = os.clock() - 60
	while list[1] and list[1] < cutoff do
		table.remove(list, 1)
	end
	return #list
end

local function buildStatsPayload(hatchRate, petRate)
	local running = Opts.AutoHatch and "On" or "Off"
	return {
		username = "BrN Hub | Tap Simulator",
		embeds = { {
			title = accountLabelText(),
			color = Tune.EmbedColor,
			fields = {
				{ name = "Hatches/min", value = tostring(hatchRate), inline = true },
				{ name = "Pets/min", value = tostring(petRate), inline = true },
				{ name = "Total hatches", value = tostring(Stats.hatches), inline = true },
				{ name = "Total pets", value = tostring(Stats.pets), inline = true },
				{ name = "Uptime", value = formatUptime(), inline = true },
			},
			footer = { text = "Egg: " .. tostring(HatchState.current or Opts.SelectedEgg) .. "  •  Auto Hatch: " .. running .. "  •  BrN Hub v" .. BrN_Tap_Ver },
			timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ"),
		} },
	}
end

local function buildSecretPayload(pet)
	return {
		username = "BrN Hub | Tap Simulator",
		embeds = { {
			title = "Secret pet hatched!",
			description = petDisplayName(pet),
			color = Tune.SecretColor,
			fields = {
				{ name = "Egg", value = tostring(HatchState.current or Opts.SelectedEgg), inline = true },
				{ name = "Total hatches", value = tostring(Stats.hatches), inline = true },
			},
			footer = { text = accountLabelText() .. "  •  BrN Hub v" .. BrN_Tap_Ver },
			timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ"),
		} },
	}
end

local function postWebhook(body)
	if HookState.busy then return false, "busy" end
	local url = Opts.WebhookURL
	if not isValidWebhookUrl(url) then return false, "invalid url" end
	local request = resolveHttpFn()
	if not request then return false, "no http on this executor" end
	HookState.busy = true
	local ok, response = pcall(request, {
		Url = url, Method = "POST",
		Headers = { ["Content-Type"] = "application/json" },
		Body = HttpSvc:JSONEncode(body),
	})
	HookState.busy = false
	if not ok or type(response) ~= "table" then return false, "request failed" end
	local status = tonumber(response.StatusCode) or 0
	if status == 429 then
		local wait = Tune.WebhookRetryFloor
		pcall(function()
			local data = HttpSvc:JSONDecode(response.Body)
			if type(data) == "table" and tonumber(data.retry_after) then
				wait = math.max(wait, tonumber(data.retry_after) or 0)
			end
		end)
		HookState.retryUntil = os.clock() + wait
		return false, "rate limited"
	end
	if status >= 200 and status < 300 then
		HookState.gapUntil = os.clock() + Tune.WebhookPostGap
		return true, "sent"
	end
	return false, "http " .. tostring(status)
end

local function canPostWebhook()
	local now = os.clock()
	return not HookState.busy and now >= HookState.retryUntil and now >= HookState.gapUntil
end

local function sendStatsWebhook(hatchRate, petRate)
	return postWebhook(buildStatsPayload(hatchRate, petRate))
end

local function sendSecretWebhook(pet)
	return postWebhook(buildSecretPayload(pet))
end

local function getOwnedPets()
	local data = getData()
	local pets = data and type(data.Pets) == "table" and data.Pets
	local owned = pets and type(pets.Owned) == "table" and pets.Owned or {}
	return owned, pets
end

local function countOwnedPets()
	local owned = getOwnedPets()
	local n = 0
	for _ in pairs(owned) do n += 1 end
	return n
end

local function getEquippedSet(pets)
	local set = {}
	local eq = pets and type(pets.Equipped) == "table" and pets.Equipped
	if type(eq) == "table" then
		for k, v in pairs(eq) do
			if type(v) == "string" then set[v] = true
			elseif type(k) == "string" then set[k] = true end
		end
	end
	return set
end

local function getStorageCap(pets)
	return tonumber(pets and pets.StorageLimit) or 150
end

local function isTrashPet(pet, id, equipped)
	if type(pet) ~= "table" then return false end
	if pet.Locked == true then return false end
	if equipped[id] then return false end
	local rarity = type(pet.Rarity) == "string" and pet.Rarity or ""
	if rarity:lower():find("secret", 1, true) then return false end
	if not Opts.DeleteRarity[rarity] then return false end
	if Opts.TrashKeepSpecial and type(pet.Tier) == "string" and pet.Tier ~= "Normal" then
		return false
	end
	return true
end

local function collectTrashPets()
	local owned, pets = getOwnedPets()
	local equipped = getEquippedSet(pets)
	local list = {}
	for id, pet in pairs(owned) do
		if isTrashPet(pet, id, equipped) then
			list[#list + 1] = { id = id, pet = pet }
		end
	end
	return list
end

local function deleteTrashPets(list)
	local remote = getRemote("PetService", "PetActionRequested")
	if not remote then return 0, "remote not found" end
	local before = countOwnedPets()
	local chunk = {}
	local sent = 0
	local batch = 0
	local function flush()
		if #chunk == 0 then return end
		batch += 1
		local ok = pcall(function()
			remote:FireServer({ Action = "Delete", PetIds = chunk, Batch = batch })
		end)
		if ok then sent += #chunk end
		chunk = {}
	end
	for _, entry in ipairs(list) do
		chunk[#chunk + 1] = entry.id
		if #chunk >= 400 then
			flush()
			task.wait(Tune.DeleteGap)
		end
	end
	flush()
	local after = countOwnedPets()
	local deadline = os.clock() + 4
	while os.clock() < deadline and (before - after) < sent do
		task.wait(0.2)
		after = countOwnedPets()
	end
	return math.max(0, before - after)
end

local function trashSummaryText()
	local on = {}
	for _, rarity in ipairs(getRarityList()) do
		if Opts.DeleteRarity[rarity] then on[#on + 1] = rarity end
	end
	return #on > 0 and table.concat(on, ", ") or "nothing selected"
end

local function goldenChanceTable()
	local cfg = getMod("Shared.Pets.MachineConfig")
	local list = cfg and type(cfg.Golden) == "table" and cfg.Golden.Chances
	return type(list) == "table" and list or nil
end

local function computeGoldenChance(data, count)
	local list = goldenChanceTable()
	local chance = list and tonumber(list[count])
	if not chance then return 0 end
	local mastery = getMod("Shared.Progression.MasteryFormula")
	if data and mastery and type(mastery.GetBonus) == "function" then
		local ok, bonus = pcall(mastery.GetBonus, data, "MachineGoldenChance")
		if ok and type(bonus) == "number" then
			chance += math.floor(bonus * 100 + 0.5)
		end
	end
	local enchant = getMod("Shared.Pets.EnchantFormula")
	if data and enchant and type(enchant.ApplyCraftChance) == "function" then
		local ok, result = pcall(enchant.ApplyCraftChance, data, chance)
		if ok and type(result) == "number" then chance = result end
	end
	return math.clamp(math.round(chance), 0, 100)
end

local function goldenNeededCount(threshold)
	local list = goldenChanceTable()
	if not list then return nil end
	local data = getData()
	for count = 1, #list do
		local chance = computeGoldenChance(data, count)
		if chance >= threshold then return count, chance end
	end
	return nil
end

local function isSpareForGolden(pet, id, equipped, teams)
	if type(pet) ~= "table" or pet.Tier ~= "Normal" then return false end
	if pet.Locked == true or pet.Equip == true or pet.Frozen ~= nil then return false end
	if equipped[id] or teams[id] then return false end
	if pet.Mutation ~= nil or pet.Enchant ~= nil or pet.Enchant2 ~= nil then return false end
	if pet.Signature ~= nil or pet.LeaderboardSerial ~= nil then return false end
	local rarity = type(pet.Rarity) == "string" and pet.Rarity or ""
	if rarity:match("^Secret") then return false end
	local lock = getMod("Shared.Pets.CraftLock")
	if lock and type(lock.IsLocked) == "function" then
		local ok, locked = pcall(lock.IsLocked, pet)
		if ok and locked then return false end
	end
	return true
end

local function planGoldenCraft(data, need)
	local pets = data and type(data.Pets) == "table" and data.Pets
	local owned = pets and type(pets.Owned) == "table" and pets.Owned
	if not owned then return nil end
	local equipped = getEquippedSet(pets)
	local teams = {}
	for _, list in pairs(type(data.PetTeams) == "table" and data.PetTeams or {}) do
		if type(list) == "table" then
			for _, id in pairs(list) do
				if type(id) == "string" then teams[id] = true end
			end
		end
	end
	local groups = {}
	for id, pet in pairs(owned) do
		if isSpareForGolden(pet, id, equipped, teams) then
			local key = tostring(pet.Name) .. "\0" .. tostring(pet.Rarity)
			local group = groups[key]
			if not group then
				group = { name = pet.Name, rarity = pet.Rarity, power = 0, pets = {} }
				groups[key] = group
			end
			group.pets[#group.pets + 1] = { id = id, pet = pet }
			group.power = math.max(group.power, tonumber(pet.Power) or 0)
		end
	end
	local best = nil
	for _, group in pairs(groups) do
		if #group.pets >= need and (not best or group.power > best.power) then
			best = group
		end
	end
	if not best then return nil end
	table.sort(best.pets, function(a, b)
		local wa = tonumber(a.pet.Weight) or 0
		local wb = tonumber(b.pet.Weight) or 0
		if wa ~= wb then return wa > wb end
		return tostring(a.id) < tostring(b.id)
	end)
	local ids = { best.pets[1].id }
	for i = #best.pets, 2, -1 do
		if #ids >= need then break end
		ids[#ids + 1] = best.pets[i].id
	end
	if #ids < need then return nil end
	return { ids = ids, name = best.name, rarity = best.rarity, count = need }
end

local function findGoldenMachinePos()
	local hrp = getHRP()
	if not hrp then return nil end
	local model = GoldenState.machine
	if model and model:IsDescendantOf(Wk) then
		local ok, pivot = pcall(model.GetPivot, model)
		if ok then
			local dist = (pivot.Position - hrp.Position).Magnitude
			if dist <= 500 then return pivot.Position, dist end
		end
	end
	local best, bestDist, bestModel = nil, math.huge, nil
	for _, d in ipairs(Wk:GetDescendants()) do
		if d:IsA("Model") and d.Name == "GoldenMachine" then
			local ok, pivot = pcall(d.GetPivot, d)
			if ok then
				local dist = (pivot.Position - hrp.Position).Magnitude
				if dist < bestDist then best, bestDist, bestModel = pivot.Position, dist, d end
			end
		end
	end
	if best then
		GoldenState.machine = bestModel
		GoldenState.pos = best
	end
	return best, bestDist
end

local function travelToGolden(force)
	local hrp = getHRP()
	if not hrp then return false, "no character" end
	local position, distance = findGoldenMachinePos()
	if not position then
		position = GoldenState.pos
		distance = nil
	end
	if not position then return false, "machine not found" end
	if distance and distance <= 10 and not force then return true end
	streamAround(position, 5)
	hrp = getHRP()
	if not hrp then return false, "no character" end
	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.CFrame = CFrame.new(position + Vector3.new(0, 3, 6))
	local deadline = os.clock() + Tune.StreamWait
	while Running and os.clock() < deadline do
		local current = getHRP()
		if current and (current.Position - position).Magnitude <= 12 then break end
		task.wait(0.1)
	end
	task.wait(0.5)
	GoldenState.force = false
	return true
end

local function warnGoldenOnce(text)
	if GoldenState.warn == text then return end
	GoldenState.warn = text
	pushNotice("Golden Machine", text, 6)
end

local function bindGoldenListener()
	if GoldenState.hooked then return end
	local remote = Remotes.GoldenResult
	if not remote then return end
	local ok, connection = pcall(function()
		return remote.OnClientEvent:Connect(function(payload)
			if type(payload) ~= "table" then return end
			if payload.Machine ~= "Golden" or payload.Action ~= "Craft" then return end
			local waiting = GoldenState.waiting
			if waiting then waiting.result = payload end
		end)
	end)
	if ok and connection then
		holdConn(connection)
		GoldenState.hooked = true
	end
end

local function craftGoldenBatch(ids)
	GoldenState.seq += 1
	local slot = { seq = GoldenState.seq, result = nil }
	GoldenState.waiting = slot
	GoldenState.busy = true
	local fired = fireSvc("MachineService", "MachineCraftRequested", { Action = "Craft", Machine = "Golden", PetIds = ids })
	if not fired then
		GoldenState.waiting = nil
		GoldenState.busy = false
		return nil
	end
	local deadline = os.clock() + 25
	while Running and not slot.result and os.clock() < deadline do task.wait(0.05) end
	if GoldenState.waiting == slot then GoldenState.waiting = nil end
	GoldenState.busy = false
	return slot.result
end

---------------------------------------------------------------- Rayfield UI Setup
pcall(setthreadidentity, 8)
Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

local Window = Rayfield:CreateWindow({
	Name = "BrN Hub | Tap Simulator",
	Icon = 0,
	LoadingTitle = "BrN Hub",
	LoadingSubtitle = "discord.gg/q7sQ33AHH2",
	Theme = "Default",
	DisableRayfieldPrompts = false,
	DisableBuildWarnings = false,
	ConfigurationSaving = {
		Enabled = true,
		FolderName = "BrNHub",
		FileName = "TapSimulator_v1"
	},
	Discord = {
		Enabled = true,
		Invite = "q7sQ33AHH2",
		RememberJoins = true
	},
	KeySystem = false
})

local pages = {}
for _, name in ipairs({ "Main", "Farm", "Trash", "Movement", "Teleport", "Webhook", "Server", "Settings" }) do
	pages[name] = Window:CreateTab(name, nil)
end

local function sec(page, title)
	local p = pages[page]
	if p and p.CreateSection then pcall(function() p:CreateSection(title) end) end
end

local function lbl(page, text)
	local p = pages[page]
	if not p or not p.CreateLabel then return nil end
	local ok, l = pcall(function() return p:CreateLabel(text) end)
	return ok and l or nil
end

local function tgl(page, name, flag, defVal, cb)
	local p = pages[page]
	pcall(function()
		p:CreateToggle({
			Name = name,
			CurrentValue = defVal == true,
			Flag = flag,
			Callback = function(v) if cb then cb(v) end end
		})
	end)
end

local function dd(page, name, options, defVal, flag, cb)
	local p = pages[page]
	pcall(function()
		p:CreateDropdown({
			Name = name,
			Options = options,
			CurrentOption = { defVal },
			MultipleOptions = false,
			Flag = flag,
			Callback = function(opt)
				local chosen = type(opt) == "table" and opt[1] or opt
				if cb then cb(chosen) end
			end
		})
	end)
end

local function sld(page, name, minV, maxV, defV, stepV, flag, cb)
	local p = pages[page]
	pcall(function()
		p:CreateSlider({
			Name = name,
			Range = { minV, maxV },
			Increment = stepV or 1,
			Suffix = "",
			CurrentValue = defV,
			Flag = flag,
			Callback = function(v) if cb then cb(v) end end
		})
	end)
end

local function btn(page, name, cb)
	local p = pages[page]
	pcall(function()
		p:CreateButton({
			Name = name,
			Callback = function() task.spawn(cb) end
		})
	end)
end

local function inp(page, name, placeholder, defVal, flag, cb)
	local p = pages[page]
	if not p or not p.CreateInput then return end
	pcall(function()
		p:CreateInput({
			Name = name,
			CurrentValue = defVal or "",
			PlaceholderText = placeholder or "",
			RemoveTextAfterFocusLost = false,
			Flag = flag,
			Callback = function(v) if cb then cb(v) end end
		})
	end)
end

-- Main Tab
sec("Main", "BrN Hub Information")
lbl("Main", "BrN Hub | Tap Simulator (v" .. BrN_Tap_Ver .. ") - discord.gg/q7sQ33AHH2")
lbl("Main", "Runs locally on your executor with full module auto-detection.")
btn("Main", "Copy Discord Invite", function()
	local url = "https://discord.gg/q7sQ33AHH2"
	if setclipboard then
		setclipboard(url)
		pushNotice("Discord", "Invite link copied to clipboard!", 3)
	else
		pushNotice("Discord", "Link: " .. url, 8)
	end
end)

-- Farm Tab (reordered: Eggs & Golden first, then Tapping & Progress)
sec("Farm", "Eggs & Golden Machine")
tgl("Farm", "Auto Hatch", "BrN_Tap_AutoHatch", Opts.AutoHatch, function(v)
	Opts.AutoHatch = v
	if not v then stopHatchSession() end
end)
dd("Farm", "Egg Mode", { "Best egg I can afford", "Chosen egg" }, "Best egg I can afford", "BrN_Tap_HatchMode", function(v)
	Opts.HatchMode = v
	HatchState.current = nil
	HatchState.failCount = 0
end)
local eggDropdownObj
pcall(function()
	eggDropdownObj = pages.Farm:CreateDropdown({
		Name = "Select Egg",
		Options = { "Basic" },
		CurrentOption = { "Basic" },
		MultipleOptions = false,
		Flag = "BrN_Tap_Egg",
		Callback = function(opt)
			Opts.SelectedEgg = type(opt) == "table" and opt[1] or opt
		end
	})
end)
tgl("Farm", "Teleport to Egg", "BrN_Tap_HatchTeleport", Opts.HatchTeleport, function(v)
	Opts.HatchTeleport = v
end)
sld("Farm", "Auto Delete Above", 0, 50, Opts.DeleteAbove, 0.5, "BrN_Tap_DeleteAbove", function(v)
	Opts.DeleteAbove = v
	DelCache = {}
end)
tgl("Farm", "Auto Golden Machine", "BrN_Tap_GoldenAuto", Opts.GoldenAuto, function(v)
	Opts.GoldenAuto = v
	GoldenState.warn = nil
	if not v then GoldenState.waiting = nil end
end)
sld("Farm", "Golden Min Chance", 10, 100, Opts.GoldenMinChance, 5, "BrN_Tap_GoldenMinChance", function(v)
	Opts.GoldenMinChance = v
end)
tgl("Farm", "Teleport to Golden Machine", "BrN_Tap_GoldenTeleport", Opts.GoldenTeleport, function(v)
	Opts.GoldenTeleport = v
end)

sec("Farm", "Tapping & Progress")
tgl("Farm", "Auto Tap", "BrN_Tap_AutoTap", Opts.AutoTap, function(v)
	Opts.AutoTap = v
end)
sld("Farm", "Tap Delay", 0.11, 0.5, Opts.TapDelay, 0.01, "BrN_Tap_Delay", function(v)
	Opts.TapDelay = v
end)
tgl("Farm", "Auto Rebirth", "BrN_Tap_AutoRebirth", Opts.AutoRebirth, function(v)
	Opts.AutoRebirth = v
end)
tgl("Farm", "Equip Best Pets", "BrN_Tap_AutoEquip", Opts.AutoEquip, function(v)
	Opts.AutoEquip = v
end)

-- Trash Tab
sec("Trash", "Delete by Rarity")
for _, rarity in ipairs(getRarityList()) do
	tgl("Trash", "Delete " .. rarity, "BrN_Tap_DelRarity_" .. rarity, Opts.DeleteRarity[rarity] == true, function(v)
		Opts.DeleteRarity[rarity] = v
		TrashConfirm = 0
	end)
end
tgl("Trash", "Keep Golden / Diamond / Rainbow / Mutated", "BrN_Tap_TrashKeepSpecial", Opts.TrashKeepSpecial, function(v)
	Opts.TrashKeepSpecial = v
	TrashConfirm = 0
end)
btn("Trash", "Preview Trash", function()
	local list = collectTrashPets()
	local _, pets = getOwnedPets()
	pushNotice("Preview", string.format("%d pets (%s) match. Storage %d/%d.",
		#list, trashSummaryText(), countOwnedPets(), getStorageCap(pets)), 6)
end)
btn("Trash", "Delete Trash (Click Twice)", function()
	local now = os.clock()
	if TrashConfirm > 0 and now - TrashConfirm <= 6 then
		TrashConfirm = 0
		local list = collectTrashPets()
		if #list == 0 then
			pushNotice("Delete", "Nothing matches the enabled rarities.", 4)
			return
		end
		local deleted = deleteTrashPets(list)
		local _, pets = getOwnedPets()
		pushNotice("Delete", string.format("Deleted %d. Storage %d/%d.",
			deleted, countOwnedPets(), getStorageCap(pets)), 5)
	else
		local list = collectTrashPets()
		if #list == 0 then
			pushNotice("Delete", "Nothing matches the enabled rarities.", 4)
			TrashConfirm = 0
			return
		end
		TrashConfirm = now
		pushNotice("Confirm", string.format("Click Delete again within 6s to remove %d pets (%s).",
			#list, trashSummaryText()), 6)
	end
end)

sec("Trash", "Automatic Storage Clean")
tgl("Trash", "Auto Delete When Storage Full", "BrN_Tap_TrashAuto", Opts.TrashAuto, function(v)
	Opts.TrashAuto = v
end)
sld("Trash", "Storage Threshold", 50, 150, Opts.TrashThreshold, 5, "BrN_Tap_TrashThreshold", function(v)
	Opts.TrashThreshold = v
end)

-- Movement Tab
sec("Movement", "Character & Flight")
sld("Movement", "Walk Speed", 16, 200, Opts.WalkSpeed, 1, "BrN_Tap_WalkSpeed", function(v)
	Opts.WalkSpeed = v
	local hum = getHum()
	if hum then hum.WalkSpeed = v end
end)
sld("Movement", "Jump Power", 50, 300, Opts.JumpPower, 5, "BrN_Tap_JumpPower", function(v)
	Opts.JumpPower = v
	local hum = getHum()
	if hum then hum.UseJumpPower = true; hum.JumpPower = v end
end)
tgl("Movement", "Infinite Jump", "BrN_Tap_InfJump", Opts.InfJump, function(v)
	Opts.InfJump = v
end)
tgl("Movement", "Noclip", "BrN_Tap_Noclip", Opts.Noclip, function(v)
	Opts.Noclip = v
	if not v then clearNoclip() end
end)
tgl("Movement", "Fly", "BrN_Tap_Fly", Opts.Fly, function(v)
	Opts.Fly = v
	if not v then stopFlight() end
end)
sld("Movement", "Fly Speed", 20, 200, Opts.FlySpeed, 10, "BrN_Tap_FlySpeed", function(v)
	Opts.FlySpeed = v
end)

-- Teleport Tab
sec("Teleport", "Locations")
btn("Teleport", "Teleport to Selected Egg", function()
	local egg = Opts.SelectedEgg
	if not egg or not Eggs[egg] then
		pushNotice("Teleport", "Pick an egg in Select Egg first.", 3)
		return
	end
	local ok, why = travelToEgg(egg)
	if ok then
		pushNotice("Teleport", "Arrived at the " .. egg .. " egg.", 3)
	else
		pushNotice("Teleport", "Could not reach " .. egg .. ": " .. tostring(why), 5)
	end
end)
btn("Teleport", "Teleport to Golden Machine", function()
	local ok, why = travelToGolden()
	if ok then
		pushNotice("Teleport", "Arrived at the Golden Machine.", 3)
	else
		pushNotice("Teleport", "Could not reach the machine: " .. tostring(why), 4)
	end
end)

-- Webhook Tab
sec("Webhook", "Discord Webhook")
lbl("Webhook", "Posts Hatches/min, Pets/min, totals, uptime and Secret hatches.")
inp("Webhook", "Webhook URL", "https://discord.com/api/webhooks/...", Opts.WebhookURL, "BrN_Tap_WebhookURL", function(v)
	Opts.WebhookURL = type(v) == "string" and v or ""
end)
inp("Webhook", "Account Label", "alt 1", Opts.WebhookLabel, "BrN_Tap_WebhookLabel", function(v)
	Opts.WebhookLabel = type(v) == "string" and v or ""
end)
tgl("Webhook", "Enable Stats Report", "BrN_Tap_WebhookEnabled", Opts.WebhookEnabled, function(v)
	if v and not isValidWebhookUrl(Opts.WebhookURL) then
		Opts.WebhookEnabled = false
		pushNotice("Webhook", "Paste a valid Discord webhook URL first.", 4)
		return
	end
	if v and not resolveHttpFn() then
		Opts.WebhookEnabled = false
		pushNotice("Webhook", "This executor has no HTTP request support.", 4)
		return
	end
	Opts.WebhookEnabled = v
	if v then HookState.nextSend = os.clock() + Tune.WebhookFirstDelay end
end)
sld("Webhook", "Post Interval", Tune.WebhookMinInterval, Tune.WebhookMaxInterval, Opts.WebhookInterval, 10, "BrN_Tap_WebhookInterval", function(v)
	Opts.WebhookInterval = v
end)
tgl("Webhook", "Announce Secret Pets", "BrN_Tap_SecretAnnounce", Opts.SecretAnnounce, function(v)
	Opts.SecretAnnounce = v
	if v then
		SecretState.known = collectSecrets(getData() or {})
		SecretState.queue = {}
	else
		SecretState.queue = {}
	end
end)
btn("Webhook", "Send Test Message", function()
	local ok, reason = sendStatsWebhook(rollingMinuteRate(Stats.recentHatch), rollingMinuteRate(Stats.recentPets))
	if ok then
		pushNotice("Webhook", "Test message sent.", 3)
	else
		pushNotice("Webhook", "Failed: " .. tostring(reason), 4)
	end
end)

-- Server Tab
sec("Server", "Server Controls")
btn("Server", "Rejoin Server", function()
	pushNotice("Server", "Reconnecting to current server...", 2)
	task.wait(0.5)
	local ok = pcall(function()
		TpSvc:TeleportToPlaceInstance(game.PlaceId, game.JobId, Me)
	end)
	if not ok then pushNotice("Server", "Rejoin failed on this executor.", 3) end
end)
btn("Server", "Join Another Server", function()
	local ok = pcall(function() TpSvc:Teleport(game.PlaceId, Me) end)
	if not ok then pushNotice("Server", "Teleport failed on this executor.", 3) end
end)

-- Settings Tab
sec("Settings", "Utility & Hub")
tgl("Settings", "Anti-AFK", "BrN_Tap_AntiAFK", Opts.AntiAFK, function(v)
	Opts.AntiAFK = v
end)
btn("Settings", "Refresh Game Remotes", function()
	TapApi = nil
	DataCtl = nil
	Mods = {}
	RemoteCache = {}
	HookState.hooked = false
	DelCache = {}
	resolveTapApi()
	findRemotes()
	loadTuneConfig()
	local eggsOk = loadEggsData()
	loadSpotsData()
	bindHatchListener()
	local choices = listEggChoices()
	if #choices > 0 and eggDropdownObj and eggDropdownObj.Refresh then
		pcall(function() eggDropdownObj:Refresh(choices, true) end)
	end
	if eggsOk and getData() then
		pushNotice("System", "Controller and remotes refreshed.", 2)
	else
		pushNotice("System", "Some modules were not found yet.", 3)
	end
end)
btn("Settings", "Unload Hub", function()
	Running = false
	Opts.AutoTap = false
	Opts.AutoHatch = false
	Opts.AutoRebirth = false
	Opts.AutoEquip = false
	Opts.Fly = false
	Opts.Noclip = false
	Opts.InfJump = false
	Opts.AntiAFK = false
	Opts.WebhookEnabled = false
	Opts.SecretAnnounce = false
	Opts.TrashAuto = false
	Opts.GoldenAuto = false
	GoldenState.waiting = nil
	GoldenState.busy = false
	stopHatchSession()
	stopFlight()
	clearNoclip()
	local hum = getHum()
	if hum then
		hum.WalkSpeed = 16
		hum.UseJumpPower = true
		hum.JumpPower = 50
		hum.PlatformStand = false
	end
	for _, c in ipairs(LifeConns) do pcall(function() c:Disconnect() end) end
	LifeConns = {}
	rootEnv.BrN_TAP_UNLOAD = nil
	pushNotice("BrN Hub | Tap Simulator", "Unloaded.", 3)
	task.delay(0.4, function()
		if Rayfield and Rayfield.Destroy then
			pcall(function() Rayfield:Destroy() end)
		end
	end)
end)

---------------------------------------------------------------- Runtime Loops
local afkTracker = { pulses = 0, lastPulse = 0 }

local function fireAfkPulse()
	if not Opts.AntiAFK then return end
	afkTracker.pulses += 1
	afkTracker.lastPulse = os.clock()
	pcall(function()
		VirtUser:CaptureController()
		VirtUser:ClickButton2(Vector2.new(0, 0))
	end)
end

holdConn(Me.Idled:Connect(fireAfkPulse))

task.spawn(function()
	while Running do
		if Opts.AntiAFK and os.clock() - afkTracker.lastPulse >= Tune.AFKInterval then
			fireAfkPulse()
		end
		task.wait(1)
	end
end)

holdConn(InputSvc.JumpRequest:Connect(function()
	if Opts.InfJump then
		local hum = getHum()
		if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
	end
end))

holdConn(Me.CharacterAdded:Connect(function(char)
	char:WaitForChild("HumanoidRootPart", 10)
	stopFlight()
	NoclipParts = {}
	task.wait(0.3)
	applyMovementStats()
end))

holdConn(RunLoop.Stepped:Connect(function()
	if not Opts.Noclip then return end
	local char = Me.Character
	if not char then return end
	for _, part in ipairs(char:GetDescendants()) do
		if part:IsA("BasePart") and part.CanCollide then
			NoclipParts[part] = true
			part.CanCollide = false
		end
	end
end))

loadTuneConfig()
loadEggsData()
loadSpotsData()
findRemotes()

task.spawn(function()
	while Running and not getData() do task.wait(1) end
	if not Running then return end
	SecretState.known = collectSecrets(getData() or {})
	local choices = listEggChoices()
	if #choices > 0 and eggDropdownObj and eggDropdownObj.Refresh then
		pcall(function() eggDropdownObj:Refresh(choices, true) end)
	end
end)

task.spawn(function()
	while Running and not findRemotes() do task.wait(1) end
	if not Running then return end
	bindHatchListener()
	bindGoldenListener()
end)

task.spawn(function()
	while Running and not resolveTapApi() do task.wait(2) end
end)

task.spawn(function()
	local eggSig
	while Running do
		task.wait(5)
		local choices = listEggChoices()
		local joined = table.concat(choices, "\0")
		if joined ~= eggSig and #choices > 0 then
			eggSig = joined
			if eggDropdownObj and eggDropdownObj.Refresh then
				pcall(function() eggDropdownObj:Refresh(choices, true) end)
			end
		end
	end
end)

task.spawn(function()
	while Running do
		if Opts.AutoTap then
			if TapApi then
				pcall(function() TapApi:Tap() end)
			elseif Remotes.Tap then
				TapSeq += 1
				rootEnv.BrN_TAP_SEQUENCE = TapSeq
				pcall(function()
					Remotes.Tap:FireServer({ Auto = false, ClientSequence = TapSeq, Source = "button" })
				end)
			end
			task.wait(math.max(Opts.TapDelay, MinTapGap * 1.04))
		else
			task.wait(Tune.IdleGap)
		end
	end
end)

task.spawn(function()
	while Running do
		if not Opts.AutoHatch then
			stopHatchSession()
			HatchState.busy = false
			HatchState.note = "Auto hatch is off."
			task.wait(Tune.IdleGap)
		elseif Opts.GoldenAuto and GoldenState.want then
			HatchState.busy = false
			HatchState.note = "Pausing for the Golden Machine."
			task.wait(0.15)
		else
			HatchState.busy = true
			local data = getData()
			if not data then
				HatchState.note = "Waiting for your data..."
				task.wait(0.5)
			else
				local egg = pickHatchEgg(data)
				if not egg then
					HatchState.note = "No egg you can afford right now."
					task.wait(1)
				else
					if egg ~= HatchState.current then
						HatchState.current = egg
						HatchState.tooFar = 0
						HatchState.failCount = 0
					end
					local count = hatchRollCount(data, egg)
					if not count then
						HatchState.note = "Not enough " .. getCoinName(getEggWorld(egg)) .. " for the " .. egg .. " egg."
						task.wait(0.5)
					else
						if Opts.HatchTeleport and (not nearEggSpot(egg) or getWorldKey(data) ~= getEggWorld(egg)) then
							local ok, why = travelToEgg(egg)
							if not ok then
								HatchState.failCount += 1
								HatchState.note = "Could not reach " .. egg .. ": " .. tostring(why)
								if HatchState.failCount >= 3 then
									HatchState.refused[egg] = os.clock() + 60
									HatchState.failCount = 0
									HatchState.current = nil
								end
								task.wait(1)
								HatchState.busy = false
								continue
							end
							HatchState.failCount = 0
						end
						syncAutoDelete(egg)
						local result = sendHatchBatch(egg, count)
						if not result then
							HatchState.note = "The server did not answer; retrying."
							task.wait(0.5)
						elseif result.Success then
							HatchState.tooFar = 0
						elseif result.Error == "RateLimited" then
							task.wait(0.4)
						elseif result.Error == "Cancelled" then
							task.wait(0.1)
						elseif result.Error == "NeedsHatch8" then
							HatchState.noOctoUntil = os.clock() + 60
							HatchState.note = "x8 hatch refused; using x3."
							task.wait(0.3)
						elseif result.Error == "TooFar" then
							HatchState.tooFar += 1
							if HatchState.tooFar >= 3 or not Opts.HatchTeleport then
								HatchState.note = "Too far from the " .. egg .. " egg. Stand next to it."
								task.wait(2)
							else
								travelToEgg(egg)
							end
						elseif result.Error == "StorageFull" then
							HatchState.note = "Storage full. Auto delete or the Trash tab frees space."
							task.wait(2)
						elseif result.Error == "NotEnoughCoins" then
							HatchState.refused[egg] = os.clock() + 5
							task.wait(0.25)
						elseif result.Error == "IslandLocked" then
							HatchState.refused[egg] = os.clock() + 60
							HatchState.note = egg .. " is on an island you have not unlocked."
						else
							HatchState.note = "Hatch refused: " .. tostring(result.Error or result.Reason or "unknown")
							task.wait(1)
						end
					end
				end
			end
			HatchState.busy = false
		end
	end
end)

task.spawn(function()
	while Running do
		if Opts.AutoRebirth then
			local data = getData()
			if data and os.clock() - RebirthState.last >= Tune.RebirthGap then
				triggerRebirth(data)
			end
			task.wait(0.25)
		else
			task.wait(Tune.IdleGap)
		end
	end
end)

task.spawn(function()
	while Running do
		if Opts.AutoEquip and Remotes.Equip then
			pcall(function() Remotes.Equip:FireServer({ Action = "EquipBest", Mode = "Clicks" }) end)
			task.wait(Tune.EquipGap)
		else
			task.wait(Tune.IdleGap)
		end
	end
end)

task.spawn(function()
	while Running do
		if not Opts.GoldenAuto then
			GoldenState.want = false
			GoldenState.note = "Auto Golden Machine is off."
			task.wait(Tune.IdleGap)
		elseif GoldenState.busy then
			task.wait(0.1)
		elseif os.clock() < GoldenState.failUntil then
			task.wait(0.3)
		else
			local data = getData()
			if not data then
				GoldenState.note = "Waiting for your data..."
				task.wait(0.5)
			else
				local need, chance = goldenNeededCount(Opts.GoldenMinChance)
				if not need then
					GoldenState.want = false
					GoldenState.note = "No copy count reaches the minimum chance."
					warnGoldenOnce("No copy count reaches the minimum chance.")
					task.wait(1)
				else
					local plan = planGoldenCraft(data, need)
					if not plan then
						GoldenState.want = false
						GoldenState.note = string.format("No pet with %d spare copies.", need)
						warnGoldenOnce(string.format("Waiting for %d spare copies of one pet.", need))
						task.wait(1)
					else
						GoldenState.warn = nil
						GoldenState.want = true
						if Opts.AutoHatch then
							local holdUntil = os.clock() + 8
							while Running and HatchState.busy and os.clock() < holdUntil do
								task.wait(0.05)
							end
							if HatchState.busy then
								GoldenState.want = false
								GoldenState.note = "Waiting for Auto Hatch to finish its batch."
								task.wait(0.2)
								continue
							end
						end
						if Opts.GoldenTeleport then
							local ok, why = travelToGolden(GoldenState.force)
							if not ok then
								GoldenState.want = false
								GoldenState.note = "Could not reach the Golden Machine: " .. tostring(why)
								GoldenState.failUntil = os.clock() + 3
								task.wait(0.5)
								continue
							end
							data = getData()
							plan = data and planGoldenCraft(data, need) or nil
							if not plan then
								GoldenState.want = false
								GoldenState.note = "The spare pets changed while teleporting; retrying."
								task.wait(0.4)
								continue
							end
						end
						GoldenState.note = string.format("Crafting %s x%d at %d%%.", tostring(plan.name), plan.count, chance)
						local result = craftGoldenBatch(plan.ids)
						GoldenState.want = false
						if not result then
							GoldenState.note = "The server did not answer; retrying."
							task.wait(0.4)
						elseif result.Success ~= true then
							local reason = tostring(result.Reason or "unknown")
							GoldenState.note = "Golden Machine refused: " .. reason
							if string.find(string.lower(reason), "near", 1, true) then
								GoldenState.force = true
							end
							GoldenState.failUntil = os.clock() + 4
							task.wait(0.4)
						elseif result.Crafted == true then
							local pet = type(result.Pet) == "table" and result.Pet or {}
							GoldenState.note = string.format("Crafted %s at %d%%.", petDisplayName(pet), tonumber(result.Chance) or chance)
							pushNotice("Golden Machine", string.format("Crafted %s!", petDisplayName(pet)), 5)
							task.wait(0.6)
						else
							GoldenState.note = string.format("Craft failed; %d pets were consumed.", plan.count)
							pushNotice("Golden Machine", "The roll failed and the pets were consumed.", 5)
							task.wait(0.6)
						end
					end
				end
			end
		end
	end
end)

task.spawn(function()
	while Running do
		task.wait(3)
		if Opts.TrashAuto and countOwnedPets() >= Opts.TrashThreshold then
			local list = collectTrashPets()
			if #list > 0 then
				local deleted = deleteTrashPets(list)
				if deleted > 0 then
					local _, pets = getOwnedPets()
					pushNotice("Auto Trash", string.format("Freed %d slots. Storage %d/%d.",
						deleted, countOwnedPets(), getStorageCap(pets)), 4)
				end
			end
		end
	end
end)

task.spawn(function()
	while Running do
		task.wait(1)
		if not HookState.hooked then bindHatchListener() end
		if Opts.WebhookEnabled and canPostWebhook() then
			local now = os.clock()
			if now >= HookState.nextSend then
				local ok = sendStatsWebhook(rollingMinuteRate(Stats.recentHatch), rollingMinuteRate(Stats.recentPets))
				if ok then
					HookState.nextSend = os.clock() + Opts.WebhookInterval + math.random() * Tune.WebhookJitter
				else
					HookState.nextSend = os.clock() + math.max(Tune.WebhookRetryFloor, HookState.retryUntil - os.clock())
				end
			end
		end
	end
end)

task.spawn(function()
	while Running do
		if Opts.SecretAnnounce and #SecretState.queue > 0 then
			if canPostWebhook() and isValidWebhookUrl(Opts.WebhookURL) then
				local pet = table.remove(SecretState.queue, 1)
				local ok = sendSecretWebhook(pet)
				if not ok then
					table.insert(SecretState.queue, 1, pet)
					task.wait(2)
				end
			else
				task.wait(0.4)
			end
		else
			if not Opts.SecretAnnounce and #SecretState.queue > 0 then
				SecretState.queue = {}
			end
			task.wait(0.5)
		end
	end
end)

task.spawn(function()
	while Running do
		RunLoop.Heartbeat:Wait()
		if Opts.Fly then
			local hrp = getHRP()
			local hum = getHum()
			if hrp and hum then
				if FlyRig.hrp ~= hrp then stopFlight() end
				if not FlyRig.bv then
					hum.PlatformStand = true
					local bv = Instance.new("BodyVelocity")
					bv.MaxForce = Vector3.new(1e5, 1e5, 1e5)
					bv.Velocity = Vector3.zero
					bv.Parent = hrp
					local bg = Instance.new("BodyGyro")
					bg.MaxTorque = Vector3.new(1e5, 1e5, 1e5)
					bg.P = 1000
					bg.Parent = hrp
					FlyRig.bv, FlyRig.bg, FlyRig.hrp = bv, bg, hrp
				end
				local cam = Wk.CurrentCamera
				local move = Vector3.zero
				if InputSvc:IsKeyDown(Enum.KeyCode.W) then move += cam.CFrame.LookVector end
				if InputSvc:IsKeyDown(Enum.KeyCode.S) then move -= cam.CFrame.LookVector end
				if InputSvc:IsKeyDown(Enum.KeyCode.A) then move -= cam.CFrame.RightVector end
				if InputSvc:IsKeyDown(Enum.KeyCode.D) then move += cam.CFrame.RightVector end
				if InputSvc:IsKeyDown(Enum.KeyCode.Space) then move += Vector3.yAxis end
				if InputSvc:IsKeyDown(Enum.KeyCode.LeftShift) then move -= Vector3.yAxis end
				FlyRig.bv.Velocity = move.Magnitude > 0 and move.Unit * Opts.FlySpeed or Vector3.zero
				FlyRig.bg.CFrame = cam.CFrame
			end
		elseif FlyRig.bv then
			stopFlight()
		end
	end
end)

rootEnv.BrN_TAP_UNLOAD = function()
	Running = false
	for _, c in ipairs(LifeConns) do pcall(function() c:Disconnect() end) end
	LifeConns = {}
end

pushNotice("BrN Hub | Tap Simulator", "Loaded v" .. BrN_Tap_Ver .. " | discord.gg/q7sQ33AHH2", 4)
