-- BrN Hub — Survive the Killer
local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Window = Rayfield:CreateWindow({
    Name = "BrN Hub",
    Icon = 0,
    LoadingTitle = "BrN Hub",
    LoadingSubtitle = "Survive the Killer",
    Theme = "Default",
    DisableRayfieldPrompts = false,
    DisableBuildWarnings = false,
    ConfigurationSaving = {
        Enabled = true,
        FolderName = "BrNHub_SurviveTheKiller",
        FileName = "Config"
    }
})

local get = cloneref or function(x) return x end
local Players = get(game:GetService("Players"))
local Workspace = get(game:GetService("Workspace"))
local TweenService = get(game:GetService("TweenService"))
local ReplicatedStorage = get(game:GetService("ReplicatedStorage"))
local RunService = get(game:GetService("RunService"))
local UserInputService = get(game:GetService("UserInputService"))
local Lighting = get(game:GetService("Lighting"))
local LocalPlayer = Players.LocalPlayer

local function notify(title, content, duration)
    Rayfield:Notify({
        Title = title or "BrN Hub",
        Content = content,
        Duration = duration or 3,
        Image = 0
    })
end

local function getHRP()
    local char = LocalPlayer.Character
    return char and char:FindFirstChild("HumanoidRootPart")
end

-- =====================================================================
-- STATES & CONNECTIONS
-- =====================================================================
local autoLootEnabled = false
local killAllEnabled = false
local autoBreakFreeEnabled = false
local espEnabled = false
local nightVisionEnabled = false
local noclipEnabled = false
local infiniteJumpEnabled = false

local noclipConn = nil
local jumpConn = nil
local espRenderConn = nil
local espBillboards = {}
local originalLighting = {}

local function saveOriginalLighting()
    if next(originalLighting) then return end
    pcall(function()
        originalLighting = {
            Ambient = Lighting.Ambient,
            ColorShift_Bottom = Lighting.ColorShift_Bottom,
            ColorShift_Top = Lighting.ColorShift_Top,
            FogEnd = Lighting.FogEnd,
            FogStart = Lighting.FogStart,
            Brightness = Lighting.Brightness,
            GlobalShadows = Lighting.GlobalShadows,
            OutdoorAmbient = Lighting.OutdoorAmbient,
            ClockTime = Lighting.ClockTime
        }
    end)
end

local function setNightVision(state)
    nightVisionEnabled = state
    if state then
        saveOriginalLighting()
        pcall(function()
            Lighting.Ambient = Color3.new(1, 1, 1)
            Lighting.ColorShift_Bottom = Color3.new(1, 1, 1)
            Lighting.ColorShift_Top = Color3.new(1, 1, 1)
            Lighting.FogEnd = 100000
            Lighting.FogStart = 100000
            Lighting.Brightness = 1
            Lighting.GlobalShadows = false
            Lighting.OutdoorAmbient = Color3.new(1, 1, 1)
            Lighting.ClockTime = 12
        end)
    elseif next(originalLighting) then
        pcall(function()
            for prop, val in pairs(originalLighting) do
                Lighting[prop] = val
            end
        end)
    end
end

local function setNoclip(state)
    noclipEnabled = state
    if state then
        if noclipConn then noclipConn:Disconnect() end
        noclipConn = RunService.Stepped:Connect(function()
            if not noclipEnabled then return end
            local char = LocalPlayer.Character
            if not char then return end
            for _, v in ipairs(char:GetDescendants()) do
                if v:IsA("BasePart") and v.CanCollide then
                    v.CanCollide = false
                end
            end
        end)
    else
        if noclipConn then noclipConn:Disconnect(); noclipConn = nil end
        local char = LocalPlayer.Character
        if char then
            for _, v in ipairs(char:GetDescendants()) do
                if v:IsA("BasePart") then
                    v.CanCollide = true
                end
            end
        end
    end
end

local function setInfiniteJump(state)
    infiniteJumpEnabled = state
    if state then
        if jumpConn then jumpConn:Disconnect() end
        jumpConn = UserInputService.JumpRequest:Connect(function()
            if not infiniteJumpEnabled then return end
            local hrp = getHRP()
            if hrp then
                pcall(function()
                    hrp.AssemblyLinearVelocity = Vector3.new(hrp.AssemblyLinearVelocity.X, 50, hrp.AssemblyLinearVelocity.Z)
                end)
            end
        end)
    else
        if jumpConn then jumpConn:Disconnect(); jumpConn = nil end
    end
end

local function teleportToPosition(position)
    local hrp = getHRP()
    if not hrp then return end
    pcall(function()
        local tween = TweenService:Create(hrp, TweenInfo.new(0.3), {CFrame = CFrame.new(position)})
        tween:Play()
        tween.Completed:Wait()
    end)
end

