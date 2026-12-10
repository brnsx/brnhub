-- BrN Hub | Tower of Hell (Rayfield UI)
local BrN_TOH_Ver = "1.0.1"

local cloneref = cloneref or function(o) return o end
local hookmetamethod = hookmetamethod
local getnamecallmethod = getnamecallmethod
local setthreadidentity = setthreadidentity or (syn and syn.set_thread_identity) or function() end

local PlrSvc = cloneref(game:GetService("Players"))
local Me = PlrSvc.LocalPlayer
local Wk = cloneref(game:GetService("Workspace"))
local RunLoop = cloneref(game:GetService("RunService"))
local InpSvc = cloneref(game:GetService("UserInputService"))
local LightSvc = cloneref(game:GetService("Lighting"))
local TpSvc = cloneref(game:GetService("TeleportService"))
local TagSvc = cloneref(game:GetService("CollectionService"))
local VirtUser = cloneref(game:GetService("VirtualUser"))
local StartPlr = cloneref(game:GetService("StarterPlayer"))

if not game:IsLoaded() then game.Loaded:Wait() end

local hookActive = false

local function grabChild(parent, name, silent)
	local found = parent and (parent:FindFirstChild(name) or parent:WaitForChild(name, 5))
	if found or silent then return found end
	error(("'%s' Not Found."):format(name), 2)
end

if type(hookmetamethod) == "function" and type(getnamecallmethod) == "function" then
	pcall(function()
		local prevCall
		prevCall = hookmetamethod(game, "__namecall", function(self, ...)
			if self == Me and getnamecallmethod() == "Kick" then
				return task.wait(9e9)
			end
			return prevCall(self, ...)
		end)
		hookActive = true
	end)
end

pcall(function()
	local localAc = grabChild(grabChild(Me, "PlayerScripts", true), "LocalScript", true)
	if localAc then localAc:Destroy() end
	local starterAc = grabChild(grabChild(StartPlr, "StarterPlayerScripts", true), "LocalScript", true)
	if starterAc then starterAc:Destroy() end
end)

local GlobalEnv = _G
pcall(function()
	if type(getgenv) == "function" then
		local g = getgenv()
		if type(g) == "table" then GlobalEnv = g end
	end
end)

if type(GlobalEnv.BrN_TOH_Cleanup) == "function" then pcall(GlobalEnv.BrN_TOH_Cleanup) end

local Opts = GlobalEnv.BrN_TOH_Opts
if type(Opts) ~= "table" then
	Opts = {
		KillImmunity = false, InfJump = false, Noclip = false,
		WalkSpeed = 16, JumpPower = 50,
		FullBright = false, NoFog = false, FOV = 70,
		ESPPlayers = false, ESPKill = false,
		Headless = false, Korblox = false,
		AntiAFK = true,
	}
	GlobalEnv.BrN_TOH_Opts = Opts
end

if Opts.Noclip == nil then Opts.Noclip = false end

local activeHub = true
local boundConns = {}
local Rayfield
local savedKillParts = {}
local savedCollideParts = {}
local savedLighting = nil
local espRoot = nil
local espGroups = { players = {}, kill = {} }
local savedVisuals = {}
local nextLoopTick = 0
local killEspCap = 25
local savedStats = nil
local korbloxAsset = "rbxassetid://101851696"
local korbloxTint = Color3.fromRGB(64, 64, 64)

local function bindSig(c)
	table.insert(boundConns, c)
	return c
end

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

local function curChar()
	return Me.Character
end

local function curHum()
	local c = curChar()
	return c and c:FindFirstChildOfClass("Humanoid")
end

local function curRoot()
	local c = curChar()
	return c and c:FindFirstChild("HumanoidRootPart")
end

local function disableKillPart(part)
	if not part:IsA("BasePart") then return end
	if savedKillParts[part] == nil then
		savedKillParts[part] = { touch = part.CanTouch, query = part.CanQuery }
	end
	part.CanTouch = false
	part.CanQuery = false
end

local function disableAllKillParts()
	local total = 0
	for _, part in ipairs(TagSvc:GetTagged("KillBrick")) do
		if part:IsA("BasePart") then
			disableKillPart(part)
			total += 1
		end
	end
	return total
