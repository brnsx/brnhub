-- BrN Hub | Muscle Legends (Rayfield UI)
local BrN_ML_Ver = "1.0.4"

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local cloneref = cloneref or function(o) return o end
local setthreadidentity = setthreadidentity or (syn and syn.set_thread_identity) or function() end

local PlrSvc = cloneref(game:GetService("Players"))
local Wk = cloneref(game:GetService("Workspace"))
local RepSvc = cloneref(game:GetService("ReplicatedStorage"))
local InputSvc = cloneref(game:GetService("UserInputService"))
local VirtUserSvc = cloneref(game:GetService("VirtualUser"))
local TpSvc = cloneref(game:GetService("TeleportService"))
local HttpSvc = cloneref(game:GetService("HttpService"))
local LightSvc = cloneref(game:GetService("Lighting"))

local Me = PlrSvc.LocalPlayer
while not Me do
	PlrSvc:GetPropertyChangedSignal("LocalPlayer"):Wait()
	Me = PlrSvc.LocalPlayer
end

local EventsFolder = RepSvc:WaitForChild("rEvents")

local Opts = {
	Speed = 16,
	Jump = 50,
	AntiAFK = true,
	InfJump = false,
	NoClip = false,
	AutoTrain = false,
	TrainSpeed = 20,
	SpeedGrind = false,
	AutoChest = false,
	AutoRebirth = false,
	AutoSize2 = false,
	AutoKillNoAnim = false,
	AutoKill = false,
	AutoBrawl = false,
	GodMode = false,
	AntiFling = false,
	WaterWalk = false,
	LockPos = false,
	HidePets = false,
	DisableTrade = false,
	KillTarget = false,
}

local WaterParts = {}
local VisitedServers = {}
local WhitelistMap = {}
local WhitelistInputName = ""
local TargetPlayerName = nil

local ExerciseList = { "Weight", "Pushups", "Handstands", "Situps" }
local ExerciseAttrMap = {
	Weight = "workoutTime",
	Pushups = "pushupTime",
	Situps = "situpTime",
	Handstands = "handstandTime",
}

local function getChar()
	return Me.Character
end

local function getRoot()
	local c = getChar()
	return c and c:FindFirstChild("HumanoidRootPart")
end

local function getHum()
	local c = getChar()
	return c and c:FindFirstChildOfClass("Humanoid")
end

local Rayfield

local function notify(title, content, duration)
	if Rayfield and Rayfield.Notify then
		pcall(function()
			Rayfield:Notify({
				Title = title or "BrN Hub | ML",
				Content = content or "",
				Duration = duration or 4,
			})
		end)
	end
end

local function invokeOrFire(remoteName, ...)
	local r = EventsFolder:FindFirstChild(remoteName)
	if not r then return false, nil end
	local args = table.pack(...)
	local returned = nil
	local ok = pcall(function()
		if r:IsA("RemoteFunction") then
			returned = r:InvokeServer(table.unpack(args, 1, args.n))
		else
			r:FireServer(table.unpack(args, 1, args.n))
		end
	end)
	return ok, returned
end

local function findTool(name)
	local char = getChar()
	local bp = Me:FindFirstChild("Backpack")
	local candidates = { name }
	local singular = name:gsub("s$", "")
	if singular ~= name then
		table.insert(candidates, singular)
	end
	for _, n in ipairs(candidates) do
		if char and char:FindFirstChild(n) then return char:FindFirstChild(n) end
		if bp and bp:FindFirstChild(n) then return bp:FindFirstChild(n) end
	end
	return nil
end

local function equipTool(name)
	local char = getChar()
	local tool = findTool(name)
	if tool and char and tool.Parent ~= char then
		pcall(function() tool.Parent = char end)
		return true
	end
	return tool ~= nil
end

local function unequipTool(name)
	local char = getChar()
	local bp = Me:FindFirstChild("Backpack")
	if not char or not bp then return end
	local tool = char:FindFirstChild(name) or char:FindFirstChild(name:gsub("s$", ""))
	if tool then
		pcall(function() tool.Parent = bp end)
	end
end

