-- BrN Hub, By BreNo (Rayfield + Wall Check)
local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local LP = Players.LocalPlayer

local Window = Rayfield:CreateWindow({
	Name = "BrN Hub, By BreNo",
	LoadingTitle = "BrN Hub, By BreNo",
	LoadingSubtitle = "Auto Farm & Movement",
	ConfigurationSaving = { Enabled = false },
	KeySystem = false,
})

local Config = {
	Enabled = false,
	WallCheck = true,
	WS = 60,
	MaxDist = 800,
	ScanInt = 5,
	SpeedOn = false,
	SpeedTarget = 80,
	SpeedMax = 120,
	RampTime = 2,
}

local S = {
	thread = nil,
	running = false,
	cache = {},
	sell = nil,
	origWS = 16,
	speedConn = nil,
	stamConn = nil,
	rampStart = 0,
	stamOn = false,
}

local mainT, speedT, stamT

local function notify(t)
	pcall(function()
		Rayfield:Notify({
			Title = "BrN Hub, By BreNo",
			Content = t,
			Duration = 3,
			Image = 4483362458,
		})
	end)
end

local function getChar()
	local c = LP.Character
	if not c then
		return nil, nil
	end
	local hrp = c:FindFirstChild("HumanoidRootPart")
	local hum = c:FindFirstChildOfClass("Humanoid")
	if hrp and hum and hum.Health > 0 then
		return hrp, hum
	end
	return nil, nil
end

local function getPos(obj)
	if obj:IsA("BasePart") then
		return obj.Position
	end
	if obj.PrimaryPart then
		return obj.PrimaryPart.Position
	end
	local p = obj:FindFirstChildWhichIsA("BasePart")
	return p and p.Position
end

local function hasLineOfSight(originPos, targetPos, targetObj)
	if not originPos or not targetPos then
		return true
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignoreList = {}
	if LP.Character then
		table.insert(ignoreList, LP.Character)
	end
	if Workspace.CurrentCamera then
		table.insert(ignoreList, Workspace.CurrentCamera)
	end
	params.FilterDescendantsInstances = ignoreList

	local delta = targetPos - originPos
	local result = Workspace:Raycast(originPos, delta, params)

	if not result then
		return true
	end

	if targetObj and (result.Instance == targetObj or result.Instance:IsDescendantOf(targetObj)) then
		return true
	end

	if (result.Position - targetPos).Magnitude <= 3 then
		return true
	end

	return false
end

local function kw(name, list)
	local n = name:lower()
	for _, k in ipairs(list) do
		if n:find(k, 1, true) then
			return true
		end
	end
	return false
end

local BLACK = {
	"drone", "shop", "store", "market", "merchant", "trader", "exchange",
	"buy", "comprar", "upgrade", "purchase", "loja", "venda", "sell",
	"vendor", "npc", "spawn", "baseplate", "terrain", "camera", "hitbox", "zone",
}
local BOX = { "box", "crate", "chest", "bau", "cofre", "caixa", "safe", "lootbox", "package", "presente", "gift" }
local MONEY = { "money", "cash", "coin", "gem", "diamond", "gold", "bank", "dollar", "dinheiro", "moeda", "reward", "prize", "loot" }

local function isBlack(obj)
	local c = obj
	for _ = 1, 4 do
		if not c then
			break
		end
		if kw(c.Name or "", BLACK) then
			return true
		end
		c = c.Parent
	end
	return false
end

local function getPrompt(obj)
	local p = obj:FindFirstChildOfClass("ProximityPrompt")
	if p then
		return p
	end
	if obj:IsA("Model") then
		for _, c in ipairs(obj:GetChildren()) do
			if c:IsA("BasePart") then
				local pp = c:FindFirstChildOfClass("ProximityPrompt")
				if pp then
					return pp
				end
			end
		end
	end
	return nil
end

local function isBuy(prompt)
	if not prompt then
		return false
	end
	local t = ((prompt.ActionText or "") .. " " .. (prompt.ObjectText or "")):lower()
	return t:find("buy") or t:find("comprar") or t:find("drone") or t:find("purchase")
end

-- STAMINA
local function applyStam()
	local char = LP.Character
	if not char then
		return
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	pcall(function()
		hum:SetAttribute("Stamina", math.huge)
	end)
	pcall(function()
		hum:SetAttribute("MaxStamina", math.huge)
	end)
	pcall(function()
		hum:SetAttribute("Tired", false)
	end)
	for _, v in ipairs(char:GetDescendants()) do
		if v:IsA("NumberValue") or v:IsA("IntValue") then
			local n = v.Name:lower()
			if n:find("stamina") or n:find("energy") then
				pcall(function()
					v.Value = 999999
				end)
			end
		end
	end
end

local function startStam()
	if S.stamConn then
		return
	end
	S.stamOn = true
	applyStam()
	S.stamConn = RunService.Heartbeat:Connect(function()
		if S.stamOn then
			applyStam()
		end
	end)
	notify("Infinite Stamina ON")
end

