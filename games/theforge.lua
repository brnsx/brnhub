-- BrN Hub — The Forge
local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Window = Rayfield:CreateWindow({
	Name = "BrN Hub",
	Icon = 0,
	LoadingTitle = "BrN Hub",
	LoadingSubtitle = "The Forge",
	Theme = "Default",
	DisableRayfieldPrompts = false,
	DisableBuildWarnings = false,
	ConfigurationSaving = {
		Enabled = true,
		FolderName = "BrNHub_TheForge",
		FileName = "Config"
	}
})

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local LocalPlayer = Players.LocalPlayer

local okG, g = pcall(function() return getgenv() end)
local genv = (okG and g) or _G

local BOOT_GUARD_WINDOW = 5
do
	local placeId = tostring(game.PlaceId)
	local now = os.clock()
	local guard = genv.__brnForgeBootGuard
	local forced = genv.__brnForgeForceBoot == true
	genv.__brnForgeForceBoot = nil

	if not forced and type(guard) == "table" and guard.place == placeId
		and type(guard.at) == "number" and (now - guard.at) < BOOT_GUARD_WINDOW then
		warn("[BrN Hub] Duplicate boot detected for place " .. placeId .. ". Cancelled.")
		return
	end
	genv.__brnForgeBootGuard = { place = placeId, at = now }
end

pcall(function()
	if genv.__BrNForgeUnload then genv.__BrNForgeUnload() end
end)

local cfg = {
	scanRadius = 200,
	tier = 4,
	dodge = false,
	dodgeHp = 25,
	dodgeDist = 40,
	antiFall = true,
	fallLimit = 100,
	fallLift = 50,
	glide = true,
	glideHeight = 10,
	glideSpeed = 35,
	engageRange = 14,
	faceDown = true,
	autoWeapon = true,
	autoResume = true,
	raidPlaceId = "84980181568016",
	rejoinOnTeleport = true,
	autoSwing = true,
	swingDelay = 0.35,
	raid = false,
	raidTier = 1,
	raidRetry = false,
	autoRaid = false,
	targetTiket = 7,
	tiketIsland = nil,
	tiketUsed = 0,
	tiketAt = 0,
	retryDelay = 8,
	retryWindow = 25,
	sellEnabled = false,
	sellCategory = 1,
	sellRune = "",
	sellRunes = {},
}

local TIERS = {"Tier 1", "Tier 2", "Tier 3", "Tier 4"}
local RAID_TIERS = {}
for i = 1, 15 do RAID_TIERS[i] = "Tier " .. i end

local SELL_CATEGORIES = {"Rune Stone"}

local statusLabels = {}
local function updateStatus(key, val)
	if statusLabels[key] then
		pcall(function() statusLabels[key]:Set(key .. ": " .. tostring(val)) end)
	end
end

local function logForge(msg)
	local line = os.date("%H:%M:%S", os.time()) .. "  " .. tostring(msg)
	print("[BrN Hub - Forge] " .. line)
	updateStatus("Log", line)
end

local function notify(msg, dur)
	Rayfield:Notify({
		Title = "BrN Hub — The Forge",
		Content = tostring(msg),
		Duration = dur or 3,
		Image = 0
	})
end

-- ============================================================
-- PERSISTENCE & TELEPORT QUEUE
-- ============================================================
local persist = {
	url = "https://raw.githubusercontent.com/ceguq/the_forge_v1/main/the_forge_v1.lua",
	file = "brn_forge_state.txt",
	session = tostring(os.time()) .. "-" .. tostring(math.random(100000, 999999)),
}

function persist.available()
	local w = genv.writefile or _G.writefile
	local r = genv.readfile or _G.readfile
	return type(w) == "function" and type(r) == "function"
end

function persist.save(mode)
	if not persist.available() then return false end
	local w = genv.writefile or _G.writefile
	local body = table.concat({
		"mode=" .. tostring(mode or "off"),
		"session=" .. tostring(persist.session),
		"tier=" .. tostring(cfg.tier or 4),
		"raidTier=" .. tostring(cfg.raidTier or 1),
		"autoRaid=" .. tostring(cfg.autoRaid and "true" or "false"),
		"targetTiket=" .. tostring(cfg.targetTiket or 7),
		"tiketIsland=" .. tostring(cfg.tiketIsland or ""),
		"tiketUsed=" .. tostring(cfg.tiketUsed or 0),
		"tiketAt=" .. tostring(cfg.tiketAt or 0),
		"raidRetry=" .. tostring(cfg.raidRetry and "true" or "false"),
		"retryDelay=" .. tostring(cfg.retryDelay or 8),
		"rejoinOnTeleport=" .. tostring(cfg.rejoinOnTeleport and "true" or "false"),
		"height=" .. tostring(cfg.glideHeight or 10),
		"speed=" .. tostring(cfg.glideSpeed or 35),
		"scan=" .. tostring(cfg.scanRadius or 200),
		"place=" .. tostring(game.PlaceId),
		"time=" .. tostring(os.time()),
	}, "\n")
	local ok = pcall(w, persist.file, body)
	return ok
end

function persist.read()
	if not persist.available() then return nil end
	local r = genv.readfile or _G.readfile
	local ok, data = pcall(r, persist.file)
	if not ok or type(data) ~= "string" then return nil end
	local out = {}
	for key, value in string.gmatch(data, "([%w_]+)=([^\n]*)") do
		out[key] = value
	end
	return out
end

function persist.clear()
	local d = genv.delfile or _G.delfile
	if type(d) == "function" then pcall(d, persist.file) end
end

function persist.restoreSettings(st)
	if not st then return end
	if tonumber(st.tier) then cfg.tier = tonumber(st.tier) end
	if tonumber(st.raidTier) then cfg.raidTier = tonumber(st.raidTier) end
	if st.autoRaid == "true" then cfg.autoRaid = true end
	if st.autoRaid == "false" then cfg.autoRaid = false end
	if tonumber(st.targetTiket) then cfg.targetTiket = tonumber(st.targetTiket) end
	if tonumber(st.tiketIsland) then cfg.tiketIsland = tonumber(st.tiketIsland) end
	if tonumber(st.tiketUsed) then cfg.tiketUsed = tonumber(st.tiketUsed) end
	if tonumber(st.tiketAt) then cfg.tiketAt = tonumber(st.tiketAt) end
	if tonumber(st.height) then cfg.glideHeight = tonumber(st.height) end
	if tonumber(st.speed) then cfg.glideSpeed = tonumber(st.speed) end
	if tonumber(st.scan) then cfg.scanRadius = tonumber(st.scan) end
	if st.raidRetry == "true" then cfg.raidRetry = true end
	if tonumber(st.retryDelay) then cfg.retryDelay = tonumber(st.retryDelay) end
	if st.rejoinOnTeleport == "false" then cfg.rejoinOnTeleport = false end
