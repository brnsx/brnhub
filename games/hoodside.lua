-- BrN Hub, By BreNo (Rayfield + Wall Check)
print("[BrN Hub, By BreNo] Loading script...")

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui", 15)

local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

local Config = {
	Aimbot = true,
	TeamCheck = true,
	WallCheck = true,
	IgnoreFriends = false,
	Prediction = true,
	Smoothness = 0.3,
	FOV = 200,
	AimPart = "Head",
	AimKey = "F",
	ShowFOV = true,
	FOVColor = Color3.fromRGB(255, 50, 50),
	ESP = true,
	ESPTeamHide = false,
	ESPHighlight = true,
	ESPBox = true,
	ESPNames = true,
	ColorFriends = true,
	EnemyColor = Color3.fromRGB(255, 50, 50),
	TeamColor = Color3.fromRGB(55, 220, 149),
	IgnoredPlayers = {},
	ESPTextSize = 14,
	ShowHealthBar = true,
	ShowWeapon = true,
}

local runtimeAlive = true
local FriendsCache = {}

local function updateFriendsCache()
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer then
			local success, isFriend = pcall(function()
				return LocalPlayer:IsFriendsWith(p.UserId)
			end)
			FriendsCache[p] = success and isFriend
		end
	end
end
updateFriendsCache()

local FOVCircle = Drawing and Drawing.new("Circle") or nil
if FOVCircle then
	FOVCircle.Thickness, FOVCircle.Visible, FOVCircle.Color = 2, false, Config.FOVColor
	FOVCircle.Transparency, FOVCircle.Filled = 0.5, false
end

local function isSameTeam(player)
	if not player or player == LocalPlayer then
		return true
	end
	if LocalPlayer.Team and player.Team and LocalPlayer.Team == player.Team then
		return true
	end
	return false
end

local function hasLineOfSight(originPos, targetPart, targetCharacter)
	local camera = Workspace.CurrentCamera
	if not camera or not targetPart then
		return true
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local filterList = {}
	if LocalPlayer.Character then
		table.insert(filterList, LocalPlayer.Character)
	end
	if camera then
		table.insert(filterList, camera)
	end
	params.FilterDescendantsInstances = filterList

	local direction = targetPart.Position - originPos
	local result = Workspace:Raycast(originPos, direction, params)

	if not result then
		return true
	end

	if targetCharacter and result.Instance:IsDescendantOf(targetCharacter) then
		return true
	end

	return false
end

local function getTarget()
	local camera = Workspace.CurrentCamera
	if not camera then
		return nil
	end
	local closestPart, closestDistance = nil, Config.FOV
	local screenCenter = camera.ViewportSize / 2
	local camPos = camera.CFrame.Position

	for _, player in ipairs(Players:GetPlayers()) do
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")

		local isFriend = FriendsCache[player]
		local isIgnored = false
		for _, name in ipairs(Config.IgnoredPlayers) do
			if name == player.Name then
				isIgnored = true
				break
			end
		end

		local canTarget = player ~= LocalPlayer
			and char
			and hum
			and hum.Health > 0
			and not (Config.TeamCheck and isSameTeam(player))
			and not (Config.IgnoreFriends and isFriend)
			and not isIgnored

		if canTarget then
			local part = char:FindFirstChild(Config.AimPart) or char:FindFirstChild("Head")
			if part and (not Config.WallCheck or hasLineOfSight(camPos, part, char)) then
				local targetPos = part.Position
				local root = char:FindFirstChild("HumanoidRootPart")
				if Config.Prediction and root then
					targetPos = targetPos + (root.AssemblyLinearVelocity * 0.08)
				end

				local screenPos, onScreen = camera:WorldToViewportPoint(targetPos)
				if onScreen then
					local dist = (Vector2.new(screenPos.X, screenPos.Y) - screenCenter).Magnitude
					if dist < closestDistance then
						closestDistance = dist
						closestPart = part
					end
				end
			end
		end
	end
	return closestPart
