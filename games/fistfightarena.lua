-- ==========================================================
-- FIRST FIGHT ARENA - BUG-FREE & STABLE (Rayfield UI)
-- ==========================================================

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VirtualUser = game:GetService("VirtualUser")
local RunService = game:GetService("RunService")
local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

-- Load Rayfield UI
local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

local Window = Rayfield:CreateWindow({
	Name = "BrN Hub | First Fight Arena",
	LoadingTitle = "BrN Hub",
	LoadingSubtitle = "by BrN",
	ConfigurationSaving = {
		Enabled = false,
		FolderName = "BrNHub",
		FileName = "FirstFightArena"
	},
	KeySystem = false
})

-- ==========================================================
-- VARIABLES & TARGET LOGIC
-- ==========================================================
local targetName = ""
local autoPunch = false
local punchDelay = 0.1
local loopTp = false
local aimlock = false
local hitboxOn = false
local hitboxSize = 8
local speedLock = false
local desiredSpeed = 16

local originalSizes = {}

local function GetTargetPlayer()
	if targetName ~= "" then
		local p = Players:FindFirstChild(targetName)
		if p and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
			return p
		end
	end

	local closest, shortest = nil, math.huge
	local myChar = LocalPlayer.Character
	local myHrp = myChar and myChar:FindFirstChild("HumanoidRootPart")
	if not myHrp then
		return nil
	end

	for _, p in pairs(Players:GetPlayers()) do
		if p ~= LocalPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart") and p.Character:FindFirstChild("Humanoid") and p.Character.Humanoid.Health > 0 then
			local dist = (p.Character.HumanoidRootPart.Position - myHrp.Position).Magnitude
			if dist < shortest then
				shortest = dist
				closest = p
			end
		end
	end
	return closest
end

-- ==========================================================
-- TAB 1: COMBAT
-- ==========================================================
local CombatTab = Window:CreateTab("Combat", 4483362458)

CombatTab:CreateSlider({
	Name = "Punch Speed (Seconds)",
	Range = {0.05, 1},
	Increment = 0.05,
	Suffix = "s",
	CurrentValue = 0.1,
	Flag = "ClickSpeed",
	Callback = function(Value)
		punchDelay = Value
	end,
})

CombatTab:CreateToggle({
	Name = "Auto Punch",
	CurrentValue = false,
	Flag = "AutoPunchToggle",
	Callback = function(Value)
		autoPunch = Value
	end,
})

CombatTab:CreateSlider({
	Name = "Hitbox Size",
	Range = {5, 15},
	Increment = 1,
	Suffix = "Studs",
	CurrentValue = 8,
	Flag = "HitboxSize",
	Callback = function(Value)
		hitboxSize = Value
	end,
})

CombatTab:CreateToggle({
	Name = "Hitbox Expander (Low Lag)",
	CurrentValue = false,
	Flag = "HitboxToggle",
	Callback = function(Value)
		hitboxOn = Value
		if not Value then
			for part, size in pairs(originalSizes) do
				if part and part.Parent then
					part.Size = size
					part.Transparency = 0
					part.CanCollide = true
					part.Massless = false
				end
			end
			originalSizes = {}
		end
	end,
})

-- ==========================================================
-- TAB 2: TELEPORT & AIM
-- ==========================================================
local TpTab = Window:CreateTab("Teleport & Aim", 4483362458)

TpTab:CreateInput({
	Name = "Target Name (Blank = Closest)",
	CurrentValue = "",
	PlaceholderText = "Enter username...",
	RemoveTextAfterFocusLost = false,
	Callback = function(Text)
		targetName = Text
	end,
})

TpTab:CreateToggle({
	Name = "Loop Teleport Behind Player",
	CurrentValue = false,
	Flag = "LoopTpToggle",
	Callback = function(Value)
		loopTp = Value
	end,
})

TpTab:CreateToggle({
	Name = "Aimlock (Lock Camera)",
	CurrentValue = false,
	Flag = "AimlockToggle",
	Callback = function(Value)
		aimlock = Value
	end,
})

TpTab:CreateButton({
	Name = "Single Teleport",
	Callback = function()
		local target = GetTargetPlayer()
		if target and target.Character and LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") and target.Character:FindFirstChild("HumanoidRootPart") then
			LocalPlayer.Character.HumanoidRootPart.CFrame = target.Character.HumanoidRootPart.CFrame * CFrame.new(0, 0, 3)
		end
	end,
})

