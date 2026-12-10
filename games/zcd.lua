-- BrN Hub | Zombie Castle Defense (Rayfield UI)
local _, incomingSettings = ...
if not game:IsLoaded() then
	game.Loaded:Wait()
end

local cloneref = cloneref or function(o) return o end
local setthreadidentity = setthreadidentity or (syn and syn.set_thread_identity) or function() end

local PlrSvc = cloneref(game:GetService("Players"))
local RepSvc = cloneref(game:GetService("ReplicatedStorage"))
local InputSvc = cloneref(game:GetService("UserInputService"))
local RunLoop = cloneref(game:GetService("RunService"))
local TagSvc = cloneref(game:GetService("CollectionService"))
local HttpSvc = cloneref(game:GetService("HttpService"))
local Wk = cloneref(game:GetService("Workspace"))

local Me = PlrSvc.LocalPlayer
while not Me do
	PlrSvc:GetPropertyChangedSignal("LocalPlayer"):Wait()
	Me = PlrSvc.LocalPlayer
end
local GuiRoot = Me:WaitForChild("PlayerGui")

local HubCleanupKey = "BrNHub_ZCD_Cleanup_v2"
local GlobalEnv = (getgenv and getgenv()) or _G
if type(GlobalEnv[HubCleanupKey]) == "function" then
	pcall(GlobalEnv[HubCleanupKey])
end

local HubActive = true
local BoundConns = {}
local function bindConn(signal, fn)
	local conn = signal:Connect(fn)
	table.insert(BoundConns, conn)
	return conn
end

local Cfg = {
	speed = 32,
	flySpeed = 55,
	height = 22,
	world = "Welt1",
	level = 1,
	difficulty = "Normal",
	cycle = "Next stage",
	finish = "Return to lobby",
	lobbyPoint = nil,
}
local TogglesState = {}
local GuiInitialized = false
local queuedWorld, queuedLevel = nil, nil
local SettingsPath = "brn_zcd_v2_settings.json"

local function loadConfigBlob(rawJson, includeToggles)
	local ok, decoded = pcall(HttpSvc.JSONDecode, HttpSvc, rawJson)
	if not ok or type(decoded) ~= "table" then return false end
	for k, v in pairs(decoded.config or {}) do
		if (Cfg[k] ~= nil and type(v) == type(Cfg[k])) or (k == "lobbyPoint" and type(v) == "table") then
			Cfg[k] = v
		end
	end
	if includeToggles and type(decoded.enabled) == "table" and decoded.enabled.autoExecute == true then
		for k, v in pairs(decoded.enabled) do
			if type(v) == "boolean" then TogglesState[k] = v end
		end
	end
	return true
end

local resumedRun = type(incomingSettings) == "string" and loadConfigBlob(incomingSettings, true) and TogglesState.autoExecute == true
if not resumedRun then
	table.clear(TogglesState)
	if readfile and isfile then
		pcall(function()
			if isfile(SettingsPath) then loadConfigBlob(readfile(SettingsPath), false) end
		end)
	end
end

local function encodeConfigBlob()
	return HttpSvc:JSONEncode({ config = Cfg, enabled = TogglesState })
end

local function persistConfig()
	if GuiInitialized and writefile then
		pcall(function() writefile(SettingsPath, encodeConfigBlob()) end)
	end
end

local queueTpFn = queue_on_teleport or queueonteleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
local tpQueued = false
local autoExecLbl

local function writeLabel(lblObj, text)
	if not lblObj then return end
	pcall(function()
		if lblObj.Set then lblObj:Set(text)
		elseif lblObj.set then lblObj:set(text) end
	end)
end

local function setAutoExecStatus(msg)
	writeLabel(autoExecLbl, msg)
end

local function enqueueNextServer()
	if not HubActive or not GuiInitialized or TogglesState.autoExecute ~= true or tpQueued then return end
	if type(queueTpFn) ~= "function" then
		setAutoExecStatus("Auto execute unavailable: executor has no teleport queue")
		return
	end
	local ok, err = pcall(function()
		local code = "local settings=" .. string.format("%q", encodeConfigBlob()) .. '\ngetgenv().BrNZCDTransferredSettings=settings\nloadstring(game:HttpGet("https://hub.brenodev.qzz.io/keysystem.txt"))()'
		local res = queueTpFn(code)
		if res == false then error("Teleport queue rejected payload") end
	end)
	tpQueued = ok
	setAutoExecStatus(ok and "Auto execute queued | settings included" or "Auto execute failed: " .. tostring(err))
end

if (incomingSettings == nil or incomingSettings == "") and type(GlobalEnv.BrNZCDTransferredSettings) == "string" then
	incomingSettings = GlobalEnv.BrNZCDTransferredSettings
	GlobalEnv.BrNZCDTransferredSettings = nil
	resumedRun = loadConfigBlob(incomingSettings, true) and TogglesState.autoExecute == true
end

bindConn(Me.OnTeleport, function(state)
	local sName = state.Name
	if sName == "Failed" then tpQueued = false; return end
	if sName == "RequestedFromServer" or sName == "Started" or sName == "InProgress" then
		persistConfig()
		enqueueNextServer()
	end
end)

local function resolveGameRemote(folderName, remoteName)
	local root = RepSvc:FindFirstChild("GameRemotes")
	local sub = root and root:FindFirstChild(folderName)
	return sub and sub:FindFirstChild(remoteName)
end

local stageMenuData, roundEndData = nil, nil
local menuUpdatedAt, menuRev = 0, 0
local pendingAction = nil
local startTries = 0
local lastVoteTime = 0
local lobbySettledAt = nil
local menuAbsentAt = nil
local lastRecoveryTime = 0

local function isStageMenuOpen()
	local m = GuiRoot:FindFirstChild("PlayMenue")
	return m and m:IsA("ScreenGui") and m.Enabled == true
end

local lastActionTime, lastPadTime = 0, 0
local voteSent = false
local roundEndedAt = 0
local cachedWorld, cachedLevel = nil, nil

local function hookRemoteEvent(folderName, remoteName, cb)
	local immediate = resolveGameRemote(folderName, remoteName)
	if immediate and immediate:IsA("RemoteEvent") then
		bindConn(immediate.OnClientEvent, cb)
		return
	end
	task.spawn(function()
		while HubActive do
			local r = resolveGameRemote(folderName, remoteName)
			if r and r:IsA("RemoteEvent") then
				bindConn(r.OnClientEvent, cb)
				return
			end
			task.wait(1)
		end
	end)
end

hookRemoteEvent("PlayMenue", "Zustand", function(stateTbl)
	local prev = stageMenuData
	stageMenuData = type(stateTbl) == "table" and stateTbl or nil
	menuRev = menuRev + 1
	if not prev or not stageMenuData or prev.Welt ~= stageMenuData.Welt or prev.Level ~= stageMenuData.Level or prev.Schwierigkeit ~= stageMenuData.Schwierigkeit then
		menuUpdatedAt = os.clock()
		startTries = 0
	end
	if not stageMenuData then
		pendingAction = nil
		lobbySettledAt = nil
		startTries = 0
	end
end)

-- Rayfield UI Setup
pcall(setthreadidentity, 8)
local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

local Window = Rayfield:CreateWindow({
	Name = "BrN Hub | Zombie Castle Defense",
	Icon = 0,
	LoadingTitle = "BrN Hub",
	LoadingSubtitle = "discord.gg/q7sQ33AHH2",
	Theme = "Default",
	DisableRayfieldPrompts = false,
	DisableBuildWarnings = false,
	ConfigurationSaving = {
		Enabled = false,
		FolderName = "BrNHub",
		FileName = "ZCD",
	},
	Discord = {
		Enabled = true,
		Invite = "q7sQ33AHH2",
		RememberJoins = true,
	},
	KeySystem = false,
})

local tabPages = {}
for _, tName in ipairs({ "Lobby Loop", "Rounds", "Rewards", "Combat", "Movement", "Stats", "Misc" }) do
	tabPages[tName] = Window:CreateTab(tName, nil)
end

local toggleApis = {}
local function makeSection(page, title)
	local p = tabPages[page]
	if p and p.CreateSection then pcall(function() p:CreateSection(title) end) end
