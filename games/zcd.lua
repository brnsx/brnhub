-- BrN Hub | Zombie Castle Defense (Rayfield UI)
local selfSource, transferredSettings = ...
if not game:IsLoaded() then game.Loaded:Wait() end

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local Run = game:GetService("RunService")
local Tags = game:GetService("CollectionService")
local Http = game:GetService("HttpService")

local me = Players.LocalPlayer
while not me do Players:GetPropertyChangedSignal("LocalPlayer"):Wait(); me = Players.LocalPlayer end
local pg = me:WaitForChild("PlayerGui")

local ID = "BrNHub_ZCD_v2"
local env = (getgenv and getgenv()) or _G
if type(env[ID]) == "function" then pcall(env[ID]) end

local alive = true
local connections = {}
local function connect(signal, fn)
	local c = signal:Connect(fn)
	table.insert(connections, c)
	return c
end

local config = {
	speed = 32, flySpeed = 55, height = 22,
	world = "Welt1", level = 1, difficulty = "Normal",
	cycle = "Next stage", finish = "Return to lobby", lobbyPoint = nil
}
local enabled = {}
local uiReady = false
local pendingWorld, pendingLevel = nil, nil
local configFile = "brn_zcd_v2_settings.json"

local function applySettings(raw, restoreToggles)
	local ok, d = pcall(Http.JSONDecode, Http, raw)
	if not ok or type(d) ~= "table" then return false end
	for k, v in pairs(d.config or {}) do
		if (config[k] ~= nil and type(v) == type(config[k])) or (k == "lobbyPoint" and type(v) == "table") then
			config[k] = v
		end
	end
	if restoreToggles and type(d.enabled) == "table" and d.enabled.autoExecute == true then
		for k, v in pairs(d.enabled) do
			if type(v) == "boolean" then enabled[k] = v end
		end
	end
	return true
end

local continued = type(transferredSettings) == "string" and applySettings(transferredSettings, true) and enabled.autoExecute == true
local restored = continued
if not continued then
	table.clear(enabled)
	if readfile and isfile then
		pcall(function()
			if isfile(configFile) then restored = applySettings(readfile(configFile), false) end
		end)
	end
end

local function snapshot()
	return Http:JSONEncode({ config = config, enabled = enabled })
end

local function save()
	if uiReady and writefile then
		pcall(function() writefile(configFile, snapshot()) end)
	end
end

local queueTeleport = queue_on_teleport or queueonteleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
local queued = false
local autoExecLabel
local function setLabelText(lbl, text)
	if not lbl then return end
	pcall(function()
		if lbl.Set then lbl:Set(text)
		elseif lbl.set then lbl.set(text) end
	end)
end

local function queueStatus(message)
	setLabelText(autoExecLabel, message)
end

local function queueNextServer()
	if not alive or not uiReady or enabled.autoExecute ~= true or queued then return end
	if type(queueTeleport) ~= "function" then
		queueStatus("Auto execute unavailable: executor has no teleport queue")
		return
	end
	local ok, err = pcall(function()
		local payload = 'local settings=' .. string.format("%q", snapshot()) .. '\ngetgenv().BrNZCDTransferredSettings=settings\nloadstring(game:HttpGet("https://hub.brenodev.qzz.io/keysystem.txt"))()'
		local result = queueTeleport(payload)
		if result == false then error("Teleport queue rejected payload") end
	end)
	queued = ok
	queueStatus(ok and "Auto execute queued | settings included" or "Auto execute failed: " .. tostring(err))
end

if (transferredSettings == nil or transferredSettings == "") and type(env.BrNZCDTransferredSettings) == "string" then
	transferredSettings = env.BrNZCDTransferredSettings
	env.BrNZCDTransferredSettings = nil
	continued = applySettings(transferredSettings, true) and enabled.autoExecute == true
	restored = continued
end

connect(me.OnTeleport, function(state)
	local name = state.Name
	if name == "Failed" then queued = false; return end
	if name == "RequestedFromServer" or name == "Started" or name == "InProgress" then
		save()
		queueNextServer()
	end
end)

local function remote(folder, name)
	local root = RS:FindFirstChild("GameRemotes")
	local f = root and root:FindFirstChild(folder)
	return f and f:FindFirstChild(name)
end

local menuState, endState = nil, nil
local menuAt, menuRevision = 0, 0
local waitingAction = nil
local startAttempts = 0
local lastVoteAt = 0
local lobbyReadyAt = nil
local menuMissingAt = nil
local recoveryAt = 0

local function menuVisible()
	local menu = pg:FindFirstChild("PlayMenue")
	return menu and menu:IsA("ScreenGui") and menu.Enabled == true
end

local lastAction, lastEntrance = 0, 0
local voted = false
local endAt = 0
local lastSelectedWorld, lastSelectedLevel = nil, nil

local function listen(folder, name, fn)
	local immediate = remote(folder, name)
	if immediate and immediate:IsA("RemoteEvent") then connect(immediate.OnClientEvent, fn); return end
	task.spawn(function()
		while alive do
			local r = remote(folder, name)
			if r and r:IsA("RemoteEvent") then connect(r.OnClientEvent, fn); return end
			task.wait(1)
		end
	end)
end

listen("PlayMenue", "Zustand", function(s)
	local previous = menuState
	menuState = type(s) == "table" and s or nil
	menuRevision = menuRevision + 1
	if not previous or not menuState or previous.Welt ~= menuState.Welt or previous.Level ~= menuState.Level or previous.Schwierigkeit ~= menuState.Schwierigkeit then
		menuAt = os.clock()
		startAttempts = 0
	end
	if not menuState then waitingAction = nil; lobbyReadyAt = nil; startAttempts = 0 end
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
		FileName = "ZCD"
	},
	Discord = {
		Enabled = true,
		Invite = "q7sQ33AHH2",
		RememberJoins = true
	},
	KeySystem = false
})

local tabs = {}
for _, name in ipairs({ "Combat", "Movement", "Lobby Loop", "Rounds", "Rewards", "Stats", "Misc" }) do
	tabs[name] = Window:CreateTab(name, nil)
end

local controls = {}
local function addSec(page, title)
	local t = tabs[page]
	if t and t.CreateSection then pcall(function() t:CreateSection(title) end) end
end

local function toggle(page, key, name)
	local initial = enabled[key] == true
	enabled[key] = initial
	local t = tabs[page]
	local ok, api = pcall(function()
		return t:CreateToggle({
			Name = name,
			CurrentValue = initial,
			Flag = "BrN_ZCD_" .. key,
			Callback = function(v)
				enabled[key] = v
				save()
			end
		})
	end)
	if ok and api then
		controls[key] = {
			Get = function() return enabled[key] == true end,
			Set = function(val)
				enabled[key] = val == true
				pcall(function() if api.Set then api:Set(val == true) end end)
			end
		}
		if controls[key]:Get() ~= initial then controls[key]:Set(initial) end
	end
end

