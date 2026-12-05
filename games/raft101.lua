-- BrN Hub — 101 Days on a Raft
local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Window = Rayfield:CreateWindow({
    Name = "BrN Hub",
    Icon = 0,
    LoadingTitle = "BrN Hub",
    LoadingSubtitle = "101 Days on a Raft",
    Theme = "Default",
    DisableRayfieldPrompts = false,
    DisableBuildWarnings = false,
    ConfigurationSaving = {
        Enabled = true,
        FolderName = "BrNHub_101DaysOnARaft",
        FileName = "Config"
    }
})

local get = cloneref or function(x) return x end
local Players = get(game:GetService("Players"))
local LocalPlayer = Players.LocalPlayer
local ReplicatedStorage = get(game:GetService("ReplicatedStorage"))
local Lighting = get(game:GetService("Lighting"))
local RunService = get(game:GetService("RunService"))
local Workspace = get(game:GetService("Workspace"))
local VirtualUser = get(game:GetService("VirtualUser"))
local Camera = Workspace.CurrentCamera

local function notify(title, content, duration)
    Rayfield:Notify({
        Title = title or "BrN Hub",
        Content = content,
        Duration = duration or 3,
        Image = 0
    })
end

-- =====================================================================
-- GAME REFERENCES
-- =====================================================================
local carryablesFolder = Workspace:FindFirstChild("_Carryables")
if not carryablesFolder then
    notify("Error", "Please load into the game before executing!", 5)
    return
end

local AxeHit = ReplicatedStorage:WaitForChild("AxeHit")
local ClaimLootEvent = ReplicatedStorage:WaitForChild("ClaimLootEvent")
local debrisFolder = Workspace:FindFirstChild("_Debris")
local npcsFolder = debrisFolder and debrisFolder:FindFirstChild("NPCs")
local islandsFolder = debrisFolder and debrisFolder:FindFirstChild("Islands")
local cratesFolder = Workspace:FindFirstChild("_Crates")

local GameplayEvents = ReplicatedStorage:FindFirstChild("Events") and ReplicatedStorage.Events:FindFirstChild("Gameplay")
local PickUpEvent = GameplayEvents and GameplayEvents:FindFirstChild("PickUpCarryable")
local DropEvent = GameplayEvents and GameplayEvents:FindFirstChild("DropCarryable")

-- =====================================================================
-- STATE
-- =====================================================================
local State = {
    SpeedEnabled = false,
    SpeedValue = 35,
    FlightEnabled = false,
    FlightSpeed = 2,
    InvincibleEnabled = false,
    InvincibleHeight = 1,
    AutoPickup = false,
    AutoCrate = false,
    AttackAura = false,
    AttackRange = 400,
    LumberAura = false,
    LumberRange = 400,
    ItemESP = false,
    NPCESP = false,
    NightVision = false,
    IslandMonitor = false,
    AntiAFK = true
}

local hitCounter = 0
local latestIsland = nil

-- =====================================================================
-- HELPERS
-- =====================================================================
local function getCharacter()
    return LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
end

local function getRootPart()
    local char = getCharacter()
    return char and char:FindFirstChild("HumanoidRootPart")
end

local function getCampfirePosition()
    local raft = Workspace:FindFirstChild("_Raft")
    if not raft then return nil end
    local campfire = raft:FindFirstChild("Campfire")
    if not campfire then return nil end
    if campfire:IsA("BasePart") then
        return campfire.Position
    elseif campfire:IsA("Model") then
        if campfire.PrimaryPart then return campfire.PrimaryPart.Position end
        for _, part in ipairs(campfire:GetDescendants()) do
            if part:IsA("BasePart") then return part.Position end
        end
    end
    return nil
end

local function teleportToPosition(pos)
    local hrp = getRootPart()
    if hrp and pos then
        hrp.CFrame = CFrame.new(pos)
        return true
    end
    return false
end

local function teleportToInstance(inst, yOffset)
    if not inst then return end
    yOffset = yOffset or 3
    local hrp = getRootPart()
    if not hrp then return end
    if inst:IsA("Model") then
        hrp.CFrame = inst:GetPivot() * CFrame.new(0, yOffset, 0)
    elseif inst:IsA("BasePart") then
        hrp.CFrame = inst.CFrame * CFrame.new(0, yOffset, 0)
    end
