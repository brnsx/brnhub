-- BrN Hub — Muscle Legends
local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Window = Rayfield:CreateWindow({
    Name = "BrN Hub",
    Icon = 0,
    LoadingTitle = "BrN Hub",
    LoadingSubtitle = "Muscle Legends",
    Theme = "Default",
    DisableRayfieldPrompts = false,
    DisableBuildWarnings = false,
    ConfigurationSaving = {
        Enabled = true,
        FolderName = "BrNHub_MuscleLegends",
        FileName = "Config"
    }
})

local get = cloneref or function(x)
    return x
end

local Players = get(game:GetService("Players"))
local RunService = get(game:GetService("RunService"))
local UIS = get(game:GetService("UserInputService"))
local VIM = get(game:GetService("VirtualInputManager"))
local VirtualUser = get(game:GetService("VirtualUser"))
local RS = get(game:GetService("ReplicatedStorage"))
local WS = get(game:GetService("Workspace"))
local LP = Players.LocalPlayer
local Camera = WS.CurrentCamera

local function notify(title, content, duration)
    Rayfield:Notify({
        Title = title or "BrN Hub",
        Content = content,
        Duration = duration or 3.5,
        Image = 0
    })
end

-- =====================================================================
-- STATE VARIABLES
-- =====================================================================
local HubUnloaded = false

local autoTrainSafe = false
local autoTrainMove = false
local autoToolMap = {
    Weight = false,
    Pushups = false,
    Situps = false,
    Handstands = false
}

local selectedTreadmill = "Beach Treadmill (10)"
local autoTreadmill = false

local selectedSquat = "Beach"
local autoSquat = false

local selectedBench = "Beach"
local autoBench = false

local selectedPullup = "Beach"
local autoPullup = false

local selectedThrow = "Beach"
local autoThrow = false

local selectedRock = "Tiny Rock"
local autoRockHit = false
local autoRockPull = false

local autoKill = false
local autoBrawl = false
local autoRebirth = false
local autoRebirthGoal = false
local rebirthGoal = 100

local selectedPet = "Muscle King"
local autoEvolve = false

local selectedCrystal = "Blue Crystal"
local autoCrystal = false

local autoConsumables = false

local customWalkSpeed = 16
local customJumpPower = 50
local infJumpEnabled = false
local noclipEnabled = false
local flyEnabled = false
local lockPosEnabled = false
local lockedCFrame = nil
local antiAfkEnabled = false

local treadmillLocations = {
    ["Beach Treadmill (10)"] = CFrame.new(238.67, 5.40, 387.71),
    ["Frost Gym (2000)"] = CFrame.new(-3005.38, 14.32, -464.70),
    ["Mythical Gym (2000)"] = CFrame.new(2571.24, 15.69, 898.65),
    ["Eternal Gym (3500)"] = CFrame.new(-7077.79, 29.67, -1457.60),
    ["Legends Gym (3000)"] = CFrame.new(4370.83, 999.36, -3621.43),
    ["Jungle Gym (20000)"] = CFrame.new(-8138.68, 28.27, 2833.51)
}

local squatLocations = {
    ["Beach"] = CFrame.new(232.63, 3.68, 96.30),
    ["Frost"] = CFrame.new(-2629.14, 3.37, -609.83),
    ["Legends"] = CFrame.new(4443.04, 987.52, -4061.13),
    ["Muscle King"] = CFrame.new(-8757.37, 13.22, -6051.24),
    ["Jungle"] = CFrame.new(-8383.45, 83.43, 2854.54)
}

local benchLocations = {
    ["Beach"] = CFrame.new(-241.83, 7.91, 346.32),
    ["Frost"] = CFrame.new(-3020.70, 32.57, -194.77),
    ["Mythical"] = CFrame.new(2363.95, 42.21, 1243.51),
    ["Eternal"] = CFrame.new(-7172.77, 48.39, -1105.06),
    ["Legends"] = CFrame.new(4109.81, 1024.03, -3800.75),
    ["Muscle King"] = CFrame.new(-8592.998, 49.11, -6042.80)
}