end

local function isAimKeyDown()
	local k = Config.AimKey
	if k == "MouseRight" then
		return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
	elseif k == "MouseLeft" then
		return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
	else
		local keyCode = Enum.KeyCode[k]
		if keyCode then
			return UserInputService:IsKeyDown(keyCode)
		end
	end
	return false
end

-- ==========================================
-- ESP SYSTEM
-- ==========================================
local ESPObjects = {}
local function hideLines(lines)
	if lines then
		for _, l in ipairs(lines) do
			if l then
				l.Visible = false
			end
		end
	end
end

local function setupCharacterVisuals(player, data, character)
	if not character or not character.Parent then
		return
	end

	if data.Highlight then
		data.Highlight:Destroy()
	end
	if data.Billboard then
		data.Billboard:Destroy()
	end

	local h = Instance.new("Highlight")
	h.Name = "BrNHub_ESP"
	h.Adornee = character
	h.FillTransparency = 0.6
	h.OutlineTransparency = 0.2
	h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	h.Parent = character
	data.Highlight = h

	local b = Instance.new("BillboardGui")
	b.Name = "BrNHub_NAME"
	b.Size = UDim2.new(0, 250, 0, 60)
	b.AlwaysOnTop = true
	b.ExtentsOffset = Vector3.new(0, 2.5, 0)
	b.Adornee = character:WaitForChild("Head", 3) or character
	b.Parent = character

	local t = Instance.new("TextLabel")
	t.Size = UDim2.new(1, 0, 1, 0)
	t.BackgroundTransparency = 1
	t.TextStrokeTransparency = 0
	t.Font = Enum.Font.GothamBold
	t.TextSize = Config.ESPTextSize
	t.RichText = true
	t.Parent = b

	data.Billboard = b
	data.Label = t
end