end

local function restoreKillParts()
	for part, prev in pairs(savedKillParts) do
		if part.Parent then
			part.CanTouch = prev.touch
			part.CanQuery = prev.query
		end
		savedKillParts[part] = nil
	end
end

local function toggleKillImmunity(state)
	Opts.KillImmunity = state == true
	if Opts.KillImmunity then
		local n = disableAllKillParts()
		pushNotice("Kill Immunity", "Disabled " .. tostring(n) .. " kill parts.", 3)
	else
		restoreKillParts()
		pushNotice("Kill Immunity", "Kill parts restored.", 3)
	end
end

local function applyNoclipStep()
	local c = curChar()
	if not c then return end
	for _, part in ipairs(c:GetDescendants()) do
		if part:IsA("BasePart") then
			if savedCollideParts[part] == nil then
				savedCollideParts[part] = part.CanCollide
			end
			if part.CanCollide then part.CanCollide = false end
		end
	end
end

local function restoreNoclipStep()
	for part, prev in pairs(savedCollideParts) do
		if part.Parent then part.CanCollide = prev end
		savedCollideParts[part] = nil
	end
end

local function toggleNoclip(state)
	Opts.Noclip = state == true
	if Opts.Noclip then
		applyNoclipStep()
	else
		restoreNoclipStep()
	end
end

local function applyMoveStats()
	local hum = curHum()
	if not hum then return end
	if not savedStats then
		savedStats = {
			walkSpeed = hum.WalkSpeed,
			jumpPower = hum.JumpPower,
			jumpHeight = hum.JumpHeight,
		}
	end
	if hum.WalkSpeed ~= Opts.WalkSpeed then
		hum.WalkSpeed = Opts.WalkSpeed
	end
	if hum.UseJumpPower then
		if hum.JumpPower ~= Opts.JumpPower then
			hum.JumpPower = Opts.JumpPower
		end
	else
		local grav = Wk.Gravity
		if grav > 0 then
			local calcHeight = (Opts.JumpPower * Opts.JumpPower) / (2 * grav)
			if math.abs(hum.JumpHeight - calcHeight) > 0.05 then
				hum.JumpHeight = calcHeight
			end
		end
	end
end

local function snapshotLighting()
	if savedLighting then return end
	savedLighting = {
		Brightness = LightSvc.Brightness,
		ClockTime = LightSvc.ClockTime,
		FogEnd = LightSvc.FogEnd,
		FogStart = LightSvc.FogStart,
		Ambient = LightSvc.Ambient,
		OutdoorAmbient = LightSvc.OutdoorAmbient,
		GlobalShadows = LightSvc.GlobalShadows,
		atmosphere = {},
	}
	for _, child in ipairs(LightSvc:GetChildren()) do
		if child:IsA("Atmosphere") then
			savedLighting.atmosphere[child] = {
				Density = child.Density, Haze = child.Haze, Glare = child.Glare,
			}
		end
	end
end

local function applyLightingMods()
	if not (Opts.FullBright or Opts.NoFog) then
		if savedLighting then
			LightSvc.Brightness = savedLighting.Brightness
			LightSvc.ClockTime = savedLighting.ClockTime
			LightSvc.FogEnd = savedLighting.FogEnd
			LightSvc.FogStart = savedLighting.FogStart
			LightSvc.Ambient = savedLighting.Ambient
			LightSvc.OutdoorAmbient = savedLighting.OutdoorAmbient
			LightSvc.GlobalShadows = savedLighting.GlobalShadows
			for atm, prev in pairs(savedLighting.atmosphere) do
				if atm.Parent then
					atm.Density = prev.Density
					atm.Haze = prev.Haze
					atm.Glare = prev.Glare
				end
			end
			savedLighting = nil
		end
		return
	end
	snapshotLighting()
	if Opts.FullBright then
		LightSvc.Brightness = 2
		LightSvc.ClockTime = 14
		LightSvc.Ambient = Color3.fromRGB(180, 180, 180)
		LightSvc.OutdoorAmbient = Color3.fromRGB(180, 180, 180)
		LightSvc.GlobalShadows = false
	end
	if Opts.NoFog then
		LightSvc.FogEnd = 1e6
		LightSvc.FogStart = 1e6
		for atm in pairs(savedLighting.atmosphere) do
			if atm.Parent then
				atm.Density = 0
				atm.Haze = 0
				atm.Glare = 0
			end
		end
	end
