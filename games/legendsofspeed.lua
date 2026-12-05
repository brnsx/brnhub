-- BrN Hub — Legends of Speed
local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Window = Rayfield:CreateWindow({
    Name = "BrN Hub",
    Icon = 0,
    LoadingTitle = "BrN Hub",
    LoadingSubtitle = "Legends of Speed",
    Theme = "Default",
    DisableRayfieldPrompts = false,
    DisableBuildWarnings = false,
    ConfigurationSaving = {
        Enabled = true,
        FolderName = "BrNHub_LegendsOfSpeed",
        FileName = "Config"
    }
})

local get = cloneref or function(x) return x end
local Players = get(game:GetService("Players"))
local Player = Players.LocalPlayer
local RunService = get(game:GetService("RunService"))
local ReplicatedStorage = get(game:GetService("ReplicatedStorage"))
local Workspace = get(game:GetService("Workspace"))
local VirtualUser = get(game:GetService("VirtualUser"))
local UserInputService = get(game:GetService("UserInputService"))
local Lighting = get(game:GetService("Lighting"))
local Camera = Workspace.CurrentCamera

local function notify(title, content, duration)
    Rayfield:Notify({
        Title = title or "BrN Hub",
        Content = content,
        Duration = duration or 3,
        Image = 0
    })
end

local function getCharacter()
    return Player.Character or Player.CharacterAdded:Wait()
end

local function getRootPart()
    local char = getCharacter()
    return char and char:FindFirstChild("HumanoidRootPart")
end

local function teleportTo(pos, label)
    local hrp = getRootPart()
    if hrp then
        hrp.CFrame = typeof(pos) == "CFrame" and pos or CFrame.new(pos)
        notify("Teleport", label and ("Teleported to " .. label .. "!") or "Teleported!", 2)
    end
end

-- =====================================================================
-- STATES & CONFIGS
-- =====================================================================
local State = {
    CollectAllChests = false,
    UnlockAllPasses = false,
    SuckHoops = false,
    AutoRace = false,
    AutoRaceWin = false,
    AutoRebirth1 = false,
    AutoRebirth2 = false,
    TargetRebirths = 100,
    FlyEnabled = false,
    NoclipEnabled = false,
    NoFog = false,
    NightVision = false,
    AutoEvolve = false,
    AutoBuyPet = false,
    SelectedPet = "Swift Samurai",
    PetFarmPurple = false,
    PetFarmRed = false,
    PetFarmBlue = false,
    PetFarmOrange = false,
    PetFarmYellow = false,
    PetFarmMode2 = false,
    Gem_City = false,
    Gem_SnowCity = false,
    Gem_MagmaCity = false,
    Gem_LegendsHighway = false,
    Gem_SpeedJungle = false,
    AutoXP = false,
    AutoSpeedCity = false,
    AutoSpeedSnow = false,
    AutoSpeedMagma = false,
    AutoSpeedHighway = false,
    AutoGemCity = false,
    AutoGemSnow = false,
    AutoGemMagma = false,
    AutoGemHighway = false,
    AutoLoopTeleport = false,
    AutoSpeedV2 = false,
    AutoBuyPetCrystal = false,
    AutoBuyTrail = false,
    AntiAFK = true
}

local PetFarmState = {
    area = "City",
    orbType = "Yellow Orb",
    multiplier = 1,
    isMaxLevel = false
}

local areaOptions = {"City", "Snow City", "Magma City", "Desert", "Space", "Legends Highway", "Speed Jungle"}
local orbOptions = {"Ethereal Orb", "Red Orb", "Blue Orb", "Orange Orb", "Yellow Orb"}
local petOptions = {"Swift Samurai", "Hyperblast", "Flaming Hedgehog", "Rainbow Steps", "Electro Golem"}