local function updateESP(player, data)
	if not runtimeAlive or not Config.ESP then
		hideLines(data.BoxLines)
		if data.HealthBarBG then
			data.HealthBarBG.Visible = false
		end
		if data.HealthBarFill then
			data.HealthBarFill.Visible = false
		end
		if data.Highlight then
			data.Highlight.Enabled = false
		end
		if data.Label then
			data.Label.Visible = false
		end
		return
	end

	local char, localChar = player.Character, LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root, localRoot = char and char:FindFirstChild("HumanoidRootPart"), localChar and localChar:FindFirstChild("HumanoidRootPart")

	if not char or not hum or hum.Health <= 0 or not root or not localRoot then
		hideLines(data.BoxLines)
		if data.HealthBarBG then
			data.HealthBarBG.Visible = false
		end
		if data.HealthBarFill then
			data.HealthBarFill.Visible = false
		end
		if data.Highlight then
			data.Highlight.Enabled = false
		end
		return
	end

	local isTeam = isSameTeam(player)
	local isFriend = FriendsCache[player] or false

	if Config.ESPTeamHide and (isTeam or (Config.ColorFriends and isFriend)) then
		hideLines(data.BoxLines)
		if data.HealthBarBG then
			data.HealthBarBG.Visible = false
		end
		if data.HealthBarFill then
			data.HealthBarFill.Visible = false
		end
		if data.Highlight then
			data.Highlight.Enabled = false
		end
		if data.Label then
			data.Label.Visible = false
		end
		return
	end

	local isGreen = isTeam or (Config.ColorFriends and isFriend)
	local color = isGreen and Config.TeamColor or Config.EnemyColor
	local dist = math.floor((root.Position - localRoot.Position).Magnitude)
	local camera = Workspace.CurrentCamera

	if data.Highlight then
		data.Highlight.Enabled = Config.ESPHighlight
		data.Highlight.FillColor = color
		data.Highlight.OutlineColor = color
	end

	local weaponText = ""
	if Config.ShowWeapon then
		local tool = char:FindFirstChildOfClass("Tool")
		if tool then
			local wName = tool.Name
			local wLower = string.lower(wName)
			local wColor = "#FFFFFF"
			if wLower:find("barret") or wLower:find("m16") or wLower:find("ak47") or wLower:find("rpg") then
				wColor = "#FF3333"
			elseif wLower:find("ar%-15") or wLower:find("shotgun") or wLower:find("scar") then
				wColor = "#A020F0"
			end
			weaponText = " | <font color='" .. wColor .. "'>[" .. wName .. "]</font>"
		end
	end

	if data.Label then
		data.Label.Visible = Config.ESPNames
		data.Label.Text = player.Name .. " [" .. dist .. "m]" .. weaponText
		data.Label.TextColor3 = color
		data.Label.TextSize = Config.ESPTextSize
	end

	local isBoxVisible = false

	if Config.ESPBox and camera then
		local size = char:GetExtentsSize()
		local topWorld = (root.CFrame * CFrame.new(0, size.Y / 2 + 0.5, 0)).Position
		local botWorld = (root.CFrame * CFrame.new(0, -(size.Y / 2 + 0.5), 0)).Position

		local top, topVis = camera:WorldToViewportPoint(topWorld)
		local bot, botVis = camera:WorldToViewportPoint(botWorld)

		if topVis and botVis then
			local h = math.abs(top.Y - bot.Y)

			if h > 0 and h < 1500 then
				local w = h / 2
				local x = top.X - w / 2
				local y = math.min(top.Y, bot.Y)

				data.BoxLines[1].From, data.BoxLines[1].To = Vector2.new(x, y), Vector2.new(x + w, y)
				data.BoxLines[2].From, data.BoxLines[2].To = Vector2.new(x, y + h), Vector2.new(x + w, y + h)
				data.BoxLines[3].From, data.BoxLines[3].To = Vector2.new(x, y), Vector2.new(x, y + h)
				data.BoxLines[4].From, data.BoxLines[4].To = Vector2.new(x + w, y), Vector2.new(x + w, y + h)

				for _, l in ipairs(data.BoxLines) do
					l.Color = color
					l.Visible = true
				end
				isBoxVisible = true

				if Config.ShowHealthBar and data.HealthBarBG and data.HealthBarFill then
					local healthPct = hum.Health / hum.MaxHealth
					local barW = 3
					local barH = h
					local barX = x - 6
					local barY = y

					data.HealthBarBG.Size = Vector2.new(barW, barH)
					data.HealthBarBG.Position = Vector2.new(barX, barY)
					data.HealthBarBG.Color = Color3.new(0, 0, 0)
					data.HealthBarBG.Visible = true

					local fillH = barH * healthPct
					local fillY = barY + (barH - fillH)

					data.HealthBarFill.Size = Vector2.new(barW, fillH)
					data.HealthBarFill.Position = Vector2.new(barX, fillY)

					if healthPct > 0.6 then
						data.HealthBarFill.Color = Color3.fromRGB(0, 255, 0)
					elseif healthPct > 0.3 then
						data.HealthBarFill.Color = Color3.fromRGB(255, 255, 0)
					else
						data.HealthBarFill.Color = Color3.fromRGB(255, 0, 0)
					end
					data.HealthBarFill.Visible = true
				end
			end
		end
	end

	if not isBoxVisible then
		hideLines(data.BoxLines)
		if data.HealthBarBG then
			data.HealthBarBG.Visible = false
		end
		if data.HealthBarFill then
			data.HealthBarFill.Visible = false
		end
	end
end