end

local function equipAnyTool()
    pcall(function()
        local char = LocalPlayer.Character
        local backpack = LocalPlayer:FindFirstChild("Backpack")
        if char and backpack then
            local tool = backpack:FindFirstChildOfClass("Tool")
            local humanoid = char:FindFirstChildOfClass("Humanoid")
            if tool and humanoid then
                humanoid:EquipTool(tool)
            end
        end
    end)
end

LocalPlayer.Idled:Connect(function()
    if State.AntiAFK then
        VirtualUser:Button2Down(Vector2.new(0, 0), Workspace.CurrentCamera.CFrame)
        task.wait(1)
        VirtualUser:Button2Up(Vector2.new(0, 0), Workspace.CurrentCamera.CFrame)
    end
end)

-- =====================================================================
-- ESP SYSTEM
-- =====================================================================
local espHighlights = { Items = {}, NPCs = {} }

local function createESP(obj, color, name)
    if not obj or not obj:IsA("PVInstance") then return nil, nil end

    local highlight = Instance.new("Highlight")
    highlight.Name = "BrN_Highlight"
    highlight.FillColor = color
    highlight.OutlineColor = color
    highlight.FillTransparency = 0.5
    highlight.OutlineTransparency = 0.2
    highlight.Adornee = obj
    highlight.Parent = obj

    local billboard = Instance.new("BillboardGui")
    billboard.Name = "BrN_ESP_Name"
    billboard.Adornee = obj
    billboard.Size = UDim2.new(0, 110, 0, 22)
    billboard.StudsOffset = Vector3.new(0, 2, 0)
    billboard.AlwaysOnTop = true
    billboard.Parent = obj

    local textLabel = Instance.new("TextLabel")
    textLabel.Size = UDim2.new(1, 0, 1, 0)
    textLabel.BackgroundTransparency = 1
    textLabel.Text = name
    textLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
    textLabel.TextStrokeTransparency = 0.4
    textLabel.Font = Enum.Font.GothamBold
    textLabel.TextSize = 12
    textLabel.TextScaled = true
    textLabel.Parent = billboard

    return highlight, billboard
end

local function clearESPGroup(groupKey)
    for _, data in ipairs(espHighlights[groupKey]) do
        if data.highlight and data.highlight.Parent then data.highlight:Destroy() end
        if data.billboard and data.billboard.Parent then data.billboard:Destroy() end
    end
    espHighlights[groupKey] = {}
end

local function refreshItemESP()
    if not State.ItemESP then return end
    clearESPGroup("Items")
    for _, obj in ipairs(carryablesFolder:GetChildren()) do
        local h, b = createESP(obj, Color3.fromRGB(0, 255, 100), obj.Name)
        if h then table.insert(espHighlights.Items, { highlight = h, billboard = b }) end
    end
end

local function refreshNPCESP()
    if not State.NPCESP or not npcsFolder then return end
    clearESPGroup("NPCs")
    for _, obj in ipairs(npcsFolder:GetChildren()) do
        local animalType = obj:GetAttribute("AnimalType")
        local displayName = animalType or obj.Name or "Unknown Creature"
        local h, b = createESP(obj, Color3.fromRGB(255, 60, 60), displayName)
        if h then table.insert(espHighlights.NPCs, { highlight = h, billboard = b }) end
    end
end

carryablesFolder.ChildAdded:Connect(function() if State.ItemESP then refreshItemESP() end end)
carryablesFolder.ChildRemoved:Connect(function() if State.ItemESP then refreshItemESP() end end)
if npcsFolder then
    npcsFolder.ChildAdded:Connect(function() if State.NPCESP then refreshNPCESP() end end)
    npcsFolder.ChildRemoved:Connect(function() if State.NPCESP then refreshNPCESP() end end)
end

task.spawn(function()
    while true do
        if State.ItemESP then refreshItemESP() end
        if State.NPCESP then refreshNPCESP() end
        task.wait(1)
    end
end)