local function sendRepEvent()
	local ev = Me:FindFirstChild("muscleEvent")
	if ev then
		pcall(function() ev:FireServer("rep") end)
	end
end

local function setPunchCooldown(value)
	local tool = findTool("Punch")
	if tool then
		local at = tool:FindFirstChild("attackTime")
		if at then
			pcall(function() at.Value = value end)
		end
	end
end

local function pulseExercise(name)
	equipTool(name)
	local tool = findTool(name)
	local char = getChar()
	if tool and char and tool.Parent == char then
		local attrName = ExerciseAttrMap[name]
		local attrObj = attrName and tool:FindFirstChild(attrName)
		if attrObj then
			pcall(function() attrObj.Value = 0 end)
		end
		pcall(function() tool:Activate() end)
	end
end

local function touchBothHands(target)
	local char = getChar()
	local rHand = char and char:FindFirstChild("RightHand")
	local lHand = char and char:FindFirstChild("LeftHand")
	if not (rHand and lHand and target and target.Character) then return end
	local root = target.Character:FindFirstChild("HumanoidRootPart")
	if not root then return end
	pcall(function()
		firetouchinterest(rHand, root, 1)
		firetouchinterest(lHand, root, 1)
		firetouchinterest(rHand, root, 0)
		firetouchinterest(lHand, root, 0)
	end)
end

local function applyAntiFlingToChar(char, active)
	if not char then return end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
	if active then
		if not hrp:FindFirstChild("BrN_AntiFling_BV") then
			local bv = Instance.new("BodyVelocity")
			bv.Name = "BrN_AntiFling_BV"
			bv.MaxForce = Vector3.new(1e5, 0, 1e5)
			bv.Velocity = Vector3.zero
			bv.P = 1250
			bv.Parent = hrp
		end
	else
		local existing = hrp:FindFirstChild("BrN_AntiFling_BV")
		if existing then
			existing:Destroy()
		end
	end
end

Me.Idled:Connect(function()
	if Opts.AntiAFK then
		pcall(function()
			VirtUserSvc:CaptureController()
			VirtUserSvc:ClickButton2(Vector2.new())
		end)
	end
end)

Me.CharacterAdded:Connect(function(char)
	char:WaitForChild("Humanoid")
	task.wait(0.3)
	char.Humanoid.WalkSpeed = Opts.Speed
	char.Humanoid.UseJumpPower = true
	char.Humanoid.JumpPower = Opts.Jump
	if Opts.LockPos then
		local hrp = char:FindFirstChild("HumanoidRootPart")
		if hrp then hrp.Anchored = true end
	end
	if Opts.AntiFling then
		task.delay(0.2, function()
			if Opts.AntiFling then applyAntiFlingToChar(char, true) end
		end)
	end
	if Opts.GodMode then
		task.spawn(function()
			task.wait(0.5)
			local root = getRoot()
			if root then root.CFrame = CFrame.new(4011, 26043, -2394) end
		end)
	end
	if Opts.AutoTrain then
		task.spawn(function()
			task.wait(1)
			for _, name in ipairs(ExerciseList) do
				equipTool(name)
			end
		end)
	end
end)

InputSvc.JumpRequest:Connect(function()
	if Opts.InfJump then
		local hum = getHum()
		if hum then
			hum:ChangeState(Enum.HumanoidStateType.Jumping)
		end
	end
end)

---------------------------------------------------------------- Rayfield UI Setup
pcall(setthreadidentity, 8)
Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

local Window = Rayfield:CreateWindow({
	Name = "BrN Hub | Muscle Legends",
	Icon = 0,
	LoadingTitle = "BrN Hub",
	LoadingSubtitle = "discord.gg/q7sQ33AHH2",
	Theme = "Default",
	DisableRayfieldPrompts = false,
	DisableBuildWarnings = false,
	ConfigurationSaving = {
		Enabled = true,
		FolderName = "BrNHub",
		FileName = "MuscleLegends_v1",
	},
	Discord = {
		Enabled = true,
		Invite = "q7sQ33AHH2",
		RememberJoins = true,
	},
	KeySystem = false,
})