local pullupLocations = {
    ["Beach"] = CFrame.new(-185.16, 5.81, 104.75),
    ["Mythical"] = CFrame.new(2315.82, 5.81, 847.15),
    ["Legends"] = CFrame.new(4305.08, 989.96, -4118.45)
}

local throwLocations = {
    ["Beach"] = CFrame.new(-91.67, 3.68, -292.43),
    ["Mythical"] = CFrame.new(2486.02, 3.68, 1237.89),
    ["Legends"] = CFrame.new(4189.96, 987.83, -3903.02),
    ["Muscle King"] = CFrame.new(-8935.44, 13.86, -5693.67),
    ["Jungle"] = CFrame.new(-8620.99, 89.81, 2673.54)
}

-- =====================================================================
-- 1. HELPERS & MACHINE ACTIONS
-- =====================================================================
local function getCharacter()
    return LP.Character
end

local function getHumanoid()
    local c = getCharacter()
    return c and c:FindFirstChildOfClass("Humanoid")
end

local function getRootPart()
    local c = getCharacter()
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function fireMuscleRep()
    pcall(function()
        if LP:FindFirstChild("muscleEvent") then
            LP.muscleEvent:FireServer("rep")
        end
    end)
end

local function pressInteractKey()
    pcall(function()
        VIM:SendKeyEvent(true, Enum.KeyCode.E, false, nil)
    end)
    task.wait(0.01)
    pcall(function()
        VIM:SendKeyEvent(false, Enum.KeyCode.E, false, nil)
    end)
end

local function machineStep(cf)
    local char = getCharacter()
    local hrp = getRootPart()
    if not char or not hrp then
        return
    end
    if cf then
        pcall(function()
            hrp.CFrame = cf
        end)
    end
    task.wait(0.01)
    pressInteractKey()
    fireMuscleRep()
end

-- =====================================================================
-- 2. TRAINING LOOPS
-- =====================================================================
task.spawn(function()
    local safePart = nil
    while not HubUnloaded do
        if autoTrainSafe then
            if not safePart or not safePart.Parent then
                safePart = Instance.new("Part")
                safePart.Name = "BrN_SafePlatform"
                safePart.Size = Vector3.new(500, 20, 530.1)
                safePart.Position = Vector3.new(0, 100000, 133.15)
                safePart.Anchored = true
                safePart.Parent = WS
            end

            local char = getCharacter()
            local hum = getHumanoid()
            local hrp = getRootPart()
            local backpack = LP:FindFirstChild("Backpack")
            if char and hum and hrp and backpack then
                pcall(function()
                    hrp.CFrame = safePart.CFrame + Vector3.new(0, 50, 0)
                end)
                for _, tool in ipairs(backpack:GetChildren()) do
                    if not autoTrainSafe or HubUnloaded then
                        break
                    end
                    if tool:IsA("Tool") and (tool.Name == "Handstands" or tool.Name == "Situps" or tool.Name == "Pushups" or tool.Name == "Weight") then
                        local nv = tool:FindFirstChildOfClass("NumberValue")
                        if nv then
                            nv.Value = 0
                        end
                        pcall(function()
                            hum:EquipTool(tool)
                        end)
                        fireMuscleRep()
                        task.wait(0.05)
                    end
                end
            end
            task.wait(0.05)
        else
            if safePart then
                pcall(function()
                    safePart:Destroy()
                end)
                safePart = nil
            end
            task.wait(0.25)
        end
    end
end)

task.spawn(function()
    while not HubUnloaded do
        if autoTrainMove then
            local char = getCharacter()
            local backpack = LP:FindFirstChild("Backpack")
            if char and backpack then
                for _, tool in ipairs(backpack:GetChildren()) do
                    if not autoTrainMove or HubUnloaded then
                        break
                    end
                    if tool:IsA("Tool") and (tool.Name == "Weight" or tool.Name == "Handstands" or tool.Name == "Pushups" or tool.Name == "Situps") then
                        pcall(function()
                            tool.Parent = char
                        end)
                        fireMuscleRep()
                        task.wait(0.02)
                        pcall(function()
                            tool.Parent = backpack
                        end)
                        task.wait(0.15)
                    end
                end
            end
            task.wait(0.1)
        else
            task.wait(0.25)
        end
    end
end)