-- =====================================================================
-- AUTO LOOT, KILL ALL & AUTO BREAK FREE LOOPS
-- =====================================================================
task.spawn(function()
    while true do
        if autoLootEnabled then
            local foundAny = false
            for _, child in ipairs(Workspace:GetChildren()) do
                if not autoLootEnabled then break end
                if child:IsA("Model") or child:IsA("Folder") then
                    local lootSpawns = child:FindFirstChild("LootSpawns")
                    if lootSpawns then
                        foundAny = true
                        for _, lootModel in ipairs(lootSpawns:GetChildren()) do
                            if not autoLootEnabled then break end
                            local targetPos
                            if lootModel:IsA("Model") then
                                targetPos = lootModel.PrimaryPart and lootModel.PrimaryPart.Position
                                if not targetPos then
                                    pcall(function()
                                        targetPos = lootModel:GetBoundingBox().Position
                                    end)
                                end
                            elseif lootModel:IsA("BasePart") then
                                targetPos = lootModel.Position
                            end
                            if targetPos then
                                teleportToPosition(targetPos)
                                task.wait(0.5)
                            end
                        end
                    end
                end
            end
            task.wait(foundAny and 1.5 or 4)
        else
            task.wait(0.3)
        end
    end
end)

task.spawn(function()
    while true do
        if killAllEnabled then
            pcall(function()
                local char = LocalPlayer.Character
                local knife = char and char:FindFirstChild("Knife")
                local event = knife and knife:FindFirstChild("KnifeSlashEvent")
                if event then
                    event:FireServer()
                end
            end)
            task.wait(0.1)
        else
            task.wait(0.25)
        end
    end
end)

task.spawn(function()
    while true do
        if killAllEnabled then
            for _, targetPlayer in ipairs(Players:GetPlayers()) do
                if not killAllEnabled then break end
                if targetPlayer ~= LocalPlayer and targetPlayer.Character then
                    local rootPart = getHRP()
                    local targetRoot = targetPlayer.Character:FindFirstChild("HumanoidRootPart")
                    if rootPart and targetRoot then
                        pcall(function()
                            rootPart.CFrame = targetRoot.CFrame * CFrame.new(0, 2, 0)
                        end)
                        task.wait(0.5)
                    end
                end
            end
            task.wait(0.1)
        else
            task.wait(0.25)
        end
    end
end)

task.spawn(function()
    while true do
        if autoBreakFreeEnabled then
            pcall(function()
                local breakFreeEvent = ReplicatedStorage:FindFirstChild("BreakFree")
                if breakFreeEvent then
                    breakFreeEvent:FireServer()
                end
            end)
            task.wait(0.1)
        else
            task.wait(0.25)
        end
    end
end)

-- =====================================================================
-- PLAYER ESP
-- =====================================================================
local function addESP(targetPlayer)
    if targetPlayer == LocalPlayer then return end
    local char = targetPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not char or not hrp then return end

    pcall(function()
        if not char:FindFirstChild("BrN_EspHighlight") then
            local hl = Instance.new("Highlight")
            hl.Name = "BrN_EspHighlight"
            hl.FillTransparency = 0.5
            hl.FillColor = Color3.fromRGB(255, 255, 0)
            hl.OutlineColor = Color3.fromRGB(255, 255, 0)
            hl.OutlineTransparency = 0
            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            hl.Parent = char
        end

        if not hrp:FindFirstChild("BrN_EspBillboard") then
            local bb = Instance.new("BillboardGui")
            bb.Name = "BrN_EspBillboard"
            bb.Size = UDim2.new(0, 200, 0, 50)
            bb.StudsOffset = Vector3.new(0, 3, 0)
            bb.AlwaysOnTop = true
            bb.Parent = hrp

            local nameLabel = Instance.new("TextLabel")
            nameLabel.Name = "NameLabel"
            nameLabel.Size = UDim2.new(1, 0, 0.5, 0)
            nameLabel.BackgroundTransparency = 1
            nameLabel.Text = targetPlayer.Name
            nameLabel.TextColor3 = Color3.fromRGB(255, 255, 0)
            nameLabel.TextStrokeTransparency = 0
            nameLabel.TextSize = 14
            nameLabel.Font = Enum.Font.SourceSansBold
            nameLabel.Parent = bb

            local distLabel = Instance.new("TextLabel")
            distLabel.Name = "DistLabel"
            distLabel.Size = UDim2.new(1, 0, 0.5, 0)
            distLabel.Position = UDim2.new(0, 0, 0.5, 0)
            distLabel.BackgroundTransparency = 1
            distLabel.Text = "0m"
            distLabel.TextColor3 = Color3.fromRGB(255, 255, 0)
            distLabel.TextStrokeTransparency = 0
            distLabel.TextSize = 12
            distLabel.Font = Enum.Font.SourceSans
            distLabel.Parent = bb

            espBillboards[targetPlayer] = bb
        end
    end)
end

local function removeESP(targetPlayer)
    pcall(function()
        local char = targetPlayer.Character
        if char then
            local hl = char:FindFirstChild("BrN_EspHighlight")
            if hl then hl:Destroy() end
            local hrp = char:FindFirstChild("HumanoidRootPart")
            local bb = hrp and hrp:FindFirstChild("BrN_EspBillboard")
            if bb then bb:Destroy() end
        end
        espBillboards[targetPlayer] = nil
    end)