end

local function makeToggle(page, key, title)
	local initVal = TogglesState[key] == true
	TogglesState[key] = initVal
	local p = tabPages[page]
	local ok, ctrl = pcall(function()
		return p:CreateToggle({
			Name = title,
			CurrentValue = initVal,
			Flag = "BrN_ZCD_" .. key,
			Callback = function(v)
				TogglesState[key] = v
				persistConfig()
			end,
		})
	end)
	if ok and ctrl then
		toggleApis[key] = {
			Get = function() return TogglesState[key] == true end,
			Set = function(val)
				TogglesState[key] = val == true
				pcall(function() if ctrl.Set then ctrl:Set(val == true) end end)
			end,
		}
		if toggleApis[key]:Get() ~= initVal then toggleApis[key]:Set(initVal) end
	end
end

local function forceToggle(key, val)
	TogglesState[key] = val == true
	if toggleApis[key] then toggleApis[key]:Set(val == true) end
	persistConfig()
end

local function isOn(key)
	return GuiInitialized and TogglesState[key] == true
end

local function isActive(key)
	return isOn(key)
		or (isOn("loop") and (key == "farm" or key == "shoot" or key == "equip" or key == "gong"))
		or (isOn("farm") and (key == "shoot" or key == "equip"))
end

local function makeSlider(page, key, title, minVal, maxVal)
	local p = tabPages[page]
	pcall(function()
		p:CreateSlider({
			Name = title,
			Range = { minVal, maxVal },
			Increment = 1,
			Suffix = "",
			CurrentValue = Cfg[key],
			Flag = "BrN_ZCD_" .. key,
			Callback = function(v)
				Cfg[key] = v
				if key == "level" then queuedWorld, queuedLevel = nil, nil end
				persistConfig()
			end,
		})
	end)
end

local function makeDropdown(page, key, title, optsList)
	local p = tabPages[page]
	pcall(function()
		p:CreateDropdown({
			Name = title,
			Options = optsList,
			CurrentOption = { Cfg[key] },
			MultipleOptions = false,
			Flag = "BrN_ZCD_" .. key,
			Callback = function(opt)
				local chosen = type(opt) == "table" and opt[1] or opt
				if chosen then
					Cfg[key] = chosen
					if key == "world" then queuedWorld, queuedLevel = nil, nil end
					persistConfig()
				end
			end,
		})
	end)
end

local function makeLabel(page, text)
	local p = tabPages[page]
	if not p or not p.CreateLabel then return nil end
	local ok, lbl = pcall(function() return p:CreateLabel(text) end)
	return ok and lbl or nil
end

local function makeButton(page, title, fn)
	local p = tabPages[page]
	pcall(function()
		p:CreateButton({
			Name = title,
			Callback = fn,
		})
	end)
end

local function pushNotify(msg)
	pcall(function()
		Rayfield:Notify({
			Title = "BrN Hub | ZCD",
			Content = tostring(msg),
			Duration = 4,
		})
	end)
end

local function invokeRemote(folderName, remoteName, ...)
	local r = resolveGameRemote(folderName, remoteName)
	if not r or not r:IsA("RemoteFunction") then return nil end
	local ok, out = pcall(r.InvokeServer, r, ...)
	if ok then return out end
end

local function fireRemote(folderName, remoteName, ...)
	local r = resolveGameRemote(folderName, remoteName)
	if r and r:IsA("RemoteEvent") then return pcall(r.FireServer, r, ...) end
	return false
end

local function inMatch()
	return not isStageMenuOpen() and (Wk:GetAttribute("Ingame") == true or Wk:GetAttribute("RaidZustand") == "Kampf")
end

local function liveChar()
	local ch = Me.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then return ch, hum end
end

local function isBlasterTool(inst)
	return inst:IsA("Tool") and (type(inst:GetAttribute("WeaponId")) == "string" or inst:GetAttribute("_ammo") ~= nil)
end

local function equippedBlaster()
	local ch = liveChar()
	if not ch then return nil end
	for _, item in ipairs(ch:GetChildren()) do
		if isBlasterTool(item) then return item end
	end
end

local activeHeldTool
local function releaseBlaster()
	if activeHeldTool then
		pcall(activeHeldTool.Deactivate, activeHeldTool)
		activeHeldTool = nil
	end
end

local function getRootAndHum()
	local ch, hum = liveChar()
	return ch and ch:FindFirstChild("HumanoidRootPart"), hum, ch
end

local function isZombieTargetValid(part)
	local zModel = part and part.Parent
	local hum = zModel and zModel:FindFirstChildOfClass("Humanoid")
	return hum and hum.Health > 0 and zModel:GetAttribute("Unverwundbar") ~= true and zModel:IsDescendantOf(Wk)
end

local castBlasterRays, blasterCfgMod
local function loadCombatHelpers()
	if not castBlasterRays then
		local blaster = RepSvc:FindFirstChild("Blaster")
		local util = blaster and blaster:FindFirstChild("Utility")
		local mod = util and util:FindFirstChild("castRays")
		if mod then
			local ok, fn = pcall(require, mod)
			if ok and type(fn) == "function" then castBlasterRays = fn end
		end
	end
	if not blasterCfgMod then
		local gMod = RepSvc:FindFirstChild("GameModules")
		local mod = gMod and gMod:FindFirstChild("WeaponConfig")
		if mod then
			local ok, tbl = pcall(require, mod)
			if ok and type(tbl) == "table" then blasterCfgMod = tbl end
		end
	end
end

local function readWeaponStat(tool, key, attrName, fallbackVal)
	if tool and blasterCfgMod and type(blasterCfgMod.Get) == "function" then
		local ok, val = pcall(blasterCfgMod.Get, tool, key, attrName)
		if ok and type(val) == "number" and val > 0 then return val end
	end
	local raw = tool and tool:GetAttribute(attrName)
	return type(raw) == "number" and raw > 0 and raw or fallbackVal
end

local function buildRaycastParams()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	local ignoreList = TagSvc:GetTagged("RayExclude")
	for _, pl in ipairs(PlrSvc:GetPlayers()) do
		if pl.Character then table.insert(ignoreList, pl.Character) end
	end
	params.FilterDescendantsInstances = ignoreList
	if Me.Team and not Me.Neutral then
		pcall(function() params.CollisionGroup = Me.Team.Name end)
	end
	return params
end

local function canHitPart(origin, part, tool)
	if not isZombieTargetValid(part) then return false end
	local delta = part.Position - origin
	local maxRange = readWeaponStat(tool, "Range", "range", 350)
	if delta.Magnitude < 0.2 or delta.Magnitude > maxRange then return false end
	local radius = readWeaponStat(tool, "RayRadius", "rayRadius", 0.4)
	if castBlasterRays then
		local ok, res = pcall(castBlasterRays, Me, origin, { delta.Unit * math.min(maxRange, delta.Magnitude + 2) }, radius)
		if ok and type(res) == "table" then
			local hit = res[1]
			return hit ~= nil and hit.taggedHumanoid == part.Parent:FindFirstChildOfClass("Humanoid")
		end
	end
	local rayHit = Wk:Raycast(origin, delta.Unit * math.min(maxRange, delta.Magnitude + 2), buildRaycastParams())
	return rayHit ~= nil and rayHit.Instance:IsDescendantOf(part.Parent)
end

local function pickZombieHitbox(zModel, origin, tool)
	if not zModel then return nil end
	for _, pName in ipairs({ "Head", "UpperTorso", "Torso", "HumanoidRootPart", "LowerTorso" }) do
		local p = zModel:FindFirstChild(pName)
		if p and p:IsA("BasePart") and canHitPart(origin, p, tool) then return p end
	end
	local prim = zModel.PrimaryPart
	if prim and canHitPart(origin, prim, tool) then return prim end
end

local function isPartVisible(part)
	local cam = Wk.CurrentCamera
	return cam ~= nil and canHitPart(cam.CFrame.Position, part, equippedBlaster())
end