local pages = {}
for _, tabName in ipairs({ "Main", "Combat", "Teleport", "Status", "Visual", "Server", "Misc", "Credits" }) do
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

local function inp(page, name, placeholder, flag, cb)
	local p = pages[page]
	if not p or not p.CreateInput then return end
	pcall(function()
		p:CreateInput({
			Name = name,
			CurrentValue = "",
			PlaceholderText = placeholder or "",
			RemoveTextAfterFocusLost = false,
			Flag = flag,
			Callback = function(txt) if cb then cb(txt) end end,
		})
	end)
end

-- Main Tab
sec("Main", "Character & Movement")
sld("Main", "Walk Speed", 16, 300, 16, 1, "BrN_ML_Speed", function(v)
	Opts.Speed = v
	local hum = getHum()
	if hum then hum.WalkSpeed = v end
end)

sld("Main", "Jump Power", 50, 500, 50, 5, "BrN_ML_Jump", function(v)
	Opts.Jump = v
	local hum = getHum()
	if hum then
		hum.UseJumpPower = true
		hum.JumpPower = v
	end
end)

tgl("Main", "Infinite Jump", "BrN_ML_InfJump", false, function(state)
	Opts.InfJump = state
end)

tgl("Main", "No Clip", "BrN_ML_NoClip", false, function(state)
	Opts.NoClip = state
	if state then
		while Opts.NoClip do
			local char = getChar()
			if char then
				for _, part in pairs(char:GetDescendants()) do
					if part:IsA("BasePart") and part.CanCollide then
						part.CanCollide = false
					end
				end
			end
			task.wait(0.1)
		end
	end
end)

sec("Main", "Training & Grinding")
tgl("Main", "Auto Train", "BrN_ML_AutoTrain", false, function(state)
	Opts.AutoTrain = state
	if state then
		while Opts.AutoTrain do
			sendRepEvent()
			for _, name in ipairs(ExerciseList) do
				pulseExercise(name)
			end
			local rate = Opts.TrainSpeed or 20
			task.wait(1 / rate)
		end
	else
		for _, name in ipairs(ExerciseList) do
			unequipTool(name)
		end
	end
end)

sld("Main", "Train Speed", 5, 100, 20, 5, "BrN_ML_TrainSpeed", function(v)
	Opts.TrainSpeed = v
end)

tgl("Main", "Speed Grind", "BrN_ML_SpeedGrind", false, function(state)
	Opts.SpeedGrind = state
	if state then
		for _ = 1, 12 do
			task.spawn(function()
				while Opts.SpeedGrind do
					sendRepEvent()
					task.wait(0.083)
				end
			end)
		end
	end
end)

for _, name in ipairs(ExerciseList) do
	local flag = "BrN_ML_Ex_" .. name
	tgl("Main", "Auto " .. name, flag, false, function(state)
		Opts[flag] = state
		if state then
			while Opts[flag] do
				pulseExercise(name)
				task.wait(0.1)
			end
		else
			unequipTool(name)
		end
	end)
end

sec("Main", "Chests & Rebirth")
tgl("Main", "Auto Collect Chests", "BrN_ML_AutoChest", false, function(state)
	Opts.AutoChest = state
	if state then
		while Opts.AutoChest do
			local root = getRoot()
			if root then
				for _, d in ipairs(Wk:GetDescendants()) do
					if not Opts.AutoChest then break end
					local lower = d.Name:lower()
					if d:IsA("BasePart") and (lower:find("chest") or lower:find("gem")) then
						root.CFrame = d.CFrame * CFrame.new(0, 1, (d.Size.Z / 2) + 2)
						task.wait(0.1)
						invokeOrFire("checkChestRemote", d.Name)
					end
				end
			end
			task.wait(1)
		end
	end
end)

tgl("Main", "Auto Rebirth", "BrN_ML_AutoRebirth", false, function(state)
	Opts.AutoRebirth = state
	if state then
		while Opts.AutoRebirth do
			invokeOrFire("rebirthRemote", "rebirthRequest")
			task.wait(0.1)
		end
	end
end)