for toolName in pairs(autoToolMap) do
    task.spawn(function()
        while not HubUnloaded do
            if autoToolMap[toolName] then
                local char = getCharacter()
                local hum = getHumanoid()
                local backpack = LP:FindFirstChild("Backpack")
                if char and hum and backpack then
                    local t = backpack:FindFirstChild(toolName)
                    if t and t:IsA("Tool") then
                        pcall(function()
                            hum:EquipTool(t)
                        end)
                        fireMuscleRep()
                    end
                end
                task.wait(0.2)
            else
                task.wait(0.25)
            end
        end
    end)
end

task.spawn(function()
    while not HubUnloaded do
        if autoTreadmill then
            local hum = getHumanoid()
            local hrp = getRootPart()
            local cf = treadmillLocations[selectedTreadmill]
            if hum and hrp and cf then
                pcall(function()
                    hum.WalkSpeed = 10
                    hrp.CFrame = cf
                    hum:Move(Vector3.new(0, 0, -1), true)
                end)
            end
            task.wait(0.05)
        else
            task.wait(0.25)
        end
    end
end)

task.spawn(function()
    while not HubUnloaded do
        if autoSquat then
            machineStep(squatLocations[selectedSquat])
            task.wait(0.1)
        elseif autoBench then
            machineStep(benchLocations[selectedBench])
            task.wait(0.1)
        elseif autoPullup then
            machineStep(pullupLocations[selectedPullup])
            task.wait(0.1)
        elseif autoThrow then
            machineStep(throwLocations[selectedThrow])
            task.wait(0.1)
        else
            task.wait(0.25)
        end
    end
end)

-- =====================================================================
-- 3. COMBAT, REBIRTH, PETS, CRYSTALS & COLLECTABLES
-- =====================================================================
task.spawn(function()
    while not HubUnloaded do
        if autoRockHit or autoRockPull then
            local char = getCharacter()
            local hum = getHumanoid()
            local hrp = getRootPart()
            local backpack = LP:FindFirstChild("Backpack")
            local machines = WS:FindFirstChild("machinesFolder")
            local machine = machines and machines:FindFirstChild(selectedRock)
            local rock = machine and machine:FindFirstChild("Rock")

            if char and hum and backpack then
                local punch = char:FindFirstChild("Punch") or backpack:FindFirstChild("Punch")
                if punch and punch:IsA("Tool") then
                    pcall(function()
                        hum:EquipTool(punch)
                        punch:Activate()
                    end)
                end
            end

            if rock and rock:IsA("BasePart") then
                if autoRockHit and char then
                    local lh = char:FindFirstChild("LeftHand")
                    if lh and firetouchinterest then
                        pcall(function()
                            firetouchinterest(rock, lh, 0)
                            firetouchinterest(rock, lh, 1)
                        end)
                    end
                end
                if autoRockPull and hrp then
                    pcall(function()
                        rock.CFrame = hrp.CFrame * CFrame.new(0, 0, -3)
                        rock.CanCollide = false
                    end)
                end
            end
            task.wait(autoRockPull and 0.35 or 0.2)
        else
            task.wait(0.25)
        end
    end
end)

task.spawn(function()
    while not HubUnloaded do
        if autoKill then
            local char = getCharacter()
            local lh = char and char:FindFirstChild("LeftHand")
            if lh and firetouchinterest then
                for _, p in ipairs(Players:GetPlayers()) do
                    if p ~= LP and p.Character then
                        local head = p.Character:FindFirstChild("Head")
                        if head and head:IsA("BasePart") then
                            pcall(function()
                                firetouchinterest(head, lh, 0)
                                firetouchinterest(head, lh, 1)
                            end)
                        end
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
    while not HubUnloaded do
        if autoBrawl then
            pcall(function()
                local rEvents = RS:FindFirstChild("rEvents")
                if rEvents and rEvents:FindFirstChild("brawlEvent") then
                    rEvents.brawlEvent:FireServer("joinBrawl")
                end
            end)
            task.wait(2)
        else
            task.wait(0.3)
        end
    end
end)