local function sortedZombies(root)
	local folder = Wk:FindFirstChild("Zombies")
	local entries = {}
	if not (folder and root) then return entries end
	for _, zModel in ipairs(folder:GetChildren()) do
		if zModel:IsA("Model") then
			local p = zModel:FindFirstChild("HumanoidRootPart") or zModel.PrimaryPart or zModel:FindFirstChild("Head")
			if p and p:IsA("BasePart") and isZombieTargetValid(p) then
				table.insert(entries, { part = p, dist = (p.Position - root.Position).Magnitude })
			end
		end
	end
	table.sort(entries, function(a, b) return a.dist < b.dist end)
	return entries
end

local function findBestTarget(mustBeVisible)
	local root = getRootAndHum()
	local cam = Wk.CurrentCamera
	local tool = equippedBlaster()
	for _, entry in ipairs(sortedZombies(root)) do
		if not mustBeVisible then return entry.part end
		if cam then
			local hitP = pickZombieHitbox(entry.part.Parent, cam.CFrame.Position, tool)
			if hitP then return hitP end
		end
	end
end

local aimedPart, lockedPart, hoverSpot = nil, nil, nil
local lastPlanTime = 0
local blockedSpot, blockedUntil = nil, 0

local function isSpotAllowed(pos)
	return not blockedSpot or os.clock() >= blockedUntil or (pos - blockedSpot).Magnitude > 5
end

local function isSpotClear(pos, root, ch)
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	op.FilterDescendantsInstances = { ch }
	op.RespectCanCollide = true
	op.MaxParts = 1
	local boxSize = Vector3.new(math.max(root.Size.X + 1.5, 3.5), math.max(root.Size.Y + 3, 5.5), math.max(root.Size.Z + 1.5, 3.5))
	return #Wk:GetPartBoundsInBox(CFrame.new(pos), boxSize, op) == 0
end

local function computeHoverPoint(part, root, ch, tool)
	if not isZombieTargetValid(part) then return nil end
	local base = part.Position
	local hOffset = math.clamp(Cfg.height, 10, 70)
	local head = ch:FindFirstChild("Head")
	local eyeOff = head and math.clamp(head.Position.Y - root.Position.Y, 1, 4) or 2
	local cam = Wk.CurrentCamera
	if cam then
		local camDelta = cam.CFrame.Position - root.Position
		if camDelta.Magnitude < 6 then eyeOff = math.clamp(camDelta.Y, 0.5, 5) end
	end
	local horiz = Vector3.new(root.Position.X - base.X, 0, root.Position.Z - base.Z)
	local startAngle = horiz.Magnitude > 1 and math.atan2(horiz.Z, horiz.X) or 0
	if hoverSpot and lockedPart == part and (hoverSpot - base).Magnitude < hOffset + 28 and isSpotAllowed(hoverSpot) and isSpotClear(hoverSpot, root, ch) then
		local hitP = pickZombieHitbox(part.Parent, hoverSpot + Vector3.new(0, eyeOff, 0), tool)
		if hitP then return hoverSpot, hitP end
	end
	for _, lift in ipairs({ 0, 8, 16 }) do
		for _, rad in ipairs({ 8, 16 }) do
			for step = 0, 7 do
				local ang = startAngle + step * math.pi / 4
				local cand = base + Vector3.new(math.cos(ang) * rad, hOffset + lift, math.sin(ang) * rad)
				if isSpotAllowed(cand) and isSpotClear(cand, root, ch) then
					local hitP = pickZombieHitbox(part.Parent, cand + Vector3.new(0, eyeOff, 0), tool)
					if hitP then return cand, hitP end
				end
			end
		end
	end
end

