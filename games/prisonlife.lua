-- BrN Hub | Prison Life (Rayfield UI)
local BrN_PL_Ver = "1.0.1"

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local rootEnv = (getgenv and getgenv()) or _G
if type(rootEnv.BrN_PL_Cleanup) == "function" then
	pcall(rootEnv.BrN_PL_Cleanup)
end

local cloneref = cloneref or function(o) return o end
local setthreadidentity = setthreadidentity or (syn and syn.set_thread_identity) or function() end

local PlrSvc = cloneref(game:GetService("Players"))
local Wk = cloneref(game:GetService("Workspace"))
local RepSvc = cloneref(game:GetService("ReplicatedStorage"))
local RunLoop = cloneref(game:GetService("RunService"))
local InputSvc = cloneref(game:GetService("UserInputService"))
local CoreGui = cloneref(game:GetService("CoreGui"))
local TeamSvc = cloneref(game:GetService("Teams"))
local TagSvc = cloneref(game:GetService("CollectionService"))
local TpSvc = cloneref(game:GetService("TeleportService"))
local VirtUser = cloneref(game:GetService("VirtualUser"))
local VirtInput = cloneref(game:GetService("VirtualInputManager"))
local LightSvc = cloneref(game:GetService("Lighting"))

local Me = PlrSvc.LocalPlayer
while not Me do
	PlrSvc:GetPropertyChangedSignal("LocalPlayer"):Wait()
	Me = PlrSvc.LocalPlayer
end

local Cfg = rootEnv.BrN_PL_Config
if type(Cfg) ~= "table" then
	Cfg = {}
	rootEnv.BrN_PL_Config = Cfg
end

local Defaults = {
	Hitbox = false,
	HitboxSize = 8,
	HitboxTransparency = 0.85,
	HitboxTeamCheck = true,
	HitboxSkipGuards = false,
	HitboxSkipInmates = false,
	HitboxSkipCriminals = false,
	HitboxSkipForceField = false,
	HitboxSkipFriends = true,
	SilentAim = false,
	SilentFOV = 200,
	SilentChance = 90,
	Silent360 = false,
	TargetPart = "Head",
	TargetMode = "Distance",
	TeamCheck = true,
	WallCheck = false,
	Priority = "Auto",
	OnlyPriority = false,
	PreferArmed = true,
	Predict = false,
	PredictAmount = 0.08,
	ShowFOV = false,
	AutoSort = false,
	FirstWeapon = "Auto",
	SortOpenInventory = true,
	ESP = false,
	ESPPanel = true,
	ESPName = true,
	ESPHealthText = true,
	ESPTool = true,
	ESPDistance = true,
	VehicleESP = false,
	Day = false,
	Night = false,
	ColorGuard = "#4696F0",
	ColorInmate = "#F0963C",
	ColorCriminal = "#EB4646",
	ColorNeutral = "#B4B4B4",
	ColorVehicle = "#F0D23C",
	WalkSpeed = 16,
	JumpHeight = 5.5,
	InfJump = false,
	Noclip = false,
	Fly = false,
	FlySpeed = 60,
	AntiAFK = true,
}

for k, v in pairs(Defaults) do
	if Cfg[k] == nil then
		Cfg[k] = v
	end
end

local Tune = {
	ScanInterval = 0.04,
	HitboxInterval = 0.05,
	SlowInterval = 0.2,
	SortInterval = 3,
	StreamInterval = 2,
	StreamTargets = 6,
	SortTimeout = 30,
	SortOpenWait = 0.3,
	SortEquipWait = 0.25,
	SortClearWait = 1,
	SortInsertWait = 0.2,
	SortSettleWait = 0.4,
	SortRefreshWait = 0.35,
	SortCloseWait = 0.2,
	RenderFrames = 2,
	RespawnWait = 0.6,
	RespawnSettle = 2,
	TargetResetWait = 0.25,
	KeyWait = 0.05,
	ServerDelay = 0.5,
	UnloadDelay = 0.4,
	FlyForce = 1e5,
	FlyGyroPower = 1e4,
	TeleportLift = 3,
	GiverPlaceWait = 0.2,
	GiverFireWait = 0.25,
	GiverRetryWait = 0.1,
	GiverReturnWait = 0.1,
	GiverSpawnTimeout = 15,
	GiverSpawnPoll = 0.25,
	GiverAllGap = 0.15,
	LockFovScale = 1.2,
	PriorityBonus = 0.4,
	PriorityPenalty = 0.5,
	ArmedBonus = 0.25,
	VisibleBonus = 0.2,
	ChanceRoll = 100,
	RankTaser = 100,
	RankUtility = 110,
	RankGun = 200,
	RankPistol = 300,
	RankMelee = 400,
	RankOther = 500,
	DayTime = "12:00:00",
	NightTime = "00:00:00",
}

local Look = {
	PlayerFill = 0.6,
	VehicleFill = 0.7,
	LabelWidth = 240,
	LabelHeight = 44,
	NameHeight = 20,
	InfoHeight = 18,
	InfoOffset = 21,
	NameSize = 15,
	InfoSize = 13,
	LabelLift = 3,
	LabelRange = 100000,
	FovStroke = 1.5,
	FovStrokeAlpha = 0.25,
	DayBrightness = 2,
	NightBrightness = 1,
	DayAmbient = Color3.fromRGB(140, 140, 140),
	NightAmbient = Color3.fromRGB(60, 60, 80),
	ClearFog = 100000,
}

local Running = true
local LifeConns = {}
local Rayfield
local HitboxSaved = {}
local CollideSaved = {}
local DisabledScripts = {}
local FriendCache = {}
local EspFolder = nil
local PlayerEspMap = {}
local VehicleEspMap = {}
local GiversMap = {}
local GettingGun = false
local SortingNow = false
local SortStarted = 0
local AppliedOrder = ""
local RespawnAt = 0
local LocationsList = {}
local NextSlow = 0
local NextHitbox = 0
local NextScan = 0
local NextSort = 0
local NextStream = 0
local BackpackSig = ""
local FovGui = nil
local FovCircle = nil
local AimTarget = nil
local SilentHooked = false
local SilentHits = 0
local FlyToggleObj = nil
local FlyBV = nil
local FlyBG = nil
local FlyConn = nil
local LightSaved = nil
local CollisionScripts = nil

local RayParams = RaycastParams.new()
RayParams.FilterType = Enum.RaycastFilterType.Exclude
RayParams.IgnoreWater = true

if type(rootEnv.BrN_PL_Silent) ~= "table" then
	rootEnv.BrN_PL_Silent = { position = nil, origin = nil }
end
local SilentData = rootEnv.BrN_PL_Silent

local InteractRemote = nil
local GiverRemote = nil
local TeamRemote = nil
pcall(function()
	local folder = RepSvc:WaitForChild("Remotes", 5)
	if folder then
		InteractRemote = folder:FindFirstChild("InteractWithItem")
		GiverRemote = folder:FindFirstChild("GiverPressed")
		TeamRemote = folder:FindFirstChild("RequestTeamChange")
	end
end)