local function createESP(player)
	if player == LocalPlayer or ESPObjects[player] then
		return
	end
	local data = { BoxLines = {} }

	local success, isFriend = pcall(function()
		return LocalPlayer:IsFriendsWith(player.UserId)
	end)
	FriendsCache[player] = success and isFriend

	for i = 1, 4 do
		local l = Drawing and Drawing.new("Line") or nil
		if l then
			l.Thickness = 1.5
			table.insert(data.BoxLines, l)
		end
	end

	if Drawing and Drawing.new then
		local okBg, bg = pcall(function()
			return Drawing.new("Square")
		end)
		if okBg and bg then
			bg.Visible = false
			data.HealthBarBG = bg
		end
		local okFill, fill = pcall(function()
			return Drawing.new("Square")
		end)
		if okFill and fill then
			fill.Visible = false
			data.HealthBarFill = fill
		end
	end

	ESPObjects[player] = data

	if player.Character then
		setupCharacterVisuals(player, data, player.Character)
	end

	data.CharAdded = player.CharacterAdded:Connect(function(char)
		setupCharacterVisuals(player, data, char)
	end)

	data.Render = RunService.RenderStepped:Connect(function()
		updateESP(player, data)
	end)
end

local function removeESP(player)
	local data = ESPObjects[player]
	if data then
		if data.CharAdded then
			data.CharAdded:Disconnect()
		end
		if data.Render then
			data.Render:Disconnect()
		end
		if data.Highlight then
			data.Highlight:Destroy()
		end
		if data.Billboard then
			data.Billboard:Destroy()
		end
		for _, l in ipairs(data.BoxLines) do
			if l then
				l:Remove()
			end
		end
		if data.HealthBarBG then
			data.HealthBarBG:Remove()
		end
		if data.HealthBarFill then
			data.HealthBarFill:Remove()
		end
		ESPObjects[player] = nil
	end
end

for _, p in ipairs(Players:GetPlayers()) do
	createESP(p)
end
Players.PlayerAdded:Connect(createESP)
Players.PlayerRemoving:Connect(removeESP)

RunService.RenderStepped:Connect(function()
	if not runtimeAlive then
		return
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end

	if FOVCircle then
		FOVCircle.Visible = Config.ShowFOV and Config.Aimbot
		FOVCircle.Radius = Config.FOV
		FOVCircle.Position = camera.ViewportSize / 2
		FOVCircle.Color = Config.FOVColor
	end

	if Config.Aimbot and isAimKeyDown() then
		local target = getTarget()
		if target then
			local screenPos = camera:WorldToViewportPoint(target.Position)
			local center = camera.ViewportSize / 2
			if type(mousemoverel) == "function" then
				mousemoverel((screenPos.X - center.X) * Config.Smoothness, (screenPos.Y - center.Y) * Config.Smoothness)
			end
		end
	end
end)

-- ==========================================
-- RAYFIELD UI (BrN Hub, By BreNo)
-- ==========================================
local Window = Rayfield:CreateWindow({
	Name = "BrN Hub, By BreNo",
	LoadingTitle = "BrN Hub, By BreNo",
	LoadingSubtitle = "Aimbot + ESP",
	ConfigurationSaving = { Enabled = false },
	KeySystem = false,
})

local AimTab = Window:CreateTab("Aimbot", 4483362458)
local ESPTab = Window:CreateTab("ESP", 4483362458)
local ConfigTab = Window:CreateTab("Config", 4483362458)