local function setToggle(key, v)
	enabled[key] = v == true
	if controls[key] then controls[key]:Set(v == true) end
	save()
end

local function on(key) return uiReady and enabled[key] == true end
local function active(key)
	return on(key) or (on("loop") and (key == "farm" or key == "shoot" or key == "equip" or key == "gong"))
		or (on("farm") and (key == "shoot" or key == "equip"))
end

local function slider(page, key, name, min, max)
	local t = tabs[page]
	pcall(function()
		t:CreateSlider({
			Name = name,
			Range = { min, max },
			Increment = 1,
			Suffix = "",
			CurrentValue = config[key],
			Flag = "BrN_ZCD_" .. key,
			Callback = function(v)
				config[key] = v
				if key == "level" then pendingWorld, pendingLevel = nil, nil end
				save()
			end
		})
	end)
end

local function drop(page, key, name, options)
	local t = tabs[page]
	pcall(function()
		t:CreateDropdown({
			Name = name,
			Options = options,
			CurrentOption = { config[key] },
			MultipleOptions = false,
			Flag = "BrN_ZCD_" .. key,
			Callback = function(opt)
				local v = type(opt) == "table" and opt[1] or opt
				if v then
					config[key] = v
					if key == "world" then pendingWorld, pendingLevel = nil, nil end
					save()
				end
			end
		})
	end)
end

local function info(page, text)
	local t = tabs[page]
	if not t or not t.CreateLabel then return nil end
	local ok, l = pcall(function() return t:CreateLabel(text) end)
	return ok and l or nil
end

local function button(page, text, fn)
	local t = tabs[page]
	pcall(function()
		t:CreateButton({
			Name = text,
			Callback = fn
		})
	end)
end

local function notify(t)
	pcall(function()
		Rayfield:Notify({
			Title = "BrN Hub | ZCD",
			Content = tostring(t),
			Duration = 4
		})
	end)
end

local function invoke(folder, name, ...)
	local r = remote(folder, name)
	if not r or not r:IsA("RemoteFunction") then return nil end
	local ok, result = pcall(r.InvokeServer, r, ...)
	if ok then return result end
end

local function fire(folder, name, ...)
	local r = remote(folder, name)
	if r and r:IsA("RemoteEvent") then return pcall(r.FireServer, r, ...) end
	return false
end

local function inGame()
	return not menuVisible() and (workspace:GetAttribute("Ingame") == true or workspace:GetAttribute("RaidZustand") == "Kampf")
end

local function character()
	local ch = me.Character
	local h = ch and ch:FindFirstChildOfClass("Humanoid")
	if h and h.Health > 0 then return ch, h end
end

local function isWeapon(v)
	return v:IsA("Tool") and (type(v:GetAttribute("WeaponId")) == "string" or v:GetAttribute("_ammo") ~= nil)
end

local function weapon()
	local ch = character()
	if not ch then return nil end
	for _, v in ipairs(ch:GetChildren()) do
		if isWeapon(v) then return v end
	end
end

local held
local function release()
	if held then pcall(held.Deactivate, held); held = nil end
end

local function rootPart()
	local ch, h = character()
	return ch and ch:FindFirstChild("HumanoidRootPart"), h, ch
end

local function valid(p)
	local z = p and p.Parent
	local h = z and z:FindFirstChildOfClass("Humanoid")
	return h and h.Health > 0 and z:GetAttribute("Unverwundbar") ~= true and z:IsDescendantOf(workspace)
end

local castGameRays, weaponConfig
local function combatModules()
	if not castGameRays then
		local blaster = RS:FindFirstChild("Blaster")
		local utility = blaster and blaster:FindFirstChild("Utility")
		local module = utility and utility:FindFirstChild("castRays")
		if module then local ok, v = pcall(require, module); if ok and type(v) == "function" then castGameRays = v end end
	end
	if not weaponConfig then
		local modules = RS:FindFirstChild("GameModules")
		local module = modules and modules:FindFirstChild("WeaponConfig")
		if module then local ok, v = pcall(require, module); if ok and type(v) == "table" then weaponConfig = v end end
	end
end

local function weaponNumber(tool, key, attr, fallback)
	if tool and weaponConfig and type(weaponConfig.Get) == "function" then
		local ok, v = pcall(weaponConfig.Get, tool, key, attr)
		if ok and type(v) == "number" and v > 0 then return v end
	end
	local v = tool and tool:GetAttribute(attr)
	return type(v) == "number" and v > 0 and v or fallback
end

local function shotParams()
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.IgnoreWater = true
	local excluded = Tags:GetTagged("RayExclude")
	for _, pl in ipairs(Players:GetPlayers()) do
		if pl.Character then table.insert(excluded, pl.Character) end
	end
	rp.FilterDescendantsInstances = excluded
	if me.Team and not me.Neutral then pcall(function() rp.CollisionGroup = me.Team.Name end) end
	return rp
end

local function shotHits(origin, p, tool)
	if not valid(p) then return false end
	local delta = p.Position - origin
	local range = weaponNumber(tool, "Range", "range", 350)
	if delta.Magnitude < 0.2 or delta.Magnitude > range then return false end
	local radius = weaponNumber(tool, "RayRadius", "rayRadius", 0.4)
	if castGameRays then
		local ok, r = pcall(castGameRays, me, origin, { delta.Unit * math.min(range, delta.Magnitude + 2) }, radius)
		if ok and type(r) == "table" then
			local hit = r[1]
			return hit ~= nil and hit.taggedHumanoid == p.Parent:FindFirstChildOfClass("Humanoid")
		end
	end
	local hit = workspace:Raycast(origin, delta.Unit * math.min(range, delta.Magnitude + 2), shotParams())
	return hit ~= nil and hit.Instance:IsDescendantOf(p.Parent)
end

local function aimPart(z, origin, tool)
	if not z then return nil end
	for _, name in ipairs({ "Head", "UpperTorso", "Torso", "HumanoidRootPart", "LowerTorso" }) do
		local p = z:FindFirstChild(name)
		if p and p:IsA("BasePart") and shotHits(origin, p, tool) then return p end
	end
	local p = z.PrimaryPart
	if p and shotHits(origin, p, tool) then return p end
end

local function visible(p)
	local cam = workspace.CurrentCamera
	return cam ~= nil and shotHits(cam.CFrame.Position, p, weapon())
end

local function zombieList(root)
	local folder = workspace:FindFirstChild("Zombies")
	local list = {}
	if not (folder and root) then return list end
	for _, z in ipairs(folder:GetChildren()) do
		if z:IsA("Model") then
			local p = z:FindFirstChild("HumanoidRootPart") or z.PrimaryPart or z:FindFirstChild("Head")
			if p and p:IsA("BasePart") and valid(p) then
				table.insert(list, { part = p, distance = (p.Position - root.Position).Magnitude })
			end
		end
	end
	table.sort(list, function(a, b) return a.distance < b.distance end)
	return list
end