end

local function applyFov(val)
	Opts.FOV = val
	local cam = Wk.CurrentCamera
	if cam then cam.FieldOfView = val end
end

local function getEspFolder()
	if espRoot and espRoot.Parent then return espRoot end
	espRoot = Instance.new("Folder")
	espRoot.Name = "BrN_TOH_ESP"
	espRoot.Parent = Wk
	return espRoot
end

local function wipeEspGroup(group)
	for target, hl in pairs(espGroups[group]) do
		if hl then hl:Destroy() end
		espGroups[group][target] = nil
	end
end

local function syncEspGroup(group, wanted, fillCol)
	local folder = getEspFolder()
	for target, hl in pairs(espGroups[group]) do
		if not wanted[target] or not target.Parent then
			hl:Destroy()
			espGroups[group][target] = nil
		end
	end
	for target in pairs(wanted) do
		if not espGroups[group][target] then
			local hl = Instance.new("Highlight")
			hl.Name = "BrN_Highlight"
			hl.Adornee = target
			hl.FillColor = fillCol
			hl.OutlineColor = Color3.fromRGB(255, 255, 255)
			hl.FillTransparency = 0.65
			hl.OutlineTransparency = 0
			hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			hl.Parent = folder
			espGroups[group][target] = hl
		end
	end
end