btn("Main", "Rebirth Now", function()
	local r = EventsFolder:FindFirstChild("rebirthRemote")
	if not r then
		notify("Rebirth", "rebirthRemote not found.", 3)
		return
	end
	local ok, ret = invokeOrFire("rebirthRemote", "rebirthRequest")
	notify("Rebirth", "ok=" .. tostring(ok) .. " return=" .. tostring(ret), 5)
end)

tgl("Main", "Auto Size 2", "BrN_ML_AutoSize2", false, function(state)
	Opts.AutoSize2 = state
	if state then
		while Opts.AutoSize2 do
			invokeOrFire("changeSpeedSizeRemote", "changeSize", 2)
			task.wait(0.1)
		end
	end
end)

-- Combat Tab (reordered: Survival & Brawl first, then Punch & Auto Kill)
sec("Combat", "Survival & Brawl")
tgl("Combat", "God Mode", "BrN_ML_GodMode", false, function(state)
	Opts.GodMode = state
	if state then
		while Opts.GodMode do
			local root = getRoot()
			if root then
				root.CFrame = CFrame.new(4011, 26043, -2394)
				root.Velocity = Vector3.zero
			end
			task.wait(0.05)
		end
	end
end)

tgl("Combat", "Anti Fling", "BrN_ML_AntiFling", false, function(state)
	Opts.AntiFling = state
	applyAntiFlingToChar(getChar(), state)
end)

tgl("Combat", "Walk on Water", "BrN_ML_Water", false, function(state)
	Opts.WaterWalk = state
	if state and #WaterParts == 0 then
		local pSize = 2048
		local basePos = Vector3.new(-2, -9.5, -2)
		for x = -5, 5 do
			for z = -5, 5 do
				local p = Instance.new("Part")
				p.Size = Vector3.new(pSize, 1, pSize)
				p.Position = basePos + Vector3.new(x * pSize, 0, z * pSize)
				p.Anchored = true
				p.Transparency = 1
				p.CanCollide = true
				p.Parent = Wk
				table.insert(WaterParts, p)
			end
		end
	end
	for _, p in ipairs(WaterParts) do
		if p and p.Parent then
			p.CanCollide = state
		end
	end
end)

btn("Combat", "FE Invisible", function()
	local root = getRoot()
	if not root then return end
	local saved = root.CFrame
	root.CFrame = CFrame.new(915.095215, 37.5268936, 349.808533)
	task.wait(0.5)
	local char = getChar()
	local lt = char and char:FindFirstChild("LowerTorso")
	if lt then
		local rootAt = lt:FindFirstChild("Root")
		if rootAt then
			local cloned = rootAt:Clone()
			rootAt:Destroy()
			cloned.Parent = lt
		end
	end
	task.wait(0.5)
	local r2 = getRoot()
	if r2 then r2.CFrame = saved end
	notify("Invisible", "Applied.", 2)
end)

tgl("Combat", "Auto Join Brawl", "BrN_ML_AutoBrawl", false, function(state)
	Opts.AutoBrawl = state
	if state then
		while Opts.AutoBrawl do
			invokeOrFire("brawlEvent", "joinBrawl")
			task.wait(2)
		end
	end
end)

sec("Combat", "Punch & Auto Kill")
btn("Combat", "Fast Punch", function()
	equipTool("Punch")
	setPunchCooldown(0.065)
	notify("Punch", "Fast punch applied.", 2)
end)

btn("Combat", "Normal Punch", function()
	setPunchCooldown(0.35)
	notify("Punch", "Normal punch restored.", 2)
end)

tgl("Combat", "Auto Punch (No Anim)", "BrN_ML_AutoKillNoAnim", false, function(state)
	Opts.AutoKillNoAnim = state
	if state then
		while Opts.AutoKillNoAnim do
			equipTool("Punch")
			setPunchCooldown(0.065)
			local ev = Me:FindFirstChild("muscleEvent")
			if ev then
				pcall(function() ev:FireServer("punch", "rightHand") end)
				pcall(function() ev:FireServer("punch", "leftHand") end)
			end
			task.wait()
		end
	else
		unequipTool("Punch")
	end
end)