-- =====================================================================
-- MOVEMENT & INVINCIBILITY (HOVER)
-- =====================================================================
task.spawn(function()
    while true do
        if State.SpeedEnabled then
            local char = LocalPlayer.Character
            local humanoid = char and char:FindFirstChildOfClass("Humanoid")
            if humanoid then humanoid.WalkSpeed = State.SpeedValue end
            task.wait(0.2)
        else
            task.wait(0.3)
        end
    end
end)

local flightConnection = nil
local function stopFlight()
    if flightConnection then flightConnection:Disconnect(); flightConnection = nil end
    local char = LocalPlayer.Character
    if char then
        local humanoid = char:FindFirstChildOfClass("Humanoid")
        local head = char:FindFirstChild("Head")
        if humanoid then humanoid.PlatformStand = false end
        if head then head.Anchored = false end
    end
end

local function startFlight()
    if flightConnection then flightConnection:Disconnect(); flightConnection = nil end
    local char = LocalPlayer.Character
    if not char then return end
    local humanoid = char:FindFirstChildOfClass("Humanoid")
    local head = char:FindFirstChild("Head")
    if not humanoid or not head then return end

    humanoid.PlatformStand = true
    head.Anchored = true

    flightConnection = RunService.Heartbeat:Connect(function(deltaTime)
        if not State.FlightEnabled or not LocalPlayer.Character then
            stopFlight()
            return
        end
        local c = LocalPlayer.Character
        local hum = c and c:FindFirstChildOfClass("Humanoid")
        local hd = c and c:FindFirstChild("Head")
        if not hum or not hd then
            stopFlight()
            return
        end

        local moveDir = hum.MoveDirection * (State.FlightSpeed * deltaTime * 50)
        local headCF = hd.CFrame
        local camCF = Camera.CFrame
        local camOffset = headCF:ToObjectSpace(camCF).Position
        local adjustedCamCF = camCF * CFrame.new(-camOffset.X, -camOffset.Y, -camOffset.Z + 1)
        local camPos = adjustedCamCF.Position
        local headPos = headCF.Position
        local objSpaceVelocity = CFrame.new(camPos, Vector3.new(headPos.X, camPos.Y, headPos.Z)):VectorToObjectSpace(moveDir)
        hd.CFrame = CFrame.new(headPos) * (adjustedCamCF - camPos) * CFrame.new(objSpaceVelocity)
    end)
end

local anchorY = 0
local function recalcAnchor()
    if not State.InvincibleEnabled then return end
    local hrp = getRootPart()
    if not hrp then return end
    local raycastResult = Workspace:Raycast(hrp.Position + Vector3.new(0, 5, 0), Vector3.new(0, -100, 0))
    anchorY = (raycastResult and raycastResult.Position.Y or hrp.Position.Y) + State.InvincibleHeight
end

task.spawn(function()
    while true do
        if State.InvincibleEnabled then
            local char = LocalPlayer.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            if hum then hum.PlatformStand = true end
            if hrp then
                hrp.CFrame = CFrame.new(hrp.Position.X, anchorY, hrp.Position.Z) * CFrame.Angles(0, math.atan2(hrp.CFrame.LookVector.X, hrp.CFrame.LookVector.Z), 0)
                hrp.AssemblyLinearVelocity = Vector3.new(hrp.AssemblyLinearVelocity.X, 0, hrp.AssemblyLinearVelocity.Z)
            end
            task.wait(0.03)
        else
            task.wait(0.25)
        end
    end
end)

-- =====================================================================
-- AUTO PICKUP & AUTO CRATE
-- =====================================================================
local tpDelay, maxPickWaitTime, maxTeleWaitTime, campfireIgnoreDistance = 0.1, 0.5, 0.3, 10