-- Aimbot Tab
AimTab:CreateSection("Aimbot Settings")
AimTab:CreateToggle({
	Name = "Enable Aimbot",
	CurrentValue = true,
	Flag = "AimbotToggle",
	Callback = function(Value)
		Config.Aimbot = Value
	end,
})
AimTab:CreateToggle({
	Name = "Team Check",
	CurrentValue = true,
	Flag = "TeamCheckToggle",
	Callback = function(Value)
		Config.TeamCheck = Value
	end,
})
AimTab:CreateToggle({
	Name = "Wall Check",
	CurrentValue = true,
	Flag = "WallCheckToggle",
	Callback = function(Value)
		Config.WallCheck = Value
	end,
})
AimTab:CreateToggle({
	Name = "Movement Prediction",
	CurrentValue = true,
	Flag = "PredictionToggle",
	Callback = function(Value)
		Config.Prediction = Value
	end,
})
AimTab:CreateDropdown({
	Name = "Aim Part",
	Options = { "Head", "UpperTorso", "HumanoidRootPart" },
	CurrentOption = { "Head" },
	MultipleOptions = false,
	Flag = "AimPartDropdown",
	Callback = function(Options)
		if Options and Options[1] then
			Config.AimPart = Options[1]
		end
	end,
})
AimTab:CreateDropdown({
	Name = "Aim Key",
	Options = { "F", "E", "Q", "MouseRight", "MouseLeft", "RightShift", "LeftAlt" },
	CurrentOption = { "F" },
	MultipleOptions = false,
	Flag = "AimKeyDropdown",
	Callback = function(Options)
		if Options and Options[1] then
			Config.AimKey = Options[1]
			Rayfield:Notify({
				Title = "Key Updated",
				Content = "Aimbot key set to: " .. Options[1],
				Duration = 3,
			})
		end
	end,
})
AimTab:CreateSlider({
	Name = "FOV Radius",
	Range = { 50, 500 },
	Increment = 10,
	Suffix = "px",
	CurrentValue = 200,
	Flag = "FOVSlider",
	Callback = function(Value)
		Config.FOV = Value
	end,
})
AimTab:CreateSlider({
	Name = "Smoothness",
	Range = { 1, 10 },
	Increment = 1,
	Suffix = "x",
	CurrentValue = 3,
	Flag = "SmoothSlider",
	Callback = function(Value)
		Config.Smoothness = Value / 10
	end,
})
AimTab:CreateToggle({
	Name = "Show FOV Circle",
	CurrentValue = true,
	Flag = "ShowFOVToggle",
	Callback = function(Value)
		Config.ShowFOV = Value
	end,
})

AimTab:CreateSection("Target Filters")
AimTab:CreateToggle({
	Name = "Ignore Friends",
	CurrentValue = false,
	Flag = "IgnoreFriendsToggle",
	Callback = function(Value)
		Config.IgnoreFriends = Value
	end,
})

local function getPlayerNames()
	local names = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer then
			table.insert(names, p.Name)
		end
	end
	return names
end

AimTab:CreateDropdown({
	Name = "Ignore Specific Players",
	Options = getPlayerNames(),
	CurrentOption = {},
	MultipleOptions = true,
	Flag = "IgnorePlayersDropdown",
	Callback = function(Options)
		Config.IgnoredPlayers = Options
	end,
})

AimTab:CreateButton({
	Name = "Refresh Player List",
	Callback = function()
		updateFriendsCache()
		Rayfield:Notify({
			Title = "List Refreshed",
			Content = "Friends and players list updated.",
			Duration = 3,
		})
	end,
})

-- ESP Tab
ESPTab:CreateSection("Visual Elements")
ESPTab:CreateToggle({
	Name = "Enable ESP",
	CurrentValue = true,
	Flag = "ESPToggle",
	Callback = function(Value)
		Config.ESP = Value
	end,
})
ESPTab:CreateToggle({
	Name = "Hide Team / Friends",
	CurrentValue = false,
	Flag = "TeamHideToggle",
	Callback = function(Value)
		Config.ESPTeamHide = Value
	end,
})
ESPTab:CreateToggle({
	Name = "Highlight",
	CurrentValue = true,
	Flag = "HighlightToggle",
	Callback = function(Value)
		Config.ESPHighlight = Value
	end,
})
ESPTab:CreateToggle({
	Name = "Box ESP",
	CurrentValue = true,
	Flag = "BoxToggle",
	Callback = function(Value)
		Config.ESPBox = Value
	end,
})
ESPTab:CreateToggle({
	Name = "Names & Distance",
	CurrentValue = true,
	Flag = "NameToggle",
	Callback = function(Value)
		Config.ESPNames = Value
	end,
})
ESPTab:CreateToggle({
	Name = "Show Health Bar",
	CurrentValue = true,
	Flag = "HealthBarToggle",
	Callback = function(Value)
		Config.ShowHealthBar = Value
	end,
})
ESPTab:CreateToggle({
	Name = "Show Equipped Weapon",
	CurrentValue = true,
	Flag = "WeaponToggle",
	Callback = function(Value)
		Config.ShowWeapon = Value
	end,
})
ESPTab:CreateSlider({
	Name = "Text Size",
	Range = { 8, 30 },
	Increment = 1,
	Suffix = "px",
	CurrentValue = 14,
	Flag = "TextSizeSlider",
	Callback = function(Value)
		Config.ESPTextSize = Value
		for _, data in pairs(ESPObjects) do
			if data.Label then
				data.Label.TextSize = Value
			end
		end
	end,
})