-- ==========================================================
-- TAB 3: PLAYER MODS
-- ==========================================================
local PlayerTab = Window:CreateTab("Player", 4483362458)

PlayerTab:CreateSlider({
	Name = "WalkSpeed",
	Range = {16, 150},
	Increment = 1,
	Suffix = "Speed",
	CurrentValue = 16,
	Flag = "WalkSpeed",
	Callback = function(Value)
		desiredSpeed = Value
	end,
})

PlayerTab:CreateToggle({
	Name = "Lock WalkSpeed (Anti-Reset)",
	CurrentValue = false,
	Flag = "LockSpeedToggle",
	Callback = function(Value)
		speedLock = Value
	end,
})

PlayerTab:CreateSlider({
	Name = "JumpPower",
	Range = {50, 300},
	Increment = 1,
	Suffix = "Power",
	CurrentValue = 50,
	Flag = "JumpPower",
	Callback = function(Value)
		if LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("Humanoid") then
			LocalPlayer.Character.Humanoid.UseJumpPower = true
			LocalPlayer.Character.Humanoid.JumpPower = Value
		end
	end,
})

-- ==========================================================
-- TAB 4: GOD MODE
-- ==========================================================
local GodTab = Window:CreateTab("God Mode", 4483362458)

local RagdollRemote = nil
pcall(function()
	RagdollRemote = ReplicatedStorage.Modules.Shared.RagdollService.LocalPlayerRagdollRemote
end)

local antiRagdoll = false
GodTab:CreateToggle({
	Name = "Keep Me Un-Ragdolled",
	CurrentValue = false,
	Flag = "AntiRagdoll",
	Callback = function(Value)
		antiRagdoll = Value
	end,
})

-- ==========================================================
-- BACKGROUND LOOPS (Safe from UI Freezes)
-- ==========================================================

-- 1. Auto Punch Loop
task.spawn(function()
	while task.wait(punchDelay) do
		if autoPunch and LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("Humanoid") and LocalPlayer.Character.Humanoid.Health > 0 then
			pcall(function()
				VirtualUser:CaptureController()
				VirtualUser:ClickButton1(Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2))
			end)
		end
	end
end)

-- 2. Teleport Loop
task.spawn(function()
	while task.wait(0.1) do
		if loopTp then
			local target = GetTargetPlayer()
			if target and target.Character and target.Character:FindFirstChild("HumanoidRootPart") and LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") then
				LocalPlayer.Character.HumanoidRootPart.CFrame = target.Character.HumanoidRootPart.CFrame * CFrame.new(0, 0, 3)
			end
		end
	end
end)

-- 3. Aimlock Loop
RunService.RenderStepped:Connect(function()
	if aimlock then
		local target = GetTargetPlayer()
		if target and target.Character and target.Character:FindFirstChild("Head") then
			Camera.CFrame = CFrame.lookAt(Camera.CFrame.Position, target.Character.Head.Position)
		end
	end
end)

-- 4. Hitbox Loop
task.spawn(function()
	while task.wait(0.5) do
		if hitboxOn then
			for _, p in pairs(Players:GetPlayers()) do
				if p ~= LocalPlayer and p.Character then
					for _, part in pairs(p.Character:GetChildren()) do
						if part.Name == "Torso" or part.Name == "UpperTorso" or part.Name == "Head" then
							if part.Size ~= Vector3.new(hitboxSize, hitboxSize, hitboxSize) then
								if not originalSizes[part] then
									originalSizes[part] = part.Size
								end
								part.Massless = true
								part.CanCollide = false
								part.Transparency = 0.5
								part.Size = Vector3.new(hitboxSize, hitboxSize, hitboxSize)
							end
						end
					end
				end
			end
		end
	end
end)

-- 5. Speed Lock Loop
task.spawn(function()
	while task.wait(0.1) do
		if speedLock then
			if LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("Humanoid") then
				if LocalPlayer.Character.Humanoid.WalkSpeed ~= desiredSpeed then
					LocalPlayer.Character.Humanoid.WalkSpeed = desiredSpeed
				end
			end
		end
	end
end)

-- 6. Anti-Ragdoll Loop
task.spawn(function()
	while task.wait(0.1) do
		if antiRagdoll and RagdollRemote then
			pcall(function()
				firesignal(RagdollRemote.OnClientEvent, false, "R15Legacy")
			end)
		end
	end
end)

Rayfield:Notify({
	Title = "BrN Hub",
	Content = "Script loaded successfully.",
	Duration = 4
})

print("[BrN Hub] Stable Script Loaded.")