end

function persist.queueRejoin(force)
	if not cfg.rejoinOnTeleport or persist.url == "" then return false end
	local placeId = tostring(game.PlaceId)
	genv.__brnForgeQueued = genv.__brnForgeQueued or {}
	if genv.__brnForgeQueued[placeId] and not force then return false end
	local fn = genv.queue_on_teleport or _G.queue_on_teleport
		or genv.queueonteleport or _G.queueonteleport
	if type(fn) ~= "function" then return false end
	local payload = string.format("pcall(function() loadstring(game:HttpGet(%q))() end)", persist.url)
	local ok = pcall(fn, payload)
	if ok then genv.__brnForgeQueued[placeId] = os.clock() end
	return ok
end

pcall(function()
	local saved = persist.read()
	if saved then persist.restoreSettings(saved) end
end)

-- ============================================================
-- ARENA & COMBAT ENGINE (ASURA)
-- ============================================================
local RUNNING = false
local engineToken = 0
local lastSwingAt = 0
local BOSS_PATTERN = "asura"
local BOSS_MIN_HEALTH = 5000
local BOSS_MAX_HEALTH = 1e9
local SPAWN_TIMEOUT = 20
local RETURN_TIMEOUT = 20
local PORTAL_POS = Vector3.new(90.762, 128.2, 226.069)
local RETURN_MAX_DISTANCE = 600
local PORTAL_TOLERANCE = 50

local phaseName = "WAIT_SPAWN"
local kills = 0
local spawnWaitStart = 0
local respawnStart = 0
local phase1Max = nil
local arenaPos = nil
local trackedBoss = nil

local glideAlign, glideOri, glideAttach = nil, nil, nil
local glideYaw = 0

local function setPhase(p)
	phaseName = p
	updateStatus("State", p)
end

local function setStatus(s)
	updateStatus("Status", s)
end

local function getRoot()
	local char = LocalPlayer and LocalPlayer.Character
	return char and char:FindFirstChild("HumanoidRootPart")
end

local function getHumanoid()
	local char = LocalPlayer and LocalPlayer.Character
	return char and char:FindFirstChildOfClass("Humanoid")
end

local function fmtHealth(v)
	if v == math.huge then return "inf" end
	if v ~= v then return "nan" end
	return tostring(math.floor(v))
end

local function bossPart(boss)
	if not boss then return nil end
	return boss:FindFirstChild("HumanoidRootPart") or boss:FindFirstChild("Head")
end

local function bossHum(boss)
	if not boss then return nil end
	return boss:FindFirstChildOfClass("Humanoid")
end

local function findBoss(rootPos, radius)
	local best, bestDist = nil, radius
	for _, obj in ipairs(Workspace:GetDescendants()) do
		if obj:IsA("Model") and obj ~= LocalPlayer.Character then
			local hum = obj:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0
				and string.find(string.lower(obj.Name), BOSS_PATTERN, 1, true) then
				local maxHealth = hum.MaxHealth
				if maxHealth >= BOSS_MIN_HEALTH and maxHealth < BOSS_MAX_HEALTH then
					local part = obj:FindFirstChild("HumanoidRootPart") or obj:FindFirstChild("Head")
					if part then
						local d = (rootPos - part.Position).Magnitude
						if d < bestDist then
							best, bestDist = obj, d
						end
					end
				end
			end
		end
	end
	return best, bestDist
end

local function isValidBoss(boss, rootPos)
	if not boss or not boss.Parent then return false end
	local hum = bossHum(boss)
	if not hum or hum.Health <= 0 then return false end
	local part = bossPart(boss)
	if not part then return false end
	return (rootPos - part.Position).Magnitude <= cfg.scanRadius
end

local function resolveBoss(rootPos)
	if isValidBoss(trackedBoss, rootPos) then
		return trackedBoss
	end
	return findBoss(rootPos, cfg.scanRadius)
end

local function stopGlide()
	if glideAlign then pcall(function() glideAlign:Destroy() end) end
	glideAlign = nil
	if glideOri then pcall(function() glideOri:Destroy() end) end
	glideOri = nil
	if glideAttach then pcall(function() glideAttach:Destroy() end) end
	glideAttach = nil
end

local function faceDownCFrame(rootPos, bossPos)
	local flat = Vector3.new(bossPos.X - rootPos.X, 0, bossPos.Z - rootPos.Z)
	if flat.Magnitude > 2 then
		local atan2 = math.atan2 or math.atan
		glideYaw = atan2(-flat.X, -flat.Z)
	end
	local c, s = math.cos(glideYaw), math.sin(glideYaw)
	local right = Vector3.new(c, 0, -s)
	local up = Vector3.new(-s, 0, -c)
	local back = Vector3.new(0, 1, 0)
	local ok, cf = pcall(function()
		return CFrame.fromMatrix(rootPos, right, up, back)
	end)
	if ok and cf then return cf end
	local ok2, cf2 = pcall(function()
		return CFrame.Angles(0, glideYaw, 0) * CFrame.Angles(math.rad(-90), 0, 0)
	end)
	return ok2 and cf2 or nil
end