ESPTab:CreateSection("ESP Colors")
ESPTab:CreateToggle({
	Name = "Color Friends as Teammates",
	CurrentValue = true,
	Flag = "ColorFriendsToggle",
	Callback = function(Value)
		Config.ColorFriends = Value
		updateFriendsCache()
	end,
})
ESPTab:CreateColorPicker({
	Name = "Enemy Color",
	Color = Config.EnemyColor,
	Flag = "EnemyColorPicker",
	Callback = function(Value)
		Config.EnemyColor = Value
	end,
})
ESPTab:CreateColorPicker({
	Name = "Team Color",
	Color = Config.TeamColor,
	Flag = "TeamColorPicker",
	Callback = function(Value)
		Config.TeamColor = Value
	end,
})

-- ==========================================
-- ESP PREVIEW WINDOW
-- ==========================================
local previewGui = Instance.new("ScreenGui")
previewGui.Name = "BrNHub_Preview"
previewGui.ResetOnSpawn = false
previewGui.Enabled = false
previewGui.Parent = PlayerGui

local mainFrame = Instance.new("Frame")
mainFrame.Size = UDim2.new(0, 150, 0, 250)
mainFrame.Position = UDim2.new(0, 20, 0.5, -125)
mainFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
mainFrame.BorderSizePixel = 0
mainFrame.Active = true
mainFrame.Draggable = true
mainFrame.Parent = previewGui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 6)
corner.Parent = mainFrame

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0, 30)
title.BackgroundTransparency = 1
title.Text = "ESP Preview"
title.TextColor3 = Color3.new(1, 1, 1)
title.Font = Enum.Font.GothamBold
title.Parent = mainFrame

local viewport = Instance.new("ViewportFrame")
viewport.Size = UDim2.new(1, -20, 1, -40)
viewport.Position = UDim2.new(0, 10, 0, 30)
viewport.BackgroundColor3 = Color3.fromRGB(40, 40, 45)
viewport.Parent = mainFrame

local cam = Instance.new("Camera")
cam.Parent = viewport
viewport.CurrentCamera = cam
cam.CFrame = CFrame.new(Vector3.new(0, 2, 6), Vector3.new(0, 0, 0))

local dummy = Instance.new("Model")
dummy.Parent = viewport

local torso = Instance.new("Part")
torso.Size = Vector3.new(2, 2, 1)
torso.Color = Color3.fromRGB(100, 100, 100)
torso.Anchored = true
torso.Parent = dummy

local head = Instance.new("Part")
head.Shape = Enum.PartType.Ball
head.Size = Vector3.new(1, 1, 1)
head.Position = Vector3.new(0, 1.5, 0)
head.Color = Color3.fromRGB(255, 255, 0)
head.Anchored = true
head.Parent = dummy

local legs = Instance.new("Part")
legs.Size = Vector3.new(1.5, 2, 1)
legs.Position = Vector3.new(0, -2, 0)
legs.Color = Color3.fromRGB(50, 50, 50)
legs.Anchored = true
legs.Parent = dummy