local function refreshEsp()
	if Opts.ESPPlayers then
		local wanted = {}
		for _, p in ipairs(PlrSvc:GetPlayers()) do
			if p ~= Me and p.Character then
				wanted[p.Character] = true
			end
		end
		syncEspGroup("players", wanted, Color3.fromRGB(80, 220, 120))
	else
		wipeEspGroup("players")
	end

	if Opts.ESPKill then
		local root = curRoot()
		local origin = root and root.Position or Vector3.zero
		local entries = {}
		for _, part in ipairs(TagSvc:GetTagged("KillBrick")) do
			if part:IsA("BasePart") and part.Parent then
				entries[#entries + 1] = { part = part, dist = (part.Position - origin).Magnitude }
			end
		end
		table.sort(entries, function(a, b) return a.dist < b.dist end)
		local wanted = {}
		local cap = 31
		if Opts.ESPPlayers then
			cap = cap - math.max(0, #PlrSvc:GetPlayers() - 1)
		end
		local maxShow = math.min(killEspCap, math.max(0, cap))
		for i = 1, math.min(#entries, maxShow) do
			wanted[entries[i].part] = true
		end
		syncEspGroup("kill", wanted, Color3.fromRGB(235, 70, 70))
	else
		wipeEspGroup("kill")
	end
end

local function collectRightLegParts(char)
	local r6 = char:FindFirstChild("Right Leg")
	if r6 and r6:IsA("BasePart") then return { r6 } end
	local out = {}
	for _, n in ipairs({ "RightUpperLeg", "RightLowerLeg", "RightFoot" }) do
		local p = char:FindFirstChild(n)
		if p and p:IsA("BasePart") then out[#out + 1] = p end
	end
	return out
end

local function capturePartLook(part)
	if savedVisuals[part] then return savedVisuals[part] end
	local rec = {
		transparency = part.Transparency,
		color = part.Color,
	}
	if part:IsA("MeshPart") then
		rec.meshId = part.MeshId
		rec.textureId = part.TextureID
	end
	local face = part:FindFirstChild("face")
	if face and face:IsA("Decal") then
		rec.face = face
		rec.faceTransparency = face.Transparency
	end
	savedVisuals[part] = rec
	return rec
end

local function restorePartLook(part, rec)
	part.Transparency = rec.transparency
	part.Color = rec.color
	if part:IsA("MeshPart") then
		if part.MeshId ~= rec.meshId then part.MeshId = rec.meshId end
		if part.TextureID ~= rec.textureId then part.TextureID = rec.textureId end
	end
	if rec.face and rec.face.Parent then
		rec.face.Transparency = rec.faceTransparency
	end
end

local function applyAvatarMods()
	local c = curChar()
	if not c then return end

	local head = c:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		local rec = capturePartLook(head)
		local hMesh = head:FindFirstChild("BrN_HeadlessMesh")
		if Opts.Headless then
			head.Transparency = 1
			if rec.face and rec.face.Parent then rec.face.Transparency = 1 end
			if not hMesh and not head:IsA("MeshPart") then
				hMesh = Instance.new("SpecialMesh")
				hMesh.Name = "BrN_HeadlessMesh"
				hMesh.MeshType = Enum.MeshType.FileMesh
				hMesh.MeshId = "rbxassetid://1095708"
				hMesh.Scale = Vector3.new(0.001, 0.001, 0.001)
				hMesh.Parent = head
			end
		else
			restorePartLook(head, rec)
			if hMesh then hMesh:Destroy() end
		end
	end

	local legs = collectRightLegParts(c)
	for idx, part in ipairs(legs) do
		local rec = capturePartLook(part)
		local kMesh = part:FindFirstChild("BrN_KorbloxMesh")
		if Opts.Korblox then
			if idx == 1 then
				part.Transparency = rec.transparency
				part.Color = korbloxTint
				if part:IsA("MeshPart") then
					if part.MeshId ~= korbloxAsset then part.MeshId = korbloxAsset end
					if part.TextureID ~= "" then part.TextureID = "" end
				elseif not kMesh then
					kMesh = Instance.new("SpecialMesh")
					kMesh.Name = "BrN_KorbloxMesh"
					kMesh.MeshType = Enum.MeshType.FileMesh
					kMesh.MeshId = korbloxAsset
					kMesh.Scale = Vector3.new(1.05, 1.05, 1.05)
					kMesh.Parent = part
				end
			else
				part.Transparency = 1
			end
		else
			restorePartLook(part, rec)
			if kMesh then kMesh:Destroy() end
		end
	end
end

local function restoreAllAvatarMods()
	for part, rec in pairs(savedVisuals) do
		if part.Parent then
			pcall(restorePartLook, part, rec)
		end
		savedVisuals[part] = nil
	end
	local c = curChar()
	if c then
		for _, d in ipairs(c:GetDescendants()) do
			if d.Name == "BrN_HeadlessMesh" or d.Name == "BrN_KorbloxMesh" then
				d:Destroy()
			end
		end
	end
end

local function findTopFinish()
	local tower = Wk:FindFirstChild("tower") or Wk:FindFirstChild("Tower")
	local scope = tower or Wk
	local bestPart, bestY = nil, -math.huge
	for _, d in ipairs(scope:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == "ParticleBrick" and d.Position.Y > bestY then
			bestPart, bestY = d, d.Position.Y
		end
	end
	return bestPart
end

local function tpToFinish()
	local root = curRoot()
	if not root then
		pushNotice("Teleport", "Character not found.", 3)
		return
	end
	local goal = findTopFinish()
	if not goal then
		pushNotice("Teleport", "Finish not loaded yet. Climb higher first.", 4)
		return
	end
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = goal.CFrame + Vector3.new(0, 3, 0)
	pushNotice("Teleport", "Moved to the finish.", 3)
end

local function cleanupHub()
	if not activeHub then return end
	activeHub = false
	Opts.KillImmunity = false
	Opts.InfJump = false
	Opts.Noclip = false
	Opts.FullBright = false
	Opts.NoFog = false
	Opts.ESPPlayers = false
	Opts.ESPKill = false
	Opts.Headless = false
	Opts.Korblox = false
	restoreKillParts()
	restoreNoclipStep()
	applyLightingMods()
	wipeEspGroup("players")
	wipeEspGroup("kill")
	if espRoot then espRoot:Destroy(); espRoot = nil end
	restoreAllAvatarMods()
	local cam = Wk.CurrentCamera
	if cam then cam.FieldOfView = 70 end
	local hum = curHum()
	if hum and savedStats then
		pcall(function()
			hum.WalkSpeed = savedStats.walkSpeed
			hum.JumpPower = savedStats.jumpPower
			hum.JumpHeight = savedStats.jumpHeight
		end)
	end
	savedStats = nil
	for _, c in ipairs(boundConns) do
		pcall(function() c:Disconnect() end)
	end
	boundConns = {}
	GlobalEnv.BrN_TOH_Cleanup = nil
	GlobalEnv.BrN_TOH_Unload = nil
	pushNotice("BrN Hub | ToH", "Unloaded.", 3)
	task.delay(0.4, function()
		if Rayfield and Rayfield.Destroy then
			pcall(function() Rayfield:Destroy() end)
		end
	end)
end

bindSig(TagSvc:GetInstanceAddedSignal("KillBrick"):Connect(function(part)
	if activeHub and Opts.KillImmunity then
		task.defer(disableKillPart, part)
	end
end))

bindSig(InpSvc.JumpRequest:Connect(function()
	if not activeHub or not Opts.InfJump then return end
	local hum = curHum()
	if hum and hum.Health > 0 then
		hum:ChangeState(Enum.HumanoidStateType.Jumping)
	end
end))

bindSig(RunLoop.Stepped:Connect(function()
	if not activeHub or not Opts.Noclip then return end
	applyNoclipStep()
end))

bindSig(Me.CharacterAdded:Connect(function()
	task.wait(0.5)
	if not activeHub then return end
	savedVisuals = {}
	savedCollideParts = {}
	savedStats = nil
	applyMoveStats()
	applyAvatarMods()
	if Opts.Noclip then applyNoclipStep() end
	if Opts.KillImmunity then disableAllKillParts() end
end))

bindSig(Me.Idled:Connect(function()
	if not activeHub or not Opts.AntiAFK then return end
	pcall(function()
		VirtUser:CaptureController()
		VirtUser:ClickButton2(Vector2.new())
	end)
end))

bindSig(RunLoop.Heartbeat:Connect(function()
	if not activeHub then return end
	local now = os.clock()
	if now < nextLoopTick then return end
	nextLoopTick = now + 0.5
	if Opts.KillImmunity then disableAllKillParts() end
	applyMoveStats()
	refreshEsp()
	applyAvatarMods()
end))

---------------------------------------------------------------- Rayfield UI Setup
pcall(setthreadidentity, 8)
Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

local Window = Rayfield:CreateWindow({
	Name = "BrN Hub | Tower of Hell",
	Icon = 0,
	LoadingTitle = "BrN Hub",
	LoadingSubtitle = "discord.gg/q7sQ33AHH2",
	Theme = "Default",
	DisableRayfieldPrompts = false,
	DisableBuildWarnings = false,
	ConfigurationSaving = {
		Enabled = true,
		FolderName = "BrNHub",
		FileName = "TowerOfHell_v1"
	},
	Discord = {
		Enabled = true,
		Invite = "q7sQ33AHH2",
		RememberJoins = true
	},
	KeySystem = false
})

local pages = {}
for _, tabName in ipairs({ "Main", "Movement", "Visuals", "Server", "Misc" }) do
	pages[tabName] = Window:CreateTab(tabName, nil)
end

local function sec(page, title)
	local p = pages[page]
	if p and p.CreateSection then pcall(function() p:CreateSection(title) end) end
end

local function lbl(page, text)
	local p = pages[page]
	if not p or not p.CreateLabel then return end
	pcall(function() p:CreateLabel(text) end)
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

-- Main Tab
sec("Main", "Protection & Tower")
tgl("Main", "Kill Brick Immunity", "BrN_TOH_KillImmunity", Opts.KillImmunity, function(state)
	toggleKillImmunity(state)
end)
btn("Main", "Teleport to Finish (High Risk)", tpToFinish)
lbl("Main", "Warning: Teleporting can trigger tower detection. Use an alt account.")

sec("Main", "Info")
lbl("Main", "BrN Hub | Tower of Hell (v" .. BrN_TOH_Ver .. ") - discord.gg/q7sQ33AHH2")
lbl("Main", "Kick Bypass: " .. (hookActive and "Active" or "Unavailable"))

-- Movement Tab
sec("Movement", "Speed & Jump")
sld("Movement", "Walk Speed", 4, 60, Opts.WalkSpeed, 1, "BrN_TOH_WalkSpeed", function(v)
	Opts.WalkSpeed = v
	applyMoveStats()
end)
sld("Movement", "Jump Power", 10, 120, Opts.JumpPower, 1, "BrN_TOH_JumpPower", function(v)
	Opts.JumpPower = v
	applyMoveStats()
end)
tgl("Movement", "Infinite Jump", "BrN_TOH_InfJump", Opts.InfJump, function(state)
	Opts.InfJump = state
end)

sec("Movement", "Collision")
tgl("Movement", "Noclip", "BrN_TOH_Noclip", Opts.Noclip, function(state)
	toggleNoclip(state)
end)

-- Visuals Tab
sec("Visuals", "ESP")
tgl("Visuals", "ESP Players", "BrN_TOH_ESPPlayers", Opts.ESPPlayers, function(state)
	Opts.ESPPlayers = state
	refreshEsp()
end)
tgl("Visuals", "ESP Kill Bricks", "BrN_TOH_ESPKill", Opts.ESPKill, function(state)
	Opts.ESPKill = state
	refreshEsp()
end)

sec("Visuals", "Avatar")
tgl("Visuals", "Headless", "BrN_TOH_Headless", Opts.Headless, function(state)
	Opts.Headless = state
	applyAvatarMods()
end)
tgl("Visuals", "Korblox", "BrN_TOH_Korblox", Opts.Korblox, function(state)
	Opts.Korblox = state
	applyAvatarMods()
end)

sec("Visuals", "Lighting & Camera")
tgl("Visuals", "Full Bright", "BrN_TOH_FullBright", Opts.FullBright, function(state)
	Opts.FullBright = state
	applyLightingMods()
end)
tgl("Visuals", "Remove Fog", "BrN_TOH_NoFog", Opts.NoFog, function(state)
	Opts.NoFog = state
	applyLightingMods()
end)
sld("Visuals", "Field of View", 70, 120, Opts.FOV, 1, "BrN_TOH_FOV", function(v)
	applyFov(v)
end)

-- Server Tab
sec("Server", "Utility")
tgl("Server", "Anti-AFK", "BrN_TOH_AntiAFK", Opts.AntiAFK, function(state)
	Opts.AntiAFK = state
end)

sec("Server", "Session")
btn("Server", "Rejoin Server", function()
	pushNotice("Server", "Rejoining current server...", 2)
	task.delay(0.4, function()
		pcall(function() TpSvc:TeleportToPlaceInstance(game.PlaceId, game.JobId, Me) end)
	end)
end)
btn("Server", "Server Hop", function()
	pushNotice("Server", "Joining another server...", 2)
	task.delay(0.4, function()
		pcall(function() TpSvc:Teleport(game.PlaceId, Me) end)
	end)
end)

-- Misc Tab
sec("Misc", "Community & Control")
lbl("Misc", "Press K to toggle Rayfield UI | Discord: discord.gg/q7sQ33AHH2")
btn("Misc", "Copy Discord Invite", function()
	if setclipboard then
		setclipboard("https://discord.gg/q7sQ33AHH2")
		pushNotice("Discord Copied", "Invite link copied to clipboard!", 3)
	end
end)
btn("Misc", "Unload Hub", cleanupHub)

GlobalEnv.BrN_TOH_Cleanup = cleanupHub
GlobalEnv.BrN_TOH_Unload = cleanupHub

if Opts.KillImmunity then disableAllKillParts() end
if Opts.Noclip then applyNoclipStep() end
applyMoveStats()
applyLightingMods()
applyFov(Opts.FOV)
applyAvatarMods()
refreshEsp()

pushNotice("BrN Hub | Tower of Hell", "Loaded v" .. BrN_TOH_Ver .. " | discord.gg/q7sQ33AHH2", 4)