task.spawn(function()
    while true do
        if State.AutoPickup then
            if not PickUpEvent or not DropEvent then
                State.AutoPickup = false
                notify("Error", "Pickup/Drop RemoteEvents not found!", 3)
            else
                local items = carryablesFolder:GetChildren()
                local raft = Workspace:FindFirstChild("_Raft")
                local campfirePos = getCampfirePosition()
                local hrp = getRootPart()

                if #items > 0 and raft and hrp and campfirePos then
                    local targetItem = nil
                    for _, item in ipairs(items) do
                        if not State.AutoPickup then break end
                        if item:IsA("Model") or (item:IsA("BasePart") and item:IsDescendantOf(Workspace)) then
                            local itemPos = item:GetPivot().Position
                            local distToCampfire = (Vector3.new(itemPos.X, 0, itemPos.Z) - Vector3.new(campfirePos.X, 0, campfirePos.Z)).Magnitude
                            if distToCampfire >= campfireIgnoreDistance then
                                targetItem = item
                                break
                            end
                        end
                    end

                    if targetItem and State.AutoPickup then
                        teleportToInstance(targetItem)
                        task.wait(tpDelay)
                        if State.AutoPickup then
                            pcall(function() PickUpEvent:FireServer(targetItem) end)
                            local pickSuccess = false
                            local waitStart = tick()
                            while tick() - waitStart < maxPickWaitTime do
                                if not State.AutoPickup then break end
                                if not targetItem:IsDescendantOf(Workspace) then
                                    pickSuccess = true
                                    break
                                end
                                task.wait(0.02)
                            end

                            if pickSuccess and State.AutoPickup then
                                task.wait(tpDelay)
                                teleportToInstance(raft)
                                local teleSuccess = false
                                local teleStart = tick()
                                local raftPos = raft:GetPivot().Position
                                while tick() - teleStart < maxTeleWaitTime do
                                    if not State.AutoPickup then break end
                                    local curPos = hrp.Position
                                    local dist = (Vector3.new(curPos.X, 0, curPos.Z) - Vector3.new(raftPos.X, 0, raftPos.Z)).Magnitude
                                    if dist <= 2 then
                                        teleSuccess = true
                                        break
                                    end
                                    task.wait(0.02)
                                end

                                if teleSuccess and State.AutoPickup then
                                    task.wait(tpDelay)
                                    pcall(function() DropEvent:FireServer() end)
                                    task.wait(tpDelay * 2)
                                end
                            end
                        end
                    else
                        task.wait(0.4)
                    end
                else
                    task.wait(0.4)
                end
            end
        else
            task.wait(0.3)
        end
    end
end)

local function openCrate(crate)
    if not crate or not crate.Parent then return false end
    local promptPart = crate:FindFirstChild("PromptPart")
    if not promptPart then return false end

    local openCratePrompt = promptPart:FindFirstChild("OpenCrate")
    if not openCratePrompt or not openCratePrompt:IsA("ProximityPrompt") then
        for _, child in ipairs(promptPart:GetChildren()) do
            if child:IsA("ProximityPrompt") then
                openCratePrompt = child
                break
            end
        end
    end
    if not openCratePrompt then return false end

    local originalHoldDuration = openCratePrompt.HoldDuration
    openCratePrompt.HoldDuration = 0
    teleportToInstance(crate, 3)
    task.wait(0.2)
    openCratePrompt:InputHoldBegin()
    task.wait(0.1)
    openCratePrompt:InputHoldEnd()
    openCratePrompt.HoldDuration = originalHoldDuration
    return true
end

task.spawn(function()
    while true do
        if State.AutoCrate then
            if not cratesFolder then
                State.AutoCrate = false
                notify("Error", "Crates folder not found!", 3)
            else
                local crates = cratesFolder:GetChildren()
                if #crates > 0 then
                    for _, crate in ipairs(crates) do
                        if not State.AutoCrate then break end
                        if openCrate(crate) then
                            notify("Auto Crate", "Opened: " .. crate.Name, 1.5)
                            task.wait(0.5)
                            pcall(function() ClaimLootEvent:InvokeServer(crate) end)
                            task.wait(1)
                        else
                            task.wait(0.4)
                        end
                    end
                else
                    task.wait(0.8)
                end
            end
        else
            task.wait(0.3)
        end
    end
end)

-- =====================================================================
-- COMBAT & LUMBER AURAS
-- =====================================================================
local function getTargetType(model)
    if model:GetAttribute("NPCHealth") ~= nil then
        return "npc_attribute"
    elseif model:FindFirstChildOfClass("Humanoid") and not Players:GetPlayerFromCharacter(model) then
        return "npc_humanoid"
    end
    if npcsFolder and model:IsDescendantOf(npcsFolder) then
        return "npc_humanoid"
    end
    return nil
end