task.spawn(function()
    while not HubUnloaded do
        if autoRebirth or autoRebirthGoal then
            pcall(function()
                local rEvents = RS:FindFirstChild("rEvents")
                local remote = rEvents and rEvents:FindFirstChild("rebirthRemote")
                if remote then
                    if autoRebirthGoal then
                        local leaderstats = LP:FindFirstChild("leaderstats")
                        local rebirthsStat = leaderstats and leaderstats:FindFirstChild("Rebirths")
                        if rebirthsStat and rebirthsStat.Value >= rebirthGoal then
                            autoRebirthGoal = false
                            notify("Auto Rebirth", "Reached target rebirths: " .. tostring(rebirthGoal), 3.5)
                        else
                            remote:InvokeServer("rebirthRequest")
                        end
                    elseif autoRebirth then
                        remote:InvokeServer("rebirthRequest")
                    end
                end
            end)
            task.wait(0.5)
        else
            task.wait(0.25)
        end
    end
end)

task.spawn(function()
    while not HubUnloaded do
        if autoEvolve then
            pcall(function()
                local rEvents = RS:FindFirstChild("rEvents")
                if rEvents and rEvents:FindFirstChild("petEvolveEvent") then
                    rEvents.petEvolveEvent:FireServer("evolvePet", selectedPet)
                end
            end)
            task.wait(1)
        else
            task.wait(0.3)
        end
    end
end)

task.spawn(function()
    while not HubUnloaded do
        if autoCrystal then
            pcall(function()
                local rEvents = RS:FindFirstChild("rEvents")
                if rEvents and rEvents:FindFirstChild("openCrystalRemote") then
                    rEvents.openCrystalRemote:InvokeServer("openCrystal", selectedCrystal)
                end
            end)
            task.wait(0.5)
        else
            task.wait(0.25)
        end
    end
end)

task.spawn(function()
    while not HubUnloaded do
        if autoConsumables then
            local char = getCharacter()
            local hum = getHumanoid()
            local backpack = LP:FindFirstChild("Backpack")
            if char and hum and backpack then
                for _, t in ipairs(backpack:GetChildren()) do
                    if not autoConsumables or HubUnloaded then
                        break
                    end
                    if t:IsA("Tool") and (t.Name:find("Shake") or t.Name:find("Bar") or t.Name:find("Egg")) then
                        pcall(function()
                            hum:EquipTool(t)
                            t:Activate()
                        end)
                        task.wait(0.1)
                    end
                end
            end
            task.wait(1)
        else
            task.wait(0.3)
        end
    end
end)

-- =====================================================================
-- 4. PLAYER ENHANCEMENTS & ANTI-AFK
-- =====================================================================
local function applyCharacterStats()
    local hum = getHumanoid()
    if hum then
        pcall(function()
            hum.WalkSpeed = customWalkSpeed
            hum.JumpPower = customJumpPower
        end)
    end
end

UIS.JumpRequest:Connect(function()
    if HubUnloaded or not infJumpEnabled then
        return
    end
    local hum = getHumanoid()
    if hum then
        pcall(function()
            hum:ChangeState(Enum.HumanoidStateType.Jumping)
        end)
    end
end)

RunService.Stepped:Connect(function()
    if HubUnloaded or not noclipEnabled then
        return
    end
    local char = getCharacter()
    if char then
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") then
                p.CanCollide = false
            end
        end
    end
end)

local flyBv = nil
local flyBg = nil
local flyCtrl = nil

local function stopFly()
    flyEnabled = false
    if flyBv then
        pcall(function()
            flyBv:Destroy()
        end)
        flyBv = nil
    end
    if flyBg then
        pcall(function()
            flyBg:Destroy()
        end)
        flyBg = nil
    end
    local hum = getHumanoid()
    if hum then
        pcall(function()
            hum.PlatformStand = false
        end)
    end
end