local function glideToBoss(root, hum, bossPos)
	if not cfg.glide or not root or not hum then return false end
	local height = math.clamp(cfg.glideHeight, 0, 40)
	local speed = math.clamp(cfg.glideSpeed, 1, 400)
	local goal = bossPos + Vector3.new(0, height, 0)
	local delta = goal - root.Position
	local horizontal = Vector3.new(delta.X, 0, delta.Z).Magnitude

	if not glideAlign or glideAlign.Parent ~= root then
		stopGlide()
		hum.PlatformStand = true
		hum.AutoRotate = false

		glideAttach = Instance.new("Attachment")
		glideAttach.Name = "BrNGlideAttach"
		glideAttach.Parent = root

		glideAlign = Instance.new("AlignPosition")
		glideAlign.Name = "BrNGlide"
		glideAlign.Mode = Enum.PositionAlignmentMode.OneAttachment
		glideAlign.Attachment0 = glideAttach
		glideAlign.MaxForce = 1e6
		glideAlign.MaxVelocity = speed
		glideAlign.Responsiveness = 40
		glideAlign.RigidityEnabled = false
		glideAlign.ApplyAtCenterOfMass = true
		glideAlign.Position = goal
		glideAlign.Parent = root

		if cfg.faceDown then
			glideOri = Instance.new("AlignOrientation")
			glideOri.Name = "BrNGlideFacing"
			glideOri.Mode = Enum.OrientationAlignmentMode.OneAttachment
			glideOri.Attachment0 = glideAttach
			glideOri.MaxTorque = 1e6
			glideOri.Responsiveness = 50
			glideOri.RigidityEnabled = false
			local cf = faceDownCFrame(root.Position, bossPos)
			if cf then glideOri.CFrame = cf end
			glideOri.Parent = root
		end
	end

	glideAlign.MaxVelocity = speed
	glideAlign.Position = goal
	return horizontal <= cfg.engageRange
end

local weapon = {}
local swingCacheTool, swingCacheRemotes = nil, nil
local toolActivatedRemote = nil
local toolActivatedSearchedAt = -999
local pointCache = { at = -999, x = 0, y = 0 }

function weapon.held()
	local char = LocalPlayer and LocalPlayer.Character
	return char and char:FindFirstChildOfClass("Tool")
end

function weapon.unequip()
	local hum = getHumanoid()
	if hum then pcall(function() hum:UnequipTools() end) end
end

function weapon.findInBackpack()
	local bp = LocalPlayer and LocalPlayer:FindFirstChild("Backpack")
	if not bp then return nil end
	local fallback = nil
	for _, obj in ipairs(bp:GetChildren()) do
		if obj:IsA("Tool") then
			local n = string.lower(obj.Name)
			local isPick = n:find("pick", 1, true) or n:find("drill", 1, true) or n:find("mining", 1, true)
			if not isPick then
				if n:find("weapon", 1, true) or n:find("sword", 1, true) or n:find("blade", 1, true)
					or n:find("scythe", 1, true) or n:find("great", 1, true) or n:find("katana", 1, true) then
					return obj
				end
				if not fallback then fallback = obj end
			end
		end
	end
	return fallback
end

function weapon.equip()
	local held = weapon.held()
	if held then
		local n = string.lower(held.Name)
		local isPick = n:find("pick", 1, true) or n:find("drill", 1, true) or n:find("mining", 1, true)
		if not isPick then return held end
	end
	local hum = getHumanoid()
	if not hum then return held end
	local tool = weapon.findInBackpack()
	if not tool or tool == held then return held end
	pcall(function() hum:EquipTool(tool) end)
	task.wait(0.25)
	local now = weapon.held()
	if now and now ~= tool then
		local nn = string.lower(now.Name)
		if nn:find("pick", 1, true) or nn:find("drill", 1, true) or nn:find("mining", 1, true) then
			pcall(function() hum:UnequipTools() end)
			task.wait(0.15)
			pcall(function() hum:EquipTool(tool) end)
			task.wait(0.2)
		end
	end
	return weapon.held() or tool
end