task.spawn(function()
    while true do
        if State.AttackAura then
            local char = LocalPlayer.Character
            if char and not char:FindFirstChildOfClass("Tool") then
                equipAnyTool()
            end
            task.wait(0.1)
            local hrp = getRootPart()
            if State.AttackAura and hrp then
                local myPos = hrp.Position
                local hitList = {}
                for _, obj in ipairs(Workspace:GetDescendants()) do
                    if not State.AttackAura then break end
                    if obj:IsA("Model") then
                        local root = obj:FindFirstChild("HumanoidRootPart") or obj.PrimaryPart
                        if root and (root.Position - myPos).Magnitude <= State.AttackRange then
                            local targetType = getTargetType(obj)
                            if targetType and not hitList[obj] then
                                hitList[obj] = true
                                hitCounter += 1
                                pcall(function() AxeHit:FireServer(obj, targetType, hitCounter) end)
                            end
                        end
                    end
                end
            end
        else
            task.wait(0.25)
        end
    end
end)

task.spawn(function()
    while true do
        if State.LumberAura then
            local char = LocalPlayer.Character
            if char and not char:FindFirstChildOfClass("Tool") then
                equipAnyTool()
            end
            task.wait(0.1)
            local hrp = getRootPart()
            if State.LumberAura and hrp then
                local myPos = hrp.Position
                local hitTrees = {}
                for _, obj in ipairs(Workspace:GetDescendants()) do
                    if not State.LumberAura then break end
                    if obj:IsA("Model") and obj:GetAttribute("TreeHealth") ~= nil then
                        local root = obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart")
                        if root and (root.Position - myPos).Magnitude <= State.LumberRange and not hitTrees[obj] then
                            hitTrees[obj] = true
                            hitCounter += 1
                            pcall(function() AxeHit:FireServer(obj, "tree", hitCounter) end)
                        end
                    end
                end
            end
        else
            task.wait(0.25)
        end
    end
end)

-- =====================================================================
-- RAYFIELD TABS & UI ELEMENTS
-- =====================================================================
local InfoTab = Window:CreateTab("Info", "info")
local PlayerTab = Window:CreateTab("Player", "user")
local SurvivalTab = Window:CreateTab("Survival", "flame")
local CombatTab = Window:CreateTab("Combat", "sword")
local ESPTab = Window:CreateTab("ESP", "eye")
local WorldTab = Window:CreateTab("World", "globe")

-- INFO TAB
InfoTab:CreateSection("Hub Information")
InfoTab:CreateLabel("BrN Hub — 101 Days on a Raft")
InfoTab:CreateButton({
    Name = "Unload BrN Hub",
    Callback = function()
        for k in pairs(State) do
            if type(State[k]) == "boolean" then State[k] = false end
        end
        stopFlight()
        clearESPGroup("Items")
        clearESPGroup("NPCs")
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then
            hum.WalkSpeed = 16
            hum.PlatformStand = false
        end
        Rayfield:Destroy()
    end
})

-- PLAYER TAB
PlayerTab:CreateSection("Movement")
PlayerTab:CreateToggle({
    Name = "WalkSpeed",
    CurrentValue = false,
    Flag = "SpeedToggle",
    Callback = function(v)
        State.SpeedEnabled = v
        if not v then
            local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
            if hum then hum.WalkSpeed = 16 end
        end
    end
})

PlayerTab:CreateSlider({
    Name = "WalkSpeed Value",
    Range = {20, 100},
    Increment = 1,
    CurrentValue = 35,
    Flag = "SpeedValue",
    Callback = function(v) State.SpeedValue = v end
})

PlayerTab:CreateToggle({
    Name = "Flight",
    CurrentValue = false,
    Flag = "FlightToggle",
    Callback = function(v)
        State.FlightEnabled = v
        if v then startFlight() else stopFlight() end
    end
})

PlayerTab:CreateSlider({
    Name = "Flight Speed",
    Range = {1, 5},
    Increment = 1,
    CurrentValue = 2,
    Flag = "FlightSpeed",
    Callback = function(v) State.FlightSpeed = v end
})

PlayerTab:CreateSection("God Mode & Teleport")
PlayerTab:CreateToggle({
    Name = "God Mode (Hover)",
    CurrentValue = false,
    Flag = "InvincibleToggle",
    Callback = function(v)
        State.InvincibleEnabled = v
        if v then
            recalcAnchor()
        else
            local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
            if hum then hum.PlatformStand = false end
        end
    end
})