local loopPoints = {
    CFrame.new(-278.8976135253906, 66.09315490722656, -10946.564453125),
    CFrame.new(3980.05029296875, 159.91925048828125, 5589.21533203125),
    CFrame.new(137.6853485107422, 75.40111541748047, -5972.4873046875),
    CFrame.new(-15376.439453125, 412.2984619140625, 4475.322265625),
    CFrame.new(-489.440673828125, 98.277099609375, 2502.03564453125),
    CFrame.new(-15167.5068359375, 382.1965026855469, 4888.2900390625),
    CFrame.new(2094.217041015625, 251.98931884765625, 12877.951171875),
    CFrame.new(-1645.1728515625, 69.02545928955078, 5337.923828125),
    CFrame.new(-13254.447265625, 222.44158935546875, 4891.56005859375),
    CFrame.new(-533.439208984375, 58.4377326965332, 209.794921875),
    CFrame.new(473.2319641113281, 66.08084106445312, -10867.8388671875),
    CFrame.new(2333.369873046875, 161.6602325439453, 13369.1240234375),
    CFrame.new(5392.5322265625, 297.8348388671875, 5885.2138671875),
    CFrame.new(3806.247802734375, 299.41748046875, 7225.6806640625),
    CFrame.new(1664.3343505859375, 80.900390625, 12589.7109375),
    CFrame.new(1769.7236328125, 80.90105438232422, 12879.7958984375),
    CFrame.new(-11097.05859375, 200.84193420410156, 4465.34375),
    CFrame.new(-13140.974609375, 200.84193420410156, 4465.39599609375),
    CFrame.new(-536.3781127929688, 58.43798065185547, -133.1399688720703),
    CFrame.new(2485.461181640625, 135.55299377441406, 12384.6455078125),
    CFrame.new(1173.287109375, 92.03070831298828, -6024.24365234375),
    CFrame.new(-85.52466583251953, 115.9759750366211, -107.73560333251953),
    CFrame.new(1805.7076416015625, 90.94168853759766, 4617.30712890625),
    CFrame.new(-350.6163330078125, 66.06715393066406, -8732.2490234375),
    CFrame.new(5666.32861328125, 326.5240478515625, 6494.826171875),
    CFrame.new(4516.66845703125, 221.20545959472656, 7181.7421875),
    CFrame.new(-1746.5504150390625, 150.5835418701172, 5372.54248046875),
    CFrame.new(5361.96826171875, 297.8207092285156, 7025.44482421875),
    CFrame.new(4650.1669921875, 221.213134765625, 5608.54345703125),
    CFrame.new(-12993.1826171875, 200.82785034179688, 5222.71337890625),
    CFrame.new(355.5094299316406, 111.75679779052734, -10924.6923828125),
    CFrame.new(1942.0057373046875, 93.18344116210938, -2047.2164306640625),
    CFrame.new(-15156.52734375, 355.08978271484375, 4141.91357421875),
    CFrame.new(2062.114990234375, 159.88404846191406, 4374.28076171875),
    CFrame.new(230.04505920410156, 94.17676544189453, 80.71623229980469),
}

RunService.Heartbeat:Connect(function()
    PetFarmState.isMaxLevel = Player:GetAttribute("IsMaxLevel") == true
end)

Player.Idled:Connect(function()
    if State.AntiAFK then
        VirtualUser:Button2Down(Vector2.new(0, 0), Workspace.CurrentCamera.CFrame)
        task.wait(1)
        VirtualUser:Button2Up(Vector2.new(0, 0), Workspace.CurrentCamera.CFrame)
    end
end)

local function fireOrbBatch(orbType, areaName, count)
    local rEvents = ReplicatedStorage:FindFirstChild("rEvents")
    local orbEvent = rEvents and rEvents:FindFirstChild("orbEvent")
    if not orbEvent then return end
    for _ = 1, count do
        orbEvent:FireServer("collectOrb", orbType, areaName)
    end
end

-- =====================================================================
-- BACKGROUND LOOPS
-- =====================================================================
task.spawn(function()
    while true do
        if State.CollectAllChests then
            pcall(function()
                local chestRewards = ReplicatedStorage:FindFirstChild("chestRewards")
                local rEvents = ReplicatedStorage:FindFirstChild("rEvents")
                local remote = rEvents and rEvents:FindFirstChild("checkChestRemote")
                if chestRewards and remote then
                    for _, v in ipairs(chestRewards:GetChildren()) do
                        remote:InvokeServer(v.Name)
                    end
                end
            end)
            task.wait(0.5)
        else
            task.wait(0.3)
        end
    end
end)

task.spawn(function()
    while true do
        if State.UnlockAllPasses then
            pcall(function()
                local gamepassIds = ReplicatedStorage:FindFirstChild("gamepassIds")
                local ownedGamepasses = Player:FindFirstChild("ownedGamepasses")
                if gamepassIds and ownedGamepasses then
                    for _, v in ipairs(gamepassIds:GetChildren()) do
                        v.Parent = ownedGamepasses
                    end
                end
            end)
            task.wait(0.5)
        else
            task.wait(0.3)
        end
    end
end)

task.spawn(function()
    while true do
        if State.SuckHoops then
            pcall(function()
                local hrp = getRootPart()
                local hoops = Workspace:FindFirstChild("Hoops")
                if hrp and hoops then
                    for _, hoop in ipairs(hoops:GetChildren()) do
                        if hoop.Name == "Hoop" and hoop:IsA("BasePart") then
                            hoop.CFrame = hrp.CFrame
                        end
                    end
                end
            end)
            task.wait()
        else
            task.wait(0.25)
        end
    end
end)

-- Pet Farm Mode 1
local function spawnPetFarmMode1(orbType, flagName)
    task.spawn(function()
        while true do
            if State[flagName] then
                if PetFarmState.isMaxLevel then
                    State[flagName] = false
                else
                    pcall(fireOrbBatch, orbType, PetFarmState.area, 10)
                end
                task.wait(0.05)
            else
                task.wait(0.25)
            end
        end
    end)
end