local GunSet = {}
local GunNames = {}
local MeleeSet = {}
pcall(function()
	local tools = RepSvc:WaitForChild("Tools", 5)
	local guns = tools:WaitForChild("Guns", 5)
	for _, gun in ipairs(guns:GetChildren()) do
		GunNames[#GunNames + 1] = gun.Name
		GunSet[gun.Name] = true
	end
	table.sort(GunNames)
	local melees = tools:FindFirstChild("Melees")
	if melees then
		for _, melee in ipairs(melees:GetChildren()) do
			GunSet[melee.Name] = true
			MeleeSet[melee.Name] = true
		end
	end
	GunSet["Taser"] = true
end)

local Pistols = { M9 = true, Revolver = true }
local WeaponPriority = { "AK-47", "Remington 870", "MP5", "M4A1", "FAL", "EBR" }
local PriorityIndex = {}
for idx, name in ipairs(WeaponPriority) do
	PriorityIndex[name] = idx
end

local function rankTool(name)
	if Cfg.FirstWeapon ~= "Auto" and name == Cfg.FirstWeapon then
		return 0
	end
	local preset = PriorityIndex[name]
	if preset then
		return preset
	end
	if name == "Taser" then
		return Tune.RankTaser
	end
	if name == "Handcuffs" or name == "Riot Shield" then
		return Tune.RankUtility
	end
	if Pistols[name] then
		return Tune.RankPistol
	end
	if MeleeSet[name] then
		return Tune.RankMelee
	end
	if GunSet[name] then
		return Tune.RankGun
	end
	return Tune.RankOther
end

local function holdConn(connection)
	table.insert(LifeConns, connection)
	return connection
end

local function pushNotice(title, content, duration)
	if Rayfield and Rayfield.Notify then
		pcall(function()
			Rayfield:Notify({
				Title = title or "BrN Hub",
				Content = content or "",
				Duration = duration or 4,
			})
		end)
	end
end

local function getChar()
	return Me.Character
end

local function getHum()
	local char = getChar()
	return char and char:FindFirstChildOfClass("Humanoid")
end

local function getRoot()
	local char = getChar()
	return char and char:FindFirstChild("HumanoidRootPart")
end

local function getBackpack()
	return Me:FindFirstChild("Backpack")
end

local function getCam()
	return Wk.CurrentCamera
end

local function hexToColor(text)
	if type(text) ~= "string" or #text < 7 then
		return Color3.new(1, 1, 1)
	end
	local r = tonumber(string.sub(text, 2, 3), 16)
	local g = tonumber(string.sub(text, 4, 5), 16)
	local b = tonumber(string.sub(text, 6, 7), 16)
	if not (r and g and b) then
		return Color3.new(1, 1, 1)
	end
	return Color3.fromRGB(r, g, b)
end

local function colorToHex(color)
	return string.format("#%02X%02X%02X",
		math.floor(color.R * 255 + 0.5),
		math.floor(color.G * 255 + 0.5),
		math.floor(color.B * 255 + 0.5))
end

local function isFriendCached(player)
	local cached = FriendCache[player.UserId]
	if cached ~= nil then
		return cached
	end
	local ok, result = pcall(function()
		return Me:IsFriendsWith(player.UserId)
	end)
	local val = ok and result == true
	FriendCache[player.UserId] = val
	return val
end

local function disableScriptObj(obj)
	if not obj then
		return
	end
	if obj:IsA("LocalScript") or obj:IsA("Script") then
		if DisabledScripts[obj] == nil then
			DisabledScripts[obj] = obj.Disabled
		end
		obj.Disabled = true
	end
end

local function restoreScriptObj(obj)
	if not obj then
		return
	end
	local saved = DisabledScripts[obj]
	if saved ~= nil then
		if obj.Parent then
			pcall(function()
				obj.Disabled = saved
			end)
		end
		DisabledScripts[obj] = nil
	end
end

local function restoreAllScripts()
	for obj, saved in pairs(DisabledScripts) do
		if obj.Parent then
			pcall(function()
				obj.Disabled = saved
			end)
		end
		DisabledScripts[obj] = nil
	end
end

local function applyCollisionBypass()
	if not CollisionScripts then
		local folder = RepSvc:FindFirstChild("Scripts")
		CollisionScripts = folder and folder:FindFirstChild("CharacterCollision")
	end
	disableScriptObj(CollisionScripts)
	local char = getChar()
	if char then
		disableScriptObj(char:FindFirstChild("CharacterCollision"))
	end
end

local function setInfJump(state)
	Cfg.InfJump = state == true
	local char = getChar()
	local antiJump = char and char:FindFirstChild("AntiJump")
	if Cfg.InfJump then
		disableScriptObj(antiJump)
	else
		restoreScriptObj(antiJump)
	end
end

local function restoreHitboxPart(part)
	local saved = HitboxSaved[part]
	if not saved then
		return
	end
	if part.Parent then
		part.Size = saved.size
		part.Transparency = saved.transparency
		part.CanCollide = saved.collide
	end
	HitboxSaved[part] = nil
end

local function canExpandPlayer(player)
	if player == Me then
		return false, "self"
	end
	local char = player.Character
	if not char then
		return false, "no char"
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return false, "no humanoid"
	end
	if hum.Health <= 0 then
		return false, "dead"
	end
	local teamName = player.Team and player.Team.Name
	if Cfg.HitboxTeamCheck and player.Team and player.Team == Me.Team then
		return false, "same team"
	end
	if Cfg.HitboxSkipGuards and teamName == "Guards" then
		return false, "guards"
	end
	if Cfg.HitboxSkipInmates and teamName == "Inmates" then
		return false, "inmates"
	end
	if Cfg.HitboxSkipCriminals and teamName == "Criminals" then
		return false, "criminals"
	end
	if Cfg.HitboxSkipForceField and char:FindFirstChildOfClass("ForceField") then
		return false, "forcefield"
	end
	if Cfg.HitboxSkipFriends and isFriendCached(player) then
		return false, "friend"
	end
	return true, nil
end

local function updateHitboxes()
	local wanted = {}
	if Cfg.Hitbox then
		local size = Cfg.HitboxSize
		local box = Vector3.new(size, size, size)
		for _, player in ipairs(PlrSvc:GetPlayers()) do
			if canExpandPlayer(player) then
				local hrp = player.Character:FindFirstChild("HumanoidRootPart")
				if hrp and hrp:IsA("BasePart") then
					if HitboxSaved[hrp] == nil then
						HitboxSaved[hrp] = {
							size = hrp.Size,
							transparency = hrp.Transparency,
							collide = hrp.CanCollide,
						}
					end
					hrp.Size = box
					hrp.Transparency = Cfg.HitboxTransparency
					hrp.CanCollide = false
					wanted[hrp] = true
				end
			end
		end
	end
	for part in pairs(HitboxSaved) do
		if not wanted[part] then
			restoreHitboxPart(part)
		end
	end
end

local function reportHitboxStatus()
	local expanded = 0
	local skipped = {}
	for _ in pairs(HitboxSaved) do
		expanded += 1
	end
	for _, player in ipairs(PlrSvc:GetPlayers()) do
		local ok, reason = canExpandPlayer(player)
		if not ok and reason ~= "self" then
			skipped[#skipped + 1] = player.Name .. "(" .. reason .. ")"
		end
	end
	local text = "Expanded: " .. expanded .. " players"
	if #skipped > 0 then
		text = text .. " | Skipped: " .. table.concat(skipped, ", ")
	end
	pushNotice("Hitbox Status", text, 7)
end

local function setCharPartCollide(char, state)
	for _, part in ipairs(char:GetDescendants()) do
		if part:IsA("BasePart") then
			if state == false then
				if CollideSaved[part] == nil then
					CollideSaved[part] = part.CanCollide
				end
				part.CanCollide = false
			else
				local saved = CollideSaved[part]
				if saved ~= nil then
					part.CanCollide = saved
					CollideSaved[part] = nil
				end
			end
		end
	end
end

local function applyNoclip()
	local char = getChar()
	if char then
		setCharPartCollide(char, false)
	end
end

local function restoreNoclip()
	for part, saved in pairs(CollideSaved) do
		if part.Parent then
			part.CanCollide = saved
		end
		CollideSaved[part] = nil
	end
end

local function applyMovementStats()
	local hum = getHum()
	if not hum then
		return
	end
	local speed = Cfg.WalkSpeed
	local jump = Cfg.JumpHeight
	if speed > Defaults.WalkSpeed and hum.WalkSpeed ~= speed then
		hum.WalkSpeed = speed
	end
	if jump > Defaults.JumpHeight then
		if hum.UseJumpPower then
			hum.UseJumpPower = false
		end
		if hum.JumpHeight ~= jump then
			hum.JumpHeight = jump
		end
	end
end

local function stopFlight()
	if FlyConn then
		FlyConn:Disconnect()
		FlyConn = nil
	end
	if FlyBV then
		FlyBV:Destroy()
		FlyBV = nil
	end
	if FlyBG then
		FlyBG:Destroy()
		FlyBG = nil
	end
	local hum = getHum()
	if hum then
		hum.PlatformStand = false
	end
end

local function startFlight()
	stopFlight()
	local hrp = getRoot()
	local hum = getHum()
	if not (hrp and hum) then
		return
	end

	hum.PlatformStand = true

	local force = Vector3.new(Tune.FlyForce, Tune.FlyForce, Tune.FlyForce)
	local bv = Instance.new("BodyVelocity")
	bv.Name = "BrN_PL_FlyVelocity"
	bv.MaxForce = force
	bv.Velocity = Vector3.zero
	bv.Parent = hrp

	local bg = Instance.new("BodyGyro")
	bg.Name = "BrN_PL_FlyGyro"
	bg.MaxTorque = force
	bg.P = Tune.FlyGyroPower
	bg.CFrame = hrp.CFrame
	bg.Parent = hrp

	FlyBV = bv
	FlyBG = bg

	FlyConn = RunLoop.Heartbeat:Connect(function()
		if not Running or not Cfg.Fly then
			return
		end
		if not FlyBV or not FlyBV.Parent then
			return
		end
		local cam = getCam()
		if not cam then
			return
		end
		local cf = cam.CFrame
		local move = Vector3.zero
		if InputSvc:IsKeyDown(Enum.KeyCode.W) then
			move += cf.LookVector
		end
		if InputSvc:IsKeyDown(Enum.KeyCode.S) then
			move -= cf.LookVector
		end
		if InputSvc:IsKeyDown(Enum.KeyCode.A) then
			move -= cf.RightVector
		end
		if InputSvc:IsKeyDown(Enum.KeyCode.D) then
			move += cf.RightVector
		end
		if InputSvc:IsKeyDown(Enum.KeyCode.Space) then
			move += Vector3.yAxis
		end
		if InputSvc:IsKeyDown(Enum.KeyCode.LeftControl) then
			move -= Vector3.yAxis
		end
		if move.Magnitude > 0 then
			FlyBV.Velocity = move.Unit * Cfg.FlySpeed
		else
			FlyBV.Velocity = Vector3.zero
		end
		if FlyBG and FlyBG.Parent then
			FlyBG.CFrame = cf
		end
	end)
end

local function setFlyState(state)
	Cfg.Fly = state == true
	if Cfg.Fly then
		startFlight()
	else
		stopFlight()
	end
end

local function readBackpackTools()
	local backpack = getBackpack()
	if not backpack then
		return {}
	end
	local names = {}
	for _, child in ipairs(backpack:GetChildren()) do
		if child:IsA("Tool") then
			names[#names + 1] = child.Name
		end
	end
	return names
end

local function getBackpackOrderText()
	if AppliedOrder ~= "" then
		return AppliedOrder
	end
	local names = readBackpackTools()
	table.sort(names)
	if #names == 0 then
		return "empty"
	end
	return table.concat(names, " > ")
end

local function isInventoryOpen()
	local ok, result = pcall(function()
		local gui = CoreGui:FindFirstChild("RobloxGui")
		local backpack = gui and gui:FindFirstChild("Backpack")
		if not backpack then
			return nil
		end
		local panel = backpack:FindFirstChild("Inventory") or backpack:FindFirstChild("Hotbar")
		if panel and panel:IsA("GuiObject") then
			return panel.Visible
		end
		return nil
	end)
	if ok then
		return result
	end
	return nil
end

local function toggleInventoryKey()
	local ok = pcall(function()
		VirtInput:SendKeyEvent(true, Enum.KeyCode.Backquote, false, game)
	end)
	if not ok then
		return false
	end
	task.wait(Tune.KeyWait)
	pcall(function()
		VirtInput:SendKeyEvent(false, Enum.KeyCode.Backquote, false, game)
	end)
	return true
end

local function waitRenderFrames()
	for _ = 1, Tune.RenderFrames do
		RunLoop.RenderStepped:Wait()
	end
end

local function sortBackpackItems()
	if SortingNow then
		if os.clock() - SortStarted < Tune.SortTimeout then
			return -1, "busy", ""
		end
		SortingNow = false
	end

	local backpack = getBackpack()
	local char = getChar()
	local hum = getHum()
	if not backpack or not char or not hum then
		return 0, "no backpack", ""
	end

	local held = char:FindFirstChildOfClass("Tool")

	if Cfg.FirstWeapon ~= "Auto" then
		local have = false
		for _, name in ipairs(readBackpackTools()) do
			if name == Cfg.FirstWeapon then
				have = true
				break
			end
		end
		if held and held.Name == Cfg.FirstWeapon then
			have = true
		end
		if not have then
			return 0, "missing first", ""
		end
	end

	local function cmp(a, b)
		local ra = rankTool(a.Name)
		local rb = rankTool(b.Name)
		if ra == rb then
			return a.Name < b.Name
		end
		return ra < rb
	end

	local all = {}
	for _, child in ipairs(backpack:GetChildren()) do
		if child:IsA("Tool") then
			all[#all + 1] = child
		end
	end
	if held then
		all[#all + 1] = held
	end
	if #all < 2 then
		return 0, "only one tool", ""
	end

	local ordered = table.clone(all)
	table.sort(ordered, cmp)

	local names = {}
	for _, tool in ipairs(ordered) do
		names[#names + 1] = tool.Name
	end
	local wanted = table.concat(names, " > ")

	SortingNow = true
	SortStarted = os.clock()
	local opened = false
	local moved = {}
	local count = 0
	local reason = "ok"

	local ok = pcall(function()
		if Cfg.SortOpenInventory and isInventoryOpen() ~= true then
			if toggleInventoryKey() then
				opened = true
				task.wait(Tune.SortOpenWait)
			end
		end

		pcall(function()
			hum:UnequipTools()
		end)
		task.wait(Tune.SortEquipWait)

		local tools = {}
		for _, child in ipairs(backpack:GetChildren()) do
			if child:IsA("Tool") then
				tools[#tools + 1] = child
			end
		end
		if #tools < 2 then
			reason = "only one tool"
			return
		end

		table.sort(tools, cmp)

		for _, tool in ipairs(tools) do
			moved[#moved + 1] = tool
			tool.Parent = nil
		end
		waitRenderFrames()
		task.wait(Tune.SortClearWait)
		waitRenderFrames()

		for _, tool in ipairs(tools) do
			tool.Parent = backpack
			waitRenderFrames()
			task.wait(Tune.SortInsertWait)
		end
		task.wait(Tune.SortSettleWait)

		toggleInventoryKey()
		task.wait(Tune.SortRefreshWait)
		toggleInventoryKey()
		task.wait(Tune.SortRefreshWait)
		waitRenderFrames()

		count = #tools
	end)

	pcall(function()
		for _, tool in ipairs(moved) do
			if tool and tool.Parent == nil then
				tool.Parent = backpack
				RunLoop.Heartbeat:Wait()
			end
		end
	end)

	pcall(function()
		if opened then
			task.wait(Tune.SortCloseWait)
			toggleInventoryKey()
		end
	end)
	SortingNow = false

	if not ok then
		return 0, "error", ""
	end
	if count > 0 then
		AppliedOrder = wanted
	end
	return count, reason, getBackpackOrderText()
end

local function computeBackpackSig()
	local names = readBackpackTools()
	local char = getChar()
	local held = char and char:FindFirstChildOfClass("Tool")
	if held then
		names[#names + 1] = held.Name
	end
	table.sort(names)
	return table.concat(names, "|")
end

local function getEspFolder()
	if EspFolder and EspFolder.Parent then
		return EspFolder
	end
	EspFolder = Instance.new("Folder")
	EspFolder.Name = "BrN_PL_ESP"
	EspFolder.Parent = Wk
	return EspFolder
end

local function getTeamEspColor(player)
	local teamName = player.Team and player.Team.Name
	if teamName == "Guards" then
		return hexToColor(Cfg.ColorGuard)
	end
	if teamName == "Inmates" then
		return hexToColor(Cfg.ColorInmate)
	end
	if teamName == "Criminals" then
		return hexToColor(Cfg.ColorCriminal)
	end
	return hexToColor(Cfg.ColorNeutral)
end

local function clearEspVisuals(entry)
	if entry.highlight then
		entry.highlight:Destroy()
	end
	if entry.billboard then
		entry.billboard:Destroy()
	end
end

local function createBillboardLabels(container, adornee)
	local billboard = Instance.new("BillboardGui")
	billboard.Adornee = adornee
	billboard.Size = UDim2.fromOffset(Look.LabelWidth, Look.LabelHeight)
	billboard.StudsOffset = Vector3.new(0, Look.LabelLift, 0)
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.MaxDistance = Look.LabelRange
	billboard.Parent = container

	local name = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.Position = UDim2.fromOffset(0, 0)
	name.Size = UDim2.new(1, 0, 0, Look.NameHeight)
	name.Font = Enum.Font.GothamBold
	name.TextSize = Look.NameSize
	name.TextColor3 = Color3.new(1, 1, 1)
	name.TextStrokeColor3 = Color3.new(0, 0, 0)
	name.TextStrokeTransparency = 0
	name.Text = ""
	name.Parent = billboard

	local info = Instance.new("TextLabel")
	info.BackgroundTransparency = 1
	info.Position = UDim2.fromOffset(0, Look.InfoOffset)
	info.Size = UDim2.new(1, 0, 0, Look.InfoHeight)
	info.Font = Enum.Font.GothamMedium
	info.TextSize = Look.InfoSize
	info.TextColor3 = Color3.fromRGB(240, 240, 240)
	info.TextStrokeColor3 = Color3.new(0, 0, 0)
	info.TextStrokeTransparency = 0
	info.Text = ""
	info.Parent = billboard

	return billboard, name, info
end

local function refreshPlayerEsp()
	local container = getEspFolder()
	local wanted = {}
	local root = getRoot()
	local origin = root and root.Position or Vector3.zero

	if Cfg.ESP then
		for _, player in ipairs(PlrSvc:GetPlayers()) do
			if player ~= Me then
				local char = player.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart")
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				if hrp and hum and hum.Health > 0 then
					wanted[player] = {
						char = char,
						hrp = hrp,
						hum = hum,
						dist = (hrp.Position - origin).Magnitude,
					}
				end
			end
		end
	end

	for player, entry in pairs(PlayerEspMap) do
		if not wanted[player] then
			clearEspVisuals(entry)
			PlayerEspMap[player] = nil
		end
	end

	for player, info in pairs(wanted) do
		local entry = PlayerEspMap[player]
		if not entry then
			local highlight = Instance.new("Highlight")
			highlight.Adornee = info.char
			highlight.FillTransparency = Look.PlayerFill
			highlight.OutlineTransparency = 0
			highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			highlight.Parent = container
			local billboard, nameLabel, infoLabel = createBillboardLabels(container, info.hrp)
			entry = {
				highlight = highlight,
				billboard = billboard,
				name = nameLabel,
				info = infoLabel,
				char = info.char,
			}
			PlayerEspMap[player] = entry
		end

		if entry.char ~= info.char then
			entry.highlight.Adornee = info.char
			entry.char = info.char
		end
		entry.billboard.Adornee = info.hrp

		local color = getTeamEspColor(player)
		entry.highlight.FillColor = color
		entry.highlight.OutlineColor = color
		entry.name.TextColor3 = color

		entry.billboard.Enabled = Cfg.ESPPanel
		if Cfg.ESPPanel then
			entry.name.Visible = Cfg.ESPName
			entry.name.Text = player.Name

			local parts = {}
			if Cfg.ESPHealthText then
				parts[#parts + 1] = string.format("%d HP", math.floor(math.max(0, info.hum.Health)))
			end
			if Cfg.ESPTool then
				local tool = info.char:FindFirstChildOfClass("Tool")
				parts[#parts + 1] = tool and tool.Name or "unarmed"
			end
			if Cfg.ESPDistance then
				parts[#parts + 1] = string.format("%d st", math.floor(info.dist))
			end
			entry.info.Text = table.concat(parts, "  |  ")
			entry.info.Visible = #parts > 0

			if Cfg.ESPName and #parts > 0 then
				entry.billboard.Size = UDim2.fromOffset(Look.LabelWidth, Look.LabelHeight)
				entry.info.Position = UDim2.fromOffset(0, Look.InfoOffset)
			elseif Cfg.ESPName then
				entry.billboard.Size = UDim2.fromOffset(Look.LabelWidth, Look.NameHeight + 2)
			else
				entry.billboard.Size = UDim2.fromOffset(Look.LabelWidth, Look.NameHeight)
				entry.info.Position = UDim2.fromOffset(0, 0)
			end
		end
	end
end

local function listWorkspaceVehicles()
	local out = {}
	local seen = {}
	local function consider(model)
		if not model:IsA("Model") or seen[model] then
			return
		end
		local seat = model:FindFirstChildWhichIsA("VehicleSeat", true)
			or model:FindFirstChildWhichIsA("DriveSeat", true)
		if not seat then
			return
		end
		seen[model] = true
		out[#out + 1] = { model = model, part = seat }
	end
	for _, folderName in ipairs({ "Vehicles", "CarContainer" }) do
		local folder = Wk:FindFirstChild(folderName)
		if folder then
			for _, model in ipairs(folder:GetChildren()) do
				consider(model)
			end
		end
	end
	for _, model in ipairs(Wk:GetChildren()) do
		consider(model)
	end
	return out
end

local function refreshVehicleEsp()
	local container = getEspFolder()
	local wanted = {}
	local root = getRoot()
	local origin = root and root.Position or Vector3.zero

	if Cfg.VehicleESP then
		for _, item in ipairs(listWorkspaceVehicles()) do
			if item.part.Parent then
				wanted[item.model] = {
					part = item.part,
					dist = (item.part.Position - origin).Magnitude,
				}
			end
		end
	end

	for model, entry in pairs(VehicleEspMap) do
		if not wanted[model] then
			clearEspVisuals(entry)
			VehicleEspMap[model] = nil
		end
	end

	local color = hexToColor(Cfg.ColorVehicle)
	for model, info in pairs(wanted) do
		local entry = VehicleEspMap[model]
		if not entry then
			local highlight = Instance.new("Highlight")
			highlight.Adornee = model
			highlight.FillTransparency = Look.VehicleFill
			highlight.OutlineTransparency = 0
			highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			highlight.Parent = container
			local billboard, nameLabel, infoLabel = createBillboardLabels(container, info.part)
			entry = {
				highlight = highlight,
				billboard = billboard,
				name = nameLabel,
				info = infoLabel,
			}
			VehicleEspMap[model] = entry
		end
		entry.billboard.Adornee = info.part
		entry.highlight.FillColor = color
		entry.highlight.OutlineColor = color
		entry.name.TextColor3 = color
		entry.name.Text = model.Name
		entry.info.Text = string.format("%d st", math.floor(info.dist))
		entry.billboard.Enabled = true
	end
end

local function clearAllEsp()
	for player, entry in pairs(PlayerEspMap) do
		clearEspVisuals(entry)
		PlayerEspMap[player] = nil
	end
	for model, entry in pairs(VehicleEspMap) do
		clearEspVisuals(entry)
		VehicleEspMap[model] = nil
	end
	if EspFolder then
		EspFolder:Destroy()
		EspFolder = nil
	end
end

local function runStreamAssist()
	if not Wk.StreamingEnabled then
		return
	end
	local root = getRoot()
	if root then
		pcall(function()
			Me:RequestStreamAroundAsync(root.Position)
		end)
	end
	local count = 0
	for player in pairs(PlayerEspMap) do
		if count >= Tune.StreamTargets then
			break
		end
		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if hrp then
			count += 1
			pcall(function()
				Me:RequestStreamAroundAsync(hrp.Position)
			end)
		end
	end
end

local function cacheLighting()
	if LightSaved then
		return
	end
	LightSaved = {
		TimeOfDay = LightSvc.TimeOfDay,
		Brightness = LightSvc.Brightness,
		Ambient = LightSvc.Ambient,
		OutdoorAmbient = LightSvc.OutdoorAmbient,
		FogEnd = LightSvc.FogEnd,
		FogStart = LightSvc.FogStart,
	}
end

local function restoreLighting()
	if not LightSaved then
		return
	end
	pcall(function()
		LightSvc.TimeOfDay = LightSaved.TimeOfDay
		LightSvc.Brightness = LightSaved.Brightness
		LightSvc.Ambient = LightSaved.Ambient
		LightSvc.OutdoorAmbient = LightSaved.OutdoorAmbient
		LightSvc.FogEnd = LightSaved.FogEnd
		LightSvc.FogStart = LightSaved.FogStart
	end)
end

local function applyLighting()
	if Cfg.Day then
		LightSvc.TimeOfDay = Tune.DayTime
		LightSvc.Brightness = Look.DayBrightness
		LightSvc.Ambient = Look.DayAmbient
		LightSvc.OutdoorAmbient = Look.DayAmbient
		LightSvc.FogEnd = Look.ClearFog
		LightSvc.FogStart = Look.ClearFog
	elseif Cfg.Night then
		LightSvc.TimeOfDay = Tune.NightTime
		LightSvc.Brightness = Look.NightBrightness
		LightSvc.Ambient = Look.NightAmbient
		LightSvc.OutdoorAmbient = Look.NightAmbient
	end
end

local function updateFovCircle()
	if not (Cfg.SilentAim and Cfg.ShowFOV and not Cfg.Silent360) then
		if FovCircle then
			FovCircle.Visible = false
		end
		return
	end
	local cam = getCam()
	if not cam then
		return
	end
	if not (FovGui and FovGui.Parent) then
		FovGui = Instance.new("ScreenGui")
		FovGui.IgnoreGuiInset = true
		FovGui.ResetOnSpawn = false
		FovGui.DisplayOrder = 999
		FovGui.Parent = Me:FindFirstChildOfClass("PlayerGui")

		FovCircle = Instance.new("Frame")
		FovCircle.BackgroundTransparency = 1
		FovCircle.AnchorPoint = Vector2.new(0.5, 0.5)
		FovCircle.Parent = FovGui

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = FovCircle

		local stroke = Instance.new("UIStroke")
		stroke.Thickness = Look.FovStroke
		stroke.Color = Color3.new(1, 1, 1)
		stroke.Transparency = Look.FovStrokeAlpha
		stroke.Parent = FovCircle
	end
	local radius = Cfg.SilentFOV
	FovCircle.Size = UDim2.fromOffset(radius * 2, radius * 2)
	FovCircle.Position = UDim2.fromOffset(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
	FovCircle.Visible = true
end

local function destroyFovCircle()
	if FovGui then
		FovGui:Destroy()
		FovGui = nil
		FovCircle = nil
	end
end

local function isPartVisible(char, part)
	local cam = getCam()
	if not cam then
		return true
	end
	RayParams.FilterDescendantsInstances = { getChar() or Wk }
	local origin = cam.CFrame.Position
	local hit = Wk:Raycast(origin, part.Position - origin, RayParams)
	return (not hit) or (hit.Instance and hit.Instance:IsDescendantOf(char))
end

local function getPriorityTeam()
	if Cfg.Priority ~= "Auto" then
		return Cfg.Priority
	end
	local mine = Me.Team and Me.Team.Name
	if mine == "Guards" then
		return "Criminals"
	end
	if mine == "Criminals" or mine == "Inmates" then
		return "Guards"
	end
	return "None"
end

local function resolveTargetPart(char, partName)
	local part = char:FindFirstChild(partName)
	if part and part:IsA("BasePart") then
		return part
	end
	for _, name in ipairs({ "Head", "HumanoidRootPart", "Torso", "UpperTorso" }) do
		local fallback = char:FindFirstChild(name)
		if fallback and fallback:IsA("BasePart") then
			return fallback
		end
	end
	return nil
end

local function validateCandidate(player, partName)
	if player == Me then
		return nil
	end
	local char = player.Character
	if not char then
		return nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return nil
	end
	if not char:FindFirstChild("HumanoidRootPart") then
		return nil
	end
	if char:FindFirstChildOfClass("ForceField") then
		return nil
	end
	if Cfg.TeamCheck and player.Team and player.Team == Me.Team then
		return nil
	end
	return resolveTargetPart(char, partName), char
end

local function computeAimPoint(part)
	if Cfg.Predict then
		return part.Position + part.AssemblyLinearVelocity * Cfg.PredictAmount
	end
	return part.Position
end

local function updateSilentTarget()
	if not Cfg.SilentAim then
		AimTarget = nil
		SilentData.position = nil
		SilentData.origin = nil
		return
	end
	local cam = getCam()
	if not cam then
		AimTarget = nil
		return
	end

	local root = getRoot()
	local myPos = root and root.Position or cam.CFrame.Position
	local center = cam.ViewportSize / 2
	local fov = math.max(1, Cfg.SilentFOV)
	local priority = getPriorityTeam()
	local ignoreFov = Cfg.Silent360
	local byDistance = Cfg.TargetMode == "Distance"
	local wallCheck = Cfg.WallCheck

	if not byDistance and AimTarget then
		local part = validateCandidate(AimTarget, Cfg.TargetPart)
		if part then
			local teamName = AimTarget.Team and AimTarget.Team.Name
			local allowed = not (Cfg.OnlyPriority and priority ~= "None" and teamName ~= priority)
			if allowed then
				local screen, onScreen = cam:WorldToViewportPoint(part.Position)
				if onScreen then
					local offset = (Vector2.new(screen.X, screen.Y) - center).Magnitude
					if ignoreFov or offset <= fov * Tune.LockFovScale then
						if not wallCheck or isPartVisible(AimTarget.Character, part) then
							SilentData.position = computeAimPoint(part)
							SilentData.origin = cam.CFrame.Position
							return
						end
					end
				end
			end
		end
		AimTarget = nil
	end

	local best, bestScore, bestPart = nil, math.huge, nil
	for _, player in ipairs(PlrSvc:GetPlayers()) do
		local part, char = validateCandidate(player, Cfg.TargetPart)
		if part then
			local teamName = player.Team and player.Team.Name
			if not (Cfg.OnlyPriority and priority ~= "None" and teamName ~= priority) then
				local screen, onScreen = cam:WorldToViewportPoint(part.Position)
				if onScreen then
					local offset = (Vector2.new(screen.X, screen.Y) - center).Magnitude
					if ignoreFov or offset <= fov then
						local score
						if byDistance then
							score = (part.Position - myPos).Magnitude
							if wallCheck and not isPartVisible(char, part) then
								score = math.huge
							end
						else
							score = offset / fov
							if priority ~= "None" then
								if teamName == priority then
									score -= Tune.PriorityBonus
								else
									score += Tune.PriorityPenalty
								end
							end
							if Cfg.PreferArmed then
								local tool = char:FindFirstChildOfClass("Tool")
								if tool and GunSet[tool.Name] then
									score -= Tune.ArmedBonus
								end
							end
							if isPartVisible(char, part) then
								score -= Tune.VisibleBonus
							elseif wallCheck then
								score = math.huge
							end
						end
						if score < bestScore then
							best = player
							bestScore = score
							bestPart = part
						end
					end
				end
			end
		end
	end

	AimTarget = best
	if bestPart then
		SilentData.position = computeAimPoint(bestPart)
		SilentData.origin = cam.CFrame.Position
	else
		SilentData.position = nil
		SilentData.origin = nil
	end
end

local function installSilentHook()
	if SilentHooked then
		return true
	end
	if type(hookmetamethod) ~= "function" or type(getnamecallmethod) ~= "function" then
		return false
	end
	local original
	local wrapper = function(self, ...)
		if getnamecallmethod() == "ViewportPointToRay" and Running and Cfg.SilentAim then
			local goal = SilentData.position
			local origin = SilentData.origin
			if goal and origin and self == getCam() then
				if math.random(1, Tune.ChanceRoll) <= Cfg.SilentChance then
					SilentHits += 1
					return Ray.new(origin, (goal - origin).Unit)
				end
			end
		end
		return original(self, ...)
	end
	if type(newcclosure) == "function" then
		local ok, wrapped = pcall(newcclosure, wrapper)
		if ok and wrapped then
			wrapper = wrapped
		end
	end
	local ok = pcall(function()
		original = hookmetamethod(game, "__namecall", wrapper)
	end)
	if ok and original then
		SilentHooked = true
		return true
	end
	return false
end

local function detectGiverKind(part)
	local ok, name = pcall(function()
		return part.Parent.Parent.Name
	end)
	if ok and (name == "giver" or name == "single" or name == "buttons") then
		return "ITEM"
	end
	return "TAG"
end

local function scanItemGivers()
	GiversMap = {}
	local function add(model)
		local toolName = model:GetAttribute("ToolName") or model.Name
		if type(toolName) ~= "string" or GiversMap[toolName] then
			return
		end
		local part = model:FindFirstChildWhichIsA("BasePart", true)
		if part then
			GiversMap[toolName] = { model = model, part = part }
		end
	end
	for _, tag in ipairs({ "Giver", "TouchGiver" }) do
		for _, model in ipairs(TagSvc:GetTagged(tag)) do
			add(model)
		end
	end
	local items = Wk:FindFirstChild("Prison_ITEMS")
	local folder = items and items:FindFirstChild("giver")
	if folder then
		for _, model in ipairs(folder:GetChildren()) do
			add(model)
		end
	end
	local names = {}
	for name in pairs(GiversMap) do
		names[#names + 1] = name
	end
	table.sort(names, function(a, b)
		local ra = rankTool(a)
		local rb = rankTool(b)
		if ra == rb then
			return a < b
		end
		return ra < rb
	end)
	if #names == 0 then
		names = { "none found" }
	end
	return names
end

local function playerHasTool(name)
	local backpack = getBackpack()
	if backpack and backpack:FindFirstChild(name) then
		return true
	end
	local char = getChar()
	return char ~= nil and char:FindFirstChild(name) ~= nil
end

local function canTeamUseGiver(model)
	if TagSvc:HasTag(model, "Team_Any") then
		return true
	end
	local teamName = Me.Team and Me.Team.Name
	return teamName ~= nil and TagSvc:HasTag(model, "Team_" .. teamName)
end

local function grabSingleItem(toolName)
	if GettingGun then
		return
	end
	GettingGun = true

	local char = getChar()
	local root = getRoot()
	if not (char and root and getHum()) then
		pushNotice("Get Item", "No character found.", 3)
		GettingGun = false
		return
	end

	if char:FindFirstChildOfClass("ForceField") then
		pushNotice("Get Item", "Waiting for spawn protection to drop...", 4)
		local deadline = os.clock() + Tune.GiverSpawnTimeout
		while os.clock() < deadline do
			task.wait(Tune.GiverSpawnPoll)
			char = getChar()
			if not char or not char:FindFirstChildOfClass("ForceField") then
				break
			end
		end
		char = getChar()
		root = getRoot()
		if not (char and root and getHum()) or char:FindFirstChildOfClass("ForceField") then
			pushNotice("Get Item", "Spawn protection still active.", 5)
			GettingGun = false
			return
		end
	end

	if playerHasTool(toolName) then
		pushNotice("Get Item", "You already have " .. toolName .. ".", 3)
		GettingGun = false
		return
	end

	local entry = GiversMap[toolName]
	if not entry or not entry.part.Parent then
		pushNotice("Get Item", "No giver for " .. toolName .. ". Try Rescan.", 5)
		GettingGun = false
		return
	end

	if not canTeamUseGiver(entry.model) then
		pushNotice("Get Item", toolName .. " is restricted to another team.", 5)
		GettingGun = false
		return
	end

	local part, model = entry.part, entry.model
	local saved = root.CFrame
	local wasFlying = Cfg.Fly
	setFlyState(false)

	local lift = Vector3.new(0, Tune.TeleportLift, 0)
	local function place()
		pcall(function()
			root.CFrame = CFrame.new(part.Position + lift)
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end)
	end
	local function fireItem()
		if InteractRemote then
			pcall(function()
				InteractRemote:InvokeServer(part)
			end)
		end
	end
	local function fireTag()
		if GiverRemote then
			pcall(function()
				GiverRemote:FireServer(model)
			end)
		end
	end

	place()
	task.wait(Tune.GiverPlaceWait)

	local kind = detectGiverKind(part)
	if kind == "ITEM" then
		fireItem()
	else
		fireTag()
	end
	task.wait(Tune.GiverFireWait)

	if not playerHasTool(toolName) then
		place()
		task.wait(Tune.GiverRetryWait)
		if kind == "ITEM" then
			fireTag()
		else
			fireItem()
		end
		task.wait(Tune.GiverFireWait)
	end

	pcall(function()
		root.CFrame = saved
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end)
	task.wait(Tune.GiverReturnWait)
	if wasFlying then
		setFlyState(true)
	end
	GettingGun = false

	if playerHasTool(toolName) then
		pushNotice("Get Item", "Grabbed " .. toolName .. ".", 3)
		BackpackSig = ""
	else
		pushNotice("Get Item", "Giver did not hand over " .. toolName .. ".", 5)
	end
end

local function grabAllItems()
	if GettingGun then
		return
	end
	local names = {}
	for name in pairs(GiversMap) do
		names[#names + 1] = name
	end
	table.sort(names, function(a, b)
		local ra = rankTool(a)
		local rb = rankTool(b)
		if ra == rb then
			return a < b
		end
		return ra < rb
	end)
	for _, name in ipairs(names) do
		if not playerHasTool(name) then
			grabSingleItem(name)
			task.wait(Tune.GiverAllGap)
		end
	end
	pushNotice("Get Item", "Finished grabbing available items.", 4)
end

local function switchPlayerTeam(teamName)
	if not TeamRemote then
		pushNotice("Team", "Team remote not found.", 4)
		return
	end
	local team = TeamSvc:FindFirstChild(teamName)
	if not team then
		pushNotice("Team", "No team named " .. teamName .. ".", 4)
		return
	end
	task.spawn(function()
		if teamName == "Guards" then
			local neutral = TeamSvc:FindFirstChild("Neutral")
			if neutral and Me.Team ~= neutral then
				pcall(function()
					TeamRemote:InvokeServer(neutral, 1)
				end)
				task.wait(Tune.ServerDelay)
			end
		end
		pcall(function()
			TeamRemote:InvokeServer(team, 1)
		end)
		task.wait(Tune.ServerDelay)
		pushNotice("Team", "Now on: " .. (Me.Team and Me.Team.Name or "none"), 4)
	end)
end

local function buildLocationList()
	LocationsList = {}
	local seen = {}
	local lift = Vector3.new(0, Tune.TeleportLift, 0)
	local function add(label, position)
		local key = label .. string.format("|%.0f,%.0f,%.0f", position.X, position.Y, position.Z)
		if seen[key] then
			return
		end
		seen[key] = true
		LocationsList[#LocationsList + 1] = { label = label, position = position }
	end

	local spawns = Wk:FindFirstChild("Prison_spawn")
	if spawns then
		for _, area in ipairs(spawns:GetChildren()) do
			local count = 0
			for _, item in ipairs(area:GetDescendants()) do
				if item:IsA("SpawnLocation") then
					count += 1
					local label = area.Name
					if count > 1 then
						label = label .. " " .. count
					end
					add(label, item.Position + lift)
				end
			end
		end
	end

	for _, name in ipairs({ "Criminals Spawn", "NEUTRAL SPAWNLOCATIONS" }) do
		local model = Wk:FindFirstChild(name)
		if model then
			local base = name == "Criminals Spawn" and "Criminal Base" or "Neutral Spawn"
			local count = 0
			for _, item in ipairs(model:GetDescendants()) do
				if item:IsA("SpawnLocation") then
					count += 1
					local label = base
					if count > 1 then
						label = label .. " " .. count
					end
					add(label, item.Position + lift)
				end
			end
		end
	end

	local items = Wk:FindFirstChild("Prison_ITEMS")
	local buttons = items and items:FindFirstChild("buttons")
	if buttons then
		local counts = {}
		for _, group in ipairs(buttons:GetChildren()) do
			counts[group.Name] = (counts[group.Name] or 0) + 1
			local part = group:FindFirstChildWhichIsA("BasePart", true)
			if part then
				local label = group.Name
				if counts[group.Name] > 1 then
					label = label .. " " .. counts[group.Name]
				end
				add(label, part.Position + lift)
			end
		end
	end

	local racks = {}
	for _, model in ipairs(Wk:GetChildren()) do
		if model:IsA("Model") and (model.Name == "Gun racks" or model.Name == "SWAT gun rack") then
			racks[model.Name] = (racks[model.Name] or 0) + 1
			local part = model:FindFirstChildWhichIsA("BasePart", true)
			if part then
				local base = model.Name == "SWAT gun rack" and "SWAT Rack" or "Gun Rack"
				local label = base
				if racks[model.Name] > 1 then
					label = label .. " " .. racks[model.Name]
				end
				add(label, part.Position + lift)
			end
		end
	end

	table.sort(LocationsList, function(a, b)
		return a.label < b.label
	end)
	local names = {}
	for _, entry in ipairs(LocationsList) do
		names[#names + 1] = entry.label
	end
	if #names == 0 then
		names = { "none found" }
	end
	return names
end

local function teleportToPoint(position)
	local hrp = getRoot()
	if not hrp then
		pushNotice("Teleport", "No character found.", 3)
		return
	end
	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.CFrame = CFrame.new(position)
end

---------------------------------------------------------------- Rayfield UI Setup
pcall(setthreadidentity, 8)
Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

local Window = Rayfield:CreateWindow({
	Name = "BrN Hub | Prison Life",
	Icon = 0,
	LoadingTitle = "BrN Hub",
	LoadingSubtitle = "discord.gg/q7sQ33AHH2",
	Theme = "Default",
	DisableRayfieldPrompts = false,
	DisableBuildWarnings = false,
	ConfigurationSaving = {
		Enabled = true,
		FolderName = "BrNHub",
		FileName = "PrisonLife_v1",
	},
	Discord = {
		Enabled = true,
		Invite = "q7sQ33AHH2",
		RememberJoins = true,
	},
	KeySystem = false,
})

local pages = {}
for _, tabName in ipairs({ "Main", "Combat", "Visuals", "Movement", "Weapons", "Teleport", "Server" }) do
	pages[tabName] = Window:CreateTab(tabName, nil)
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
	local obj
	pcall(function()
		obj = p:CreateToggle({
			Name = name,
			CurrentValue = defVal == true,
			Flag = flag,
			Callback = function(v) if cb then cb(v) end end,
		})
	end)
	return obj
end

local function dd(page, name, options, defVal, flag, cb)
	local p = pages[page]
	local obj
	pcall(function()
		obj = p:CreateDropdown({
			Name = name,
			Options = options,
			CurrentOption = { defVal },
			MultipleOptions = false,
			Flag = flag,
			Callback = function(opt)
				local chosen = type(opt) == "table" and opt[1] or opt
				if cb then cb(chosen) end
			end,
		})
	end)
	return obj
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
			Callback = function(v) if cb then cb(v) end end,
		})
	end)
end

local function btn(page, name, cb)
	local p = pages[page]
	pcall(function()
		p:CreateButton({
			Name = name,
			Callback = function() task.spawn(cb) end,
		})
	end)
end

local function kb(page, name, defKey, flag, cb)
	local p = pages[page]
	if not p or not p.CreateKeybind then return end
	pcall(function()
		p:CreateKeybind({
			Name = name,
			CurrentKeybind = defKey,
			HoldToInteract = false,
			Flag = flag,
			Callback = function() if cb then cb() end end,
		})
	end)
end

local function cp(page, name, defColor, flag, cb)
	local p = pages[page]
	if not p or not p.CreateColorPicker then return end
	pcall(function()
		p:CreateColorPicker({
			Name = name,
			Color = defColor,
			Flag = flag,
			Callback = function(col) if cb then cb(col) end end,
		})
	end)
end

-- Main Tab
sec("Main", "BrN Hub Information")
lbl("Main", "BrN Hub | Prison Life (v" .. BrN_PL_Ver .. ") - discord.gg/q7sQ33AHH2")
lbl("Main", "Client-side combat, visuals, movement & item utilities.")
btn("Main", "Copy Discord Invite", function()
	local invite = "https://discord.gg/q7sQ33AHH2"
	if type(setclipboard) == "function" then
		setclipboard(invite)
		pushNotice("Discord", "Invite link copied to clipboard!", 3)
	else
		pushNotice("Discord", "Link: " .. invite, 8)
	end
end)

sec("Main", "Team Switch")
btn("Main", "Become Guard", function()
	switchPlayerTeam("Guards")
end)
btn("Main", "Become Inmate", function()
	switchPlayerTeam("Inmates")
end)
btn("Main", "Become Neutral", function()
	switchPlayerTeam("Neutral")
end)

-- Combat Tab (reordered: Silent Aim first, then Hitbox Expander)
sec("Combat", "Silent Aim")
tgl("Combat", "Silent Aim", "BrN_PL_SilentAim", Cfg.SilentAim, function(state)
	Cfg.SilentAim = state
	if state and not installSilentHook() then
		Cfg.SilentAim = false
		pushNotice("Silent Aim", "Not supported on this executor.", 6)
	end
	updateFovCircle()
end)
dd("Combat", "Target Selection", { "Distance", "Crosshair" }, Cfg.TargetMode, "BrN_PL_TargetMode", function(value)
	Cfg.TargetMode = value
	AimTarget = nil
end)
dd("Combat", "Target Part", { "Head", "HumanoidRootPart", "Torso", "UpperTorso", "LowerTorso" }, Cfg.TargetPart, "BrN_PL_TargetPart", function(value)
	Cfg.TargetPart = value
end)
sld("Combat", "Silent FOV", 20, 800, Cfg.SilentFOV, 5, "BrN_PL_SilentFOV", function(value)
	Cfg.SilentFOV = value
	updateFovCircle()
end)
sld("Combat", "Hit Chance", 1, 100, Cfg.SilentChance, 1, "BrN_PL_SilentChance", function(value)
	Cfg.SilentChance = value
end)
tgl("Combat", "Ignore FOV (360)", "BrN_PL_Silent360", Cfg.Silent360, function(state)
	Cfg.Silent360 = state
	updateFovCircle()
end)
dd("Combat", "Priority Team", { "Auto", "Guards", "Criminals", "Inmates", "None" }, Cfg.Priority, "BrN_PL_Priority", function(value)
	Cfg.Priority = value
	AimTarget = nil
end)
tgl("Combat", "Only Priority Team", "BrN_PL_OnlyPriority", Cfg.OnlyPriority, function(state)
	Cfg.OnlyPriority = state
	AimTarget = nil
end)
tgl("Combat", "Prefer Armed", "BrN_PL_PreferArmed", Cfg.PreferArmed, function(state)
	Cfg.PreferArmed = state
end)
tgl("Combat", "Team Check", "BrN_PL_TeamCheck", Cfg.TeamCheck, function(state)
	Cfg.TeamCheck = state
	AimTarget = nil
end)
tgl("Combat", "Wall Check", "BrN_PL_WallCheck", Cfg.WallCheck, function(state)
	Cfg.WallCheck = state
end)
tgl("Combat", "Velocity Prediction", "BrN_PL_Predict", Cfg.Predict, function(state)
	Cfg.Predict = state
end)
sld("Combat", "Prediction Strength", 0.01, 0.25, Cfg.PredictAmount, 0.01, "BrN_PL_PredictAmount", function(value)
	Cfg.PredictAmount = value
end)
tgl("Combat", "Show FOV Circle", "BrN_PL_ShowFOV", Cfg.ShowFOV, function(state)
	Cfg.ShowFOV = state
	updateFovCircle()
end)
btn("Combat", "Silent Aim Status", function()
	local dist = "-"
	local root = getRoot()
	if AimTarget and root then
		local hrp = AimTarget.Character and AimTarget.Character:FindFirstChild("HumanoidRootPart")
		if hrp then
			dist = string.format("%.0f st", (hrp.Position - root.Position).Magnitude)
		end
	end
	pushNotice("Silent Aim", string.format("Active=%s | Hits=%d | Mode=%s | Target=%s (%s)",
		tostring(SilentHooked), SilentHits, Cfg.TargetMode,
		AimTarget and AimTarget.Name or "none", dist), 7)
end)

sec("Combat", "Hitbox Expander")
tgl("Combat", "Hitbox Expander", "BrN_PL_Hitbox", Cfg.Hitbox, function(state)
	Cfg.Hitbox = state
	updateHitboxes()
end)
sld("Combat", "Hitbox Size", 2, 12, Cfg.HitboxSize, 0.5, "BrN_PL_HitboxSize", function(value)
	Cfg.HitboxSize = value
	updateHitboxes()
end)
sld("Combat", "Hitbox Transparency", 0, 1, Cfg.HitboxTransparency, 0.05, "BrN_PL_HitboxTransparency", function(value)
	Cfg.HitboxTransparency = value
	updateHitboxes()
end)
tgl("Combat", "Hitbox Team Check", "BrN_PL_HitboxTeamCheck", Cfg.HitboxTeamCheck, function(state)
	Cfg.HitboxTeamCheck = state
	updateHitboxes()
end)
tgl("Combat", "Skip Guards", "BrN_PL_HitboxSkipGuards", Cfg.HitboxSkipGuards, function(state)
	Cfg.HitboxSkipGuards = state
	updateHitboxes()
end)
tgl("Combat", "Skip Inmates", "BrN_PL_HitboxSkipInmates", Cfg.HitboxSkipInmates, function(state)
	Cfg.HitboxSkipInmates = state
	updateHitboxes()
end)
tgl("Combat", "Skip Criminals", "BrN_PL_HitboxSkipCriminals", Cfg.HitboxSkipCriminals, function(state)
	Cfg.HitboxSkipCriminals = state
	updateHitboxes()
end)
tgl("Combat", "Skip Spawn Protection", "BrN_PL_HitboxSkipForceField", Cfg.HitboxSkipForceField, function(state)
	Cfg.HitboxSkipForceField = state
	updateHitboxes()
end)
tgl("Combat", "Skip Friends", "BrN_PL_HitboxSkipFriends", Cfg.HitboxSkipFriends, function(state)
	Cfg.HitboxSkipFriends = state
	updateHitboxes()
end)
btn("Combat", "Hitbox Status", reportHitboxStatus)

-- Visuals Tab
sec("Visuals", "ESP")
tgl("Visuals", "Player ESP", "BrN_PL_ESP", Cfg.ESP, function(state)
	Cfg.ESP = state
	refreshPlayerEsp()
end)
tgl("Visuals", "Vehicle ESP", "BrN_PL_VehicleESP", Cfg.VehicleESP, function(state)
	Cfg.VehicleESP = state
	refreshVehicleEsp()
end)

sec("Visuals", "Labels")
tgl("Visuals", "Show Labels", "BrN_PL_ESPPanel", Cfg.ESPPanel, function(state)
	Cfg.ESPPanel = state
	refreshPlayerEsp()
end)
tgl("Visuals", "Name", "BrN_PL_ESPName", Cfg.ESPName, function(state)
	Cfg.ESPName = state
	refreshPlayerEsp()
end)
tgl("Visuals", "Health", "BrN_PL_ESPHealthText", Cfg.ESPHealthText, function(state)
	Cfg.ESPHealthText = state
	refreshPlayerEsp()
end)
tgl("Visuals", "Held Item", "BrN_PL_ESPTool", Cfg.ESPTool, function(state)
	Cfg.ESPTool = state
	refreshPlayerEsp()
end)
tgl("Visuals", "Distance", "BrN_PL_ESPDistance", Cfg.ESPDistance, function(state)
	Cfg.ESPDistance = state
	refreshPlayerEsp()
end)

sec("Visuals", "World")
tgl("Visuals", "Always Day", "BrN_PL_Day", Cfg.Day, function(state)
	Cfg.Day = state
	if state then
		Cfg.Night = false
		cacheLighting()
		applyLighting()
	elseif not Cfg.Night then
		restoreLighting()
	end
end)
tgl("Visuals", "Always Night", "BrN_PL_Night", Cfg.Night, function(state)
	Cfg.Night = state
	if state then
		Cfg.Day = false
		cacheLighting()
		applyLighting()
	elseif not Cfg.Day then
		restoreLighting()
	end
end)

sec("Visuals", "Team Colors")
cp("Visuals", "Guards", hexToColor(Cfg.ColorGuard), "BrN_PL_ColorGuard", function(color)
	Cfg.ColorGuard = colorToHex(color)
	refreshPlayerEsp()
end)
cp("Visuals", "Inmates", hexToColor(Cfg.ColorInmate), "BrN_PL_ColorInmate", function(color)
	Cfg.ColorInmate = colorToHex(color)
	refreshPlayerEsp()
end)
cp("Visuals", "Criminals", hexToColor(Cfg.ColorCriminal), "BrN_PL_ColorCriminal", function(color)
	Cfg.ColorCriminal = colorToHex(color)
	refreshPlayerEsp()
end)
cp("Visuals", "Neutral", hexToColor(Cfg.ColorNeutral), "BrN_PL_ColorNeutral", function(color)
	Cfg.ColorNeutral = colorToHex(color)
	refreshPlayerEsp()
end)
cp("Visuals", "Vehicles", hexToColor(Cfg.ColorVehicle), "BrN_PL_ColorVehicle", function(color)
	Cfg.ColorVehicle = colorToHex(color)
	refreshVehicleEsp()
end)

-- Movement Tab
sec("Movement", "Stats & Physics")
sld("Movement", "Walk Speed", 16, 120, Cfg.WalkSpeed, 1, "BrN_PL_WalkSpeed", function(value)
	Cfg.WalkSpeed = value
	applyMovementStats()
end)
sld("Movement", "Jump Height", 5.5, 60, Cfg.JumpHeight, 0.5, "BrN_PL_JumpHeight", function(value)
	Cfg.JumpHeight = value
	applyMovementStats()
end)
tgl("Movement", "Infinite Jump", "BrN_PL_InfJump", Cfg.InfJump, function(state)
	setInfJump(state)
end)
tgl("Movement", "Noclip", "BrN_PL_Noclip", Cfg.Noclip, function(state)
	Cfg.Noclip = state
	if state then
		applyCollisionBypass()
		applyNoclip()
	else
		restoreNoclip()
		restoreAllScripts()
	end
end)

sec("Movement", "Fly")
FlyToggleObj = tgl("Movement", "Fly", "BrN_PL_Fly", Cfg.Fly, function(state)
	setFlyState(state)
end)
kb("Movement", "Fly Keybind", "G", "BrN_PL_FlyBind", function()
	if FlyToggleObj and FlyToggleObj.Set then
		FlyToggleObj:Set(not Cfg.Fly)
	else
		setFlyState(not Cfg.Fly)
	end
end)
sld("Movement", "Fly Speed", 20, 200, Cfg.FlySpeed, 5, "BrN_PL_FlySpeed", function(value)
	Cfg.FlySpeed = value
end)

-- Weapons Tab (reordered: Item Giver first, then Inventory Order)
sec("Weapons", "Item Giver")
local GiverNames = scanItemGivers()
local SelectedGun = GiverNames[1]
local GunDropdownObj = dd("Weapons", "Select Item", GiverNames, SelectedGun, "BrN_PL_GunSelect", function(value)
	SelectedGun = value
end)
btn("Weapons", "Get Selected Item", function()
	grabSingleItem(SelectedGun)
end)
btn("Weapons", "Get All Available Items", function()
	grabAllItems()
end)
btn("Weapons", "Rescan Givers", function()
	GiverNames = scanItemGivers()
	SelectedGun = GiverNames[1]
	if GunDropdownObj and GunDropdownObj.Refresh then
		pcall(function()
			GunDropdownObj:Refresh(GiverNames, true)
		end)
	end
	pushNotice("Item Giver", "Found " .. #GiverNames .. " items.", 3)
end)

local WeaponValues = { "Auto" }
for _, name in ipairs(GunNames) do
	WeaponValues[#WeaponValues + 1] = name
end

sec("Weapons", "Inventory Order")
dd("Weapons", "First Weapon (Slot 1)", WeaponValues, Cfg.FirstWeapon, "BrN_PL_FirstWeapon", function(value)
	Cfg.FirstWeapon = value
	BackpackSig = ""
end)
tgl("Weapons", "Open Inventory While Sorting", "BrN_PL_SortOpenInventory", Cfg.SortOpenInventory, function(state)
	Cfg.SortOpenInventory = state
end)
tgl("Weapons", "Auto Sort Backpack", "BrN_PL_AutoSort", Cfg.AutoSort, function(state)
	Cfg.AutoSort = state
	BackpackSig = ""
end)
btn("Weapons", "Sort Backpack Now", function()
	local count, reason, order = sortBackpackItems()
	if count == -1 then
		pushNotice("Inventory", "Already sorting, wait a moment.", 3)
	elseif reason == "only one tool" then
		pushNotice("Inventory", "Only one tool in the backpack.", 3)
	elseif reason == "missing first" then
		pushNotice("Inventory", "You don't have " .. Cfg.FirstWeapon .. ". Sort skipped.", 6)
	elseif reason == "error" then
		pushNotice("Inventory", "Sort interrupted, weapons restored.", 5)
	else
		pushNotice("Inventory", "Order: " .. order, 6)
	end
	BackpackSig = computeBackpackSig()
end)
btn("Weapons", "Show Backpack Order", function()
	pushNotice("Backpack", getBackpackOrderText(), 8)
end)
btn("Weapons", "Toggle Inventory", function()
	if toggleInventoryKey() then
		pushNotice("Inventory", "Toggled.", 3)
	else
		pushNotice("Inventory", "Not available on this executor.", 4)
	end
end)

-- Teleport Tab
sec("Teleport", "Locations")
local LocationNames = buildLocationList()
local SelectedLocation = LocationNames[1]
local LocationDropdownObj = dd("Teleport", "Select Location", LocationNames, SelectedLocation, "BrN_PL_Location", function(value)
	SelectedLocation = value
end)
btn("Teleport", "Teleport to Location", function()
	for _, entry in ipairs(LocationsList) do
		if entry.label == SelectedLocation then
			teleportToPoint(entry.position)
			pushNotice("Teleport", "Moved to " .. entry.label .. ".", 2)
			return
		end
	end
	pushNotice("Teleport", "Location not found.", 3)
end)
btn("Teleport", "Refresh Locations", function()
	LocationNames = buildLocationList()
	SelectedLocation = LocationNames[1]
	if LocationDropdownObj and LocationDropdownObj.Refresh then
		pcall(function()
			LocationDropdownObj:Refresh(LocationNames, true)
		end)
	end
	pushNotice("Teleport", "Found " .. #LocationsList .. " locations.", 3)
end)

sec("Teleport", "Players")
local PlayerNamesList = {}
local function refreshPlayerList()
	PlayerNamesList = {}
	for _, player in ipairs(PlrSvc:GetPlayers()) do
		if player ~= Me then
			PlayerNamesList[#PlayerNamesList + 1] = player.Name
		end
	end
	if #PlayerNamesList == 0 then
		PlayerNamesList = { "none" }
	end
	return PlayerNamesList
end
refreshPlayerList()
local SelectedPlayer = PlayerNamesList[1]
local PlayerDropdownObj = dd("Teleport", "Select Player", PlayerNamesList, SelectedPlayer, "BrN_PL_TargetPlayer", function(value)
	SelectedPlayer = value
end)
btn("Teleport", "Teleport to Player", function()
	local target = PlrSvc:FindFirstChild(SelectedPlayer)
	local hrp = target and target.Character and target.Character:FindFirstChild("HumanoidRootPart")
	if hrp then
		teleportToPoint(hrp.Position + Vector3.new(0, Tune.TeleportLift, 0))
		pushNotice("Teleport", "Moved to " .. target.Name .. ".", 2)
	else
		pushNotice("Teleport", "Player has no character.", 3)
	end
end)
btn("Teleport", "Refresh Player List", function()
	refreshPlayerList()
	if PlayerDropdownObj and PlayerDropdownObj.Refresh then
		pcall(function()
			PlayerDropdownObj:Refresh(PlayerNamesList, true)
		end)
	end
end)

-- Server Tab
sec("Server", "Utility & Server")
tgl("Server", "Anti-AFK", "BrN_PL_AntiAFK", Cfg.AntiAFK, function(state)
	Cfg.AntiAFK = state
end)
btn("Server", "Rejoin Server", function()
	pushNotice("Server", "Reconnecting...", 2)
	task.delay(Tune.ServerDelay, function()
		pcall(function()
			TpSvc:TeleportToPlaceInstance(game.PlaceId, game.JobId, Me)
		end)
	end)
end)
btn("Server", "Server Hop", function()
	pushNotice("Server", "Joining another server...", 2)
	task.delay(Tune.ServerDelay, function()
		pcall(function()
			TpSvc:Teleport(game.PlaceId, Me)
		end)
	end)
end)

local function unloadHub()
	if not Running then
		return
	end
	Running = false
	Cfg.Hitbox = false
	Cfg.SilentAim = false
	Cfg.ESP = false
	Cfg.VehicleESP = false
	Cfg.Noclip = false
	Cfg.Fly = false
	Cfg.InfJump = false
	Cfg.AutoSort = false
	Cfg.Day = false
	Cfg.Night = false
	Cfg.WalkSpeed = Defaults.WalkSpeed
	Cfg.JumpHeight = Defaults.JumpHeight
	AimTarget = nil
	SilentData.position = nil
	SilentData.origin = nil
	updateHitboxes()
	restoreNoclip()
	restoreAllScripts()
	stopFlight()
	clearAllEsp()
	destroyFovCircle()
	restoreLighting()
	local hum = getHum()
	if hum then
		pcall(function()
			hum.WalkSpeed = Defaults.WalkSpeed
			hum.JumpHeight = Defaults.JumpHeight
		end)
	end
	for _, connection in ipairs(LifeConns) do
		pcall(function()
			connection:Disconnect()
		end)
	end
	LifeConns = {}
	rootEnv.BrN_PL_Cleanup = nil
	rootEnv.BrN_PL_Unload = nil
	pushNotice("BrN Hub | Prison Life", "Unloaded.", 3)
	task.delay(Tune.UnloadDelay, function()
		if Rayfield and Rayfield.Destroy then
			pcall(function()
				Rayfield:Destroy()
			end)
		end
	end)
end

btn("Server", "Unload Hub", unloadHub)

rootEnv.BrN_PL_Cleanup = unloadHub
rootEnv.BrN_PL_Unload = unloadHub

---------------------------------------------------------------- Connections & Main Loop
holdConn(InputSvc.JumpRequest:Connect(function()
	if not Running or not Cfg.InfJump then
		return
	end
	local hum = getHum()
	if hum and hum.Health > 0 then
		hum:ChangeState(Enum.HumanoidStateType.Jumping)
	end
end))

holdConn(RunLoop.Stepped:Connect(function()
	if Running and Cfg.Noclip then
		applyNoclip()
	end
end))

holdConn(Me.CharacterAdded:Connect(function()
	task.wait(Tune.RespawnWait)
	if not Running then
		return
	end
	RespawnAt = os.clock()
	BackpackSig = ""
	AppliedOrder = ""
	CollideSaved = {}
	FlyBV = nil
	FlyBG = nil
	applyMovementStats()
	applyCollisionBypass()
	if Cfg.InfJump then
		local char = getChar()
		disableScriptObj(char and char:FindFirstChild("AntiJump"))
	end
	if Cfg.Noclip then
		applyNoclip()
	end
	if Cfg.Fly then
		startFlight()
	end
end))

local function watchOtherPlayer(player)
	if player == Me then
		return
	end
	holdConn(player.CharacterAdded:Connect(function()
		task.wait(Tune.TargetResetWait)
		if not Running then
			return
		end
		updateHitboxes()
		if AimTarget == player then
			AimTarget = nil
		end
	end))
end

for _, player in ipairs(PlrSvc:GetPlayers()) do
	watchOtherPlayer(player)
end
holdConn(PlrSvc.PlayerAdded:Connect(watchOtherPlayer))

holdConn(PlrSvc.PlayerRemoving:Connect(function(player)
	FriendCache[player.UserId] = nil
	if AimTarget == player then
		AimTarget = nil
	end
	local entry = PlayerEspMap[player]
	if entry then
		clearEspVisuals(entry)
		PlayerEspMap[player] = nil
	end
end))

holdConn(Me.Idled:Connect(function()
	if not Running or not Cfg.AntiAFK then
		return
	end
	pcall(function()
		VirtUser:CaptureController()
		VirtUser:ClickButton2(Vector2.new())
	end)
end))

holdConn(LightSvc:GetPropertyChangedSignal("TimeOfDay"):Connect(function()
	if Running and (Cfg.Day or Cfg.Night) then
		applyLighting()
	end
end))

holdConn(RunLoop.Heartbeat:Connect(function()
	if not Running then
		return
	end
	local now = os.clock()

	if now >= NextScan then
		NextScan = now + Tune.ScanInterval
		updateSilentTarget()
	end

	if now >= NextHitbox then
		NextHitbox = now + Tune.HitboxInterval
		updateHitboxes()
	end

	if now < NextSlow then
		return
	end
	NextSlow = now + Tune.SlowInterval

	applyMovementStats()
	applyCollisionBypass()
	refreshPlayerEsp()
	refreshVehicleEsp()
	updateFovCircle()

	if now >= NextStream then
		NextStream = now + Tune.StreamInterval
		task.spawn(runStreamAssist)
	end

	local hum = getHum()
	local alive = hum and hum.Health > 0
	local settled = (now - RespawnAt) > Tune.RespawnSettle
	if Cfg.AutoSort and alive and settled and now >= NextSort and not SortingNow and not GettingGun then
		NextSort = now + Tune.SortInterval
		local signature = computeBackpackSig()
		if signature ~= BackpackSig then
			task.spawn(function()
				sortBackpackItems()
				BackpackSig = computeBackpackSig()
			end)
		end
	end
end))

applyMovementStats()
applyCollisionBypass()
updateHitboxes()
refreshPlayerEsp()
refreshVehicleEsp()
updateFovCircle()
if Cfg.Fly then
	startFlight()
end
if Cfg.SilentAim then
	installSilentHook()
end
if Cfg.InfJump then
	setInfJump(true)
end
if Cfg.Day or Cfg.Night then
	cacheLighting()
	applyLighting()
end

pushNotice("BrN Hub | Prison Life", "Loaded v" .. BrN_PL_Ver .. " | discord.gg/q7sQ33AHH2", 4)