local function stopStam()
	S.stamOn = false
	if S.stamConn then
		S.stamConn:Disconnect()
		S.stamConn = nil
	end
end

-- ANTI-RUBBERBAND SPEED (ramped)
local function startSpeed()
	if S.speedConn then
		return
	end
	Config.SpeedOn = true
	S.rampStart = tick()
	local target = math.min(Config.SpeedTarget, Config.SpeedMax)

	S.speedConn = RunService.Heartbeat:Connect(function()
		if not Config.SpeedOn then
			return
		end
		local _, hum = getChar()
		if not hum then
			return
		end
		local elapsed = tick() - S.rampStart
		local p = math.clamp(elapsed / Config.RampTime, 0, 1)
		local targetSpeed = S.origWS + (target - S.origWS) * p
		if math.abs(hum.WalkSpeed - targetSpeed) > 5 then
			hum.WalkSpeed = targetSpeed
		end
	end)
	notify("Speed Boost ON — target: " .. math.floor(target))
end

local function stopSpeed()
	Config.SpeedOn = false
	if S.speedConn then
		S.speedConn:Disconnect()
		S.speedConn = nil
	end
	local _, hum = getChar()
	if hum then
		hum.WalkSpeed = S.origWS
	end
end

-- SCAN
local function scan()
	local hrp = getChar()
	if not hrp then
		return
	end
	local myPos = hrp.Position
	local found, sell = {}, nil

	local function visit(obj)
		if not obj or (not obj:IsA("Model") and not obj:IsA("BasePart")) then
			return
		end
		local prompt = getPrompt(obj)
		local at = prompt and (prompt.ActionText or ""):lower() or ""

		if at:find("sell") or at:find("vender") or kw(obj.Name, { "sellzone", "venda" }) then
			if not sell then
				sell = obj
			end
			return
		end
		if isBlack(obj) then
			return
		end

		local pos = getPos(obj)
		if not pos then
			return
		end
		local dist = (pos - myPos).Magnitude
		if dist > Config.MaxDist then
			return
		end

		if Config.WallCheck and not hasLineOfSight(myPos, pos, obj) then
			return
		end

		local pri = 0
		if kw(obj.Name, BOX) or (obj.Parent and kw(obj.Parent.Name, BOX)) then
			pri = 100
		elseif kw(obj.Name, MONEY) then
			pri = 80
		elseif prompt and not isBuy(prompt) then
			pri = 40
		end

		if pri > 0 then
			table.insert(found, { obj = obj, pos = pos, dist = dist, pri = pri })
		end
	end

	for _, child in ipairs(Workspace:GetChildren()) do
		if child ~= LP.Character then
			visit(child)
			if child:IsA("Model") or child:IsA("Folder") then
				for _, sub in ipairs(child:GetChildren()) do
					visit(sub)
				end
			end
		end
	end

	table.sort(found, function(a, b)
		if a.pri ~= b.pri then
			return a.pri > b.pri
		end
		return a.dist < b.dist
	end)

	S.cache = found
	S.sell = sell
end

-- WALK (MoveTo — avoids obstacles)
local function walkTo(targetPos, targetObj)
	local start = tick()
	while S.running do
		local hrp, hum = getChar()
		if not hrp or not hum then
			return false
		end
		if targetObj and not targetObj.Parent then
			pcall(function()
				hum:MoveTo(hrp.Position)
			end)
			return false
		end
		local dx = hrp.Position.X - targetPos.X
		local dz = hrp.Position.Z - targetPos.Z
		if math.sqrt(dx * dx + dz * dz) <= 5 then
			pcall(function()
				hum:MoveTo(hrp.Position)
			end)
			return true
		end
		if tick() - start > 15 then
			pcall(function()
				hum:MoveTo(hrp.Position)
			end)
			return false
		end
		pcall(function()
			hum:MoveTo(Vector3.new(targetPos.X, hrp.Position.Y, targetPos.Z))
		end)
		task.wait(0.15)
	end
	return false
end

-- COLLECT
local function collect(target)
	local pos = getPos(target.obj)
	if not pos then
		return
	end
	if not walkTo(pos, target.obj) then
		return
	end
	if not target.obj.Parent then
		return
	end

	local prompt = getPrompt(target.obj)
	if prompt and not isBuy(prompt) then
		pcall(function()
			prompt.HoldDuration = 0
		end)
		pcall(function()
			fireproximityprompt(prompt)
		end)
		task.wait(0.4)
	elseif target.obj:IsA("BasePart") then
		local hrp = getChar()
		if hrp then
			pcall(function()
				firetouchinterest(hrp, target.obj, 0)
				task.wait(0.05)
				firetouchinterest(hrp, target.obj, 1)
			end)
		end
	end
end

local function sellAll()
	if not S.sell or not S.sell.Parent then
		return
	end
	local pos = getPos(S.sell)
	if not pos then
		return
	end
	if not walkTo(pos, S.sell) then
		return
	end
	local prompt = getPrompt(S.sell)
	if prompt then
		pcall(function()
			prompt.HoldDuration = 0
		end)
		pcall(function()
			fireproximityprompt(prompt)
		end)
		task.wait(0.4)
	end