spawnPetFarmMode1("Ethereal Orb", "PetFarmPurple")
spawnPetFarmMode1("Red Orb", "PetFarmRed")
spawnPetFarmMode1("Blue Orb", "PetFarmBlue")
spawnPetFarmMode1("Orange Orb", "PetFarmOrange")
spawnPetFarmMode1("Yellow Orb", "PetFarmYellow")

-- Pet Farm Mode 2
task.spawn(function()
    while true do
        if State.PetFarmMode2 then
            if PetFarmState.isMaxLevel then
                State.PetFarmMode2 = false
            else
                pcall(fireOrbBatch, PetFarmState.orbType, PetFarmState.area, math.max(1, PetFarmState.multiplier or 1))
            end
            task.wait()
        else
            task.wait(0.25)
        end
    end
end)

-- Gem Mode Loops
local function spawnGemMode(areaName, flagName)
    task.spawn(function()
        while true do
            if State[flagName] then
                pcall(fireOrbBatch, "Gem", areaName, 5)
                task.wait()
            else
                task.wait(0.25)
            end
        end
    end)
end

spawnGemMode("City", "Gem_City")
spawnGemMode("Snow City", "Gem_SnowCity")
spawnGemMode("Magma City", "Gem_MagmaCity")
spawnGemMode("Legends Highway", "Gem_LegendsHighway")
spawnGemMode("Speed Jungle", "Gem_SpeedJungle")

-- Auto Race & Auto Race Win
task.spawn(function()
    while true do
        if State.AutoRace then
            pcall(function()
                local rEvents = ReplicatedStorage:FindFirstChild("rEvents")
                local raceEvent = rEvents and rEvents:FindFirstChild("raceEvent")
                if raceEvent then raceEvent:FireServer("joinRace") end
            end)
            task.wait(0.2)
        else
            task.wait(0.3)
        end
    end
end)

task.spawn(function()
    while true do
        if State.AutoRaceWin then
            pcall(function()
                local rEvents = ReplicatedStorage:FindFirstChild("rEvents")
                local raceEvent = rEvents and rEvents:FindFirstChild("raceEvent")
                if raceEvent then raceEvent:FireServer("joinRace") end

                local hrp = getRootPart()
                local raceMaps = Workspace:FindFirstChild("raceMaps")
                if hrp and raceMaps then
                    if game.PlaceId == 3101667897 then
                        if raceMaps:FindFirstChild("Grassland") and raceMaps.Grassland:FindFirstChild("finishPart") then
                            hrp.CFrame = raceMaps.Grassland.finishPart.CFrame
                        end
                        task.wait(0.1)
                        if raceMaps:FindFirstChild("Magma") and raceMaps.Magma:FindFirstChild("finishPart") then
                            hrp.CFrame = raceMaps.Magma.finishPart.CFrame
                        end
                        task.wait(0.1)
                        if raceMaps:FindFirstChild("Desert") and raceMaps.Desert:FindFirstChild("finishPart") then
                            hrp.CFrame = raceMaps.Desert.finishPart.CFrame
                        end
                    elseif game.PlaceId == 3276265788 then
                        if raceMaps:FindFirstChild("Speedway") and raceMaps.Speedway:FindFirstChild("finishPart") then
                            hrp.CFrame = raceMaps.Speedway.finishPart.CFrame
                        end
                    elseif game.PlaceId == 3232996272 then
                        if raceMaps:FindFirstChild("Starway") and raceMaps.Starway:FindFirstChild("finishPart") then
                            hrp.CFrame = raceMaps.Starway.finishPart.CFrame
                        end
                    end
                end
            end)
            task.wait(0.3)
        else
            task.wait(0.3)
        end
    end
end)

-- Auto Rebirth
task.spawn(function()
    while true do
        if State.AutoRebirth1 then
            pcall(function()
                local rEvents = ReplicatedStorage:FindFirstChild("rEvents")
                local rebirthEvent = rEvents and rEvents:FindFirstChild("rebirthEvent")
                if rebirthEvent then rebirthEvent:FireServer("rebirthRequest") end
            end)
            task.wait(0.1)
        elseif State.AutoRebirth2 then
            local rebirths = Player:FindFirstChild("leaderstats") and Player.leaderstats:FindFirstChild("Rebirths")
            if rebirths and rebirths.Value >= State.TargetRebirths then
                State.AutoRebirth2 = false
                notify("Auto Rebirth", "Reached target rebirths!", 3)
            else
                pcall(function()
                    local rEvents = ReplicatedStorage:FindFirstChild("rEvents")
                    local rebirthEvent = rEvents and rEvents:FindFirstChild("rebirthEvent")
                    if rebirthEvent then rebirthEvent:FireServer("rebirthRequest") end
                end)
            end
            task.wait(0.1)
        else
            task.wait(0.3)
        end
    end
end)