PlayerTab:CreateSlider({
    Name = "Hover Height",
    Range = {1, 3},
    Increment = 1,
    CurrentValue = 1,
    Flag = "InvincibleHeight",
    Callback = function(v)
        State.InvincibleHeight = v
        recalcAnchor()
    end
})

PlayerTab:CreateButton({
    Name = "Teleport to Campfire",
    Callback = function()
        local firePos = getCampfirePosition()
        if firePos and teleportToPosition(firePos) then
            notify("Teleport", "Teleported to the Campfire!", 2)
        else
            notify("Teleport", "Campfire not found!", 2)
        end
    end
})

-- SURVIVAL TAB
SurvivalTab:CreateSection("Automation & Gathering")
SurvivalTab:CreateToggle({
    Name = "Auto Collect Items to Raft",
    CurrentValue = false,
    Flag = "AutoPickup",
    Callback = function(v)
        State.AutoPickup = v
        notify("Auto Pickup", v and "Started collecting items to raft" or "Stopped auto pickup", 2)
    end
})

SurvivalTab:CreateToggle({
    Name = "Auto Open & Claim Crates",
    CurrentValue = false,
    Flag = "AutoCrate",
    Callback = function(v)
        State.AutoCrate = v
        notify("Auto Crate", v and "Started opening crates" or "Stopped auto crate", 2)
    end
})

SurvivalTab:CreateButton({
    Name = "Collect All Island Seashells",
    Callback = function()
        if not islandsFolder then
            notify("Error", "Islands folder not found!", 3)
            return
        end
        local total = 0
        for _, island in ipairs(islandsFolder:GetChildren()) do
            if island:IsA("Model") then
                local objects = island:FindFirstChild("Objects")
                local seashells = objects and objects:FindFirstChild("Seashells")
                if seashells then
                    for _, shell in ipairs(seashells:GetChildren()) do
                        local part = shell:IsA("BasePart") and shell or (shell:IsA("Model") and (shell:FindFirstChild("Base") or shell:FindFirstChildWhichIsA("BasePart")))
                        local cd = part and part:FindFirstChildOfClass("ClickDetector")
                        if cd then
                            fireclickdetector(cd)
                            total += 1
                        end
                    end
                end
            end
        end
        if total == 0 then
            notify("Seashells", "No seashells available right now.", 2)
        else
            notify("Seashells", "Collected " .. total .. " seashells!", 2)
        end
    end
})

-- COMBAT TAB
CombatTab:CreateSection("Kill Aura & Lumber Aura")
CombatTab:CreateToggle({
    Name = "Creature Kill Aura",
    CurrentValue = false,
    Flag = "AttackAura",
    Callback = function(v)
        State.AttackAura = v
        notify("Kill Aura", v and "Creature Kill Aura enabled!" or "Creature Kill Aura disabled!", 2)
    end
})

CombatTab:CreateSlider({
    Name = "Kill Aura Range",
    Range = {50, 2000},
    Increment = 25,
    CurrentValue = 400,
    Flag = "AttackRange",
    Callback = function(v) State.AttackRange = v end
})

CombatTab:CreateToggle({
    Name = "Tree Chop Aura",
    CurrentValue = false,
    Flag = "LumberAura",
    Callback = function(v)
        State.LumberAura = v
        notify("Chop Aura", v and "Tree Chop Aura enabled!" or "Tree Chop Aura disabled!", 2)
    end
})

CombatTab:CreateSlider({
    Name = "Chop Aura Range",
    Range = {50, 2000},
    Increment = 25,
    CurrentValue = 400,
    Flag = "LumberRange",
    Callback = function(v) State.LumberRange = v end
})

-- ESP TAB
ESPTab:CreateSection("Highlights & Labels")
ESPTab:CreateToggle({
    Name = "Item ESP",
    CurrentValue = false,
    Flag = "ItemESP",
    Callback = function(v)
        State.ItemESP = v
        if v then refreshItemESP() else clearESPGroup("Items") end
    end
})

ESPTab:CreateToggle({
    Name = "Creature / NPC ESP",
    CurrentValue = false,
    Flag = "NPCESP",
    Callback = function(v)
        State.NPCESP = v
        if v then refreshNPCESP() else clearESPGroup("NPCs") end
    end
})