local function target(requireVisible)
	local root = rootPart()
	local cam = workspace.CurrentCamera
	local tool = weapon()
	for _, entry in ipairs(zombieList(root)) do
		if not requireVisible then return entry.part end
		if cam then
			local p = aimPart(entry.part.Parent, cam.CFrame.Position, tool)
			if p then return p end
		end
	end
end

local chosen, locked, farmGoal = nil, nil, nil
local lastPlan = 0
local rejectedPos, rejectedUntil = nil, 0

local function positionAllowed(pos)
	return not rejectedPos or os.clock() >= rejectedUntil or (pos - rejectedPos).Magnitude > 5
end

local function clearAt(pos, root, ch)
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	op.FilterDescendantsInstances = { ch }
	op.RespectCanCollide = true
	op.MaxParts = 1
	local size = Vector3.new(math.max(root.Size.X + 1.5, 3.5), math.max(root.Size.Y + 3, 5.5), math.max(root.Size.Z + 1.5, 3.5))
	return #workspace:GetPartBoundsInBox(CFrame.new(pos), size, op) == 0
end

local function planFor(p, root, ch, tool)
	if not valid(p) then return nil end
	local base = p.Position
	local height = math.clamp(config.height, 10, 70)
	local head = ch:FindFirstChild("Head")
	local eyeOffset = head and math.clamp(head.Position.Y - root.Position.Y, 1, 4) or 2
	local cam = workspace.CurrentCamera
	if cam then
		local actual = cam.CFrame.Position - root.Position
		if actual.Magnitude < 6 then eyeOffset = math.clamp(actual.Y, 0.5, 5) end
	end
	local near = Vector3.new(root.Position.X - base.X, 0, root.Position.Z - base.Z)
	local start = near.Magnitude > 1 and math.atan2(near.Z, near.X) or 0
	if farmGoal and locked == p and (farmGoal - base).Magnitude < height + 28 and positionAllowed(farmGoal) and clearAt(farmGoal, root, ch) then
		local part = aimPart(p.Parent, farmGoal + Vector3.new(0, eyeOffset, 0), tool)
		if part then return farmGoal, part end
	end
	for _, rise in ipairs({ 0, 8, 16 }) do
		for _, radius in ipairs({ 8, 16 }) do
			for i = 0, 7 do
				local angle = start + i * math.pi / 4
				local pos = base + Vector3.new(math.cos(angle) * radius, height + rise, math.sin(angle) * radius)
				if positionAllowed(pos) and clearAt(pos, root, ch) then
					local part = aimPart(p.Parent, pos + Vector3.new(0, eyeOffset, 0), tool)
					if part then return pos, part end
				end
			end
		end
	end
end