local function startFly()
    stopFly()
    local hrp = getRootPart()
    if not hrp then
        return
    end
    if not flyCtrl then
        pcall(function()
            local playerScripts = LP:WaitForChild("PlayerScripts", 3)
            local playerModule = playerScripts and playerScripts:WaitForChild("PlayerModule", 3)
            local controlModule = playerModule and playerModule:WaitForChild("ControlModule", 3)
            if controlModule then
                flyCtrl = require(controlModule)
            end
        end)
    end

    flyBv = Instance.new("BodyVelocity")
    flyBv.Name = "BrN_FlyVel"
    flyBv.MaxForce = Vector3.new(9e9, 9e9, 9e9)
    flyBv.Velocity = Vector3.zero
    flyBv.Parent = hrp

    flyBg = Instance.new("BodyGyro")
    flyBg.Name = "BrN_FlyGyro"
    flyBg.MaxTorque = Vector3.new(9e9, 9e9, 9e9)
    flyBg.P = 1000
    flyBg.D = 50
    flyBg.CFrame = Camera.CFrame
    flyBg.Parent = hrp

    flyEnabled = true
end

RunService.RenderStepped:Connect(function()
    if HubUnloaded then
        return
    end
    if flyEnabled then
        local hrp = getRootPart()
        local hum = getHumanoid()
        if hrp and hum and flyBv and flyBg then
            hum.PlatformStand = true
            flyBg.CFrame = Camera.CFrame
            local moveVec = Vector3.zero
            if flyCtrl and type(flyCtrl.GetMoveVector) == "function" then
                moveVec = flyCtrl:GetMoveVector()
            end
            local speed = 150
            local vel = Camera.CFrame:VectorToWorldSpace(Vector3.new(moveVec.X, 0, moveVec.Z)) * speed
            if UIS:IsKeyDown(Enum.KeyCode.Space) then
                vel += Vector3.new(0, speed / 2, 0)
            end
            flyBv.Velocity = vel
        end
    end
end)

task.spawn(function()
    while not HubUnloaded do
        if lockPosEnabled and lockedCFrame then
            local hrp = getRootPart()
            if hrp then
                pcall(function()
                    hrp.CFrame = lockedCFrame
                end)
            end
            task.wait(0.1)
        else
            task.wait(0.25)
        end
    end
end)

LP.Idled:Connect(function()
    if not HubUnloaded and antiAfkEnabled then
        pcall(function()
            VirtualUser:Button2Down(Vector2.new(0, 0), Camera.CFrame)
            task.wait(1)
            VirtualUser:Button2Up(Vector2.new(0, 0), Camera.CFrame)
        end)
    end
end)

LP.CharacterAdded:Connect(function(char)
    if HubUnloaded then
        return
    end
    char:WaitForChild("Humanoid", 5)
    task.wait(0.15)
    applyCharacterStats()
    if flyEnabled then
        startFly()
    end
end)

-- =====================================================================
-- RAYFIELD TABS & UI ELEMENTS
-- =====================================================================
local InfoTab = Window:CreateTab("Info", "info")
local TrainTab = Window:CreateTab("Training", "dumbbell")
local CombatTab = Window:CreateTab("Combat & Pets", "swords")
local PlayerTab = Window:CreateTab("Player & Stats", "zap")

-- INFO TAB
InfoTab:CreateSection("Hub Information")
InfoTab:CreateLabel("BrN Hub — Muscle Legends")
InfoTab:CreateButton({
    Name = "Unload BrN Hub",
    Callback = function()
        HubUnloaded = true
        autoTrainSafe = false
        autoTrainMove = false
        for k in pairs(autoToolMap) do
            autoToolMap[k] = false
        end
        autoTreadmill = false
        autoSquat = false
        autoBench = false
        autoPullup = false
        autoThrow = false
        autoRockHit = false
        autoRockPull = false
        autoKill = false
        autoBrawl = false
        autoRebirth = false
        autoRebirthGoal = false
        autoEvolve = false
        autoCrystal = false
        autoConsumables = false
        infJumpEnabled = false
        noclipEnabled = false
        lockPosEnabled = false
        antiAfkEnabled = false
        stopFly()

        customWalkSpeed = 16
        customJumpPower = 50
        applyCharacterStats()

        local safePart = WS:FindFirstChild("BrN_SafePlatform")
        if safePart then
            safePart:Destroy()
        end

        Rayfield:Destroy()
    end
})

-- TRAINING TAB
TrainTab:CreateSection("Tool Training")
TrainTab:CreateToggle({
    Name = "Auto Train All Tools (Safe Sky Platform)",
    CurrentValue = false,
    Flag = "AutoTrainSafe",
    Callback = function(v)
        autoTrainSafe = v
    end
})