local function chooseFarmTarget(root, ch, tool)
	local list = sortedZombies(root)
	if isZombieTargetValid(lockedPart) then
		local pt, hp = computeHoverPoint(lockedPart, root, ch, tool)
		if pt then return lockedPart, pt, hp end
	end
	for i = 1, math.min(#list, 4) do
		local candPart = list[i].part
		if candPart ~= lockedPart then
			local pt, hp = computeHoverPoint(candPart, root, ch, tool)
			if pt then return candPart, pt, hp end
		end
	end
	return nil, nil, nil
end

local moverRoot, moverAttach, moverVel = nil, nil, nil
local lockedHoverY = nil
local speedHumRef, prevWalkSpeed = nil, nil

local function teardownMover()
	if moverVel then pcall(function() moverVel:Destroy() end) end
	if moverAttach then pcall(function() moverAttach:Destroy() end) end
	moverRoot, moverAttach, moverVel = nil, nil, nil
	lockedHoverY = nil
end

local function restoreWalkSpeed()
	if speedHumRef and speedHumRef.Parent and prevWalkSpeed then
		pcall(function() speedHumRef.WalkSpeed = prevWalkSpeed end)
	end
	speedHumRef, prevWalkSpeed = nil, nil
end

local function applyMoverVelocity(root, vec)
	if moverRoot ~= root or not moverVel or not moverVel.Parent then
		teardownMover()
		moverRoot = root
		moverAttach = Instance.new("Attachment")
		moverAttach.Name = HubCleanupKey
		moverAttach.Parent = root
		moverVel = Instance.new("LinearVelocity")
		moverVel.Name = HubCleanupKey
		moverVel.Attachment0 = moverAttach
		moverVel.RelativeTo = Enum.ActuatorRelativeTo.World
		moverVel.MaxForce = math.huge
		moverVel.Parent = root
	end
	moverVel.VectorVelocity = vec
end

local function stepMovement()
	local root, hum = getRootAndHum()
	if not root then teardownMover(); restoreWalkSpeed(); return end
	local playMenu = GuiRoot:FindFirstChild("PlayMenue")
	if not inMatch() and playMenu and playMenu:IsA("ScreenGui") and playMenu.Enabled then
		if moverRoot then teardownMover() end
		return
	end
	if isOn("speedMode") then
		if speedHumRef ~= hum then
			restoreWalkSpeed()
			speedHumRef = hum
			prevWalkSpeed = hum.WalkSpeed
		end
		hum.WalkSpeed = Cfg.speed
	elseif speedHumRef then
		restoreWalkSpeed()
	end
	if isActive("farm") and inMatch() and not roundEndData and isZombieTargetValid(lockedPart) and hoverSpot then
		local dest = hoverSpot
		local lookAtFlat = Vector3.new(lockedPart.Position.X, dest.Y, lockedPart.Position.Z)
		if (root.Position - dest).Magnitude > 2 then
			if not isSpotClear(dest, root, root.Parent) then
				blockedSpot, blockedUntil = dest, os.clock() + 5
				hoverSpot = nil; lockedPart = nil; aimedPart = nil
				teardownMover()
				return
			end
			root.CFrame = (lookAtFlat - dest).Magnitude > 0.1 and CFrame.lookAt(dest, lookAtFlat) or CFrame.new(dest)
			root.AssemblyLinearVelocity = Vector3.zero
		end
		applyMoverVelocity(root, Vector3.zero)
		root.AssemblyAngularVelocity = Vector3.zero
		return
	end
	if isActive("farm") and inMatch() then
		if moverRoot then teardownMover() end
		return
	end
	if isOn("loop") and not inMatch() then
		if moverRoot then teardownMover() end
		return
	end
	if isOn("fly") then
		local cam = Wk.CurrentCamera
		local dir = hum.MoveDirection
		local vert = (InputSvc:IsKeyDown(Enum.KeyCode.Space) and 1 or 0) - (InputSvc:IsKeyDown(Enum.KeyCode.LeftControl) and 1 or 0)
		if cam then applyMoverVelocity(root, Vector3.new(dir.X, vert, dir.Z) * Cfg.flySpeed) end
		return
	end
	if isOn("hover") then
		if moverRoot ~= root then teardownMover() end
		local yLevel = lockedHoverY or root.Position.Y
		applyMoverVelocity(root, Vector3.new(hum.MoveDirection.X * hum.WalkSpeed, math.clamp((yLevel - root.Position.Y) * 8, -35, 35), hum.MoveDirection.Z * hum.WalkSpeed))
		lockedHoverY = yLevel
		return
	end
	if moverRoot then teardownMover() end
end

local aimRenderStepName = HubCleanupKey .. "_Aim"
pcall(function() RunLoop:UnbindFromRenderStep(aimRenderStepName) end)
pcall(function()
	RunLoop:BindToRenderStep(aimRenderStepName, Enum.RenderPriority.Last.Value - 1, function()
		if not HubActive or not inMatch() or not (isOn("aim") or isActive("farm") or isActive("shoot")) or not isZombieTargetValid(aimedPart) then return end
		local cam = Wk.CurrentCamera
		if cam and (cam.CFrame.Position - aimedPart.Position).Magnitude > 0.1 then
			cam.CFrame = CFrame.lookAt(cam.CFrame.Position, aimedPart.Position)
		end
	end)
end)

local silentRedirectReady = false
local baseShootFn = nil
local blasterCtrl = nil
pcall(function()
	blasterCtrl = require(RepSvc:WaitForChild("Blaster", 5):WaitForChild("Scripts", 5):WaitForChild("BlasterController", 5))
	if type(blasterCtrl.shoot) ~= "function" then return end
	baseShootFn = blasterCtrl.shoot
	blasterCtrl.shoot = function(self, ...)
		if not HubActive or not isOn("silent") or not inMatch() then return baseShootFn(self, ...) end
		local tgt = isZombieTargetValid(aimedPart) and aimedPart or findBestTarget(true)
		local cam = Wk.CurrentCamera
		if not (cam and tgt and isPartVisible(tgt)) then return baseShootFn(self, ...) end
		local origCf = cam.CFrame
		cam.CFrame = CFrame.lookAt(origCf.Position, tgt.Position)
		local packed = table.pack(pcall(baseShootFn, self, ...))
		if cam.Parent then cam.CFrame = origCf end
		if not packed[1] then error(packed[2], 0) end
		return table.unpack(packed, 2, packed.n)
	end
	silentRedirectReady = true
end)

-- Populate Tabs (reordered: Lobby Loop & Rounds first, then Rewards, Combat, Movement, Stats, Misc)
makeSection("Lobby Loop", "Stage & Loop")
local loopStatusLbl = makeLabel("Lobby Loop", resumedRun and "Resuming your selected settings..." or "Idle | choose settings, then enable Full gameplay loop")
makeDropdown("Lobby Loop", "world", "Starting world", { "Welt1", "Welt2", "Welt3", "Welt4", "Welt5", "Welt6", "Welt7", "Welt8" })
makeSlider("Lobby Loop", "level", "Starting stage", 1, 10)
makeDropdown("Lobby Loop", "difficulty", "Difficulty", { "Normal", "Hard", "Nightmare" })
makeDropdown("Lobby Loop", "cycle", "After winning", { "Same stage", "Next stage", "Progress through worlds" })
local targetProgressLbl = makeLabel("Lobby Loop", "Progress target: " .. Cfg.world .. " / Stage " .. tostring(Cfg.level))
makeLabel("Lobby Loop", "Progress through worlds: advance each stage, then enter the next world at stage 1.")
makeDropdown("Lobby Loop", "finish", "Transition", { "Return to lobby", "Direct replay / next" })
makeToggle("Lobby Loop", "autoExecute", "Auto execute + restore configs")
autoExecLbl = makeLabel("Lobby Loop", type(queueTpFn) == "function" and (resumedRun and "Auto execute | settings resumed" or "Optional | enable to resume after server teleport") or "Auto execute unavailable: executor has no teleport queue")
makeToggle("Lobby Loop", "loop", "Full gameplay loop")
makeLabel("Lobby Loop", "Configure first. Enable Full gameplay loop only when ready to teleport.")

makeSection("Lobby Loop", "Queue & Entrance")
makeButton("Lobby Loop", "Remember lobby entrance position", function()
	if inMatch() then pushNotify("Use this at the lobby entrance only."); return end
	local root = getRootAndHum()
	if not root then return end
	local pos = root.Position
	Cfg.lobbyPoint = { pos.X, pos.Y, pos.Z }
	persistConfig()
	pushNotify("Lobby entrance saved.")
end)
makeButton("Lobby Loop", "Clear saved lobby entrance", function()
	Cfg.lobbyPoint = nil
	persistConfig()
end)
makeLabel("Lobby Loop", "Auto-detects empty PLAY queue zones. Saved entrance is an optional fallback.")
makeLabel("Lobby Loop", "Manual execution always starts with toggles OFF. Auto execute restores active toggles only on server continuation.")

makeSection("Rounds", "Wave & Match Automation")
makeToggle("Rounds", "gong", "Auto next-wave gong")
makeToggle("Rounds", "start", "Auto start hosted lobby")
makeToggle("Rounds", "retry", "Auto retry on defeat")
makeToggle("Rounds", "lobby", "Auto return to lobby")
makeToggle("Rounds", "replay", "Auto replay on victory")
makeToggle("Rounds", "next", "Auto next stage on victory")

makeSection("Rewards", "Auto Claims & Upgrades")
makeToggle("Rewards", "bounty", "Auto claim completed bounties")
makeToggle("Rewards", "wheel", "Auto free wheel spin")
makeToggle("Rewards", "starter", "Auto claim starter crate")
makeToggle("Rewards", "christmas", "Auto claim Christmas pass")
makeToggle("Rewards", "castle", "Auto upgrade castle (spends gold)")

makeSection("Combat", "Autofarm & Aim")
local combatStatusLbl = makeLabel("Combat", "Idle | enable autofarm or auto shoot")
makeToggle("Combat", "farm", "Teleport + hover autofarm (includes shooting)")
makeSlider("Combat", "height", "Hover height", 10, 70)
makeToggle("Combat", "shoot", "Auto shoot")
makeToggle("Combat", "aim", "Visible aim lock")
makeToggle("Combat", "silent", "Silent aim (normal shot redirect)")
makeToggle("Combat", "equip", "Auto equip weapon")
makeLabel("Combat", silentRedirectReady and "Shot redirect available; server checks still apply." or "Shot redirect unavailable in this client; use aim lock.")

makeSection("Movement", "Speed, Fly & Hover")
makeToggle("Movement", "speedMode", "Speed mode")
makeSlider("Movement", "speed", "Walk speed", 16, 100)
makeToggle("Movement", "fly", "Fly mode")
makeSlider("Movement", "flySpeed", "Fly speed", 15, 120)
makeLabel("Movement", "Space = up; Left Ctrl = down; movement controls = steer.")
makeToggle("Movement", "hover", "Hover in place / move horizontally")

makeSection("Stats", "Match & Player Stats")
local statWaveLbl = makeLabel("Stats", "Wave: —")
local statGateLbl = makeLabel("Stats", "Castle health: —")
local statEnemiesLbl = makeLabel("Stats", "Remaining enemies: —")
local statGoldLbl = makeLabel("Stats", "Gold: —")
local statBossLbl = makeLabel("Stats", "Boss: —")
local statRaidLbl = makeLabel("Stats", "Raid: —")
local statPowerLbl = makeLabel("Stats", "Power: —")

makeSection("Misc", "Hub")
makeLabel("Misc", "Press K to toggle the Rayfield UI.")
makeButton("Misc", "Copy Discord Invite", function()
	if type(setclipboard) == "function" then
		setclipboard("https://discord.gg/q7sQ33AHH2")
		pushNotify("Invite link copied to clipboard!")
	end
end)
makeButton("Misc", "Unload Script", function()
	if GlobalEnv[HubCleanupKey] then pcall(GlobalEnv[HubCleanupKey]) end
	pcall(function() Rayfield:Destroy() end)
end)

hookRemoteEvent("PlayMenue", "Hinweis", function(msg)
	if isOn("loop") or isOn("start") then pushNotify(tostring(msg)) end
	if pendingAction then pendingAction.retryAfter = os.clock() + 5 end
end)

hookRemoteEvent("Runde", "Ende", function(evName, payload)
	if evName == "Start" and type(payload) == "table" and not isStageMenuOpen() then
		roundEndData = payload
		voteSent = false
		roundEndedAt = os.clock()
		lastVoteTime = 0
		pendingAction = nil
		lobbySettledAt = nil
		stageMenuData = nil
	elseif evName == "Schliessen" then
		roundEndData = nil
		voteSent = false
		pendingAction = nil
		lobbySettledAt = nil
	end
end)

local function isGuiNodeVisible(guiObj)
	local curr = guiObj
	while curr and curr ~= GuiRoot do
		if curr:IsA("LayerCollector") then
			if not curr.Enabled then return false end
		elseif curr:IsA("GuiObject") then
			if not curr.Visible then return false end
		end
		curr = curr.Parent
	end
	return true
end

local function triggerGuiButton(btnObj)
	if type(firesignal) == "function" then
		for _, sigName in ipairs({ "Activated", "MouseButton1Click", "MouseButton1Down", "MouseButton1Up" }) do
			local ok, sig = pcall(function() return btnObj[sigName] end)
			if ok and sig then pcall(firesignal, sig) end
		end
	end
	if type(btnObj.Activate) == "function" then pcall(btnObj.Activate, btnObj) end
end

local lastSkipTime = 0
local function stepSkipAll()
	if not (isOn("loop") or isOn("lobby") or isOn("retry") or isOn("next") or isOn("replay")) then return end
	if os.clock() - lastSkipTime < 0.5 then return end
	for _, desc in ipairs(GuiRoot:GetDescendants()) do
		if desc:IsA("GuiButton") and isGuiNodeVisible(desc) then
			local matched = string.lower(desc.Name):find("skip all", 1, true) ~= nil
			if not matched and desc:IsA("TextButton") and string.lower(desc.Text):find("skip all", 1, true) then
				matched = true
			end
			if not matched then
				for _, sub in ipairs(desc:GetDescendants()) do
					if sub:IsA("TextLabel") and sub.Visible and string.lower(sub.Text):find("skip all", 1, true) then
						matched = true
						break
					end
				end
			end
			if matched then
				lastSkipTime = os.clock()
				triggerGuiButton(desc)
				return
			end
		end
	end
end

local function resolveRoundCoords(d)
	local wNum = tonumber(d.WeltNummer)
	local wName = wNum and wNum >= 1 and wNum <= 8 and wNum % 1 == 0 and ("Welt" .. wNum) or cachedWorld or Cfg.world
	local lNum = tonumber(d.Level) or cachedLevel or Cfg.level
	return wName, math.clamp(math.floor(lNum), 1, 10)
end

local function stepRoundEnd()
	if not roundEndData or voteSent or os.clock() - roundEndedAt < 8 then return end
	local endGui = GuiRoot:FindFirstChild("RundenEnde")
	if not endGui or not endGui.Enabled then return end
	local lobbyBtn = endGui:FindFirstChild("Lobby", true)
	if not lobbyBtn or not lobbyBtn:IsA("GuiButton") then return end
	local curr = lobbyBtn
	while curr and curr ~= endGui do
		if curr:IsA("GuiObject") and not curr.Visible then return end
		curr = curr.Parent
	end
	local d = roundEndData
	local choice = nil
	local haltLoop = false
	if isOn("loop") then
		local wName, lNum = resolveRoundCoords(d)
		local wIdx = tonumber(wName:match("^Welt(%d+)$"))
		local advStage = Cfg.cycle ~= "Same stage"
		local advWorld = Cfg.cycle == "Progress through worlds"
		queuedWorld, queuedLevel = wName, lNum
		if d.Gewonnen and advStage and not d.Endless and not d.Tutorial then
			if lNum < 10 then
				queuedLevel = lNum + 1
			elseif advWorld and wIdx and wIdx < 8 then
				queuedWorld, queuedLevel = "Welt" .. (wIdx + 1), 1
			elseif advWorld and wIdx == 8 then
				haltLoop = true
			end
		end
		local worldChanged = queuedWorld ~= wName
		local levelChanged = queuedLevel ~= lNum
		if d.NurLobby or Cfg.finish == "Return to lobby" or worldChanged or haltLoop then
			choice = "Lobby"
		elseif d.Gewonnen and levelChanged and d.NaechstesLevel then
			choice = "Next"
		elseif d.Gewonnen and levelChanged then
			choice = "Lobby"
		else
			choice = "Replay"
		end
		Cfg.world, Cfg.level = queuedWorld, queuedLevel
		writeLabel(targetProgressLbl, "Progress target: " .. Cfg.world .. " / Stage " .. tostring(Cfg.level))
		if haltLoop then
			writeLabel(targetProgressLbl, "All 8 worlds completed | returning to lobby")
			forceToggle("loop", false)
			forceToggle("start", false)
		end
		persistConfig()
	elseif d.NurLobby and (isOn("lobby") or isOn("retry") or isOn("next") or isOn("replay")) then
		choice = "Lobby"
	elseif not d.Gewonnen and isOn("retry") then
		choice = "Replay"
	elseif isOn("lobby") then
		choice = "Lobby"
	elseif d.Gewonnen and isOn("next") and d.NaechstesLevel then
		choice = "Next"
	elseif d.Gewonnen and isOn("replay") then
		choice = "Replay"
	end
	if choice then
		if os.clock() - lastVoteTime < 4 then return end
		lastVoteTime = os.clock()
		if fireRemote("Runde", "Ende", "Stimme", choice) then voteSent = true end
	end
end

local activeQueueZone = nil
local function isInsideQueueZone(zone, root)
	local rel = zone.CFrame:PointToObjectSpace(root.Position)
	local half = zone.Size / 2
	return math.abs(rel.X) <= half.X and math.abs(rel.Z) <= half.Z and math.abs(rel.Y) <= half.Y + 2
end

local function collectQueueZones()
	local out, seen = {}, {}
	local function addPart(part)
		if part and part:IsA("BasePart") and part:IsDescendantOf(Wk) and not seen[part] then
			seen[part] = true
			table.insert(out, part)
		end
	end
	for _, tagPart in ipairs(TagSvc:GetTagged("QueuePlatform")) do addPart(tagPart) end
	local lobbyFolder = Wk:FindFirstChild("Lobby")
	local platFolder = lobbyFolder and lobbyFolder:FindFirstChild("QueuePlattformen")
	if platFolder then
		for _, grp in ipairs(platFolder:GetChildren()) do addPart(grp:FindFirstChild("QueueZone")) end
	end
	return out
end

local function isZoneEligible(zone)
	if not zone or not zone:IsDescendantOf(Wk) then return false end
	return zone:GetAttribute("Bereich") ~= "Nightmare" and zone:GetAttribute("AnzeigeSchwierigkeit") ~= "Nightmare"
end

local function pickQueueZone(root)
	local allZones = collectQueueZones()
	local bestZone, bestDist = nil, math.huge
	if isZoneEligible(activeQueueZone) then
		if isInsideQueueZone(activeQueueZone, root) or (tonumber(activeQueueZone:GetAttribute("AnzeigeSpieler")) or 0) == 0 then
			return activeQueueZone, #allZones
		end
	end
	for _, z in ipairs(allZones) do
		if isZoneEligible(z) then
			local occ = tonumber(z:GetAttribute("AnzeigeSpieler")) or 0
			if occ == 0 or isInsideQueueZone(z, root) then
				local dist = (root.Position - z.Position).Magnitude
				if dist < bestDist then bestZone, bestDist = z, dist end
			end
		end
	end
	activeQueueZone = bestZone
	return bestZone, #allZones
end

local function moveToLobbySpot(root, hum, targetCf)
	teardownMover()
	hum:Move(Vector3.zero, false)
	root.CFrame = targetCf
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
end

local function parseMenuFromGui()
	if not isStageMenuOpen() then return nil end
	local menu = GuiRoot:FindFirstChild("PlayMenue")
	local root = menu and menu:FindFirstChild("Root")
	local stage = root and root:FindFirstChild("Stage")
	local banner = stage and stage:FindFirstChild("Banner")
	local worldLbl = banner and banner:FindFirstChild("Welt")
	local selLbl = stage and stage:FindFirstChild("Auswahl")
	local startBtn = stage and stage:FindFirstChild("Start")
	local cdObj = stage and stage:FindFirstChild("Countdown")
	if not (worldLbl and worldLbl:IsA("TextLabel") and selLbl and selLbl:IsA("TextLabel") and startBtn and startBtn:IsA("TextButton")) then return nil end
	local wNum = tonumber(worldLbl.Text:match("^World%s+(%d+)$"))
	local lStr, diffStr = selLbl.Text:match("^Level%s+(%d+),%s*(%a+)$")
	if not wNum or not lStr then return nil end
	local parsed = {
		Welt = "Welt" .. wNum,
		Level = tonumber(lStr),
		Schwierigkeit = diffStr,
		IchBinHost = startBtn.Visible,
		Spielbar = startBtn.Text == "Start",
		CountdownBis = cdObj and cdObj.Visible and true or nil,
		Modus = "Level",
		Offen = tonumber(lStr),
		Welten = {},
		HardFrei = {},
		fromGui = true,
	}
	for _, child in ipairs(stage:GetChildren()) do
		if child.Name == "Block" and child:IsA("GuiObject") and child.Visible then
			for _, btnObj in ipairs(child:GetChildren()) do
				local idx = tonumber(btnObj.Name:match("^Level_(%d+)$"))
				local lock = btnObj:FindFirstChild("Schloss")
				if idx and btnObj:IsA("GuiButton") and btnObj.Visible and lock and lock:IsA("GuiObject") and not lock.Visible then
					parsed.Offen = math.max(parsed.Offen, idx)
				end
			end
		end
	end
	for _, arrowSpec in ipairs({ { "WeltZurueck", -1 }, { "WeltWeiter", 1 } }) do
		local arrow = banner:FindFirstChild(arrowSpec[1])
		local img = arrow and arrow:FindFirstChild("Bild")
		if arrow and arrow.Visible and img and img:IsA("ImageLabel") and img.ImageTransparency < 0.1 then
			table.insert(parsed.Welten, { Name = "Welt" .. (wNum + arrowSpec[2]), Frei = true })
		end
	end
	return parsed
end

local function stepLobbyLoop()
	local now = os.clock()
	if not (isOn("loop") or isOn("start")) then
		activeQueueZone = nil; pendingAction = nil; lobbySettledAt = nil; menuAbsentAt = nil; startTries = 0
		writeLabel(loopStatusLbl, "Idle | choose settings, then enable Full gameplay loop")
		return
	end
	local openMenu = isStageMenuOpen()
	if not openMenu and (inMatch() or Wk:GetAttribute("RundeZustand") ~= nil) then
		activeQueueZone = nil; pendingAction = nil; lobbySettledAt = nil; menuAbsentAt = nil
		writeLabel(loopStatusLbl, "Waiting for lobby | Ingame=" .. tostring(Wk:GetAttribute("Ingame")) .. " / round=" .. tostring(Wk:GetAttribute("RundeZustand")))
		return
	end
	if roundEndData then
		if isStageMenuOpen() or voteSent then
			roundEndData = nil; voteSent = false
		else
			writeLabel(loopStatusLbl, "Waiting for round results to close")
			return
		end
	end
	if not lobbySettledAt then lobbySettledAt = now end
	if now - lobbySettledAt < 3 then
		writeLabel(loopStatusLbl, "Lobby loaded | allowing 3 seconds to settle")
		return
	end
	local st = stageMenuData
	if openMenu then
		local guiSt = parseMenuFromGui()
		if type(st) ~= "table" then
			st = guiSt
		elseif guiSt and (guiSt.Welt ~= st.Welt or guiSt.Level ~= tonumber(st.Level) or guiSt.Schwierigkeit ~= st.Schwierigkeit or guiSt.CountdownBis and not st.CountdownBis) and now - menuUpdatedAt > 1.5 then
			st = guiSt
		end
	end
	if not openMenu or type(st) ~= "table" then
		if isStageMenuOpen() then
			menuAbsentAt = menuAbsentAt or now
			writeLabel(loopStatusLbl, "Stage menu open | waiting for fresh server state")
			if isOn("loop") and now - menuAbsentAt > 8 and now - lastRecoveryTime > 12 then
				lastRecoveryTime = now; menuAbsentAt = nil; stageMenuData = nil; pendingAction = nil
				fireRemote("PlayMenue", "Aktion", "Verlassen", nil)
				writeLabel(loopStatusLbl, "Refreshing stage menu | re-entering PLAY pad")
			end
			return
		end
		menuAbsentAt = nil
		if now - lastRecoveryTime < 4 then return end
		if not isOn("loop") then
			writeLabel(loopStatusLbl, "Waiting for you to enter a PLAY pad")
			return
		end
		local root, hum = getRootAndHum()
		if not root or not hum then
			writeLabel(loopStatusLbl, "Waiting for character")
			return
		end
		local zone, zoneCount = pickQueueZone(root)
		if zone then
			local zLabel = tostring(zone:GetAttribute("PlatformId") or zone.Parent.Name)
			if isInsideQueueZone(zone, root) then
				writeLabel(loopStatusLbl, "Inside PLAY pad " .. zLabel .. " | waiting for server stage menu")
				if lastRecoveryTime > 0 and now - lastRecoveryTime >= 4 and now - lastRecoveryTime < 9 and now - lastPadTime > 3 then
					lastPadTime = now; lastRecoveryTime = 0
					moveToLobbySpot(root, hum, zone.CFrame * CFrame.new(zone.Size.X / 2 + 5, 0, 0))
				end
			else
				writeLabel(loopStatusLbl, "Teleporting to PLAY pad " .. zLabel)
				if now - lastPadTime > 3 then
					lastPadTime = now
					moveToLobbySpot(root, hum, CFrame.new(zone.Position) * root.CFrame.Rotation)
				end
			end
		else
			local lp = Cfg.lobbyPoint
			if zoneCount == 0 and type(lp) == "table" and type(lp[1]) == "number" and type(lp[2]) == "number" and type(lp[3]) == "number" then
				writeLabel(loopStatusLbl, "Teleporting to saved entrance | no live queue zones found")
				if now - lastPadTime > 3 then
					lastPadTime = now
					moveToLobbySpot(root, hum, CFrame.new(lp[1], lp[2], lp[3]) * root.CFrame.Rotation)
				end
			elseif zoneCount == 0 then
				writeLabel(loopStatusLbl, "No PLAY queue zones loaded | waiting")
			else
				writeLabel(loopStatusLbl, "All normal PLAY pads occupied | waiting for a free pad")
			end
		end
		return
	end
	menuAbsentAt = nil
	if not st.IchBinHost then
		writeLabel(loopStatusLbl, "Waiting for host permissions")
		return
	end
	if st.CountdownBis then
		pendingAction = nil; startTries = 0
		writeLabel(loopStatusLbl, "Starting selected stage | countdown confirmed")
		return
	end
	if now - menuUpdatedAt < 1.5 then
		writeLabel(loopStatusLbl, "Stage menu updated | allowing server state to settle")
		return
	end
	if pendingAction then
		local act = pendingAction
		local okConf = (act.name == "Welt" and st.Welt == act.value)
			or (act.name == "Level" and tonumber(st.Level) == act.value and st.Modus ~= "Endless")
			or (act.name == "Schwierigkeit" and st.Schwierigkeit == act.value)
		if okConf and (menuRev > act.revision or st.fromGui) then
			pendingAction = nil; lastActionTime = now
			writeLabel(loopStatusLbl, "Confirmed " .. act.name .. " | waiting before next action")
			return
		elseif now < math.max(act.at + 8, act.retryAfter or 0) then
			writeLabel(loopStatusLbl, "Waiting for server to confirm " .. act.name .. " " .. tostring(act.value or ""))
			return
		else
			pendingAction = nil
		end
	end
	if now - lastActionTime < 3 then return end
	local function dispatchMenuAction(actName, actVal)
		lastActionTime = now
		pendingAction = { name = actName, value = actVal, at = now, revision = menuRev }
		if not fireRemote("PlayMenue", "Aktion", actName, actVal) then
			pendingAction = nil
			writeLabel(loopStatusLbl, "Could not send " .. actName .. " | retrying")
		else
			writeLabel(loopStatusLbl, "Requested " .. actName .. " " .. tostring(actVal or "") .. " | awaiting confirmation")
		end
	end
	if isOn("loop") then
		local reqWorld = queuedWorld or Cfg.world
		local reqLevel = math.max(1, math.floor(tonumber(queuedLevel or Cfg.level) or 1))
		if st.Welt ~= reqWorld then
			local unlocked = false
			for _, wEntry in pairs(st.Welten or {}) do
				if wEntry.Name == reqWorld and wEntry.Frei then unlocked = true; break end
			end
			if unlocked then dispatchMenuAction("Welt", reqWorld); return end
			writeLabel(loopStatusLbl, "Waiting for " .. tostring(reqWorld) .. " unlock | target preserved")
			return
		end
		local maxOpen = tonumber(st.Offen) or 0
		if maxOpen < 1 then
			writeLabel(loopStatusLbl, "Waiting for unlocked stages")
			return
		end
		if reqLevel > maxOpen then
			writeLabel(loopStatusLbl, "Stage " .. reqLevel .. " not unlocked yet | server allows " .. maxOpen)
			return
		end
		if tonumber(st.Level) ~= reqLevel or st.Modus == "Endless" then
			dispatchMenuAction("Level", reqLevel)
			return
		end
		if st.Schwierigkeit ~= Cfg.difficulty then
			if Cfg.difficulty == "Normal" or (Cfg.difficulty == "Hard" and type(st.HardFrei) == "table" and st.HardFrei[reqLevel]) then
				dispatchMenuAction("Schwierigkeit", Cfg.difficulty)
				return
			end
			writeLabel(loopStatusLbl, "Selected difficulty not confirmed unlocked; choose it manually")
			return
		end
	end
	if st.Spielbar == false then
		writeLabel(loopStatusLbl, "Selected stage is not playable")
		return
	end
	local mScreen = GuiRoot:FindFirstChild("PlayMenue")
	local mRoot = mScreen and mScreen:FindFirstChild("Root")
	local mStage = mRoot and mRoot:FindFirstChild("Stage")
	local startBtn = mStage and mStage:FindFirstChild("Start")
	if not (startBtn and startBtn:IsA("TextButton") and startBtn.Visible and startBtn.Text == "Start") then
		writeLabel(loopStatusLbl, "Waiting for enabled Start button")
		return
	end
	cachedWorld, cachedLevel = st.Welt, tonumber(st.Level) or Cfg.level
	if isOn("loop") then
		queuedWorld, queuedLevel = cachedWorld, cachedLevel
		Cfg.world, Cfg.level = queuedWorld, queuedLevel
		persistConfig()
	end
	writeLabel(targetProgressLbl, "Progress target: " .. tostring(st.Welt) .. " / Stage " .. tostring(st.Level))
	if startTries >= 3 then
		writeLabel(loopStatusLbl, "Start not confirmed after 3 attempts | check game notice; toggle loop off/on to retry")
		return
	end
	startTries = startTries + 1
	dispatchMenuAction("Start", nil)
end

local function closestGongModel()
	local ch = liveChar()
	local root = ch and ch:FindFirstChild("HumanoidRootPart")
	if not root then return nil end
	local bestG, bestD = nil, math.huge
	for _, gModel in ipairs(TagSvc:GetTagged("WellenGongModell")) do
		if gModel:IsA("Model") and gModel:IsDescendantOf(Wk) then
			local dist = (gModel:GetPivot().Position - root.Position).Magnitude
			if dist < bestD then bestG, bestD = gModel, dist end
		end
	end
	return bestG
end

local function claimBounties()
	local res = invokeRemote("Bounty", "Holen")
	if not (type(res) == "table" and res.Erfolg and type(res.Ansicht) == "table") then return end
	for _, bucket in ipairs({ "Daily", "Weekly" }) do
		local grp = res.Ansicht[bucket]
		for _, qItem in pairs(grp and grp.Quests or {}) do
			if not HubActive or not TogglesState.bounty then return end
			if not qItem.Geholt and not qItem.Gesperrt and type(qItem.Fortschritt) == "number" and type(qItem.Anzahl) == "number" and qItem.Fortschritt >= qItem.Anzahl and qItem.Id ~= nil then
				local invFull = false
				for _, rew in pairs(qItem.Rewards or {}) do
					if rew.Art == "Aufsatz" and Me:GetAttribute("AttachmentsFull") == true then invFull = true end
				end
				if not invFull then
					invokeRemote("Bounty", "Abholen", bucket, qItem.Id)
					return
				end
			end
		end
	end
end

local function spinFreeWheel()
	local st = invokeRemote("Gluecksrad", "Status")
	if HubActive and TogglesState.wheel and type(st) == "table" and st.Geladen and st.Frei == true then
		invokeRemote("Gluecksrad", "Drehen")
	end
end

local function claimStarterBox()
	local st = invokeRemote("StarterKiste", "Status")
	if HubActive and TogglesState.starter and type(st) == "table" and st.Geladen and st.InGruppe and not st.Voll and not st.Geholt then
		invokeRemote("StarterKiste", "Abholen")
	end
end

local function claimHolidayPass()
	local st = invokeRemote("Weihnachten", "Holen")
	if HubActive and TogglesState.christmas and type(st) == "table" and st.Geladen then
		invokeRemote("Weihnachten", "Abholen", "alle")
	end
end

local function upgradeCastle()
	local gMod = RepSvc:FindFirstChild("GameModules")
	local cfgMod = gMod and gMod:FindFirstChild("BurgConfig")
	if not cfgMod then return end
	local ok, cTbl = pcall(require, cfgMod)
	if not ok or type(cTbl) ~= "table" then return end
	local cost = cTbl.preis(cTbl.vonSpieler(Me))
	if HubActive and TogglesState.castle and type(cost) == "number" and (tonumber(Me:GetAttribute("Gold")) or 0) >= cost then
		invokeRemote("Weapons", "BurgLevelUp")
	end
end

local function startRewardTask(flagKey, delaySec, taskFn)
	task.spawn(function()
		while HubActive do
			if isOn(flagKey) and not inMatch() then pcall(taskFn) end
			task.wait(delaySec)
		end
	end)
end

startRewardTask("bounty", 15, claimBounties)
startRewardTask("wheel", 60, spinFreeWheel)
startRewardTask("starter", 60, claimStarterBox)
startRewardTask("christmas", 60, claimHolidayPass)
startRewardTask("castle", 12, upgradeCastle)

local lastGongTime, lastFirePulse, lastEquipTime = 0, 0, 0
local lastAmmoVal, lastAmmoTick = nil, 0
local function setCombatStatus(msg)
	writeLabel(combatStatusLbl, msg)
end

local function clearCombatState()
	aimedPart, lockedPart, hoverSpot = nil, nil, nil
	lastPlanTime = 0; lastAmmoVal = nil; lastAmmoTick = 0; blockedSpot = nil; blockedUntil = 0
	releaseBlaster()
end

local function stepCombat()
	if not (isActive("farm") or isActive("shoot") or isOn("aim") or isOn("silent") or isActive("equip")) then
		clearCombatState()
		setCombatStatus("Idle | enable autofarm or auto shoot")
		return
	end
	if not inMatch() or roundEndData then
		clearCombatState()
		setCombatStatus("Waiting for battle")
		return
	end
	local root, hum, ch = getRootAndHum()
	if not root then
		clearCombatState()
		setCombatStatus("Waiting for living character")
		return
	end
	if Wk:GetAttribute("KarteFertig") == false then
		clearCombatState()
		setCombatStatus("Waiting for map loading")
		return
	end
	loadCombatHelpers()
	local tool = equippedBlaster()
	if not tool then
		releaseBlaster()
		if isActive("equip") and os.clock() - lastEquipTime > 0.1 then
			lastEquipTime = os.clock()
			local bp = Me:FindFirstChildOfClass("Backpack")
			if bp then
				for _, item in ipairs(bp:GetChildren()) do
					if isBlasterTool(item) then hum:EquipTool(item); break end
				end
			end
		end
		setCombatStatus("Waiting for equipped weapon")
		return
	end
	if Me:GetAttribute("WaffeBereit") == false then
		releaseBlaster()
		setCombatStatus("Weapon controller loading")
		return
	end
	local cam = Wk.CurrentCamera
	if not cam then
		releaseBlaster()
		setCombatStatus("Waiting for camera")
		return
	end
	if isActive("farm") then
		if not isZombieTargetValid(lockedPart) or not hoverSpot or os.clock() - lastPlanTime > 0.01 then
			lastPlanTime = os.clock()
			lockedPart, hoverSpot, aimedPart = chooseFarmTarget(root, ch, tool)
		end
		if isZombieTargetValid(lockedPart) and hoverSpot then
			aimedPart = pickZombieHitbox(lockedPart.Parent, cam.CFrame.Position, tool)
			if not aimedPart then
				releaseBlaster()
				setCombatStatus("Repositioning | searching for clear shot")
				if (root.Position - hoverSpot).Magnitude < 3 then
					blockedSpot, blockedUntil = hoverSpot, os.clock() + 5
					lastPlanTime = 0; hoverSpot = nil
				end
				return
			end
		else
			aimedPart = findBestTarget(true)
			if not aimedPart then
				releaseBlaster()
				setCombatStatus("No clear hover point or living target | retrying")
				return
			end
		end
	else
		lockedPart, hoverSpot = nil, nil
		aimedPart = findBestTarget(true)
	end
	if not aimedPart then
		releaseBlaster()
		setCombatStatus("Waiting for visible zombies")
		return
	end
	if not isActive("shoot") then
		releaseBlaster()
		setCombatStatus("Tracking " .. aimedPart.Parent.Name .. " | auto shoot off")
		return
	end
	if InputSvc:GetFocusedTextBox() then
		releaseBlaster()
		setCombatStatus("Paused | text field focused")
		return
	end
	local delta = aimedPart.Position - cam.CFrame.Position
	if delta.Magnitude < 0.2 or not canHitPart(cam.CFrame.Position, aimedPart, tool) then
		releaseBlaster()
		setCombatStatus("Shot obstructed | finding another position")
		lastPlanTime = 0
		return
	end
	cam.CFrame = CFrame.lookAt(cam.CFrame.Position, aimedPart.Position)
	local now = os.clock()
	if activeHeldTool ~= tool then
		releaseBlaster()
		lastAmmoVal = nil; lastAmmoTick = now
	end
	local ammo = tool:GetAttribute("_ammo")
	if ammo ~= lastAmmoVal then
		lastAmmoVal = ammo; lastAmmoTick = now
	end
	if not activeHeldTool then
		local ok, err = pcall(tool.Activate, tool)
		if not ok then
			setCombatStatus("Weapon activation failed: " .. tostring(err))
			return
		end
		activeHeldTool = tool; lastFirePulse = now
	elseif tool:GetAttribute("_reloading") ~= true and now - lastFirePulse > 0.01 then
		lastFirePulse = now
		pcall(activeHeldTool.Deactivate, activeHeldTool)
		pcall(activeHeldTool.Activate, activeHeldTool)
	end
	setCombatStatus((tool:GetAttribute("_reloading") == true and "Reloading | " or "Attacking | ") .. aimedPart.Parent.Name .. " | ammo " .. tostring(ammo or "?"))
end

local function stepGong()
	if not isActive("gong") or not inMatch() or roundEndData or Wk:GetAttribute("RundeGongStumm") ~= false or os.clock() - lastGongTime < 0.5 then return end
	local gong = closestGongModel()
	if gong then
		local root, hum = getRootAndHum()
		if not root then return end
		local gPos = gong:GetPivot().Position
		if (root.Position - gPos).Magnitude <= 12 then
			lastGongTime = os.clock()
			fireRemote("Runde", "GongTreffer", gong, "Taste")
		elseif isOn("loop") and not isZombieTargetValid(lockedPart) then
			lastGongTime = os.clock()
			hum:MoveTo(gPos)
		end
	end
end

local function readWkAttr(name) return Wk:GetAttribute(name) end
local function fmtVal(val) return val == nil and "—" or tostring(val) end
local function refreshStats()
	local curWave, totalWaves = readWkAttr("RundeWelle"), readWkAttr("RundeWellen")
	local gateHp, gateMax = readWkAttr("TorLeben"), readWkAttr("TorMaxLeben")
	if (readWkAttr("TorAnzahl") or 1) >= 2 then
		gateHp = (readWkAttr("TorLeben_1") or 0) + (readWkAttr("TorLeben_2") or 0)
		gateMax = (readWkAttr("TorMaxLeben_1") or 0) + (readWkAttr("TorMaxLeben_2") or 0)
	end
	local totEnemies, deadEnemies = readWkAttr("RundeGegnerGesamt"), readWkAttr("RundeGegnerBesiegt") or 0
	writeLabel(statWaveLbl, "Wave: " .. fmtVal(curWave) .. " / " .. fmtVal(totalWaves))
	writeLabel(statGateLbl, "Castle health: " .. fmtVal(gateHp) .. " / " .. fmtVal(gateMax))
	writeLabel(statEnemiesLbl, "Remaining enemies: " .. fmtVal(type(totEnemies) == "number" and math.max(0, totEnemies - deadEnemies) or nil))
	writeLabel(statGoldLbl, "Gold: " .. fmtVal(Me:GetAttribute("Gold")))
	writeLabel(statBossLbl, "Boss: " .. fmtVal(readWkAttr("RundeBoss")))
	writeLabel(statRaidLbl, "Raid: " .. fmtVal(readWkAttr("RaidZustand")) .. " | " .. fmtVal(readWkAttr("RaidBoss")))
	writeLabel(statPowerLbl, "Power: " .. fmtVal(Me:GetAttribute("GesamtPower")))
	if inMatch() then
		writeLabel(loopStatusLbl, "In battle | Wave " .. fmtVal(curWave) .. " / " .. fmtVal(totalWaves))
	end
end

local function cleanupHub()
	if not HubActive then return end
	HubActive = false
	releaseBlaster()
	teardownMover()
	restoreWalkSpeed()
	pcall(function() RunLoop:UnbindFromRenderStep(aimRenderStepName) end)
	if blasterCtrl and baseShootFn then pcall(function() blasterCtrl.shoot = baseShootFn end) end
	for _, conn in ipairs(BoundConns) do pcall(function() conn:Disconnect() end) end
	table.clear(BoundConns)
end

GlobalEnv[HubCleanupKey] = cleanupHub
bindConn(Me.CharacterRemoving, function()
	clearCombatState()
	teardownMover()
	restoreWalkSpeed()
end)

bindConn(RunLoop.Heartbeat, function()
	if not HubActive then return end
	local mOk, mErr = pcall(stepMovement)
	if not mOk then pcall(function() setCombatStatus("Movement error: " .. tostring(mErr)) end) end
	local cOk, cErr = pcall(stepCombat)
	if not cOk then
		releaseBlaster()
		pcall(function() setCombatStatus("Combat error: " .. tostring(cErr)) end)
	end
end)

GuiInitialized = true
persistConfig()

local prevInMatch = false
local function stepMatchState()
	local nowInMatch = inMatch()
	if nowInMatch and not prevInMatch and not isStageMenuOpen() then
		stageMenuData = nil; roundEndData = nil; voteSent = false; clearCombatState()
		activeQueueZone = nil; pendingAction = nil; lobbySettledAt = nil; menuAbsentAt = nil
		if queuedWorld then cachedWorld = queuedWorld; cachedLevel = queuedLevel end
	end
	prevInMatch = nowInMatch
	if nowInMatch then
		local wAttr = Wk:GetAttribute("RundeWelt")
		if type(wAttr) == "string" then cachedWorld = wAttr end
		local lAttr = Wk:GetAttribute("RundeLevel")
		if type(lAttr) == "number" then cachedLevel = lAttr end
	end
end

task.spawn(function()
	while HubActive do
		pcall(stepMatchState)
		pcall(stepSkipAll)
		pcall(stepRoundEnd)
		local lOk, lErr = pcall(stepLobbyLoop)
		if not lOk and (isOn("loop") or isOn("start")) then
			pcall(function() writeLabel(loopStatusLbl, "Lobby error: " .. tostring(lErr)) end)
		end
		pcall(stepGong)
		task.wait(0.2)
	end
end)

task.spawn(function()
	while HubActive do
		pcall(refreshStats)
		task.wait(1)
	end
end)

pushNotify("BrN Hub loaded! Press K to toggle the UI.")