local function selectFarm(root, ch, tool)
	local candidates = zombieList(root)
	if valid(locked) then
		local pos, p = planFor(locked, root, ch, tool)
		if pos then return locked, pos, p end
	end
	for i = 1, math.min(#candidates, 4) do
		local enemy = candidates[i].part
		if enemy ~= locked then
			local pos, p = planFor(enemy, root, ch, tool)
			if pos then return enemy, pos, p end
		end
	end
	return nil, nil, nil
end

local flightPart, flightAttachment, flightVelocity = nil, nil, nil
local hoverY = nil
local speedHumanoid, speedOriginal = nil, nil

local function clearFlight()
	if flightVelocity then pcall(function() flightVelocity:Destroy() end) end
	if flightAttachment then pcall(function() flightAttachment:Destroy() end) end
	flightPart, flightAttachment, flightVelocity = nil, nil, nil
	hoverY = nil
end

local function restoreSpeed()
	if speedHumanoid and speedHumanoid.Parent and speedOriginal then
		pcall(function() speedHumanoid.WalkSpeed = speedOriginal end)
	end
	speedHumanoid, speedOriginal = nil, nil
end

local function velocity(root, v)
	if flightPart ~= root or not flightVelocity or not flightVelocity.Parent then
		clearFlight()
		flightPart = root
		flightAttachment = Instance.new("Attachment")
		flightAttachment.Name = ID
		flightAttachment.Parent = root
		flightVelocity = Instance.new("LinearVelocity")
		flightVelocity.Name = ID
		flightVelocity.Attachment0 = flightAttachment
		flightVelocity.RelativeTo = Enum.ActuatorRelativeTo.World
		flightVelocity.MaxForce = math.huge
		flightVelocity.Parent = root
	end
	flightVelocity.VectorVelocity = v
end

local function movementTick()
	local root, h = rootPart()
	if not root then clearFlight(); restoreSpeed(); return end
	local playMenu = pg:FindFirstChild("PlayMenue")
	if not inGame() and playMenu and playMenu:IsA("ScreenGui") and playMenu.Enabled then
		if flightPart then clearFlight() end
		return
	end
	if on("speedMode") then
		if speedHumanoid ~= h then restoreSpeed(); speedHumanoid = h; speedOriginal = h.WalkSpeed end
		h.WalkSpeed = config.speed
	elseif speedHumanoid then
		restoreSpeed()
	end
	if active("farm") and inGame() and not endState and valid(locked) and farmGoal then
		local pos = farmGoal
		local flat = Vector3.new(locked.Position.X, pos.Y, locked.Position.Z)
		if (root.Position - pos).Magnitude > 2 then
			if not clearAt(pos, root, root.Parent) then
				rejectedPos, rejectedUntil = pos, os.clock() + 5
				farmGoal = nil; locked = nil; chosen = nil
				clearFlight()
				return
			end
			root.CFrame = (flat - pos).Magnitude > 0.1 and CFrame.lookAt(pos, flat) or CFrame.new(pos)
			root.AssemblyLinearVelocity = Vector3.zero
		end
		velocity(root, Vector3.zero)
		root.AssemblyAngularVelocity = Vector3.zero
		return
	end
	if active("farm") and inGame() then
		if flightPart then clearFlight() end
		return
	end
	if on("loop") and not inGame() then
		if flightPart then clearFlight() end
		return
	end
	if on("fly") then
		local cam = workspace.CurrentCamera
		local move = h.MoveDirection
		local y = (UIS:IsKeyDown(Enum.KeyCode.Space) and 1 or 0) - (UIS:IsKeyDown(Enum.KeyCode.LeftControl) and 1 or 0)
		if cam then velocity(root, Vector3.new(move.X, y, move.Z) * config.flySpeed) end
		return
	end
	if on("hover") then
		if flightPart ~= root then clearFlight() end
		local y = hoverY or root.Position.Y
		velocity(root, Vector3.new(h.MoveDirection.X * h.WalkSpeed, math.clamp((y - root.Position.Y) * 8, -35, 35), h.MoveDirection.Z * h.WalkSpeed))
		hoverY = y
		return
	end
	if flightPart then clearFlight() end
end

local renderName = ID .. "_Aim"
pcall(function() Run:UnbindFromRenderStep(renderName) end)
pcall(function()
	Run:BindToRenderStep(renderName, Enum.RenderPriority.Last.Value - 1, function()
		if not alive or not inGame() or not (on("aim") or active("farm") or active("shoot")) or not valid(chosen) then return end
		local cam = workspace.CurrentCamera
		if cam and (cam.CFrame.Position - chosen.Position).Magnitude > 0.1 then
			cam.CFrame = CFrame.lookAt(cam.CFrame.Position, chosen.Position)
		end
	end)
end)

local silentAvailable = false
local originalShoot = nil
local controller = nil
pcall(function()
	controller = require(RS:WaitForChild("Blaster", 5):WaitForChild("Scripts", 5):WaitForChild("BlasterController", 5))
	if type(controller.shoot) ~= "function" then return end
	originalShoot = controller.shoot
	controller.shoot = function(self, ...)
		if not alive or not on("silent") or not inGame() then return originalShoot(self, ...) end
		local t = valid(chosen) and chosen or target(true)
		local cam = workspace.CurrentCamera
		if not (cam and t and visible(t)) then return originalShoot(self, ...) end
		local cf = cam.CFrame
		cam.CFrame = CFrame.lookAt(cf.Position, t.Position)
		local results = table.pack(pcall(originalShoot, self, ...))
		if cam.Parent then cam.CFrame = cf end
		if not results[1] then error(results[2], 0) end
		return table.unpack(results, 2, results.n)
	end
	silentAvailable = true
end)

-- Populate Tabs
addSec("Combat", "Autofarm & Aim")
local combatStatus = info("Combat", "Idle | enable autofarm or auto shoot")
toggle("Combat", "farm", "Teleport + hover autofarm (includes shooting)")
slider("Combat", "height", "Hover height", 10, 70)
toggle("Combat", "shoot", "Auto shoot")
toggle("Combat", "aim", "Visible aim lock")
toggle("Combat", "silent", "Silent aim (normal shot redirect)")
toggle("Combat", "equip", "Auto equip weapon")
info("Combat", silentAvailable and "Shot redirect available; server checks still apply." or "Shot redirect unavailable in this client; use aim lock.")

addSec("Movement", "Speed, Fly & Hover")
toggle("Movement", "speedMode", "Speed mode")
slider("Movement", "speed", "Walk speed", 16, 100)
toggle("Movement", "fly", "Fly mode")
slider("Movement", "flySpeed", "Fly speed", 15, 120)
info("Movement", "Space = up; Left Ctrl = down; movement controls = steer.")
toggle("Movement", "hover", "Hover in place / move horizontally")

addSec("Lobby Loop", "Stage & Loop")
local status = info("Lobby Loop", continued and "Resuming your selected settings..." or "Idle | choose settings, then enable Full gameplay loop")
drop("Lobby Loop", "world", "Starting world", { "Welt1", "Welt2", "Welt3", "Welt4", "Welt5", "Welt6", "Welt7", "Welt8" })
slider("Lobby Loop", "level", "Starting stage", 1, 10)
drop("Lobby Loop", "difficulty", "Difficulty", { "Normal", "Hard", "Nightmare" })
drop("Lobby Loop", "cycle", "After winning", { "Same stage", "Next stage", "Progress through worlds" })
local progressLabel = info("Lobby Loop", "Progress target: " .. config.world .. " / Stage " .. tostring(config.level))
info("Lobby Loop", "Progress through worlds: advance each stage, then enter the next world at stage 1.")
drop("Lobby Loop", "finish", "Transition", { "Return to lobby", "Direct replay / next" })
toggle("Lobby Loop", "autoExecute", "Auto execute + restore configs")
autoExecLabel = info("Lobby Loop", type(queueTeleport) == "function" and (continued and "Auto execute | settings resumed" or "Optional | enable to resume after server teleport") or "Auto execute unavailable: executor has no teleport queue")
toggle("Lobby Loop", "loop", "Full gameplay loop")
info("Lobby Loop", "Configure first. Enable Full gameplay loop only when ready to teleport.")

addSec("Lobby Loop", "Queue & Entrance")
button("Lobby Loop", "Remember lobby entrance position", function()
	if inGame() then notify("Use this at the lobby entrance only."); return end
	local root = rootPart(); if not root then return end
	local p = root.Position; config.lobbyPoint = { p.X, p.Y, p.Z }; save(); notify("Lobby entrance saved.")
end)
button("Lobby Loop", "Clear saved lobby entrance", function() config.lobbyPoint = nil; save() end)
info("Lobby Loop", "Auto-detects empty PLAY queue zones. Saved entrance is an optional fallback.")
info("Lobby Loop", "Manual execution always starts with toggles OFF. Auto execute restores active toggles only on server continuation.")

addSec("Rounds", "Wave & Match Automation")
toggle("Rounds", "gong", "Auto next-wave gong")
toggle("Rounds", "start", "Auto start hosted lobby")
toggle("Rounds", "retry", "Auto retry on defeat")
toggle("Rounds", "lobby", "Auto return to lobby")
toggle("Rounds", "replay", "Auto replay on victory")
toggle("Rounds", "next", "Auto next stage on victory")

addSec("Rewards", "Auto Claims & Upgrades")
toggle("Rewards", "bounty", "Auto claim completed bounties")
toggle("Rewards", "wheel", "Auto free wheel spin")
toggle("Rewards", "starter", "Auto claim starter crate")
toggle("Rewards", "christmas", "Auto claim Christmas pass")
toggle("Rewards", "castle", "Auto upgrade castle (spends gold)")

addSec("Stats", "Match & Player Stats")
local statWave = info("Stats", "Wave: —")
local statGate = info("Stats", "Castle health: —")
local statEnemies = info("Stats", "Remaining enemies: —")
local statGold = info("Stats", "Gold: —")
local statBoss = info("Stats", "Boss: —")
local statRaid = info("Stats", "Raid: —")
local statPower = info("Stats", "Power: —")

addSec("Misc", "Hub")
info("Misc", "Press K to toggle the Rayfield UI.")
button("Misc", "Copy Discord Invite", function()
	if setclipboard then
		setclipboard("https://discord.gg/q7sQ33AHH2")
		notify("Invite link copied to clipboard!")
	end
end)
button("Misc", "Unload Script", function()
	if env[ID] then pcall(env[ID]) end
	pcall(function() Rayfield:Destroy() end)
end)

listen("PlayMenue", "Hinweis", function(message)
	if on("loop") or on("start") then notify(tostring(message)) end
	if waitingAction then waitingAction.retryAfter = os.clock() + 5 end
end)

listen("Runde", "Ende", function(event, data)
	if event == "Start" and type(data) == "table" and not menuVisible() then
		endState = data; voted = false; endAt = os.clock(); lastVoteAt = 0; waitingAction = nil; lobbyReadyAt = nil; menuState = nil
	elseif event == "Schliessen" then
		endState = nil; voted = false; waitingAction = nil; lobbyReadyAt = nil
	end
end)

local function isGuiVisible(obj)
	local node = obj
	while node and node ~= pg do
		if node:IsA("LayerCollector") then
			if not node.Enabled then return false end
		elseif node:IsA("GuiObject") then
			if not node.Visible then return false end
		end
		node = node.Parent
	end
	return true
end

local function clickButton(btn)
	if type(firesignal) == "function" then
		for _, sig in ipairs({ "Activated", "MouseButton1Click", "MouseButton1Down", "MouseButton1Up" }) do
			local ok, s = pcall(function() return btn[sig] end)
			if ok and s then pcall(firesignal, s) end
		end
	end
	if type(btn.Activate) == "function" then pcall(btn.Activate, btn) end
end

local lastSkipAt = 0
local function skipAllTick()
	if not (on("loop") or on("lobby") or on("retry") or on("next") or on("replay")) then return end
	if os.clock() - lastSkipAt < 0.5 then return end
	for _, inst in ipairs(pg:GetDescendants()) do
		if inst:IsA("GuiButton") and isGuiVisible(inst) then
			local match = string.lower(inst.Name):find("skip all", 1, true) ~= nil
			if not match and inst:IsA("TextButton") and string.lower(inst.Text):find("skip all", 1, true) then
				match = true
			end
			if not match then
				for _, child in ipairs(inst:GetDescendants()) do
					if child:IsA("TextLabel") and child.Visible and string.lower(child.Text):find("skip all", 1, true) then
						match = true; break
					end
				end
			end
			if match then
				lastSkipAt = os.clock()
				clickButton(inst)
				return
			end
		end
	end
end

local function roundLocation(d)
	local n = tonumber(d.WeltNummer)
	local w = n and n >= 1 and n <= 8 and n % 1 == 0 and ("Welt" .. n) or lastSelectedWorld or config.world
	local l = tonumber(d.Level) or lastSelectedLevel or config.level
	return w, math.clamp(math.floor(l), 1, 10)
end

local function finishRound()
	if not endState or voted or os.clock() - endAt < 8 then return end
	local results = pg:FindFirstChild("RundenEnde")
	if not results or not results.Enabled then return end
	local lobbyButton = results:FindFirstChild("Lobby", true)
	if not lobbyButton or not lobbyButton:IsA("GuiButton") then return end
	local node = lobbyButton
	while node and node ~= results do
		if node:IsA("GuiObject") and not node.Visible then return end
		node = node.Parent
	end
	local d = endState
	local vote = nil
	local stopAtEnd = false
	if on("loop") then
		local w, l = roundLocation(d)
		local worldNumber = tonumber(w:match("^Welt(%d+)$"))
		local progressing = config.cycle ~= "Same stage"
		local crossWorld = config.cycle == "Progress through worlds"
		pendingWorld, pendingLevel = w, l
		if d.Gewonnen and progressing and not d.Endless and not d.Tutorial then
			if l < 10 then
				pendingLevel = l + 1
			elseif crossWorld and worldNumber and worldNumber < 8 then
				pendingWorld, pendingLevel = "Welt" .. (worldNumber + 1), 1
			elseif crossWorld and worldNumber == 8 then
				stopAtEnd = true
			end
		end
		local changedWorld = pendingWorld ~= w
		local changedLevel = pendingLevel ~= l
		if d.NurLobby or config.finish == "Return to lobby" or changedWorld or stopAtEnd then
			vote = "Lobby"
		elseif d.Gewonnen and changedLevel and d.NaechstesLevel then
			vote = "Next"
		elseif d.Gewonnen and changedLevel then
			vote = "Lobby"
		else
			vote = "Replay"
		end
		config.world, config.level = pendingWorld, pendingLevel
		setLabelText(progressLabel, "Progress target: " .. config.world .. " / Stage " .. tostring(config.level))
		if stopAtEnd then
			setLabelText(progressLabel, "All 8 worlds completed | returning to lobby")
			setToggle("loop", false)
			setToggle("start", false)
		end
		save()
	elseif d.NurLobby and (on("lobby") or on("retry") or on("next") or on("replay")) then
		vote = "Lobby"
	elseif not d.Gewonnen and on("retry") then
		vote = "Replay"
	elseif on("lobby") then
		vote = "Lobby"
	elseif d.Gewonnen and on("next") and d.NaechstesLevel then
		vote = "Next"
	elseif d.Gewonnen and on("replay") then
		vote = "Replay"
	end
	if vote then
		if os.clock() - lastVoteAt < 4 then return end
		lastVoteAt = os.clock()
		if fire("Runde", "Ende", "Stimme", vote) then voted = true end
	end
end

local selectedQueue = nil
local function insideQueue(zone, root)
	local p = zone.CFrame:PointToObjectSpace(root.Position)
	local half = zone.Size / 2
	return math.abs(p.X) <= half.X and math.abs(p.Z) <= half.Z and math.abs(p.Y) <= half.Y + 2
end

local function queueZones()
	local zones, seen = {}, {}
	local function add(zone)
		if zone and zone:IsA("BasePart") and zone:IsDescendantOf(workspace) and not seen[zone] then
			seen[zone] = true; table.insert(zones, zone)
		end
	end
	for _, zone in ipairs(Tags:GetTagged("QueuePlatform")) do add(zone) end
	local lobby = workspace:FindFirstChild("Lobby")
	local folder = lobby and lobby:FindFirstChild("QueuePlattformen")
	if folder then
		for _, group in ipairs(folder:GetChildren()) do add(group:FindFirstChild("QueueZone")) end
	end
	return zones
end

local function eligibleQueue(zone)
	if not zone or not zone:IsDescendantOf(workspace) then return false end
	return zone:GetAttribute("Bereich") ~= "Nightmare" and zone:GetAttribute("AnzeigeSchwierigkeit") ~= "Nightmare"
end

local function findLobbyEntrance(root)
	local zones = queueZones()
	local best, dist = nil, math.huge
	if eligibleQueue(selectedQueue) then
		if insideQueue(selectedQueue, root) or (tonumber(selectedQueue:GetAttribute("AnzeigeSpieler")) or 0) == 0 then
			return selectedQueue, #zones
		end
	end
	for _, zone in ipairs(zones) do
		if eligibleQueue(zone) then
			local occupied = tonumber(zone:GetAttribute("AnzeigeSpieler")) or 0
			if occupied == 0 or insideQueue(zone, root) then
				local d = (root.Position - zone.Position).Magnitude
				if d < dist then best, dist = zone, d end
			end
		end
	end
	selectedQueue = best
	return best, #zones
end

local function teleportLobby(root, h, cf)
	clearFlight()
	h:Move(Vector3.zero, false)
	root.CFrame = cf
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
end

local function readDisplayedMenu()
	if not menuVisible() then return nil end
	local menu = pg:FindFirstChild("PlayMenue")
	local root = menu:FindFirstChild("Root")
	local stage = root and root:FindFirstChild("Stage")
	local banner = stage and stage:FindFirstChild("Banner")
	local worldLabel = banner and banner:FindFirstChild("Welt")
	local selection = stage and stage:FindFirstChild("Auswahl")
	local startButton = stage and stage:FindFirstChild("Start")
	local countdown = stage and stage:FindFirstChild("Countdown")
	if not (worldLabel and worldLabel:IsA("TextLabel") and selection and selection:IsA("TextLabel") and startButton and startButton:IsA("TextButton")) then return nil end
	local number = tonumber(worldLabel.Text:match("^World%s+(%d+)$"))
	local level, difficulty = selection.Text:match("^Level%s+(%d+),%s*(%a+)$")
	if not number or not level then return nil end
	local data = {
		Welt = "Welt" .. number,
		Level = tonumber(level),
		Schwierigkeit = difficulty,
		IchBinHost = startButton.Visible,
		Spielbar = startButton.Text == "Start",
		CountdownBis = countdown and countdown.Visible and true or nil,
		Modus = "Level",
		Offen = tonumber(level),
		Welten = {},
		HardFrei = {},
		fromGui = true
	}
	local blocks = {}
	for _, child in ipairs(stage:GetChildren()) do
		if child.Name == "Block" and child:IsA("GuiObject") and child.Visible then table.insert(blocks, child) end
	end
	for _, block in ipairs(blocks) do
		for _, btn in ipairs(block:GetChildren()) do
			local index = tonumber(btn.Name:match("^Level_(%d+)$"))
			local lock = btn:FindFirstChild("Schloss")
			if index and btn:IsA("GuiButton") and btn.Visible and lock and lock:IsA("GuiObject") and not lock.Visible then
				data.Offen = math.max(data.Offen, index)
			end
		end
	end
	for _, entry in ipairs({ { "WeltZurueck", -1 }, { "WeltWeiter", 1 } }) do
		local arrow = banner:FindFirstChild(entry[1])
		local pic = arrow and arrow:FindFirstChild("Bild")
		if arrow and arrow.Visible and pic and pic:IsA("ImageLabel") and pic.ImageTransparency < 0.1 then
			table.insert(data.Welten, { Name = "Welt" .. (number + entry[2]), Frei = true })
		end
	end
	return data
end

local function lobbyTick()
	local now = os.clock()
	if not (on("loop") or on("start")) then
		selectedQueue = nil; waitingAction = nil; lobbyReadyAt = nil; menuMissingAt = nil; startAttempts = 0
		setLabelText(status, "Idle | choose settings, then enable Full gameplay loop")
		return
	end
	local visibleMenu = menuVisible()
	if not visibleMenu and (inGame() or workspace:GetAttribute("RundeZustand") ~= nil) then
		selectedQueue = nil; waitingAction = nil; lobbyReadyAt = nil; menuMissingAt = nil
		setLabelText(status, "Waiting for lobby | Ingame=" .. tostring(workspace:GetAttribute("Ingame")) .. " / round=" .. tostring(workspace:GetAttribute("RundeZustand")))
		return
	end
	if endState then
		if menuVisible() or voted then endState = nil; voted = false
		else setLabelText(status, "Waiting for round results to close"); return end
	end
	if not lobbyReadyAt then lobbyReadyAt = now end
	if now - lobbyReadyAt < 3 then setLabelText(status, "Lobby loaded | allowing 3 seconds to settle"); return end
	local s = menuState
	if visibleMenu then
		local display = readDisplayedMenu()
		if type(s) ~= "table" then s = display
		elseif display and (display.Welt ~= s.Welt or display.Level ~= tonumber(s.Level) or display.Schwierigkeit ~= s.Schwierigkeit or display.CountdownBis and not s.CountdownBis) and now - menuAt > 1.5 then
			s = display
		end
	end
	if not visibleMenu or type(s) ~= "table" then
		if menuVisible() then
			menuMissingAt = menuMissingAt or now
			setLabelText(status, "Stage menu open | waiting for fresh server state")
			if on("loop") and now - menuMissingAt > 8 and now - recoveryAt > 12 then
				recoveryAt = now; menuMissingAt = nil; menuState = nil; waitingAction = nil
				fire("PlayMenue", "Aktion", "Verlassen", nil)
				setLabelText(status, "Refreshing stage menu | re-entering PLAY pad")
			end
			return
		end
		menuMissingAt = nil
		if now - recoveryAt < 4 then return end
		if not on("loop") then setLabelText(status, "Waiting for you to enter a PLAY pad"); return end
		local root, h = rootPart()
		if not root or not h then setLabelText(status, "Waiting for character"); return end
		local zone, count = findLobbyEntrance(root)
		if zone then
			local label = tostring(zone:GetAttribute("PlatformId") or zone.Parent.Name)
			if insideQueue(zone, root) then
				setLabelText(status, "Inside PLAY pad " .. label .. " | waiting for server stage menu")
				if recoveryAt > 0 and now - recoveryAt >= 4 and now - recoveryAt < 9 and now - lastEntrance > 3 then
					lastEntrance = now; recoveryAt = 0
					local out = zone.CFrame * CFrame.new(zone.Size.X / 2 + 5, 0, 0)
					teleportLobby(root, h, out)
				end
			else
				setLabelText(status, "Teleporting to PLAY pad " .. label)
				if now - lastEntrance > 3 then
					lastEntrance = now
					teleportLobby(root, h, CFrame.new(zone.Position) * root.CFrame.Rotation)
				end
			end
		else
			local p = config.lobbyPoint
			if count == 0 and type(p) == "table" and type(p[1]) == "number" and type(p[2]) == "number" and type(p[3]) == "number" then
				setLabelText(status, "Teleporting to saved entrance | no live queue zones found")
				if now - lastEntrance > 3 then lastEntrance = now; teleportLobby(root, h, CFrame.new(p[1], p[2], p[3]) * root.CFrame.Rotation) end
			elseif count == 0 then setLabelText(status, "No PLAY queue zones loaded | waiting")
			else setLabelText(status, "All normal PLAY pads occupied | waiting for a free pad") end
		end
		return
	end
	menuMissingAt = nil
	if not s.IchBinHost then setLabelText(status, "Waiting for host permissions"); return end
	if s.CountdownBis then waitingAction = nil; startAttempts = 0; setLabelText(status, "Starting selected stage | countdown confirmed"); return end
	if now - menuAt < 1.5 then setLabelText(status, "Stage menu updated | allowing server state to settle"); return end
	if waitingAction then
		local a = waitingAction
		local confirmed = (a.name == "Welt" and s.Welt == a.value)
			or (a.name == "Level" and tonumber(s.Level) == a.value and s.Modus ~= "Endless")
			or (a.name == "Schwierigkeit" and s.Schwierigkeit == a.value)
		if confirmed and (menuRevision > a.revision or s.fromGui) then
			waitingAction = nil; lastAction = now
			setLabelText(status, "Confirmed " .. a.name .. " | waiting before next action"); return
		elseif now < math.max(a.at + 8, a.retryAfter or 0) then
			setLabelText(status, "Waiting for server to confirm " .. a.name .. " " .. tostring(a.value or "")); return
		else waitingAction = nil end
	end
	if now - lastAction < 3 then return end
	local function send(action, value)
		lastAction = now
		waitingAction = { name = action, value = value, at = now, revision = menuRevision }
		if not fire("PlayMenue", "Aktion", action, value) then
			waitingAction = nil; setLabelText(status, "Could not send " .. action .. " | retrying")
		else setLabelText(status, "Requested " .. action .. " " .. tostring(value or "") .. " | awaiting confirmation") end
	end
	if on("loop") then
		local wantWorld = pendingWorld or config.world
		local wantLevel = math.max(1, math.floor(tonumber(pendingLevel or config.level) or 1))
		if s.Welt ~= wantWorld then
			local allowed = false
			for _, w in pairs(s.Welten or {}) do if w.Name == wantWorld and w.Frei then allowed = true; break end end
			if allowed then send("Welt", wantWorld); return end
			setLabelText(status, "Waiting for " .. tostring(wantWorld) .. " unlock | target preserved"); return
		end
		local open = tonumber(s.Offen) or 0
		if open < 1 then setLabelText(status, "Waiting for unlocked stages"); return end
		if wantLevel > open then
			setLabelText(status, "Stage " .. wantLevel .. " not unlocked yet | server allows " .. open); return
		end
		if tonumber(s.Level) ~= wantLevel or s.Modus == "Endless" then send("Level", wantLevel); return end
		if s.Schwierigkeit ~= config.difficulty then
			if config.difficulty == "Normal" or (config.difficulty == "Hard" and type(s.HardFrei) == "table" and s.HardFrei[wantLevel]) then
				send("Schwierigkeit", config.difficulty); return
			end
			setLabelText(status, "Selected difficulty not confirmed unlocked; choose it manually"); return
		end
	end
	if s.Spielbar == false then setLabelText(status, "Selected stage is not playable"); return end
	local screen = pg:FindFirstChild("PlayMenue")
	local uiRoot = screen and screen:FindFirstChild("Root")
	local stage = uiRoot and uiRoot:FindFirstChild("Stage")
	local startButton = stage and stage:FindFirstChild("Start")
	if not (startButton and startButton:IsA("TextButton") and startButton.Visible and startButton.Text == "Start") then
		setLabelText(status, "Waiting for enabled Start button"); return
	end
	lastSelectedWorld, lastSelectedLevel = s.Welt, tonumber(s.Level) or config.level
	if on("loop") then
		pendingWorld, pendingLevel = lastSelectedWorld, lastSelectedLevel
		config.world, config.level = pendingWorld, pendingLevel; save()
	end
	setLabelText(progressLabel, "Progress target: " .. tostring(s.Welt) .. " / Stage " .. tostring(s.Level))
	if startAttempts >= 3 then
		setLabelText(status, "Start not confirmed after 3 attempts | check game notice; toggle loop off/on to retry")
		return
	end
	startAttempts = startAttempts + 1
	send("Start", nil)
end

local function nearestGong()
	local ch = character(); local root = ch and ch:FindFirstChild("HumanoidRootPart")
	if not root then return nil end
	local best, dist = nil, math.huge
	for _, g in ipairs(Tags:GetTagged("WellenGongModell")) do
		if g:IsA("Model") and g:IsDescendantOf(workspace) then
			local d = (g:GetPivot().Position - root.Position).Magnitude
			if d < dist then best, dist = g, d end
		end
	end
	return best
end

local function bounty()
	local data = invoke("Bounty", "Holen")
	if not (type(data) == "table" and data.Erfolg and type(data.Ansicht) == "table") then return end
	for _, period in ipairs({ "Daily", "Weekly" }) do
		local group = data.Ansicht[period]
		for _, q in pairs(group and group.Quests or {}) do
			if not alive or not enabled.bounty then return end
			if not q.Geholt and not q.Gesperrt and type(q.Fortschritt) == "number" and type(q.Anzahl) == "number" and q.Fortschritt >= q.Anzahl and q.Id ~= nil then
				local full = false
				for _, reward in pairs(q.Rewards or {}) do
					if reward.Art == "Aufsatz" and me:GetAttribute("AttachmentsFull") == true then full = true end
				end
				if not full then invoke("Bounty", "Abholen", period, q.Id); return end
			end
		end
	end
end

local function wheel()
	local s = invoke("Gluecksrad", "Status")
	if alive and enabled.wheel and type(s) == "table" and s.Geladen and s.Frei == true then invoke("Gluecksrad", "Drehen") end
end

local function starter()
	local s = invoke("StarterKiste", "Status")
	if alive and enabled.starter and type(s) == "table" and s.Geladen and s.InGruppe and not s.Voll and not s.Geholt then invoke("StarterKiste", "Abholen") end
end

local function christmas()
	local s = invoke("Weihnachten", "Holen")
	if alive and enabled.christmas and type(s) == "table" and s.Geladen then invoke("Weihnachten", "Abholen", "alle") end
end

local function castle()
	local modules = RS:FindFirstChild("GameModules"); local mod = modules and modules:FindFirstChild("BurgConfig")
	if not mod then return end
	local ok, c = pcall(require, mod)
	if not ok or type(c) ~= "table" then return end
	local price = c.preis(c.vonSpieler(me))
	if alive and enabled.castle and type(price) == "number" and (tonumber(me:GetAttribute("Gold")) or 0) >= price then invoke("Weapons", "BurgLevelUp") end
end

local function worker(key, interval, fn)
	task.spawn(function()
		while alive do
			if on(key) and not inGame() then pcall(fn) end
			task.wait(interval)
		end
	end)
end

worker("bounty", 15, bounty)
worker("wheel", 60, wheel)
worker("starter", 60, starter)
worker("christmas", 60, christmas)
worker("castle", 12, castle)

local lastGong, lastPulse, lastEquip = 0, 0, 0
local lastAmmo, lastAmmoChange = nil, 0
local function combatMessage(message) setLabelText(combatStatus, message) end

local function resetCombat()
	chosen, locked, farmGoal = nil, nil, nil
	lastPlan = 0; lastAmmo = nil; lastAmmoChange = 0; rejectedPos = nil; rejectedUntil = 0
	release()
end

local function combatTick()
	if not (active("farm") or active("shoot") or on("aim") or on("silent") or active("equip")) then
		resetCombat(); combatMessage("Idle | enable autofarm or auto shoot"); return
	end
	if not inGame() or endState then resetCombat(); combatMessage("Waiting for battle"); return end
	local root, h, ch = rootPart()
	if not root then resetCombat(); combatMessage("Waiting for living character"); return end
	if workspace:GetAttribute("KarteFertig") == false then resetCombat(); combatMessage("Waiting for map loading"); return end
	combatModules()
	local tool = weapon()
	if not tool then
		release()
		if active("equip") and os.clock() - lastEquip > 0.1 then
			lastEquip = os.clock()
			local bp = me:FindFirstChildOfClass("Backpack")
			if bp then
				for _, t in ipairs(bp:GetChildren()) do
					if isWeapon(t) then h:EquipTool(t); break end
				end
			end
		end
		combatMessage("Waiting for equipped weapon"); return
	end
	if me:GetAttribute("WaffeBereit") == false then release(); combatMessage("Weapon controller loading"); return end
	local cam = workspace.CurrentCamera
	if not cam then release(); combatMessage("Waiting for camera"); return end
	if active("farm") then
		if not valid(locked) or not farmGoal or os.clock() - lastPlan > 0.01 then
			lastPlan = os.clock()
			locked, farmGoal, chosen = selectFarm(root, ch, tool)
		end
		if valid(locked) and farmGoal then
			chosen = aimPart(locked.Parent, cam.CFrame.Position, tool)
			if not chosen then
				release()
				combatMessage("Repositioning | searching for clear shot")
				if (root.Position - farmGoal).Magnitude < 3 then
					rejectedPos, rejectedUntil = farmGoal, os.clock() + 5
					lastPlan = 0; farmGoal = nil
				end
				return
			end
		else
			chosen = target(true)
			if not chosen then release(); combatMessage("No clear hover point or living target | retrying"); return end
		end
	else
		locked, farmGoal = nil, nil
		chosen = target(true)
	end
	if not chosen then release(); combatMessage("Waiting for visible zombies"); return end
	if not active("shoot") then release(); combatMessage("Tracking " .. chosen.Parent.Name .. " | auto shoot off"); return end
	if UIS:GetFocusedTextBox() then release(); combatMessage("Paused | text field focused"); return end
	local delta = chosen.Position - cam.CFrame.Position
	if delta.Magnitude < 0.2 or not shotHits(cam.CFrame.Position, chosen, tool) then
		release(); combatMessage("Shot obstructed | finding another position"); lastPlan = 0; return
	end
	cam.CFrame = CFrame.lookAt(cam.CFrame.Position, chosen.Position)
	local now = os.clock()
	if held ~= tool then release(); lastAmmo = nil; lastAmmoChange = now end
	local ammo = tool:GetAttribute("_ammo")
	if ammo ~= lastAmmo then lastAmmo = ammo; lastAmmoChange = now end
	if not held then
		local ok, err = pcall(tool.Activate, tool)
		if not ok then combatMessage("Weapon activation failed: " .. tostring(err)); return end
		held = tool; lastPulse = now
	elseif tool:GetAttribute("_reloading") ~= true and now - lastPulse > 0.01 then
		lastPulse = now
		pcall(held.Deactivate, held); pcall(held.Activate, held)
	end
	combatMessage((tool:GetAttribute("_reloading") == true and "Reloading | " or "Attacking | ") .. chosen.Parent.Name .. " | ammo " .. tostring(ammo or "?"))
end

local function gongTick()
	if not active("gong") or not inGame() or endState or workspace:GetAttribute("RundeGongStumm") ~= false or os.clock() - lastGong < 0.5 then return end
	local g = nearestGong()
	if g then
		local root, h = rootPart()
		if not root then return end
		local pos = g:GetPivot().Position
		if (root.Position - pos).Magnitude <= 12 then
			lastGong = os.clock(); fire("Runde", "GongTreffer", g, "Taste")
		elseif on("loop") and not valid(locked) then
			lastGong = os.clock(); h:MoveTo(pos)
		end
	end
end

local function attr(n) return workspace:GetAttribute(n) end
local function show(v) return v == nil and "—" or tostring(v) end
local function updateStats()
	local wave, waves = attr("RundeWelle"), attr("RundeWellen")
	local hp, max = attr("TorLeben"), attr("TorMaxLeben")
	if (attr("TorAnzahl") or 1) >= 2 then
		hp = (attr("TorLeben_1") or 0) + (attr("TorLeben_2") or 0)
		max = (attr("TorMaxLeben_1") or 0) + (attr("TorMaxLeben_2") or 0)
	end
	local total, defeated = attr("RundeGegnerGesamt"), attr("RundeGegnerBesiegt") or 0
	setLabelText(statWave, "Wave: " .. show(wave) .. " / " .. show(waves))
	setLabelText(statGate, "Castle health: " .. show(hp) .. " / " .. show(max))
	setLabelText(statEnemies, "Remaining enemies: " .. show(type(total) == "number" and math.max(0, total - defeated) or nil))
	setLabelText(statGold, "Gold: " .. show(me:GetAttribute("Gold")))
	setLabelText(statBoss, "Boss: " .. show(attr("RundeBoss")))
	setLabelText(statRaid, "Raid: " .. show(attr("RaidZustand")) .. " | " .. show(attr("RaidBoss")))
	setLabelText(statPower, "Power: " .. show(me:GetAttribute("GesamtPower")))
	if inGame() then setLabelText(status, "In battle | Wave " .. show(wave) .. " / " .. show(waves)) end
end

local function shutdown()
	if not alive then return end
	alive = false
	release()
	clearFlight()
	restoreSpeed()
	pcall(function() Run:UnbindFromRenderStep(renderName) end)
	if controller and originalShoot then pcall(function() controller.shoot = originalShoot end) end
	for _, c in ipairs(connections) do pcall(function() c:Disconnect() end) end
	table.clear(connections)
end

env[ID] = shutdown
connect(me.CharacterRemoving, function() resetCombat(); clearFlight(); restoreSpeed() end)
connect(Run.Heartbeat, function()
	if not alive then return end
	local ok, err = pcall(movementTick)
	if not ok then pcall(function() combatMessage("Movement error: " .. tostring(err)) end) end
	local combatOK, combatErr = pcall(combatTick)
	if not combatOK then release(); pcall(function() combatMessage("Combat error: " .. tostring(combatErr)) end) end
end)

uiReady = true
save()

local wasInGame = false
local function stateTick()
	local nowInGame = inGame()
	if nowInGame and not wasInGame and not menuVisible() then
		menuState = nil; endState = nil; voted = false; resetCombat()
		selectedQueue = nil; waitingAction = nil; lobbyReadyAt = nil; menuMissingAt = nil
		if pendingWorld then lastSelectedWorld = pendingWorld; lastSelectedLevel = pendingLevel end
	end
	wasInGame = nowInGame
	if nowInGame then
		local w = workspace:GetAttribute("RundeWelt")
		if type(w) == "string" then lastSelectedWorld = w end
		local stage = workspace:GetAttribute("RundeLevel")
		if type(stage) == "number" then lastSelectedLevel = stage end
	end
end

task.spawn(function()
	while alive do
		pcall(stateTick)
		pcall(skipAllTick)
		pcall(finishRound)
		local ok, err = pcall(lobbyTick)
		if not ok and (on("loop") or on("start")) then pcall(function() setLabelText(status, "Lobby error: " .. tostring(err)) end) end
		pcall(gongTick)
		task.wait(0.2)
	end
end)

task.spawn(function()
	while alive do
		pcall(updateStats)
		task.wait(1)
	end
end)

notify("BrN Hub loaded! Press K to toggle the UI.")