TrainTab:CreateToggle({
    Name = "Auto Train All Tools (Movable)",
    CurrentValue = false,
    Flag = "AutoTrainMove",
    Callback = function(v)
        autoTrainMove = v
    end
})

TrainTab:CreateToggle({
    Name = "Auto Weight",
    CurrentValue = false,
    Flag = "AutoWeight",
    Callback = function(v)
        autoToolMap.Weight = v
    end
})

TrainTab:CreateToggle({
    Name = "Auto Pushups",
    CurrentValue = false,
    Flag = "AutoPushups",
    Callback = function(v)
        autoToolMap.Pushups = v
    end
})

TrainTab:CreateToggle({
    Name = "Auto Situps",
    CurrentValue = false,
    Flag = "AutoSitups",
    Callback = function(v)
        autoToolMap.Situps = v
    end
})

TrainTab:CreateToggle({
    Name = "Auto Handstands",
    CurrentValue = false,
    Flag = "AutoHandstands",
    Callback = function(v)
        autoToolMap.Handstands = v
    end
})

TrainTab:CreateSection("Gym Machines")
TrainTab:CreateDropdown({
    Name = "Select Treadmill",
    Options = {
        "Beach Treadmill (10)",
        "Frost Gym (2000)",
        "Mythical Gym (2000)",
        "Eternal Gym (3500)",
        "Legends Gym (3000)",
        "Jungle Gym (20000)"
    },
    CurrentOption = {"Beach Treadmill (10)"},
    MultipleOptions = false,
    Flag = "Treadmill",
    Callback = function(option)
        selectedTreadmill = type(option) == "table" and option[1] or option
    end
})

TrainTab:CreateToggle({
    Name = "Auto Treadmill",
    CurrentValue = false,
    Flag = "AutoTreadmill",
    Callback = function(v)
        autoTreadmill = v
        if not v then
            local hum = getHumanoid()
            if hum then
                hum.WalkSpeed = customWalkSpeed
            end
        end
    end
})

TrainTab:CreateDropdown({
    Name = "Select Squat Location",
    Options = {"Beach", "Frost", "Legends", "Muscle King", "Jungle"},
    CurrentOption = {"Beach"},
    MultipleOptions = false,
    Flag = "Squat",
    Callback = function(option)
        selectedSquat = type(option) == "table" and option[1] or option
    end
})

TrainTab:CreateToggle({
    Name = "Auto Squat",
    CurrentValue = false,
    Flag = "AutoSquat",
    Callback = function(v)
        autoSquat = v
    end
})

TrainTab:CreateDropdown({
    Name = "Select Bench Press Location",
    Options = {"Beach", "Frost", "Mythical", "Eternal", "Legends", "Muscle King"},
    CurrentOption = {"Beach"},
    MultipleOptions = false,
    Flag = "Bench",
    Callback = function(option)
        selectedBench = type(option) == "table" and option[1] or option
    end
})

TrainTab:CreateToggle({
    Name = "Auto Bench Press",
    CurrentValue = false,
    Flag = "AutoBench",
    Callback = function(v)
        autoBench = v
    end
})

TrainTab:CreateDropdown({
    Name = "Select Pullup Location",
    Options = {"Beach", "Mythical", "Legends"},
    CurrentOption = {"Beach"},
    MultipleOptions = false,
    Flag = "Pullup",
    Callback = function(option)
        selectedPullup = type(option) == "table" and option[1] or option
    end
})

TrainTab:CreateToggle({
    Name = "Auto Pullups",
    CurrentValue = false,
    Flag = "AutoPullup",
    Callback = function(v)
        autoPullup = v
    end
})

TrainTab:CreateDropdown({
    Name = "Select Throw Location",
    Options = {"Beach", "Mythical", "Legends", "Muscle King", "Jungle"},
    CurrentOption = {"Beach"},
    MultipleOptions = false,
    Flag = "Throw",
    Callback = function(option)
        selectedThrow = type(option) == "table" and option[1] or option
    end
})

TrainTab:CreateToggle({
    Name = "Auto Throw",
    CurrentValue = false,
    Flag = "AutoThrow",
    Callback = function(v)
        autoThrow = v
    end
})