local previewBox = Instance.new("Frame")
previewBox.Size = UDim2.new(0, 80, 0, 140)
previewBox.Position = UDim2.new(0.5, -40, 0.5, -70)
previewBox.BackgroundTransparency = 1
previewBox.BorderSizePixel = 0
previewBox.Parent = viewport

local stroke = Instance.new("UIStroke")
stroke.Thickness = 1.5
stroke.Color = Config.EnemyColor
stroke.Parent = previewBox

local previewHealthBG = Instance.new("Frame")
previewHealthBG.Size = UDim2.new(0, 3, 1, 0)
previewHealthBG.Position = UDim2.new(0, -6, 0, 0)
previewHealthBG.BackgroundColor3 = Color3.new(0, 0, 0)
previewHealthBG.BorderSizePixel = 0
previewHealthBG.Parent = previewBox

local previewHealthFill = Instance.new("Frame")
previewHealthFill.Size = UDim2.new(1, 0, 0.7, 0)
previewHealthFill.Position = UDim2.new(0, 0, 0.3, 0)
previewHealthFill.BackgroundColor3 = Color3.fromRGB(0, 255, 0)
previewHealthFill.BorderSizePixel = 0
previewHealthFill.Parent = previewHealthBG

local previewText = Instance.new("TextLabel")
previewText.Size = UDim2.new(1, 120, 0, 20)
previewText.Position = UDim2.new(0.5, -60, 0, -25)
previewText.BackgroundTransparency = 1
previewText.TextColor3 = Config.EnemyColor
previewText.Font = Enum.Font.GothamBold
previewText.TextSize = Config.ESPTextSize
previewText.RichText = true
previewText.Parent = viewport

local function updatePreview()
	stroke.Color = Config.EnemyColor
	previewText.TextColor3 = Config.EnemyColor
	previewText.TextSize = Config.ESPTextSize
	previewHealthBG.Visible = Config.ShowHealthBar

	local weaponTxt = Config.ShowWeapon and " | <font color='#FF3333'>[AK47]</font>" or ""
	previewText.Text = "Dummy [10m]" .. weaponTxt
end

ESPTab:CreateButton({
	Name = "Toggle ESP Preview",
	Callback = function()
		previewGui.Enabled = not previewGui.Enabled
		updatePreview()
	end,
})

-- ==========================================
-- CONFIG TAB
-- ==========================================
ConfigTab:CreateSection("Menu")
ConfigTab:CreateButton({
	Name = "Toggle Menu",
	Callback = function()
		Rayfield:Toggle()
	end,
})

ConfigTab:CreateSection("System")
ConfigTab:CreateButton({
	Name = "Unload Script",
	Callback = function()
		runtimeAlive = false
		if FOVCircle then
			FOVCircle:Remove()
		end
		if previewGui then
			previewGui:Destroy()
		end
		for _, data in pairs(ESPObjects) do
			if data.Render then
				data.Render:Disconnect()
			end
			if data.CharAdded then
				data.CharAdded:Disconnect()
			end
			if data.Highlight then
				data.Highlight:Destroy()
			end
			if data.Billboard then
				data.Billboard:Destroy()
			end
			if data.BoxLines then
				for _, l in ipairs(data.BoxLines) do
					l:Remove()
				end
			end
			if data.HealthBarBG then
				data.HealthBarBG:Remove()
			end
			if data.HealthBarFill then
				data.HealthBarFill:Remove()
			end
		end
		Rayfield:Destroy()
	end,
})

ConfigTab:CreateSection("About")
ConfigTab:CreateParagraph({
	Title = "Creator",
	Content = "BrN Hub, By BreNo",
})

Rayfield:Notify({
	Title = "BrN Hub, By BreNo",
	Content = "Script loaded successfully.",
	Duration = 5,
	Image = 4483362458,
})