tgl("Combat", "Auto Kill Players", "BrN_ML_AutoKill", false, function(state)
	Opts.AutoKill = state
	if state then
		if not firetouchinterest then
			notify("Combat", "Your executor lacks firetouchinterest.", 3)
			return
		end
		while Opts.AutoKill do
			equipTool("Punch")
			setPunchCooldown(0.065)
			for _, target in ipairs(PlrSvc:GetPlayers()) do
				if target ~= Me and not WhitelistMap[target.Name] then
					touchBothHands(target)
				end
			end
			task.wait(0.1)
		end
	else
		unequipTool("Punch")
	end
end)

inp("Combat", "Whitelist Player", "username", "BrN_ML_WhitelistInput", function(txt)
	WhitelistInputName = txt
end)

btn("Combat", "Add to Whitelist", function()
	if WhitelistInputName and WhitelistInputName ~= "" then
		WhitelistMap[WhitelistInputName] = true
		notify("Whitelist", WhitelistInputName .. " added.", 2)
	end
end)

btn("Combat", "Remove from Whitelist", function()
	if WhitelistInputName and WhitelistInputName ~= "" then
		WhitelistMap[WhitelistInputName] = nil
		notify("Whitelist", WhitelistInputName .. " removed.", 2)
	end
end)

inp("Combat", "Target Player", "exact username", "BrN_ML_TargetInput", function(txt)
	TargetPlayerName = txt
end)

tgl("Combat", "Kill Target Player", "BrN_ML_KillTarget", false, function(state)
	Opts.KillTarget = state
	if state then
		if not firetouchinterest then
			notify("Combat", "Your executor lacks firetouchinterest.", 3)
			return
		end
		while Opts.KillTarget do
			equipTool("Punch")
			setPunchCooldown(0.065)
			local target = TargetPlayerName and PlrSvc:FindFirstChild(TargetPlayerName)
			if target and target ~= Me then
				touchBothHands(target)
			end
			task.wait(0.1)
		end
	else
		unequipTool("Punch")
	end
end)

-- Teleport Tab
sec("Teleport", "Gyms & Areas")
local LocationData = {
	{ "Starter Island", CFrame.new(226.252472, 13.1526947, 219.366516) },
	{ "Tiny Island", CFrame.new(-31.8626194, 11.0588026, 2087.88672) },
	{ "Beach", CFrame.new(-365.798309, 49.5082932, -501.618591) },
	{ "Jungle Gym", CFrame.new(-8137, 33, 2820) },
	{ "Jungle Bench", CFrame.new(-8629.88086, 69.8842468, 1855.03467) },
	{ "Jungle Bar Lift", CFrame.new(-8678.05566, 19.5030098, 2089.25977) },
	{ "Jungle Squat", CFrame.new(-8374.25586, 39.5933418, 2932.44995) },
	{ "Frost Gym", CFrame.new(-2933.47998, 34.6399612, -579.946045) },
	{ "Mythical Gym", CFrame.new(2659.50635, 26.6095238, 934.690613) },
	{ "Eternal Gym", CFrame.new(-7176.19141, 50.394104, -1106.31421) },
	{ "Legend Gym", CFrame.new(4446.91699, 1009.46698, -3983.76074) },
	{ "Muscle King", CFrame.new(-8626, 20, -5730) },
	{ "Brawl Aura 1", CFrame.new(985.910645, 168.795364, -7037.80615) },
	{ "Brawl Aura 2", CFrame.new(4466.75342, 339.973602, -8425.74512) },
	{ "Brawl Aura 3", CFrame.new(-1901.87695, 256.895432, -5899.64795) },
}

local ChosenCFrame = LocationData[1][2]
local LocationLabels = {}
for _, entry in ipairs(LocationData) do
	table.insert(LocationLabels, entry[1])
end

dd("Teleport", "Location", LocationLabels, LocationLabels[1], "BrN_ML_Location", function(v)
	for _, entry in ipairs(LocationData) do
		if entry[1] == v then
			ChosenCFrame = entry[2]
			break
		end
	end
end)