-- COMBAT & PETS TAB
CombatTab:CreateSection("Rocks & Combat")
CombatTab:CreateDropdown({
    Name = "Select Rock",
    Options = {
        "Tiny Rock",
        "Inferno Rock",
        "Punching Rock",
        "Rock Of Legends",
        "Muscle King Mountain",
        "Ancient Jungle Rock"
    },
    CurrentOption = {"Tiny Rock"},
    MultipleOptions = false,
    Flag = "Rock",
    Callback = function(option)
        selectedRock = type(option) == "table" and option[1] or option
    end
})

CombatTab:CreateToggle({
    Name = "Auto Punch Rock (Touch)",
    CurrentValue = false,
    Flag = "AutoRockHit",
    Callback = function(v)
        autoRockHit = v
    end
})

CombatTab:CreateToggle({
    Name = "Auto Punch Rock (Pull Rock)",
    CurrentValue = false,
    Flag = "AutoRockPull",
    Callback = function(v)
        autoRockPull = v
    end
})

CombatTab:CreateToggle({
    Name = "Auto Kill Nearby Players",
    CurrentValue = false,
    Flag = "AutoKill",
    Callback = function(v)
        autoKill = v
    end
})

CombatTab:CreateToggle({
    Name = "Auto Join Brawl",
    CurrentValue = false,
    Flag = "AutoBrawl",
    Callback = function(v)
        autoBrawl = v
    end
})

CombatTab:CreateSection("Rebirth, Pets & Crystals")
CombatTab:CreateToggle({
    Name = "Auto Rebirth",
    CurrentValue = false,
    Flag = "AutoRebirth",
    Callback = function(v)
        autoRebirth = v
    end
})

CombatTab:CreateInput({
    Name = "Target Rebirths Goal",
    PlaceholderText = "e.g. 100",
    RemoveTextAfterFocusLost = false,
    Flag = "RebirthCount",
    Callback = function(v)
        rebirthGoal = tonumber(v) or 100
    end
})

CombatTab:CreateToggle({
    Name = "Auto Rebirth Until Goal",
    CurrentValue = false,
    Flag = "AutoRebirthGoal",
    Callback = function(v)
        autoRebirthGoal = v
    end
})

CombatTab:CreateDropdown({
    Name = "Select Pet to Evolve",
    Options = {
        "Muscle King",
        "Darkstar Hunter",
        "Neon Guardian",
        "Cybernetic Showdown Dragon"
    },
    CurrentOption = {"Muscle King"},
    MultipleOptions = false,
    Flag = "EvolvePet",
    Callback = function(option)
        selectedPet = type(option) == "table" and option[1] or option
    end
})

CombatTab:CreateToggle({
    Name = "Auto Evolve Selected Pet",
    CurrentValue = false,
    Flag = "AutoEvolve",
    Callback = function(v)
        autoEvolve = v
    end
})

CombatTab:CreateDropdown({
    Name = "Select Crystal",
    Options = {
        "Blue Crystal",
        "Green Crystal",
        "Frost Crystal",
        "Mythical Crystal",
        "Inferno Crystal",
        "Legends Crystal",
        "Galaxy Oracle Crystal",
        "Jungle Crystal"
    },
    CurrentOption = {"Blue Crystal"},
    MultipleOptions = false,
    Flag = "Crystal",
    Callback = function(option)
        selectedCrystal = type(option) == "table" and option[1] or option
    end
})

CombatTab:CreateToggle({
    Name = "Auto Open Crystal",
    CurrentValue = false,
    Flag = "AutoCrystal",
    Callback = function(v)
        autoCrystal = v
    end
})

CombatTab:CreateToggle({
    Name = "Auto Use Consumables (Shakes/Bars/Eggs)",
    CurrentValue = false,
    Flag = "AutoCollect",
    Callback = function(v)
        autoConsumables = v
    end
})