-- Farm Tab Loops (XP, Speed, Gems, V2, Loop Teleport)
local function spawnBatchFarm(flagName, orbType, areaName, count)
    task.spawn(function()
        while true do
            if State[flagName] then
                pcall(fireOrbBatch, orbType, areaName, count)
                task.wait()
            else
                task.wait(0.25)
            end
        end
    end)
end

spawnBatchFarm("AutoXP", "Orange Orb", "City", 17)
spawnBatchFarm("AutoSpeedCity", "Red Orb", "City", 18)
spawnBatchFarm("AutoSpeedSnow", "Red Orb", "Snow City", 18)
spawnBatchFarm("AutoSpeedMagma", "Red Orb", "Magma City", 16)
spawnBatchFarm("AutoSpeedHighway", "Red Orb", "Legends Highway", 16)
spawnBatchFarm("AutoGemCity", "Gem", "City", 20)
spawnBatchFarm("AutoGemSnow", "Gem", "Snow City", 20)
spawnBatchFarm("AutoGemMagma", "Gem", "Magma City", 20)
spawnBatchFarm("AutoGemHighway", "Gem", "Legends Highway", 20)

task.spawn(function()
    while true do
        if State.AutoSpeedV2 then
            pcall(function()
                local rEvents = ReplicatedStorage:FindFirstChild("rEvents")
                local questsEvent = rEvents and rEvents:FindFirstChild("questsEvent")
                if questsEvent then
                    for _ = 1, 20 do
                        questsEvent:FireServer("collectQuest", Instance.new("Folder"))
                    end
                end
            end)
            task.wait()
        else
            task.wait(0.25)
        end
    end
end)

task.spawn(function()
    while true do
        if State.AutoLoopTeleport then
            for _, cf in ipairs(loopPoints) do
                if not State.AutoLoopTeleport then break end
                local hrp = getRootPart()
                if hrp then hrp.CFrame = cf end
                task.wait()
            end
            if not State.AutoLoopTeleport then
                local hrp = getRootPart()
                if hrp then
                    hrp.CFrame = CFrame.new(-568.6292114257812, 3.1723721027374268, 412.86492919921875)
                end
            end
            task.wait()
        else
            task.wait(0.3)
        end
    end
end)

-- Pet Shop, Evolve & Crystal Loops
task.spawn(function()
    while true do
        if State.AutoBuyPet and State.SelectedPet ~= "" then
            pcall(function()
                local petShopFolder = ReplicatedStorage:FindFirstChild("cPetShopFolder")
                local petShopRemote = ReplicatedStorage:FindFirstChild("cPetShopRemote")
                if petShopFolder and petShopRemote then
                    local pet = petShopFolder:FindFirstChild(State.SelectedPet)
                    if pet then petShopRemote:InvokeServer(pet) end
                end
            end)
            task.wait(0.5)
        else
            task.wait(0.3)
        end
    end
end)