btn("Teleport", "Teleport to Location", function()
	local root = getRoot()
	if root and ChosenCFrame then
		root.CFrame = ChosenCFrame
		notify("Teleport", "Arrived.", 2)
	end
end)

btn("Teleport", "Random Player", function()
	local others = {}
	for _, p in ipairs(PlrSvc:GetPlayers()) do
		if p ~= Me and p.Character and p.Character:FindFirstChild("Head") then
			table.insert(others, p)
		end
	end
	if #others > 0 then
		local t = others[math.random(1, #others)]
		local root = getRoot()
		if root then
			root.CFrame = CFrame.new(t.Character.Head.Position)
		end
	end
end)

-- Status Tab
sec("Status", "Session Gains")

local function formatCompact(value)
	if value >= 1e15 then return string.format("%.1fQa", value / 1e15)
	elseif value >= 1e12 then return string.format("%.1fT", value / 1e12)
	elseif value >= 1e9 then return string.format("%.1fB", value / 1e9)
	elseif value >= 1e6 then return string.format("%.1fM", value / 1e6)
	elseif value >= 1e3 then return string.format("%.1fK", value / 1e3)
	else return tostring(value) end
end

local StatusLabels = {
	Time = lbl("Status", "Time spent in this server: 00:00"),
	Strength = lbl("Status", "Strength gained: 0"),
	Durability = lbl("Status", "Durability gained: 0"),
	Agility = lbl("Status", "Agility gained: 0"),
	Kills = lbl("Status", "Kills gained: 0"),
	Evil = lbl("Status", "Evil Karma gained: 0"),
	Good = lbl("Status", "Good Karma gained: 0"),
}

local function safeSetLabel(labelObj, text)
	if labelObj and labelObj.Set then
		pcall(function() labelObj:Set(text) end)
	end
end

task.spawn(function()
	pcall(function()
		local leaderstats = Me:WaitForChild("leaderstats", 15)
		local strengthStat = leaderstats:WaitForChild("Strength", 15)
		local killsStat = leaderstats:WaitForChild("Kills", 15)
		local durabilityStat = Me:WaitForChild("Durability", 15)
		local agilityStat = Me:WaitForChild("Agility", 15)
		local evilStat = Me:WaitForChild("evilKarma", 5)
		local goodStat = Me:WaitForChild("goodKarma", 5)

		local baseVals = {
			strength = strengthStat.Value,
			durability = durabilityStat.Value,
			agility = agilityStat.Value,
			kills = killsStat.Value,
			evil = evilStat and evilStat.Value or 0,
			good = goodStat and goodStat.Value or 0,
		}
		local sessionStart = tick()

		local function refreshStats()
			safeSetLabel(StatusLabels.Strength, "Strength gained: " .. formatCompact(strengthStat.Value - baseVals.strength))
			safeSetLabel(StatusLabels.Durability, "Durability gained: " .. formatCompact(durabilityStat.Value - baseVals.durability))
			safeSetLabel(StatusLabels.Agility, "Agility gained: " .. formatCompact(agilityStat.Value - baseVals.agility))
			safeSetLabel(StatusLabels.Kills, "Kills gained: " .. formatCompact(killsStat.Value - baseVals.kills))
			if evilStat then safeSetLabel(StatusLabels.Evil, "Evil Karma gained: " .. formatCompact(evilStat.Value - baseVals.evil)) end
			if goodStat then safeSetLabel(StatusLabels.Good, "Good Karma gained: " .. formatCompact(goodStat.Value - baseVals.good)) end
		end

		strengthStat.Changed:Connect(refreshStats)
		durabilityStat.Changed:Connect(refreshStats)
		agilityStat.Changed:Connect(refreshStats)
		killsStat.Changed:Connect(refreshStats)
		if evilStat then evilStat.Changed:Connect(refreshStats) end
		if goodStat then goodStat.Changed:Connect(refreshStats) end

		while true do
			local elapsed = tick() - sessionStart
			local mins = math.floor(elapsed / 60)
			local secs = math.floor(elapsed % 60)
			safeSetLabel(StatusLabels.Time, string.format("Time spent in this server: %02d:%02d", mins, secs))
			task.wait(1)
		end
	end)
end)

-- Visual Tab
sec("Visual", "Optimization & Lighting")
btn("Visual", "Anti Lag", function()
	local count = 0
	for _, obj in pairs(Wk:GetDescendants()) do
		if obj:IsA("ParticleEmitter") then
			pcall(function() obj.Enabled = false end)
			count = count + 1
		elseif obj:IsA("PointLight") or obj:IsA("SpotLight") or obj:IsA("SurfaceLight") then
			pcall(function() obj.Enabled = false end)
		end
	end
	LightSvc.FogEnd = 100000
	notify("Visual", count .. " emitters disabled.", 2)
end)

dd("Visual", "Time of Day", { "Day", "Night", "Midnight" }, "Day", "BrN_ML_Time", function(v)
	if v == "Day" then
		LightSvc.ClockTime = 12
	elseif v == "Night" then
		LightSvc.ClockTime = 0
	elseif v == "Midnight" then
		LightSvc.ClockTime = 6
	end
end)

-- Server Tab
sec("Server", "Session & Hop")
btn("Server", "Rejoin Server", function()
	pcall(function() TpSvc:Teleport(game.PlaceId, Me) end)
end)

btn("Server", "Server Hop", function()
	local ok, res = pcall(function()
		return game:HttpGet("https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100")
	end)
	if not ok then
		notify("Hop", "Failed to fetch servers.", 2)
		return
	end
	local parsed = HttpSvc:JSONDecode(res)
	if parsed and parsed.data then
		for _, srv in ipairs(parsed.data) do
			if srv.id ~= game.JobId and not VisitedServers[srv.id]
				and srv.playing < srv.maxPlayers and not srv.privateServer
			then
				VisitedServers[srv.id] = true
				pcall(function() TpSvc:TeleportToPlaceInstance(game.PlaceId, srv.id, Me) end)
				return
			end
		end
	end
	notify("Hop", "No new server found.", 2)
end)

btn("Server", "Copy Server Link", function()
	local link = "https://www.roblox.com/games/" .. game.PlaceId .. "/?serverId=" .. game.JobId
	if type(setclipboard) == "function" then
		setclipboard(link)
		notify("Server", "Server link copied.", 2)
	end
end)

-- Misc Tab
sec("Misc", "Utility Toggles")
tgl("Misc", "Anti AFK", "BrN_ML_AntiAFK", true, function(state)
	Opts.AntiAFK = state
end)

tgl("Misc", "Lock Position", "BrN_ML_LockPos", false, function(state)
	Opts.LockPos = state
	local hrp = getRoot()
	if hrp then
		hrp.Anchored = state
	end
end)

tgl("Misc", "Hide Pets", "BrN_ML_HidePets", false, function(state)
	Opts.HidePets = state
	invokeOrFire("showPetsEvent", state and "hidePets" or "showPets")
end)

tgl("Misc", "Disable Trade", "BrN_ML_DisableTrade", false, function(state)
	Opts.DisableTrade = state
	invokeOrFire("tradingEvent", state and "disableTrading" or "enableTrading")
end)

btn("Misc", "Turn Small", function()
	invokeOrFire("changeSpeedSizeRemote", "changeSize", 1)
end)

-- Credits Tab
sec("Credits", "BrN Hub Info")
lbl("Credits", "BrN Hub | Muscle Legends (v" .. BrN_ML_Ver .. ")")
lbl("Credits", "Discord: discord.gg/q7sQ33AHH2")
btn("Credits", "Copy Discord Invite", function()
	local inviteUrl = "https://discord.gg/q7sQ33AHH2"
	if type(setclipboard) == "function" then
		setclipboard(inviteUrl)
		notify("Discord", "Invite link copied to clipboard!", 3)
	else
		notify("Discord", "Copy this link: " .. inviteUrl, 8)
	end
end)

task.delay(1, function()
	notify("BrN Hub | Muscle Legends", "v" .. BrN_ML_Ver .. " loaded | discord.gg/q7sQ33AHH2", 3)
end)