CombatTab:CreateButton({
    Name = "Claim Available Gem Chests",
    Callback = function()
        task.spawn(function()
            local chestRewards = RS:FindFirstChild("chestRewards")
            local rEvents = RS:FindFirstChild("rEvents")
            local chestRemote = rEvents and rEvents:FindFirstChild("checkChestRemote")
            if chestRewards and chestRemote then
                for _, item in ipairs(chestRewards:GetDescendants()) do
                    if item.Name ~= "Light Karma Chest" and item.Name ~= "Evil Karma Chest" then
                        pcall(function()
                            chestRemote:InvokeServer(item.Name)
                        end)
                        task.wait(0.35)
                    end
                end
                notify("Chests", "Finished checking gem chests.", 3)
            end
        end)
    end
})

CombatTab:CreateButton({
    Name = "Unlock Owned Gamepasses Folder",
    Callback = function()
        pcall(function()
            local gpFolder = RS:FindFirstChild("gamepassIds")
            local owned = LP:FindFirstChild("ownedGamepasses")
            if gpFolder and owned then
                for _, pass in ipairs(gpFolder:GetChildren()) do
                    pass.Parent = owned
                end
                notify("Gamepasses", "Moved gamepass IDs to owned folder.", 3)
            end
        end)
    end
})

-- PLAYER & STATS TAB
PlayerTab:CreateSection("Movement & Protection")
PlayerTab:CreateSlider({
    Name = "WalkSpeed",
    Range = {16, 200},
    Increment = 1,
    CurrentValue = 16,
    Flag = "WalkSpeed",
    Callback = function(v)
        customWalkSpeed = v
        applyCharacterStats()
    end
})

PlayerTab:CreateSlider({
    Name = "JumpPower",
    Range = {50, 300},
    Increment = 1,
    CurrentValue = 50,
    Flag = "JumpPower",
    Callback = function(v)
        customJumpPower = v
        applyCharacterStats()
    end
})

PlayerTab:CreateToggle({
    Name = "Infinite Jump",
    CurrentValue = false,
    Flag = "InfJump",
    Callback = function(v)
        infJumpEnabled = v
    end
})

PlayerTab:CreateToggle({
    Name = "Noclip",
    CurrentValue = false,
    Flag = "Noclip",
    Callback = function(v)
        noclipEnabled = v
    end
})

PlayerTab:CreateToggle({
    Name = "Fly Mode",
    CurrentValue = false,
    Flag = "Fly",
    Callback = function(v)
        if v then
            startFly()
        else
            stopFly()
        end
    end
})

PlayerTab:CreateToggle({
    Name = "Lock Current Position",
    CurrentValue = false,
    Flag = "LockPos",
    Callback = function(v)
        lockPosEnabled = v
        if v then
            local hrp = getRootPart()
            lockedCFrame = hrp and hrp.CFrame or CFrame.new(0, 10, 0)
        else
            lockedCFrame = nil
        end
    end
})

PlayerTab:CreateToggle({
    Name = "Anti-AFK",
    CurrentValue = false,
    Flag = "AntiAFK",
    Callback = function(v)
        antiAfkEnabled = v
    end
})

PlayerTab:CreateSection("Local Stats Modifier")
local localStatNames = {"Strength", "Durability", "Agility", "Gems", "evilKarma", "goodKarma"}
for _, statName in ipairs(localStatNames) do
    PlayerTab:CreateInput({
        Name = "Set Local " .. statName,
        PlaceholderText = "Enter numeric value",
        RemoveTextAfterFocusLost = false,
        Flag = "Mod_" .. statName,
        Callback = function(v)
            local val = tonumber(v)
            if val then
                pcall(function()
                    local obj = LP:FindFirstChild(statName)
                    if obj and obj:IsA("ValueBase") then
                        obj.Value = val
                    end
                end)
            end
        end
    })
end

local leaderStatNames = {"Rebirths", "Kills"}
for _, statName in ipairs(leaderStatNames) do
    PlayerTab:CreateInput({
        Name = "Set Local " .. statName,
        PlaceholderText = "Enter numeric value",
        RemoveTextAfterFocusLost = false,
        Flag = "ModLeader_" .. statName,
        Callback = function(v)
            local val = tonumber(v)
            if val then
                pcall(function()
                    local ls = LP:FindFirstChild("leaderstats")
                    local obj = ls and ls:FindFirstChild(statName)
                    if obj and obj:IsA("ValueBase") then
                        obj.Value = val
                    end
                end)
            end
        end
    })
end

notify("BrN Hub", "Loaded successfully!", 4)