end

-- LOOP
local function loop()
	while S.running do
		local hrp, hum = getChar()
		if not hrp or not hum then
			break
		end
		scan()
		if #S.cache == 0 then
			if S.sell then
				sellAll()
				task.wait(1)
			else
				task.wait(Config.ScanInt)
			end
		else
			local t = S.cache[1]
			table.remove(S.cache, 1)
			if t and t.obj and t.obj.Parent then
				collect(t)
			end
			task.wait(0.1)
		end
	end
	if Config.Enabled then
		S.running = false
		Config.Enabled = false
		if mainT then
			pcall(function()
				mainT:Set(false)
			end)
		end
	end
end

local function stopFarm()
	S.running = false
	Config.Enabled = false
	local hrp, hum = getChar()
	if hum then
		if not Config.SpeedOn then
			hum.WalkSpeed = S.origWS
		end
		if hrp then
			pcall(function()
				hum:MoveTo(hrp.Position)
			end)
		end
	end
	if S.thread then
		pcall(function()
			task.cancel(S.thread)
		end)
		S.thread = nil
	end
	if mainT then
		pcall(function()
			mainT:Set(false)
		end)
	end
end

local function startFarm()
	if S.running then
		return
	end
	local hrp, hum = getChar()
	if not hrp then
		notify("Character not found")
		if mainT then
			pcall(function()
				mainT:Set(false)
			end)
		end
		return
	end
	S.origWS = hum.WalkSpeed
	Config.Enabled = true
	S.running = true
	scan()
	S.thread = task.spawn(loop)
	notify("Farm ACTIVE — targets: " .. #S.cache)
end

-- UI
local Tab = Window:CreateTab("Farm", 4483362458)

Tab:CreateSection("Control")
mainT = Tab:CreateToggle({
	Name = "Auto Farm Money",
	CurrentValue = false,
	Flag = "Farm",
	Callback = function(v)
		if v == Config.Enabled then
			return
		end
		if v then
			startFarm()
		else
			stopFarm()
		end
	end,
})

Tab:CreateToggle({
	Name = "Wall Check",
	CurrentValue = true,
	Flag = "WallCheck",
	Callback = function(v)
		Config.WallCheck = v
	end,
})

Tab:CreateButton({
	Name = "STOP ALL",
	Callback = function()
		stopFarm()
		stopSpeed()
		stopStam()
		if speedT then
			pcall(function()
				speedT:Set(false)
			end)
		end
		if stamT then
			pcall(function()
				stamT:Set(false)
			end)
		end
	end,
})

Tab:CreateSection("Anti-Rubberband Speed")

speedT = Tab:CreateToggle({
	Name = "Speed Boost (ramped)",
	CurrentValue = false,
	Flag = "Speed",
	Callback = function(v)
		if v then
			startSpeed()
		else
			stopSpeed()
		end
	end,
})

Tab:CreateSlider({
	Name = "Target WalkSpeed",
	Range = { 40, 200 },
	Increment = 5,
	Suffix = "",
	CurrentValue = 80,
	Flag = "SpeedTarget",
	Callback = function(v)
		Config.SpeedTarget = v
		if Config.SpeedOn then
			S.rampStart = tick()
		end
	end,
})

Tab:CreateSlider({
	Name = "Ramp Time",
	Range = { 0.5, 5 },
	Increment = 0.5,
	Suffix = "s",
	CurrentValue = 2,
	Flag = "RampTime",
	Callback = function(v)
		Config.RampTime = v
	end,
})

Tab:CreateSlider({
	Name = "Max Safe (AC limit)",
	Range = { 60, 250 },
	Increment = 10,
	Suffix = "",
	CurrentValue = 120,
	Flag = "SpeedMax",
	Callback = function(v)
		Config.SpeedMax = v
	end,
})

Tab:CreateSection("Extra")

stamT = Tab:CreateToggle({
	Name = "Infinite Stamina",
	CurrentValue = false,
	Flag = "Stam",
	Callback = function(v)
		if v then
			startStam()
		else
			stopStam()
		end
	end,
})

Tab:CreateSlider({
	Name = "Farm WalkSpeed",
	Range = { 20, 120 },
	Increment = 5,
	Suffix = "",
	CurrentValue = 60,
	Flag = "WS",
	Callback = function(v)
		Config.WS = v
	end,
})

Tab:CreateSlider({
	Name = "Max Distance",
	Range = { 200, 2000 },
	Increment = 100,
	Suffix = " studs",
	CurrentValue = 800,
	Flag = "MaxDist",
	Callback = function(v)
		Config.MaxDist = v
	end,
})

Tab:CreateSlider({
	Name = "Scan Interval",
	Range = { 3, 15 },
	Increment = 1,
	Suffix = "s",
	CurrentValue = 5,
	Flag = "ScanInt",
	Callback = function(v)
		Config.ScanInt = v
	end,
})

notify("BrN Hub, By BreNo loaded")
print("[BrN Hub, By BreNo] Loaded")