end

local function setPlayerESP(state)
    espEnabled = state
    if state then
        for _, p in ipairs(Players:GetPlayers()) do
            addESP(p)
        end
        if espRenderConn then espRenderConn:Disconnect() end
        espRenderConn = RunService.RenderStepped:Connect(function()
            if not espEnabled then return end
            local myRoot = getHRP()
            local myPos = myRoot and myRoot.Position
            if not myPos then return end
            for targetPlayer, billboard in pairs(espBillboards) do
                pcall(function()
                    local tRoot = targetPlayer.Character and targetPlayer.Character:FindFirstChild("HumanoidRootPart")
                    local distLabel = billboard and billboard.Parent and billboard:FindFirstChild("DistLabel")
                    if tRoot and distLabel then
                        local dist = (tRoot.Position - myPos).Magnitude
                        distLabel.Text = string.format("%.0fm", dist)
                    end
                end)
            end
        end)
    else
        if espRenderConn then espRenderConn:Disconnect(); espRenderConn = nil end
        for _, p in ipairs(Players:GetPlayers()) do
            removeESP(p)
        end
    end
end

Players.PlayerAdded:Connect(function(targetPlayer)
    targetPlayer.CharacterAdded:Connect(function(char)
        char:WaitForChild("HumanoidRootPart", 10)
        if espEnabled then
            addESP(targetPlayer)
        end
    end)
end)

Players.PlayerRemoving:Connect(function(targetPlayer)
    removeESP(targetPlayer)
end)

-- =====================================================================
-- RAYFIELD TABS & ELEMENTS
-- =====================================================================
local InfoTab = Window:CreateTab("Info", "info")
local MainTab = Window:CreateTab("Main", "swords")
local VisualsTab = Window:CreateTab("Visuals", "eye")

-- INFO TAB
InfoTab:CreateSection("Hub Information")
InfoTab:CreateLabel("BrN Hub — Survive the Killer")
InfoTab:CreateButton({
    Name = "Unload BrN Hub",
    Callback = function()
        autoLootEnabled = false
        killAllEnabled = false
        autoBreakFreeEnabled = false
        setPlayerESP(false)
        setNightVision(false)
        setNoclip(false)
        setInfiniteJump(false)
        Rayfield:Destroy()
    end
})

-- MAIN TAB: COMBAT
MainTab:CreateSection("Combat")
MainTab:CreateToggle({
    Name = "Auto Loot Teleport",
    CurrentValue = false,
    Flag = "AutoLootToggle",
    Callback = function(v)
        autoLootEnabled = v
        notify("Auto Loot", v and "Enabled" or "Disabled", 2)
    end
})

MainTab:CreateToggle({
    Name = "Kill All (Killer)",
    CurrentValue = false,
    Flag = "KillAllToggle",
    Callback = function(v)
        killAllEnabled = v
        notify("Kill All", v and "Enabled" or "Disabled", 2)
    end
})

MainTab:CreateToggle({
    Name = "Auto Break Free",
    CurrentValue = false,
    Flag = "AutoBreakFreeToggle",
    Callback = function(v)
        autoBreakFreeEnabled = v
        notify("Auto Break Free", v and "Enabled" or "Disabled", 2)
    end
})

-- MAIN TAB: UTILITY
MainTab:CreateSection("Utility & Movement")
MainTab:CreateButton({
    Name = "Teleport to Safe Spot",
    Callback = function()
        local hrp = getHRP()
        if hrp then
            hrp.CFrame = CFrame.new(19.7, 262.9, -90.6)
            notify("Teleport", "Teleported to safe spot!", 2)
        end
    end
})

MainTab:CreateToggle({
    Name = "Night Vision / Fullbright",
    CurrentValue = false,
    Flag = "NightVisionToggle",
    Callback = function(v)
        setNightVision(v)
        notify("Night Vision", v and "Enabled" or "Disabled", 2)
    end
})

MainTab:CreateToggle({
    Name = "Noclip",
    CurrentValue = false,
    Flag = "NoclipToggle",
    Callback = function(v)
        setNoclip(v)
        notify("Noclip", v and "Enabled" or "Disabled", 2)
    end
})

MainTab:CreateToggle({
    Name = "Infinite Jump",
    CurrentValue = false,
    Flag = "InfiniteJumpToggle",
    Callback = function(v)
        setInfiniteJump(v)
        notify("Infinite Jump", v and "Enabled" or "Disabled", 2)
    end
})

-- VISUALS TAB
VisualsTab:CreateSection("ESP")
VisualsTab:CreateToggle({
    Name = "Player ESP (Highlight & Distance)",
    CurrentValue = false,
    Flag = "PlayerESPToggle",
    Callback = function(v)
        setPlayerESP(v)
        notify("Player ESP", v and "Enabled" or "Disabled", 2)
    end
})

notify("BrN Hub", "Loaded successfully!", 4)