local function weaponRemotes(tool)
	if swingCacheTool == tool and swingCacheRemotes then return swingCacheRemotes end
	local list = {}
	for _, remote in ipairs(tool:GetDescendants()) do
		if remote:IsA("RemoteEvent") then list[#list + 1] = remote end
	end
	swingCacheTool, swingCacheRemotes = tool, list
	return list
end

local function findToolActivated()
	if toolActivatedRemote and toolActivatedRemote.Parent then return toolActivatedRemote end
	local now = os.clock()
	if now - (toolActivatedSearchedAt or 0) < 3 then return toolActivatedRemote end
	toolActivatedSearchedAt = now

	local roots = { ReplicatedStorage, Workspace }
	local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
	if pg then roots[#roots + 1] = pg end

	for _, root in ipairs(roots) do
		pcall(function()
			local direct = root:FindFirstChild("ToolActivated", true)
			if direct and direct:IsA("RemoteFunction") then toolActivatedRemote = direct end
		end)
		if toolActivatedRemote then break end
		pcall(function()
			for _, obj in ipairs(root:GetDescendants()) do
				if obj.Name == "ToolActivated" and (obj:IsA("RemoteFunction") or obj:IsA("RemoteEvent")) then
					toolActivatedRemote = obj
					break
				end
			end
		end)
		if toolActivatedRemote then break end
	end
	return toolActivatedRemote
end

function weapon.fireToolActivated(tool)
	local remote = findToolActivated()
	if not remote then return false end
	local name = tool and tool.Name or "Weapon"
	return pcall(function()
		if remote:IsA("RemoteFunction") then
			remote:InvokeServer(name, nil)
		else
			remote:FireServer(name, nil)
		end
	end)
end

function weapon.point()
	local now = os.clock()
	if now - pointCache.at < 2 then return pointCache.x, pointCache.y end
	local cam = Workspace.CurrentCamera
	local v = (cam and cam.ViewportSize) or Vector2.new(1280, 720)
	local rx, ry = v.X * 0.5, v.Y * 0.78
	pointCache.at, pointCache.x, pointCache.y = now, rx, ry
	return rx, ry
end

function weapon.swing()
	local tool = weapon.held()
	if tool then
		pcall(function() tool:Activate() end)
		for _, remote in ipairs(weaponRemotes(tool)) do
			pcall(function() remote:FireServer() end)
		end
	end
	local vim = game:GetService("VirtualInputManager")
	if not vim then return true end
	local x, y = weapon.point()
	pcall(function()
		vim:SendMouseMoveEvent(x, y, game)
		vim:SendMouseButtonEvent(x, y, 0, true, game, 1)
		vim:SendMouseButtonEvent(x, y, 0, false, game, 1)
	end)
	return true
end

local function clearHover()
	local hum = getHumanoid()
	local root = getRoot()
	stopGlide()
	if hum and hum.PlatformStand then
		hum.PlatformStand = false
		hum.AutoRotate = true
		pcall(function() hum:ChangeState(Enum.HumanoidStateType.GettingUp) end)
	end
	if root then
		pcall(function()
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end)
	end
end

local function teleportTo(pos)
	local char = LocalPlayer and LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not char or not root then return false end
	local ok = pcall(function() char:PivotTo(CFrame.new(pos)) end)
	if not ok then
		pcall(function() root.Anchored = true end)
		ok = pcall(function() root.CFrame = CFrame.new(pos) end)
		task.wait(0.05)
		pcall(function() root.Anchored = false end)
	end
	if not ok then return false end
	pcall(function()
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end)
	task.wait(0.05)
	local check = char:FindFirstChild("HumanoidRootPart")
	if not check or (check.Position - pos).Magnitude > 50 then return false end
	return true
end

local function distanceToPortal(root)
	if not root then return math.huge end
	return (root.Position - PORTAL_POS).Magnitude
end

local function movedAwayFromArena(root)
	if not arenaPos or not root then return false end
	return (root.Position - arenaPos).Magnitude > 400
end

local cachedTeleportRemote = nil
local function findTeleportRemote()
	if cachedTeleportRemote and cachedTeleportRemote.Parent then return cachedTeleportRemote end
	cachedTeleportRemote = nil
	for _, obj in ipairs(ReplicatedStorage:GetDescendants()) do
		if obj.Name == "RequestTeleport" and (obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction")) then
			cachedTeleportRemote = obj
			return obj
		end
	end
	return nil
end

local function generateUUID()
	local template = "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx"
	return (string.gsub(template, "[xy]", function(c)
		local v = (c == "x") and math.random(0, 0xF) or math.random(8, 0xB)
		return string.format("%x", v)
	end))
end

local function gotoPortal(token)
	local root = getRoot()
	if not root then return false end
	if distanceToPortal(root) <= PORTAL_TOLERANCE then return true end
	local startPos = root.Position
	local tpRemote = findTeleportRemote()
	local arrived = false
	if tpRemote then
		setStatus("Teleporting to Temple...")
		pcall(function()
			if tpRemote:IsA("RemoteFunction") then
				tpRemote:InvokeServer("Asura's Temple")
			else
				tpRemote:FireServer("Asura's Temple")
			end
		end)
		local deadline = os.clock() + 10
		while os.clock() < deadline do
			if not RUNNING or engineToken ~= token then return false end
			local cur = getRoot()
			if cur and (cur.Position - startPos).Magnitude > 50 then
				arrived = true
				break
			end
			task.wait(0.1)
		end
		if not arrived then
			if LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Tool") then
				weapon.unequip()
				task.wait(3)
				return false
			end
			teleportTo(Vector3.new(144.4, 126.7, 145.7))
		end
	end
	task.wait(0.3)
	if not RUNNING or engineToken ~= token then return false end
	setStatus("Moving to portal...")
	teleportTo(PORTAL_POS)
	task.wait(0.4)
	local final = getRoot()
	return final and distanceToPortal(final) <= PORTAL_TOLERANCE
end

local function enterArena(token)
	setStatus("Syncing 1.5s...")
	task.wait(1.5)
	if not RUNNING or engineToken ~= token then return "aborted" end
	local root = getRoot()
	if root and distanceToPortal(root) > PORTAL_TOLERANCE then return "retry" end

	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local packages = shared and shared:FindFirstChild("Packages")
	local knit = packages and packages:FindFirstChild("Knit")
	local services = knit and knit:FindFirstChild("Services")
	local partyService = services and services:FindFirstChild("PartyService")
	local RF = partyService and partyService:FindFirstChild("RF")
	local createRemote = RF and RF:FindFirstChild("CreateParty")
	if not createRemote then return "config" end

	setStatus("Creating party...")
	local success, done, response = false, false, nil
	task.spawn(function()
		local ok, resp = pcall(function() return createRemote:InvokeServer("Asura's Incarnate") end)
		if ok then
			response = resp
			if resp == true then success = true end
		end
		done = true
	end)
	local deadline = os.clock() + 5
	while not done and os.clock() < deadline do
		if not RUNNING or engineToken ~= token then return "aborted" end
		task.wait(0.1)
	end
	if not success then return "cooldown" end

	local tier = math.clamp(math.floor(cfg.tier or 4), 1, 4)
	local setTierRemote = RF:FindFirstChild("SetTier")
	if setTierRemote then
		for t = 1, tier do
			pcall(function() setTierRemote:InvokeServer(t) end)
			task.wait(0.2)
		end
	end
	local activateRemote = RF:FindFirstChild("Activate")
	if activateRemote then pcall(function() activateRemote:InvokeServer() end) end
	task.wait(1)

	local bossService = services and services:FindFirstChild("BossSpawnService")
	local bossRE = bossService and bossService:FindFirstChild("RE")
	local arenaReady = bossRE and bossRE:FindFirstChild("ArenaReady")
	if arenaReady then pcall(function() arenaReady:FireServer(generateUUID()) end) end
	return "ok"
end

local function cooldownRemaining()
	local now = os.time()
	local m = tonumber(os.date("%M", now)) or 0
	local s = tonumber(os.date("%S", now)) or 0
	return (600 - ((m % 10) * 60 + s)) % 600
end

local function waitCooldown(token)
	while RUNNING and engineToken == token do
		local remain = cooldownRemaining()
		if remain <= 0 then break end
		local root = getRoot()
		if root and findBoss(root.Position, cfg.scanRadius) then return end
		setStatus(string.format("Boss cooldown %d:%02d", math.floor(remain / 60), remain % 60))
		task.wait(1)
	end
end

local function antiFall(root)
	if not cfg.antiFall or not root then return end
	local limit = math.max(1, tonumber(cfg.fallLimit) or 100)
	if root.Position.Y < -limit then
		local lift = math.max(0, tonumber(cfg.fallLift) or 50)
		teleportTo(Vector3.new(root.Position.X, lift, root.Position.Z))
	end
end

local function dodgeFrom(root, targetPos)
	local dir = Vector3.new(root.Position.X - targetPos.X, 0, root.Position.Z - targetPos.Z)
	if dir.Magnitude < 0.01 then dir = Vector3.new(0, 0, 1) end
	local dist = math.max(1, tonumber(cfg.dodgeDist) or 40)
	teleportTo(root.Position + dir.Unit * dist + Vector3.new(0, 10, 0))
end

local function fightLoop(token)
	spawnWaitStart = os.clock()
	phase1Max = nil
	trackedBoss = nil
	arenaPos = nil
	setPhase("WAIT_SPAWN")

	while RUNNING and engineToken == token do
		local root = getRoot()
		local hum = getHumanoid()
		if not root or not hum then
			setStatus("Waiting for character...")
			task.wait(1)
		elseif hum.Health <= 0 then
			if phaseName ~= "DEAD" then
				setPhase("DEAD")
				setStatus("Character dead, waiting respawn...")
				clearHover()
			end
			task.wait(1)
		else
			antiFall(root)
			if phaseName == "DEAD" then
				trackedBoss = nil
				spawnWaitStart = os.clock()
				setPhase("WAIT_SPAWN")
			end

			local dodgePct = math.clamp(tonumber(cfg.dodgeHp) or 25, 1, 99) / 100
			if cfg.dodge and hum.Health / math.max(hum.MaxHealth, 1) < dodgePct then
				local bossNow = findBoss(root.Position, cfg.scanRadius)
				local bp = bossPart(bossNow)
				if bp then
					dodgeFrom(root, bp.Position)
					setStatus("Dodging low HP...")
					task.wait(0.5)
				else
					task.wait(0.2)
				end
			else
				local boss = resolveBoss(root.Position)
				if phaseName == "WAIT_SPAWN" then
					if boss then
						local bh = bossHum(boss)
						trackedBoss = boss
						if not arenaPos then arenaPos = root.Position end
						if phase1Max and bh and bh.MaxHealth > phase1Max * 1.5 then
							setPhase("FIGHT_PHASE_2")
						else
							phase1Max = bh and bh.MaxHealth or nil
							setPhase("FIGHT_PHASE_1")
						end
					elseif os.clock() - spawnWaitStart > SPAWN_TIMEOUT then
						return "fail"
					else
						setStatus("Waiting for boss spawn...")
						task.wait(1)
					end
				elseif phaseName == "FIGHT_PHASE_1" or phaseName == "FIGHT_PHASE_2" then
					if not boss then
						local stillAlive = trackedBoss ~= nil and trackedBoss.Parent ~= nil and (function()
							local h = bossHum(trackedBoss)
							return h and h.Health > 0
						end)()
						if stillAlive then
							setStatus("Boss out of scan range...")
							task.wait(0.5)
						else
							clearHover()
							trackedBoss = nil
							respawnStart = os.clock()
							setPhase("WAIT_RESPAWN")
						end
					else
						trackedBoss = boss
						local bh = bossHum(boss)
						local bp = bossPart(boss)
						if bh and phase1Max and bh.MaxHealth > phase1Max * 1.5 and phaseName == "FIGHT_PHASE_1" then
							setPhase("FIGHT_PHASE_2")
						end
						if phaseName == "FIGHT_PHASE_1" and bh and phase1Max and bh.Health <= phase1Max * 0.25 then
							setPhase("FIGHT_PHASE_2")
						end
						if bp then
							local dx, dz = root.Position.X - bp.Position.X, root.Position.Z - bp.Position.Z
							local horizontal = math.sqrt(dx * dx + dz * dz)
							local engaged = cfg.glide and glideToBoss(root, hum, bp.Position) or false
							local tool = cfg.autoWeapon and weapon.equip() or nil
							if engaged and cfg.autoSwing and tool then
								if os.clock() - lastSwingAt >= cfg.swingDelay then
									lastSwingAt = os.clock()
									weapon.swing()
								end
								setStatus(string.format("%s: attacking %s", phaseName, boss.Name))
							else
								setStatus(string.format("%s: %s (HP %s, dist %d)",
									phaseName, boss.Name, fmtHealth(bh and bh.Health or 0), math.floor(horizontal)))
							end
							task.wait(0.05)
						else
							task.wait(0.3)
						end
					end
				elseif phaseName == "WAIT_RESPAWN" then
					local elapsed = os.clock() - respawnStart
					local wentHome = arenaPos and movedAwayFromArena(root) or (distanceToPortal(root) < RETURN_MAX_DISTANCE)
					if boss then
						local bh = bossHum(boss)
						trackedBoss = boss
						setPhase((bh and phase1Max and bh.MaxHealth > phase1Max * 1.5) and "FIGHT_PHASE_2" or "FIGHT_PHASE_1")
					elseif wentHome then
						kills = kills + 1
						setPhase("DONE")
						updateStatus("Boss defeated", kills)
						logForge("Boss defeated! Total: " .. kills)
						return "kill"
					elseif elapsed > RETURN_TIMEOUT then
						setPhase("DONE")
						return "fail"
					else
						task.wait(0.5)
					end
				end
			end
		end
	end
	clearHover()
	return "fail"
end

local function fullCycle(token)
	while RUNNING and engineToken == token do
		setPhase("SCAN")
		local root = getRoot()
		if root and findBoss(root.Position, cfg.scanRadius) then
			local res = fightLoop(token)
			if res == "kill" or res == "fail" then
				setPhase("COOLDOWN")
				waitCooldown(token)
			end
		else
			setPhase("TO_PORTAL")
			if gotoPortal(token) then
				setPhase("ENTER_ARENA")
				local res = enterArena(token)
				if res == "aborted" then break end
				if res == "cooldown" then
					setPhase("COOLDOWN")
					waitCooldown(token)
				elseif res == "ok" then
					setPhase("WAIT_TELEPORT")
					task.wait(3)
					if RUNNING and engineToken == token then
						local fRes = fightLoop(token)
						if fRes == "kill" or fRes == "fail" then
							setPhase("COOLDOWN")
							waitCooldown(token)
						end
					end
				else
					task.wait(3)
				end
			else
				task.wait(3)
			end
		end
		task.wait(1)
	end
end

-- ============================================================
-- RAID ENGINE
-- ============================================================
local RAID_KEYWORDS = {
	"zombie", "delver", "bomber", "skeleton", "deathaxe", "rogue", "elite",
	"blight", "reaper", "slime", "blazing", "crystal", "diamond", "prismarine",
	"orc", "yeti", "cthulhu", "chuthlu", "golem", "demonic", "mountain",
	"ape", "panda", "oni", "hellbringer", "abyssal", "watcher",
}

local raid = {
	scanInterval = 0.4,
	tolerance = 15,
	maxHeightDiff = 2000,
	landDist = 6,
	tick = 1 / 30,
	running = false,
	token = 0,
	target = nil,
	attacking = false,
	lastSearchAt = 0,
	lastFullScanAt = 0,
	mobFolders = { "Living", "Mobs", "Mob", "Enemies", "Monsters" },
	alignPos = nil,
	alignOri = nil,
	attach = nil,
	noclipConn = nil,
	retryPhase = "idle",
	retryTryAt = 0,
	retryLastTryAt = 0,
	retryHits = 0,
	retryGoneAt = nil,
	retryCooldownAt = 0,
	voteAccepted = false,
	leaving = false,
	farming = false,
	farmToken = nil,
	checkpointName = "Raids",
	activity = "Tower Of Hell",
	islandPlaceId = 74414241680540,
	portalPos = Vector3.new(214.06, 84.13, -680.58),
	checkpointPos = Vector3.new(200.87, 82.39, -622.09),
	portalTolerance = 12,
	checkpointTimeout = 10,
	entryPhase = "idle",
	entryToken = 0,
	entryDone = false,
	battleAt = 0,
	entryDelay = 3,
	tiket = nil,
	tiketAt = 0,
}

local function raidClearHover()
	if raid.alignPos then pcall(function() raid.alignPos:Destroy() end) end
	if raid.alignOri then pcall(function() raid.alignOri:Destroy() end) end
	if raid.attach then pcall(function() raid.attach:Destroy() end) end
	raid.alignPos, raid.alignOri, raid.attach = nil, nil, nil
end

local function raidDisableNoclip()
	if raid.noclipConn then
		pcall(function() raid.noclipConn:Disconnect() end)
		raid.noclipConn = nil
	end
	local char = LocalPlayer and LocalPlayer.Character
	if not char then return end
	for _, part in ipairs(char:GetChildren()) do
		if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
			part.CanCollide = true
		end
	end
end

local function raidEnableNoclip()
	if raid.noclipConn then return end
	local function applyParts()
		local char = LocalPlayer and LocalPlayer.Character
		if not char then return end
		for _, part in ipairs(char:GetChildren()) do
			if part:IsA("BasePart") then part.CanCollide = false end
		end
	end
	applyParts()
	raid.noclipConn = RunService.Stepped:Connect(applyParts)
end

function raid.findStash()
	local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
	if not pg then return nil end
	local node = pg:FindFirstChild("Menu")
	if node then node = node:FindFirstChild("Frame") end
	if node then node = node:FindFirstChild("Frame") end
	if node then node = node:FindFirstChild("Menus") end
	if node then node = node:FindFirstChild("Stash") end
	return node
end

function raid.loadRuneNames()
	local out = {}
	local stash = raid.findStash()
	if not stash then return out end
	for _, obj in ipairs(stash:GetDescendants()) do
		if obj:IsA("TextLabel") and obj.Name == "ItemName" then
			local nm = (obj.Text or ""):gsub("^%s+", ""):gsub("%s+$", "")
			if nm ~= "" then
				local low = string.lower(nm)
				if low:find("rune", 1, true) or low:find("batu", 1, true) then
					local dup = false
					for _, v in ipairs(out) do
						if v == nm then dup = true break end
					end
					if not dup then out[#out + 1] = nm end
				end
			end
		end
	end
	table.sort(out)
	return out
end

function raid.isDummy(name)
	local n = string.lower(name or "")
	return string.find(n, "dummy", 1, true) ~= nil or string.find(n, "training", 1, true) ~= nil
end

function raid.isAsuraBoss(name)
	local n = string.lower(name or "")
	return string.find(n, "incarnate", 1, true) ~= nil or string.find(n, "asura", 1, true) ~= nil
end

function raid.scanContainer(container, rootPos, radius, best, bestDist)
	if not container then return best, bestDist end
	for _, obj in ipairs(container:GetChildren()) do
		if obj:IsA("Model") and obj ~= LocalPlayer.Character and not raid.isDummy(obj.Name) and not raid.isAsuraBoss(obj.Name) then
			local hum = obj:FindFirstChildOfClass("Humanoid")
			local part = obj:FindFirstChild("Head") or obj:FindFirstChild("HumanoidRootPart")
			if hum and part and hum.Health > 0 then
				local lower = string.lower(obj.Name)
				for _, kw in ipairs(RAID_KEYWORDS) do
					if string.find(lower, kw, 1, true) then
						local mobPos = part.Position
						if math.abs(rootPos.Y - mobPos.Y) <= raid.maxHeightDiff then
							local d = (rootPos - mobPos).Magnitude
							if d < bestDist then
								bestDist = d
								best = obj
							end
						end
						break
					end
				end
			end
		end
	end
	return best, bestDist
end

function raid.findMob(rootPos, radius)
	local best, bestDist = nil, radius
	for _, folderName in ipairs(raid.mobFolders) do
		local folder = Workspace:FindFirstChild(folderName)
		if folder then
			best, bestDist = raid.scanContainer(folder, rootPos, radius, best, bestDist)
		end
	end
	if best then return best end
	best, bestDist = raid.scanContainer(Workspace, rootPos, radius, best, bestDist)
	return best
end

function raid.attackOnce(mob)
	local tool = weapon.held()
	if not tool then return end
	pcall(function() tool:Activate() end)
	pcall(function() weapon.fireToolActivated(tool) end)
	for _, remote in ipairs(weaponRemotes(tool)) do
		pcall(function() remote:FireServer(mob) end)
		pcall(function() remote:FireServer() end)
	end
	local vim = game:GetService("VirtualInputManager")
	if not vim then return end
	local x, y = weapon.point()
	pcall(function()
		vim:SendMouseMoveEvent(x, y, game)
		vim:SendMouseButtonEvent(x, y, 0, true, game, 1)
		vim:SendMouseButtonEvent(x, y, 0, false, game, 1)
	end)
end

local function raidStop()
	if not raid.running then return end
	raid.running = false
	raid.token = raid.token + 1
	raid.target = nil
	raid.attacking = false
	raidClearHover()
	raidDisableNoclip()
	local hum = getHumanoid()
	if hum then
		hum.PlatformStand = false
		hum.AutoRotate = true
		pcall(function() hum:ChangeState(Enum.HumanoidStateType.GettingUp) end)
	end
	setPhase("STOPPED")
	logForge("Raid stopped")
end

local function arenaStart()
	if RUNNING then return end
	if raid.running then
		notify("Stop Raid before starting Asura.", 3)
		return
	end
	RUNNING = true
	engineToken = engineToken + 1
	local myToken = engineToken
	spawnWaitStart = os.clock()
	respawnStart = 0
	phase1Max = nil
	trackedBoss = nil
	arenaPos = nil
	lastSwingAt = 0
	stopGlide()
	setPhase("WAITING")
	pcall(persist.save, "asura")
	pcall(persist.queueRejoin)

	task.spawn(function()
		while RUNNING and engineToken == myToken do
			local ok, err = pcall(fullCycle, myToken)
			if ok then break end
			logForge("Asura loop error: " .. tostring(err))
			pcall(clearHover)
			if engineToken ~= myToken or not RUNNING then break end
			task.wait(3)
		end
		if engineToken == myToken then
			RUNNING = false
			clearHover()
			setPhase("STOPPED")
			setStatus("Engine stopped")
		end
	end)
end

local function arenaStop()
	if raid.running then pcall(raidStop) end
	if not RUNNING then return end
	RUNNING = false
	engineToken = engineToken + 1
	clearHover()
	setPhase("STOPPED")
	setStatus("Stopped")
	logForge("Emergency stop triggered")
	pcall(persist.clear)
end

local function raidStart()
	if raid.running then return end
	if RUNNING then
		notify("Stop Asura before starting Raid.", 3)
		return
	end
	raid.running = true
	raid.token = raid.token + 1
	local myToken = raid.token
	raid.target = nil
	raid.attacking = false
	setPhase("RAID_RUNNING")
	logForge("Raid started")
	pcall(persist.save, "raid")
	pcall(persist.queueRejoin)

	task.spawn(function()
		while raid.running and raid.token == myToken do
			local char = LocalPlayer and LocalPlayer.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if not char or not hum or not root or hum.Health <= 0 then
				raid.attacking = false
				raidClearHover()
				raidDisableNoclip()
				raid.target = nil
				setStatus("Raid standby (dead/respawning)")
				task.wait(0.5)
			else
				if raid.target then
					local mh = raid.target:FindFirstChildOfClass("Humanoid")
					if not raid.target.Parent or not mh or mh.Health <= 0 then
						raid.attacking = false
						raid.target = nil
					end
				end
				if not raid.target and os.clock() - raid.lastSearchAt >= raid.scanInterval then
					raid.lastSearchAt = os.clock()
					raid.target = raid.findMob(root.Position, cfg.scanRadius)
				end
				if raid.target then
					raidEnableNoclip()
					pcall(function() weapon.equip() end)
					local part = raid.target:FindFirstChild("HumanoidRootPart") or raid.target:FindFirstChild("Head")
					if part then
						local mobPos = part.Position
						local goal = mobPos + Vector3.new(0, math.clamp(cfg.glideHeight, 0, 40), 1.5)
						if not raid.attach or raid.attach.Parent ~= root then
							raidClearHover()
							raid.attach = Instance.new("Attachment")
							raid.attach.Name = "BrNRaidAttach"
							raid.attach.Parent = root

							raid.alignPos = Instance.new("AlignPosition")
							raid.alignPos.Name = "BrNRaidPos"
							raid.alignPos.Mode = Enum.PositionAlignmentMode.OneAttachment
							raid.alignPos.Attachment0 = raid.attach
							raid.alignPos.MaxForce = 1e6
							raid.alignPos.RigidityEnabled = false
							raid.alignPos.Parent = root

							raid.alignOri = Instance.new("AlignOrientation")
							raid.alignOri.Name = "BrNRaidOri"
							raid.alignOri.Mode = Enum.OrientationAlignmentMode.OneAttachment
							raid.alignOri.Attachment0 = raid.attach
							raid.alignOri.MaxTorque = 1e6
							raid.alignOri.RigidityEnabled = false
							raid.alignOri.Parent = root
						end
						hum.PlatformStand = true
						hum.AutoRotate = false
						raid.alignPos.MaxVelocity = math.clamp(cfg.glideSpeed, 5, 400)
						raid.alignPos.Position = goal
						local dist = (root.Position - mobPos).Magnitude
						if dist <= math.abs(cfg.glideHeight) + raid.tolerance then
							setStatus("Raid attacking " .. raid.target.Name)
							raid.attackOnce(raid.target)
						else
							setStatus(string.format("Raid chasing %s (%.0f)", raid.target.Name, dist))
						end
					end
				else
					raid.attacking = false
					raidClearHover()
					raidDisableNoclip()
					hum.PlatformStand = false
					hum.AutoRotate = true
					setStatus("Raid standby, waiting for mobs")
				end
				task.wait(raid.tick)
			end
		end
		raidClearHover()
		raidDisableNoclip()
	end)
end

-- ============================================================
-- RAYFIELD UI
-- ============================================================
local ProfileTab = Window:CreateTab("Profile", "user")
local GeneralTab = Window:CreateTab("General", "sliders")
local CombatTab = Window:CreateTab("Combat", "swords")
local SettingsTab = Window:CreateTab("Settings", "settings")

ProfileTab:CreateSection("Session Info")
ProfileTab:CreateLabel("Player: " .. LocalPlayer.DisplayName .. " (@" .. LocalPlayer.Name .. ")")
ProfileTab:CreateLabel("User ID: " .. tostring(LocalPlayer.UserId))
ProfileTab:CreateLabel("Place ID: " .. tostring(game.PlaceId))

GeneralTab:CreateSection("Movement & Flight")
GeneralTab:CreateSlider({
	Name = "Hover Height",
	Range = {0, 40},
	Increment = 1,
	Suffix = " studs",
	CurrentValue = cfg.glideHeight,
	Flag = "Forge_GlideHeight",
	Callback = function(v) cfg.glideHeight = v end
})
GeneralTab:CreateSlider({
	Name = "Glide Speed",
	Range = {5, 120},
	Increment = 5,
	Suffix = " studs/s",
	CurrentValue = cfg.glideSpeed,
	Flag = "Forge_GlideSpeed",
	Callback = function(v) cfg.glideSpeed = v end
})
GeneralTab:CreateSlider({
	Name = "Scan Radius",
	Range = {50, 500},
	Increment = 10,
	Suffix = " studs",
	CurrentValue = cfg.scanRadius,
	Flag = "Forge_ScanRadius",
	Callback = function(v) cfg.scanRadius = v end
})

GeneralTab:CreateSection("Safety & Dodge")
GeneralTab:CreateToggle({
	Name = "Dodge on Low HP",
	CurrentValue = cfg.dodge,
	Flag = "Forge_Dodge",
	Callback = function(v) cfg.dodge = v end
})
GeneralTab:CreateSlider({
	Name = "Dodge HP Threshold",
	Range = {5, 90},
	Increment = 5,
	Suffix = "%",
	CurrentValue = cfg.dodgeHp,
	Flag = "Forge_DodgeHp",
	Callback = function(v) cfg.dodgeHp = v end
})
GeneralTab:CreateSlider({
	Name = "Dodge Distance",
	Range = {10, 150},
	Increment = 10,
	Suffix = " studs",
	CurrentValue = cfg.dodgeDist,
	Flag = "Forge_DodgeDist",
	Callback = function(v) cfg.dodgeDist = v end
})
GeneralTab:CreateToggle({
	Name = "Anti Fall",
	CurrentValue = cfg.antiFall,
	Flag = "Forge_AntiFall",
	Callback = function(v) cfg.antiFall = v end
})
GeneralTab:CreateSlider({
	Name = "Fall Limit (-Y)",
	Range = {50, 500},
	Increment = 25,
	Suffix = " Y",
	CurrentValue = cfg.fallLimit,
	Flag = "Forge_FallLimit",
	Callback = function(v) cfg.fallLimit = v end
})
GeneralTab:CreateSlider({
	Name = "Lift Height (Y)",
	Range = {0, 300},
	Increment = 10,
	Suffix = " Y",
	CurrentValue = cfg.fallLift,
	Flag = "Forge_FallLift",
	Callback = function(v) cfg.fallLift = v end
})

CombatTab:CreateSection("Asura Boss")
CombatTab:CreateToggle({
	Name = "Auto Asura",
	CurrentValue = false,
	Flag = "Forge_AutoAsura",
	Callback = function(v)
		if v then arenaStart() else arenaStop() end
	end
})
CombatTab:CreateDropdown({
	Name = "Asura Difficulty",
	Options = TIERS,
	CurrentOption = {TIERS[cfg.tier] or "Tier 4"},
	MultipleOptions = false,
	Flag = "Forge_AsuraTier",
	Callback = function(opt)
		local sel = type(opt) == "table" and opt[1] or opt
		for i, name in ipairs(TIERS) do
			if name == sel then cfg.tier = i break end
		end
	end
})

CombatTab:CreateSection("Raid")
CombatTab:CreateDropdown({
	Name = "Raid Mode",
	Options = {"Normal Raid", "Auto Raid"},
	CurrentOption = {cfg.autoRaid and "Auto Raid" or "Normal Raid"},
	MultipleOptions = false,
	Flag = "Forge_RaidMode",
	Callback = function(opt)
		local sel = type(opt) == "table" and opt[1] or opt
		cfg.autoRaid = (sel == "Auto Raid")
		updateStatus("Mode", cfg.autoRaid and "AUTO RAID" or "NORMAL RAID")
	end
})
CombatTab:CreateToggle({
	Name = "Auto Raid Farm",
	CurrentValue = false,
	Flag = "Forge_RaidToggle",
	Callback = function(v)
		if v then raidStart() else raidStop() end
	end
})
CombatTab:CreateDropdown({
	Name = "Raid Tier",
	Options = RAID_TIERS,
	CurrentOption = {RAID_TIERS[cfg.raidTier] or "Tier 1"},
	MultipleOptions = false,
	Flag = "Forge_RaidTier",
	Callback = function(opt)
		local sel = type(opt) == "table" and opt[1] or opt
		for i, name in ipairs(RAID_TIERS) do
			if name == sel then cfg.raidTier = i break end
		end
	end
})
CombatTab:CreateSlider({
	Name = "Target Raid Tickets",
	Range = {1, 7},
	Increment = 1,
	Suffix = " tickets",
	CurrentValue = cfg.targetTiket,
	Flag = "Forge_TargetTickets",
	Callback = function(v) cfg.targetTiket = v end
})

CombatTab:CreateSection("Rune Selection")
local runeDropdown = CombatTab:CreateDropdown({
	Name = "Rune Stone",
	Options = {"(Empty - Load Stash)"},
	CurrentOption = {"(Empty - Load Stash)"},
	MultipleOptions = false,
	Flag = "Forge_RuneSelect",
	Callback = function(opt)
		local sel = type(opt) == "table" and opt[1] or opt
		cfg.sellRune = sel or ""
		logForge("Selected rune: " .. cfg.sellRune)
	end
})
CombatTab:CreateButton({
	Name = "Load Runes from Stash",
	Callback = function()
		local list = raid.loadRuneNames()
		if #list == 0 then
			notify("No runes found in Stash (open Stash first).", 3)
			return
		end
		cfg.sellRunes = list
		runeDropdown:Refresh(list, true)
		notify("Loaded " .. #list .. " rune(s).", 3)
	end
})

CombatTab:CreateSection("Status & Control")
statusLabels["Mode"] = CombatTab:CreateLabel("Mode: " .. (cfg.autoRaid and "AUTO RAID" or "NORMAL RAID"))
statusLabels["State"] = CombatTab:CreateLabel("State: IDLE")
statusLabels["Boss defeated"] = CombatTab:CreateLabel("Boss defeated: 0")
statusLabels["Status"] = CombatTab:CreateLabel("Status: Ready")
statusLabels["Log"] = CombatTab:CreateLabel("Log: Initialized")

CombatTab:CreateButton({
	Name = "Emergency Stop",
	Callback = function()
		arenaStop()
		notify("All automation stopped.", 3)
	end
})

SettingsTab:CreateSection("Teleport & Persistence")
SettingsTab:CreateToggle({
	Name = "Auto Load on Teleport",
	CurrentValue = cfg.rejoinOnTeleport,
	Flag = "Forge_AutoLoadTeleport",
	Callback = function(v)
		cfg.rejoinOnTeleport = v
		if v then pcall(persist.queueRejoin, true) end
	end
})
SettingsTab:CreateButton({
	Name = "Clear Saved State",
	Callback = function()
		persist.clear()
		notify("Saved state cleared.", 3)
	end
})
SettingsTab:CreateButton({
	Name = "Unload BrN Hub",
	Callback = function()
		arenaStop()
		Rayfield:Destroy()
	end
})

genv.__BrNForgeUnload = function()
	arenaStop()
	pcall(function() Rayfield:Destroy() end)
end

notify("BrN Hub loaded for The Forge!", 3)