task.spawn(function()
    while true do
        if State.AutoEvolve then
            pcall(function()
                local ownedPets = Player:FindFirstChild("ownedPets")
                local rEvents = ReplicatedStorage:FindFirstChild("rEvents")
                local petEvolveEvent = rEvents and rEvents:FindFirstChild("petEvolveEvent")
                if ownedPets and petEvolveEvent then
                    local pets = ownedPets:GetChildren()
                    if #pets > 0 then
                        local randomPet = pets[math.random(#pets)]
                        petEvolveEvent:FireServer("evolvePet", randomPet.Name)
                    end
                end
            end)
            task.wait(0.1)
        else
            task.wait(0.3)
        end
    end
end)

task.spawn(function()
    while true do
        if State.AutoBuyPetCrystal then
            pcall(function()
                local rEvents = ReplicatedStorage:FindFirstChild("rEvents")
                local remote = rEvents and rEvents:FindFirstChild("openCrystalRemote")
                if remote then remote:InvokeServer("openCrystal", "Jungle Crystal") end
            end)
            task.wait(0.1)
        else
            task.wait(0.3)
        end
    end
end)

task.spawn(function()
    while true do
        if State.AutoBuyTrail then
            pcall(function()
                local rEvents = ReplicatedStorage:FindFirstChild("rEvents")
                local remote = rEvents and rEvents:FindFirstChild("openCrystalRemote")
                if remote then remote:InvokeServer("openCrystal", "Inferno Crystal") end
            end)
            task.wait(0.1)
        else
            task.wait(0.3)
        end
    end
end)

-- =====================================================================
-- NOCLIP & FLY
-- =====================================================================
local noclipConnection = nil
local function toggleNoclip(state)
    State.NoclipEnabled = state
    if state then
        if noclipConnection then noclipConnection:Disconnect() end
        noclipConnection = RunService.Stepped:Connect(function()
            local char = getCharacter()
            if char then
                for _, part in ipairs(char:GetDescendants()) do
                    if part:IsA("BasePart") then part.CanCollide = false end
                end
            end
        end)
    else
        if noclipConnection then noclipConnection:Disconnect(); noclipConnection = nil end
        local char = getCharacter()
        if char then
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") then part.CanCollide = true end
            end
        end
    end
end

local flySpeed = 150
local flyMultiplier = 5
local flyConnection = nil

local function toggleFly(state)
    State.FlyEnabled = state
    if state then
        local playerScripts = Player:FindFirstChild("PlayerScripts")
        local playerModule = playerScripts and playerScripts:FindFirstChild("PlayerModule")
        if not playerModule then return end
        local controlModule = require(playerModule:WaitForChild("ControlModule"))
        local char = getCharacter()
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if not hrp then return end

        if hrp:FindFirstChild("BrN_VelocityHandler") then hrp.BrN_VelocityHandler:Destroy() end
        if hrp:FindFirstChild("BrN_GyroHandler") then hrp.BrN_GyroHandler:Destroy() end

        local bv = Instance.new("BodyVelocity")
        bv.Name = "BrN_VelocityHandler"
        bv.MaxForce = Vector3.new(9e9, 9e9, 9e9)
        bv.Velocity = Vector3.zero
        bv.Parent = hrp

        local bg = Instance.new("BodyGyro")
        bg.Name = "BrN_GyroHandler"
        bg.MaxTorque = Vector3.new(9e9, 9e9, 9e9)
        bg.P = 1000
        bg.D = 50
        bg.Parent = hrp

        local humanoid = char:FindFirstChildOfClass("Humanoid")
        if humanoid then humanoid.PlatformStand = true end

        flyConnection = RunService.RenderStepped:Connect(function()
            local curChar = getCharacter()
            local curHRP = curChar and curChar:FindFirstChild("HumanoidRootPart")
            if curChar and curHRP and curHRP:FindFirstChild("BrN_VelocityHandler") and curHRP:FindFirstChild("BrN_GyroHandler") and State.FlyEnabled then
                curHRP.BrN_GyroHandler.CFrame = Camera.CFrame
                local dir = controlModule:GetMoveVector()
                local actualSpeed = flySpeed * flyMultiplier
                local vel = Vector3.zero
                if dir.X ~= 0 then
                    vel += Camera.CFrame.RightVector * (dir.X * actualSpeed)
                end
                if dir.Z ~= 0 then
                    vel -= Camera.CFrame.LookVector * (dir.Z * actualSpeed)
                end
                if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
                    vel += Vector3.new(0, actualSpeed / 2, 0)
                end
                if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
                    vel -= Vector3.new(0, actualSpeed / 2, 0)
                end
                curHRP.BrN_VelocityHandler.Velocity = vel
            end
        end)
    else
        if flyConnection then flyConnection:Disconnect(); flyConnection = nil end
        local char = getCharacter()
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if hrp then
            if hrp:FindFirstChild("BrN_VelocityHandler") then hrp.BrN_VelocityHandler:Destroy() end
            if hrp:FindFirstChild("BrN_GyroHandler") then hrp.BrN_GyroHandler:Destroy() end
        end
        local humanoid = char and char:FindFirstChildOfClass("Humanoid")
        if humanoid then humanoid.PlatformStand = false end
    end
end

-- =====================================================================
-- RAYFIELD TABS & ELEMENTS
-- =====================================================================
local InfoTab = Window:CreateTab("Info", "info")
local MainTab = Window:CreateTab("Main", "zap")
local FarmTab = Window:CreateTab("Farm", "flame")
local PetsTab = Window:CreateTab("Pets", "paw-print")
local TeleportTab = Window:CreateTab("Teleports", "map-pin")
local MiscTab = Window:CreateTab("Misc", "settings")

-- INFO TAB
InfoTab:CreateSection("Hub Information")
InfoTab:CreateLabel("BrN Hub — Legends of Speed")
InfoTab:CreateButton({
    Name = "Unload BrN Hub",
    Callback = function()
        for k in pairs(State) do
            if type(State[k]) == "boolean" then State[k] = false end
        end
        toggleFly(false)
        toggleNoclip(false)
        Rayfield:Destroy()
    end
})

-- MAIN TAB
MainTab:CreateSection("General")
MainTab:CreateToggle({
    Name = "Collect All Chests",
    CurrentValue = false,
    Flag = "CollectAllChests",
    Callback = function(v) State.CollectAllChests = v end
})

MainTab:CreateToggle({
    Name = "Unlock All Gamepasses",
    CurrentValue = false,
    Flag = "UnlockAllPasses",
    Callback = function(v) State.UnlockAllPasses = v end
})

MainTab:CreateToggle({
    Name = "Magnet All Hoops",
    CurrentValue = false,
    Flag = "SuckHoops",
    Callback = function(v) State.SuckHoops = v end
})

MainTab:CreateSection("Pet XP Farm — Mode 1 (Single Orb)")
MainTab:CreateDropdown({
    Name = "Select Area",
    Options = areaOptions,
    CurrentOption = {"City"},
    MultipleOptions = false,
    Flag = "PetFarmArea",
    Callback = function(opt)
        PetFarmState.area = type(opt) == "table" and opt[1] or opt
    end
})

local function setExclusiveOrb(flagName, value)
    if value then
        State.PetFarmPurple = false
        State.PetFarmRed = false
        State.PetFarmBlue = false
        State.PetFarmOrange = false
        State.PetFarmYellow = false
    end
    State[flagName] = value
end

MainTab:CreateToggle({
    Name = "Farm Ethereal Orbs (Purple)",
    CurrentValue = false,
    Flag = "PetFarmPurple",
    Callback = function(v) setExclusiveOrb("PetFarmPurple", v) end
})

MainTab:CreateToggle({
    Name = "Farm Red Orbs",
    CurrentValue = false,
    Flag = "PetFarmRed",
    Callback = function(v) setExclusiveOrb("PetFarmRed", v) end
})

MainTab:CreateToggle({
    Name = "Farm Blue Orbs",
    CurrentValue = false,
    Flag = "PetFarmBlue",
    Callback = function(v) setExclusiveOrb("PetFarmBlue", v) end
})

MainTab:CreateToggle({
    Name = "Farm Orange Orbs",
    CurrentValue = false,
    Flag = "PetFarmOrange",
    Callback = function(v) setExclusiveOrb("PetFarmOrange", v) end
})

MainTab:CreateToggle({
    Name = "Farm Yellow Orbs (XP)",
    CurrentValue = false,
    Flag = "PetFarmYellow",
    Callback = function(v) setExclusiveOrb("PetFarmYellow", v) end
})

MainTab:CreateSection("Pet XP Farm — Mode 2 (Custom Multiplier)")
MainTab:CreateDropdown({
    Name = "Orb Type",
    Options = orbOptions,
    CurrentOption = {"Yellow Orb"},
    MultipleOptions = false,
    Flag = "PetFarmOrbType",
    Callback = function(opt)
        PetFarmState.orbType = type(opt) == "table" and opt[1] or opt
    end
})

MainTab:CreateSlider({
    Name = "Collect Multiplier",
    Range = {1, 100},
    Increment = 1,
    CurrentValue = 1,
    Flag = "PetFarmMultiplier",
    Callback = function(v) PetFarmState.multiplier = v end
})

MainTab:CreateToggle({
    Name = "Enable Pet Farm Mode 2",
    CurrentValue = false,
    Flag = "PetFarmMode2",
    Callback = function(v) State.PetFarmMode2 = v end
})

MainTab:CreateSection("Gem Mode (Per Area)")
MainTab:CreateToggle({
    Name = "Gems — City",
    CurrentValue = false,
    Flag = "Gem_City",
    Callback = function(v) State.Gem_City = v end
})

MainTab:CreateToggle({
    Name = "Gems — Snow City",
    CurrentValue = false,
    Flag = "Gem_SnowCity",
    Callback = function(v) State.Gem_SnowCity = v end
})

MainTab:CreateToggle({
    Name = "Gems — Magma City",
    CurrentValue = false,
    Flag = "Gem_MagmaCity",
    Callback = function(v) State.Gem_MagmaCity = v end
})

MainTab:CreateToggle({
    Name = "Gems — Legends Highway",
    CurrentValue = false,
    Flag = "Gem_LegendsHighway",
    Callback = function(v) State.Gem_LegendsHighway = v end
})

MainTab:CreateToggle({
    Name = "Gems — Speed Jungle",
    CurrentValue = false,
    Flag = "Gem_SpeedJungle",
    Callback = function(v) State.Gem_SpeedJungle = v end
})

MainTab:CreateSection("Races & Rebirths")
MainTab:CreateToggle({
    Name = "Auto Join Race",
    CurrentValue = false,
    Flag = "AutoRace",
    Callback = function(v) State.AutoRace = v end
})

MainTab:CreateToggle({
    Name = "Auto Win Race",
    CurrentValue = false,
    Flag = "AutoRaceWin",
    Callback = function(v) State.AutoRaceWin = v end
})

MainTab:CreateToggle({
    Name = "Auto Rebirth (Infinite)",
    CurrentValue = false,
    Flag = "AutoRebirth1",
    Callback = function(v) State.AutoRebirth1 = v end
})

MainTab:CreateSlider({
    Name = "Target Rebirths",
    Range = {0, 1000},
    Increment = 5,
    CurrentValue = 100,
    Flag = "TargetRebirths",
    Callback = function(v) State.TargetRebirths = v end
})

MainTab:CreateToggle({
    Name = "Auto Rebirth to Target",
    CurrentValue = false,
    Flag = "AutoRebirth2",
    Callback = function(v) State.AutoRebirth2 = v end
})

-- FARM TAB
FarmTab:CreateSection("Auto Speed & XP")
FarmTab:CreateToggle({
    Name = "Auto Farm XP (City)",
    CurrentValue = false,
    Flag = "AutoXP",
    Callback = function(v) State.AutoXP = v end
})

FarmTab:CreateToggle({
    Name = "Auto Speed — City",
    CurrentValue = false,
    Flag = "AutoSpeedCity",
    Callback = function(v) State.AutoSpeedCity = v end
})

FarmTab:CreateToggle({
    Name = "Auto Speed — Snow City",
    CurrentValue = false,
    Flag = "AutoSpeedSnow",
    Callback = function(v) State.AutoSpeedSnow = v end
})

FarmTab:CreateToggle({
    Name = "Auto Speed — Magma City",
    CurrentValue = false,
    Flag = "AutoSpeedMagma",
    Callback = function(v) State.AutoSpeedMagma = v end
})

FarmTab:CreateToggle({
    Name = "Auto Speed — Legends Highway",
    CurrentValue = false,
    Flag = "AutoSpeedHighway",
    Callback = function(v) State.AutoSpeedHighway = v end
})

FarmTab:CreateToggle({
    Name = "Auto Speed V2 (Quest Spam)",
    CurrentValue = false,
    Flag = "AutoSpeedV2",
    Callback = function(v) State.AutoSpeedV2 = v end
})

FarmTab:CreateToggle({
    Name = "Auto Loop Teleport Farm",
    CurrentValue = false,
    Flag = "AutoLoopTeleport",
    Callback = function(v) State.AutoLoopTeleport = v end
})

FarmTab:CreateSection("Auto Gems")
FarmTab:CreateToggle({
    Name = "Auto Gems — City",
    CurrentValue = false,
    Flag = "AutoGemCity",
    Callback = function(v) State.AutoGemCity = v end
})

FarmTab:CreateToggle({
    Name = "Auto Gems — Snow City",
    CurrentValue = false,
    Flag = "AutoGemSnow",
    Callback = function(v) State.AutoGemSnow = v end
})

FarmTab:CreateToggle({
    Name = "Auto Gems — Magma City",
    CurrentValue = false,
    Flag = "AutoGemMagma",
    Callback = function(v) State.AutoGemMagma = v end
})

FarmTab:CreateToggle({
    Name = "Auto Gems — Legends Highway",
    CurrentValue = false,
    Flag = "AutoGemHighway",
    Callback = function(v) State.AutoGemHighway = v end
})

-- PETS TAB
PetsTab:CreateSection("Pet Shop")
PetsTab:CreateDropdown({
    Name = "Select Pet",
    Options = petOptions,
    CurrentOption = {"Swift Samurai"},
    MultipleOptions = false,
    Flag = "SelectedPetDropdown",
    Callback = function(opt)
        State.SelectedPet = type(opt) == "table" and opt[1] or opt
    end
})

PetsTab:CreateButton({
    Name = "Buy Selected Pet Once",
    Callback = function()
        if State.SelectedPet == "" then return end
        pcall(function()
            local petShopFolder = ReplicatedStorage:FindFirstChild("cPetShopFolder")
            local petShopRemote = ReplicatedStorage:FindFirstChild("cPetShopRemote")
            if petShopFolder and petShopRemote then
                local pet = petShopFolder:FindFirstChild(State.SelectedPet)
                if pet then
                    petShopRemote:InvokeServer(pet)
                    notify("Pet Shop", "Purchased " .. State.SelectedPet .. "!", 2)
                end
            end
        end)
    end
})

PetsTab:CreateToggle({
    Name = "Auto Buy Selected Pet",
    CurrentValue = false,
    Flag = "AutoBuyPet",
    Callback = function(v) State.AutoBuyPet = v end
})

PetsTab:CreateSection("Evolution & Crystals")
PetsTab:CreateButton({
    Name = "Evolve Random Pet Once",
    Callback = function()
        pcall(function()
            local ownedPets = Player:FindFirstChild("ownedPets")
            local rEvents = ReplicatedStorage:FindFirstChild("rEvents")
            local petEvolveEvent = rEvents and rEvents:FindFirstChild("petEvolveEvent")
            if ownedPets and petEvolveEvent then
                local pets = ownedPets:GetChildren()
                if #pets > 0 then
                    local randomPet = pets[math.random(#pets)]
                    petEvolveEvent:FireServer("evolvePet", randomPet.Name)
                    notify("Evolution", "Evolved " .. randomPet.Name .. "!", 2)
                end
            end
        end)
    end
})

PetsTab:CreateToggle({
    Name = "Auto Evolve Pets",
    CurrentValue = false,
    Flag = "AutoEvolve",
    Callback = function(v) State.AutoEvolve = v end
})

PetsTab:CreateToggle({
    Name = "Auto Open Jungle Crystal (Pets)",
    CurrentValue = false,
    Flag = "AutoBuyPetCrystal",
    Callback = function(v) State.AutoBuyPetCrystal = v end
})

PetsTab:CreateToggle({
    Name = "Auto Open Inferno Crystal (Trails)",
    CurrentValue = false,
    Flag = "AutoBuyTrail",
    Callback = function(v) State.AutoBuyTrail = v end
})

-- TELEPORT TAB
TeleportTab:CreateSection("Quick Areas")
TeleportTab:CreateButton({
    Name = "City",
    Callback = function() teleportTo(Vector3.new(2002.0133056640625, 1.2624330520629883, 985.2265625), "City") end
})
TeleportTab:CreateButton({
    Name = "Snow City",
    Callback = function() teleportTo(Vector3.new(-9675.25, 59.63568115234375, 3783.50146484375), "Snow City") end
})
TeleportTab:CreateButton({
    Name = "Magma City",
    Callback = function() teleportTo(Vector3.new(-11052.4189453125, 217.59571838378906, 4898.76416015625), "Magma City") end
})
TeleportTab:CreateButton({
    Name = "Legends Highway",
    Callback = function() teleportTo(Vector3.new(-13095.255859375, 217.59567260742188, 5905.240234375), "Legends Highway") end
})
TeleportTab:CreateButton({
    Name = "Speed Jungle",
    Callback = function() teleportTo(Vector3.new(-15267.9, 399.0, 5575.7), "Speed Jungle") end
})

TeleportTab:CreateSection("Spawns & Caves")
TeleportTab:CreateButton({
    Name = "City Spawn",
    Callback = function() teleportTo(Vector3.new(-568.6292114257812, 3.1723721027374268, 412.86492919921875), "City Spawn") end
})
TeleportTab:CreateButton({
    Name = "Mystery Cave",
    Callback = function() teleportTo(Vector3.new(-9683.048828125, 58.352359771728516, 3136.626953125), "Mystery Cave") end
})
TeleportTab:CreateButton({
    Name = "Snow City Spawn",
    Callback = function() teleportTo(Vector3.new(-866.3868408203125, 3.222372055053711, 2165.70654296875), "Snow City Spawn") end
})
TeleportTab:CreateButton({
    Name = "Inferno Cave",
    Callback = function() teleportTo(Vector3.new(-11041.357421875, 58.352359771728516, 4111.8251953125), "Inferno Cave") end
})
TeleportTab:CreateButton({
    Name = "Magma City Spawn",
    Callback = function() teleportTo(Vector3.new(1616.8270263671875, 3.2723801136016846, 4330.65234375), "Magma City Spawn") end
})
TeleportTab:CreateButton({
    Name = "Sailor Route",
    Callback = function() teleportTo(Vector3.new(-1618.4071044921875, 8.759234428405762, 4892.44091796875), "Sailor Route") end
})
TeleportTab:CreateButton({
    Name = "Electro Cave",
    Callback = function() teleportTo(Vector3.new(-13107.9892578125, 58.352359771728516, 4099.099609375), "Electro Cave") end
})
TeleportTab:CreateButton({
    Name = "Legends Highway Spawn",
    Callback = function() teleportTo(Vector3.new(3673.601318359375, 70.75231170654297, 5588.7958984375), "Legends Highway Spawn") end
})
TeleportTab:CreateButton({
    Name = "Jungle Cave",
    Callback = function() teleportTo(Vector3.new(-15266.7880859375, 239.7072296142578, 3769.77490234375), "Jungle Cave") end
})

-- MISC TAB
MiscTab:CreateSection("Movement & Utility")
MiscTab:CreateToggle({
    Name = "Noclip",
    CurrentValue = false,
    Flag = "NoclipToggle",
    Callback = function(v) toggleNoclip(v) end
})

MiscTab:CreateSlider({
    Name = "Fly Speed Multiplier",
    Range = {1, 20},
    Increment = 1,
    CurrentValue = 5,
    Flag = "FlyMultiplier",
    Callback = function(v) flyMultiplier = v end
})

MiscTab:CreateToggle({
    Name = "Fly",
    CurrentValue = false,
    Flag = "FlyToggle",
    Callback = function(v) toggleFly(v) end
})

MiscTab:CreateSection("Visuals")
MiscTab:CreateToggle({
    Name = "No Fog",
    CurrentValue = false,
    Flag = "NoFogToggle",
    Callback = function(v)
        State.NoFog = v
        Lighting.FogStart = v and 100000 or 0
        Lighting.FogEnd = v and 200000 or 100000
    end
})

MiscTab:CreateToggle({
    Name = "Night Vision",
    CurrentValue = false,
    Flag = "NightVisionToggle",
    Callback = function(v)
        State.NightVision = v
        if v then
            Lighting.Brightness = 2
            Lighting.Ambient = Color3.new(0.4, 0.6, 0.4)
            Lighting.ColorShift_Top = Color3.new(0.3, 0.5, 0.3)
        else
            Lighting.Brightness = 1
            Lighting.Ambient = Color3.new(0, 0, 0)
            Lighting.ColorShift_Top = Color3.new(0, 0, 0)
        end
    end
})

notify("BrN Hub", "Loaded successfully!", 4)