-- WORLD TAB
WorldTab:CreateSection("Islands")
local islandMonitorConnection = nil
WorldTab:CreateToggle({
    Name = "New Island Notifier",
    CurrentValue = false,
    Flag = "IslandMonitor",
    Callback = function(v)
        State.IslandMonitor = v
        if v then
            if not islandsFolder then
                notify("Error", "Islands folder not found!", 3)
                return
            end
            if islandMonitorConnection then islandMonitorConnection:Disconnect() end
            islandMonitorConnection = islandsFolder.ChildAdded:Connect(function(newIsland)
                latestIsland = newIsland
                notify("New Island Spawned!", "Discovered: " .. newIsland.Name, 3)
            end)
            notify("Island Monitor", "Monitoring for new islands...", 2)
        else
            if islandMonitorConnection then islandMonitorConnection:Disconnect(); islandMonitorConnection = nil end
            notify("Island Monitor", "Disabled", 2)
        end
    end
})

WorldTab:CreateButton({
    Name = "Teleport to Latest Island",
    Callback = function()
        if not State.IslandMonitor then
            notify("Teleport", "Enable New Island Notifier first!", 2)
            return
        end
        if not latestIsland or not latestIsland.Parent then
            notify("Teleport", "No new island discovered yet!", 2)
            return
        end
        teleportToInstance(latestIsland, 5)
        notify("Teleport", "Teleported to " .. latestIsland.Name .. "!", 2)
    end
})

WorldTab:CreateSection("Visuals & Performance")
local origBrightness, origAmbient, origOutdoorAmbient, origFogEnd = Lighting.Brightness, Lighting.Ambient, Lighting.OutdoorAmbient, Lighting.FogEnd
local origAtmoDensity = Lighting:FindFirstChild("Atmosphere") and Lighting.Atmosphere.Density or nil

WorldTab:CreateToggle({
    Name = "Night Vision",
    CurrentValue = false,
    Flag = "NightVision",
    Callback = function(v)
        State.NightVision = v
        if v then
            origBrightness, origAmbient, origOutdoorAmbient, origFogEnd = Lighting.Brightness, Lighting.Ambient, Lighting.OutdoorAmbient, Lighting.FogEnd
            if Lighting:FindFirstChild("Atmosphere") then origAtmoDensity = Lighting.Atmosphere.Density end
            Lighting.Brightness = 3
            Lighting.Ambient = Color3.new(1, 1, 1)
            Lighting.OutdoorAmbient = Color3.new(1, 1, 1)
            Lighting.FogEnd = 100000
            if Lighting:FindFirstChild("Atmosphere") then Lighting.Atmosphere.Density = 0 end
        else
            Lighting.Brightness, Lighting.Ambient, Lighting.OutdoorAmbient, Lighting.FogEnd = origBrightness, origAmbient, origOutdoorAmbient, origFogEnd
            if Lighting:FindFirstChild("Atmosphere") and origAtmoDensity then Lighting.Atmosphere.Density = origAtmoDensity end
        end
    end
})

WorldTab:CreateButton({
    Name = "Remove Fog & Sky",
    Callback = function()
        if Lighting:FindFirstChild("Atmosphere") then Lighting.Atmosphere:Destroy() end
        if Lighting:FindFirstChild("Sky") then Lighting.Sky:Destroy() end
        notify("Visuals", "Atmosphere and Sky removed!", 2)
    end
})

WorldTab:CreateButton({
    Name = "FPS Boost",
    Callback = function()
        settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
        Lighting.FogEnd = 9e9
        for _, v in ipairs(Workspace:GetDescendants()) do
            if v:IsA("Part") or v:IsA("MeshPart") then
                v.Material = Enum.Material.SmoothPlastic
                v.Reflectance = 0
            elseif v:IsA("Decal") or v:IsA("Texture") then
                v.Transparency = 1
            elseif v:IsA("ParticleEmitter") or v:IsA("Trail") then
                v.Enabled = false
            end
        end
        notify("Performance", "Applied lowest graphics settings!", 2)
    end
})

notify("BrN Hub", "Loaded successfully!", 4)
