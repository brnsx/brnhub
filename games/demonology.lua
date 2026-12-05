-- BrN Hub — Demonology
local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Window = Rayfield:CreateWindow({
    Name = "BrN Hub",
    Icon = 0,
    LoadingTitle = "BrN Hub",
    LoadingSubtitle = "Demonology",
    Theme = "Default",
    DisableRayfieldPrompts = false,
    DisableBuildWarnings = false,
    ConfigurationSaving = {
        Enabled = true,
        FolderName = "BrNHub_Demonology",
        FileName = "Config"
    }
})

local get = cloneref or function(x) return x end
local Players = get(game:GetService("Players"))
local ReplicatedStorage = get(game:GetService("ReplicatedStorage"))
local Workspace = get(game:GetService("Workspace"))
local Lighting = get(game:GetService("Lighting"))
local RunService = get(game:GetService("RunService"))
local Debris = get(game:GetService("Debris"))
local LocalPlayer = Players.LocalPlayer

local function notify(title, content, duration)
    Rayfield:Notify({
        Title = title or "BrN Hub",
        Content = content,
        Duration = duration or 4,
        Image = 0
    })
end

local State = {
    SeeGhost = false,
    GhostPrints = false,
    SayInChat = false,
    SayInChat2 = false,
    GhostApproach = false,
    GhostApproachDist = 15,
    HuntWarning = false,
    ChatNotify = false,
    GhostRoomTemp = false,
    DoorNoclip = false,
    MaxBrightness = false,
    SpamDoors = false,
    SpamLights = false,
    VanishItems = false
}

local Connections = {
    PrintsAdded = nil,
    HuntChanged = nil,
    RoomTempChanged = nil,
    PlayerChatted = {}
}

local lightingBackup = {
    Brightness = Lighting.Brightness,
    ClockTime = Lighting.ClockTime,
    GlobalShadows = Lighting.GlobalShadows,
    OutdoorAmbient = Lighting.OutdoorAmbient
}

-- =====================================================================
-- 1. GHOST & EVIDENCE FUNCTIONS
-- =====================================================================
local function setGhostVisible(state)
    State.SeeGhost = state
    if state then
        task.spawn(function()
            while State.SeeGhost do
                pcall(function()
                    local ghost = Workspace:FindFirstChild("Ghost")
                    if not ghost then return end
                    if ghost:GetAttribute("VisualModel") == "Biter" and LocalPlayer:GetAttribute("TrypophobiaSafe") == true then
                        local hrp = ghost:FindFirstChild("HumanoidRootPart")
                        local cat = hrp and hrp:FindFirstChild("Cat")
                        local img = cat and cat:FindFirstChild("ImageLabel")
                        if img then img.ImageTransparency = 0.25 end
                    else
                        local transparency = ghost:GetAttribute("Transparency") or 0.25
                        if transparency > 0.25 then transparency = 0.25 end
                        local visParts = ghost:FindFirstChild("VisibleParts")
                        if visParts then
                            for _, d in ipairs(visParts:GetDescendants()) do
                                if d:IsA("BasePart") then
                                    d.Transparency = transparency
                                elseif d:IsA("ParticleEmitter") or d:IsA("Light") then
                                    d.Enabled = true
                                end
                            end
                        end
                    end
                end)
                task.wait()
            end

            pcall(function()
                local ghost = Workspace:FindFirstChild("Ghost")
                local visParts = ghost and ghost:FindFirstChild("VisibleParts")
                if visParts then
                    for _, d in ipairs(visParts:GetDescendants()) do
                        if d:IsA("BasePart") then
                            d.Transparency = 1
                        elseif d:IsA("ParticleEmitter") or d:IsA("Light") then
                            d.Enabled = false
                        end
                    end
                end
            end)
        end)
    end
end

local function setHandprintsVisible(state)
    State.GhostPrints = state
    if Connections.PrintsAdded then
        Connections.PrintsAdded:Disconnect()
        Connections.PrintsAdded = nil
    end

    local handprints = Workspace:FindFirstChild("Handprints")
    if not handprints then return end

    for _, d in ipairs(handprints:GetChildren()) do
        local decal = d:FindFirstChildOfClass("Decal")
        if decal then decal.Transparency = state and 0 or 1 end
    end

    if state then
        Connections.PrintsAdded = handprints.ChildAdded:Connect(function(handprint)
            if not State.GhostPrints then return end
            task.wait(0.05)
            local decal = handprint:FindFirstChildOfClass("Decal")
            if decal then decal.Transparency = 0 end
        end)
    end
end

local function getGhostInfoText()
    local ghost = Workspace:FindFirstChild("Ghost")
    if not ghost then return nil, nil end
    local age = tostring(ghost:GetAttribute("Age") or "Unknown")
    local favRoom = tostring(ghost:GetAttribute("FavoriteRoom") or "Unknown")
    local crntRoom = tostring(ghost:GetAttribute("CurrentRoom") or "Unknown")
    local gender = tostring(ghost:GetAttribute("Gender") or "Unknown")
    local chatMsg = "Ghost is a " .. string.lower(gender) .. ", age " .. age .. " and favorite room is " .. string.lower(favRoom)
    local notifyMsg = gender .. " | Age " .. age .. "\nFavorite Room | " .. favRoom .. "\nCurrent Room | " .. crntRoom
    return chatMsg, notifyMsg
end

task.spawn(function()
    while true do
        if State.GhostApproach then
            pcall(function()
                local ghost = Workspace:FindFirstChild("Ghost")
                local gRoot = ghost and ghost:FindFirstChild("HumanoidRootPart")
                local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
                if gRoot and myRoot and ghost:GetAttribute("Hunting") then
                    local dist = (gRoot.Position - myRoot.Position).Magnitude
                    if dist <= State.GhostApproachDist and dist >= 5 then
                        notify("Ghost Warning", "Ghost is " .. tostring(math.floor(dist)) .. " studs away!", 3.5)
                    end
                end
            end)
            task.wait(1)
        else
            task.wait(0.3)
        end
    end
end)

local function setHuntWarning(state)
    State.HuntWarning = state
    if Connections.HuntChanged then
        Connections.HuntChanged:Disconnect()
        Connections.HuntChanged = nil
    end

    if state then
        local ghost = Workspace:FindFirstChild("Ghost")
        if ghost then
            Connections.HuntChanged = ghost:GetAttributeChangedSignal("Hunting"):Connect(function()
                if not State.HuntWarning then return end
                if ghost:GetAttribute("Hunting") == true then
                    notify("Hunt Alert", "Ghost started hunting!", 5)
                else
                    notify("Hunt Alert", "Ghost ended hunt!", 5)
                end
            end)
        end
    end
end

local function triggerAllSaltPiles()
    local saltFolder = Workspace:FindFirstChild("SaltPiles")
    local ghostTorso = Workspace:FindFirstChild("Ghost") and Workspace.Ghost:FindFirstChild("Torso")
    if not saltFolder or not ghostTorso or not firetouchinterest then
        notify("Salt Piles", "No salt piles or Ghost torso found.", 3.5)
        return
    end

    local count = 0
    for _, d in ipairs(saltFolder:GetChildren()) do
        if d.Name == "SaltLine" then
            local tracker = d:FindFirstChild("GhostTracker")
            if tracker then
                count += 1
                task.spawn(function()
                    pcall(function()
                        firetouchinterest(ghostTorso, tracker, 0)
                        firetouchinterest(ghostTorso, tracker, 1)
                    end)
                end)
            end
        end
    end

    if count == 0 then
        notify("Salt Piles", "No salt piles found!", 3.5)
    else
        notify("Salt Piles", "Triggered " .. tostring(count) .. " salt pile(s)!", 3)
    end
end

-- =====================================================================
-- 2. PLAYER CHAT NOTIFY
-- =====================================================================
local function clearChatConnections()
    for _, conn in pairs(Connections.PlayerChatted) do
        pcall(function() conn:Disconnect() end)
    end
    table.clear(Connections.PlayerChatted)
end

local function setChatNotify(state)
    State.ChatNotify = state
    clearChatConnections()
    if not state then return end

    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer then
            Connections.PlayerChatted[p.Name] = p.Chatted:Connect(function(msg)
                if not State.ChatNotify then return end
                local topName = p.Name
                local ragdolls = Workspace:FindFirstChild("Ragdolls")
                if ragdolls and ragdolls:FindFirstChild(p.Name) then
                    topName = topName .. " (Dead)"
                end
                notify(topName .. " says:", msg, 8)
                if State.SayInChat2 then
                    pcall(function()
                        ReplicatedStorage:WaitForChild("Events"):WaitForChild("AskSpiritBoxFromUI"):FireServer(topName .. " says: " .. msg)
                    end)
                end
            end)
        end
    end
end

-- =====================================================================
-- 3. ITEMS, LIDAR SCANNER & ROOMS
-- =====================================================================
local function runLidarScan()
    pcall(function()
        local u3 = RunService
        local u4 = LocalPlayer
        local v5 = u4:WaitForChild("PlayerScripts")
        local u9 = Workspace:FindFirstChild("LIDAR_V2") or Instance.new("Folder")
        local u10 = Workspace.CurrentCamera

        u9.Name = "LIDAR_V2"
        u9.Parent = Workspace

        local function generateScreenPoints(density, w, h)
            local total = w * h
            local count = math.ceil(total * density)
            local area = total / count
            local step = math.sqrt(area)
            local rows = math.floor(h / step)
            local cols = math.floor(w / step)
            local pts = {}
            for r = 0, rows - 1 do
                for c = 0, cols - 1 do
                    if #pts >= count then break end
                    local x = math.random(c * step, math.min((c + 1) * step - 1, w))
                    local y = math.random(r * step, math.min((r + 1) * step - 1, h))
                    table.insert(pts, Vector2.new(x, y))
                end
            end
            return pts
        end

        local function getColorFromScreenPos(pt)
            local center = Vector2.new(u10.ViewportSize.X / 2, u10.ViewportSize.Y / 2)
            local ratio = math.clamp((pt - center).Magnitude / (center.Magnitude * 0.7), 0, 1)
            local col
            if ratio < 0.5 then
                local t = ratio * 2
                col = Color3.new(1 - t, t, 0)
            else
                local t = (ratio - 0.5) * 2
                col = Color3.new(t, 1, t)
            end
            local hue, sat, val = col:ToHSV()
            return Color3.fromHSV(hue, sat, val * 0.7)
        end

        local scannerPart = v5:WaitForChild("ItemControllers"):WaitForChild("LIDAR Scanner"):FindFirstChild("Part")
        if not scannerPart then return end

        local function createLidarSphere(pt)
            local ray = u10:ViewportPointToRay(pt.X, pt.Y)
            local params = RaycastParams.new()
            params.FilterDescendantsInstances = { u4.Character }
            params.FilterType = Enum.RaycastFilterType.Exclude
            local res = Workspace:Raycast(ray.Origin, ray.Direction * 1000, params)
            if res then
                local sphere = scannerPart:Clone()
                sphere.Position = res.Position
                sphere.Color = getColorFromScreenPos(pt)
                sphere.Parent = u9
            end
        end

        local pts = generateScreenPoints(0.001, u10.ViewportSize.X, u10.ViewportSize.Y)
        local lidarFolder = Workspace:FindFirstChild("LIDAR")
        if lidarFolder then lidarFolder:ClearAllChildren() end

        local ghostClone = Workspace:FindFirstChild("Ghost") and Workspace.Ghost:Clone()
        if ghostClone then
            for _, part in ipairs(ghostClone:GetDescendants()) do
                if part:IsA("BasePart") then
                    part.CanCollide = false
                    part.CanQuery = true
                    part.Anchored = true
                    part.CollisionGroup = "Default"
                    part.Transparency = 1
                end
            end
            ghostClone.Parent = Workspace
        end

        for idx, pt in ipairs(pts) do
            if idx % 100 == 0 then
                u3.Heartbeat:Wait()
            end
            createLidarSphere(pt)
        end

        if ghostClone then ghostClone:Destroy() end
    end)
    notify("LIDAR Scanner", "Scan completed!", 3)
end

local function scanRareItems()
    local itemsFolder = Workspace:FindFirstChild("Items")
    if not itemsFolder then
        notify("Rare Items", "Items folder not found.", 3)
        return
    end

    local found = false
    for _, d in ipairs(itemsFolder:GetChildren()) do
        local itemName = d:GetAttribute("ItemName")
        if itemName then
            local valid = not (d:GetAttribute("Uninteractable") == true or d:GetAttribute("Broken") == true)
            local isRare = (itemName == "Energy Drink" or itemName == "Music Box" or itemName == "Umbra Board" or itemName == "Energy Watch" or (tonumber(d.Name) and tonumber(d.Name) >= 100))
            if valid and isRare then
                found = true
                notify("Rare Item Alert", "Found rare item: " .. tostring(itemName), 4)
                local hl = Instance.new("Highlight")
                hl.FillColor = Color3.fromRGB(37, 161, 255)
                hl.Parent = d
                Debris:AddItem(hl, 5)
            end
        end
    end

    if not found then
        notify("Rare Item Alert", "No rare items found.", 3.5)
    end
end

local function setGhostRoomTempAlert(state)
    State.GhostRoomTemp = state
    if Connections.RoomTempChanged then
        Connections.RoomTempChanged:Disconnect()
        Connections.RoomTempChanged = nil
    end

    if not state then return end
    local ghost = Workspace:FindFirstChild("Ghost")
    local favRoom = ghost and ghost:GetAttribute("FavoriteRoom")
    local roomObj = favRoom and Workspace:FindFirstChild("Map") and Workspace.Map:FindFirstChild("Rooms") and Workspace.Map.Rooms:FindFirstChild(favRoom)
    if not roomObj then return end

    local temp = roomObj:GetAttribute("Temperature")
    if temp and temp <= 0 then
        notify("Ghost Room Temp", tostring(favRoom) .. " is below 0°C!", 4)
    end

    Connections.RoomTempChanged = roomObj:GetAttributeChangedSignal("Temperature"):Connect(function()
        if not State.GhostRoomTemp then return end
        local curTemp = roomObj:GetAttribute("Temperature")
        if curTemp and curTemp <= 0 then
            notify("Ghost Room Temp", tostring(favRoom) .. " is below 0°C!", 4)
        end
    end)
end

local function setDoorNoclip(state)
    State.DoorNoclip = state
    local doors = Workspace:FindFirstChild("Doors")
    if not doors then return end

    for _, d in ipairs(doors:GetChildren()) do
        task.spawn(function()
            local doorModel = d:FindFirstChild("Door")
            if doorModel then
                for _, part in ipairs(doorModel:GetChildren()) do
                    if part:IsA("BasePart") and part.Name ~= "GhostTracker" then
                        part.CanCollide = not state
                    end
                end
            end
        end)
    end
end

-- =====================================================================
-- 4. VISUALS & TROLL LOOPS
-- =====================================================================
local function setMaxBrightness(state)
    State.MaxBrightness = state
    if state then
        Lighting.Brightness = 2
        Lighting.ClockTime = 14
        Lighting.GlobalShadows = false
        Lighting.OutdoorAmbient = Color3.fromRGB(209, 209, 209)
    else
        Lighting.Brightness = lightingBackup.Brightness
        Lighting.ClockTime = lightingBackup.ClockTime
        Lighting.GlobalShadows = lightingBackup.GlobalShadows
        Lighting.OutdoorAmbient = lightingBackup.OutdoorAmbient
    end
end

task.spawn(function()
    while true do
        if State.SpamDoors then
            pcall(function()
                local doors = Workspace:FindFirstChild("Doors")
                local remote = ReplicatedStorage:FindFirstChild("Events") and ReplicatedStorage.Events:FindFirstChild("ClientChangeDoorState")
                if doors and remote then
                    for _, d in ipairs(doors:GetChildren()) do
                        if d:GetAttribute("Locked") ~= true then
                            local doorObj = d:FindFirstChild("Door")
                            if doorObj then remote:FireServer(doorObj) end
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

task.spawn(function()
    while true do
        if State.SpamLights then
            pcall(function()
                local rooms = Workspace:FindFirstChild("Map") and Workspace.Map:FindFirstChild("Rooms")
                local remote = ReplicatedStorage:FindFirstChild("Events") and ReplicatedStorage.Events:FindFirstChild("UseLightSwitch")
                if rooms and remote then
                    for _, r in ipairs(rooms:GetChildren()) do
                        if r:FindFirstChild("LightSwitch") then
                            remote:FireServer(r)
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

task.spawn(function()
    while true do
        if State.VanishItems then
            pcall(function()
                local farPos = Vector3.new(1000000, 1000000, 1000000)
                local items = Workspace:FindFirstChild("Items")
                if items then
                    for _, d in ipairs(items:GetChildren()) do
                        if d.PrimaryPart and not d.PrimaryPart:FindFirstChild("BrN_VanishForce") then
                            local bp = Instance.new("BodyPosition")
                            bp.Name = "BrN_VanishForce"
                            bp.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
                            bp.Position = farPos
                            bp.Parent = d.PrimaryPart
                        end
                    end
                end

                for _, p in ipairs(Players:GetPlayers()) do
                    local holder = p:FindFirstChild("ToolsHolder")
                    if holder then
                        for _, t in ipairs(holder:GetChildren()) do
                            if t.PrimaryPart and not t.PrimaryPart:FindFirstChild("BrN_VanishForce") then
                                local bp = Instance.new("BodyPosition")
                                bp.Name = "BrN_VanishForce"
                                bp.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
                                bp.Position = farPos
                                bp.Parent = t.PrimaryPart
                            end
                        end
                    end
                end
            end)
            task.wait(0.1)
        else
            task.wait(0.3)
        end
    end
end)

-- =====================================================================
-- RAYFIELD TABS & UI ELEMENTS
-- =====================================================================
local InfoTab = Window:CreateTab("Info", "info")
local GhostTab = Window:CreateTab("Ghost", "ghost")
local PlayerTab = Window:CreateTab("Player", "user")
local ItemTab = Window:CreateTab("Items", "package")
local RoomTab = Window:CreateTab("Room", "door-open")
local VisualTab = Window:CreateTab("Visuals", "eye")
local TrollTab = Window:CreateTab("Troll", "zap")

-- INFO TAB
InfoTab:CreateSection("Hub Information")
InfoTab:CreateLabel("BrN Hub — Demonology")
InfoTab:CreateButton({
    Name = "Unload BrN Hub",
    Callback = function()
        for k in pairs(State) do
            if type(State[k]) == "boolean" then State[k] = false end
        end
        setGhostVisible(false)
        setHandprintsVisible(false)
        setHuntWarning(false)
        setChatNotify(false)
        setGhostRoomTempAlert(false)
        setDoorNoclip(false)
        setMaxBrightness(false)
        Rayfield:Destroy()
    end
})

-- GHOST TAB
GhostTab:CreateSection("Ghost & Evidence")
GhostTab:CreateToggle({
    Name = "See Ghost",
    CurrentValue = false,
    Flag = "SeeGhost",
    Callback = function(v) setGhostVisible(v) end
})

GhostTab:CreateToggle({
    Name = "Show Ghost Handprints",
    CurrentValue = false,
    Flag = "GhostPrints",
    Callback = function(v) setHandprintsVisible(v) end
})

GhostTab:CreateButton({
    Name = "Get Ghost Info",
    Callback = function()
        local chatMsg, notifyMsg = getGhostInfoText()
        if not notifyMsg then
            notify("Ghost Info", "Ghost not found.", 3)
            return
        end
        if State.SayInChat then
            pcall(function()
                ReplicatedStorage:WaitForChild("Events"):WaitForChild("AskSpiritBoxFromUI"):FireServer(chatMsg)
            end)
        else
            notify("Ghost Info", notifyMsg, 5)
        end
    end
})

GhostTab:CreateButton({
    Name = "Get Ghost Current Room",
    Callback = function()
        local ghost = Workspace:FindFirstChild("Ghost")
        local crntRoom = ghost and tostring(ghost:GetAttribute("CurrentRoom") or "Unknown")
        if not crntRoom then return end
        if State.SayInChat then
            pcall(function()
                ReplicatedStorage:WaitForChild("Events"):WaitForChild("AskSpiritBoxFromUI"):FireServer("Ghost is in " .. string.lower(crntRoom))
            end)
        else
            notify("Ghost Room", crntRoom, 4)
        end
    end
})

GhostTab:CreateToggle({
    Name = "Send Ghost Info To Chat",
    CurrentValue = false,
    Flag = "SayInChat",
    Callback = function(v) State.SayInChat = v end
})

GhostTab:CreateToggle({
    Name = "Ghost Approach Alert (Hunting)",
    CurrentValue = false,
    Flag = "GhostApproach",
    Callback = function(v) State.GhostApproach = v end
})

GhostTab:CreateToggle({
    Name = "Hunt Event Alert",
    CurrentValue = false,
    Flag = "HuntWarning",
    Callback = function(v) setHuntWarning(v) end
})

GhostTab:CreateButton({
    Name = "Trigger All Salt Piles",
    Callback = function() triggerAllSaltPiles() end
})

GhostTab:CreateSection("Quick Evidence Checks")
GhostTab:CreateButton({
    Name = "Check Headless Ghost",
    Callback = function()
        local ghost = Workspace:FindFirstChild("Ghost")
        local isHeadless = ghost and ghost:GetAttribute("Headless")
        notify("Headless Check", isHeadless and "Ghost is Headless!" or "Ghost is NOT Headless.", 3.5)
    end
})

GhostTab:CreateButton({
    Name = "Check Ghost Orb",
    Callback = function()
        notify("Ghost Orb Check", Workspace:FindFirstChild("GhostOrb") and "Ghost Orb detected!" or "No Ghost Orb found.", 3.5)
    end
})

GhostTab:CreateButton({
    Name = "Check Handprints",
    Callback = function()
        local hp = Workspace:FindFirstChild("Handprints")
        notify("Handprints Check", (hp and #hp:GetChildren() > 0) and "Handprints present!" or "No handprints found.", 3.5)
    end
})

GhostTab:CreateButton({
    Name = "Check Laser Visibility",
    Callback = function()
        local ghost = Workspace:FindFirstChild("Ghost")
        local vis = ghost and ghost:GetAttribute("LaserVisible") and ((ghost:GetAttribute("Transparency") or 1) < 1)
        notify("Laser Check", vis and "Ghost is visible to Laser!" or "Ghost is not visible to Laser (place projector in favorite room).", 5)
    end
})

-- PLAYER TAB
PlayerTab:CreateSection("Chat Notifications")
PlayerTab:CreateToggle({
    Name = "Notify Player Chat Messages",
    CurrentValue = false,
    Flag = "ChatNotify",
    Callback = function(v) setChatNotify(v) end
})

PlayerTab:CreateToggle({
    Name = "Send Chat Alerts To Chat",
    CurrentValue = false,
    Flag = "SayInChat2",
    Callback = function(v) State.SayInChat2 = v end
})

-- ITEMS TAB
ItemTab:CreateSection("Item Tools")
ItemTab:CreateButton({
    Name = "Run LIDAR Scanner",
    Callback = function() runLidarScan() end
})

ItemTab:CreateButton({
    Name = "Scan & Highlight Rare Items",
    Callback = function() scanRareItems() end
})

ItemTab:CreateButton({
    Name = "Toggle Fuse Box",
    Callback = function()
        pcall(function()
            ReplicatedStorage:WaitForChild("Events"):WaitForChild("ToggleFuseBox"):FireServer()
        end)
        notify("Fuse Box", "Toggled fuse box!", 2.5)
    end
})

-- ROOM TAB
RoomTab:CreateSection("Room & Doors")
RoomTab:CreateButton({
    Name = "Get Current Room Temperature",
    Callback = function()
        local room = LocalPlayer:GetAttribute("CurrentRoom")
        local roomObj = room and Workspace:FindFirstChild("Map") and Workspace.Map:FindFirstChild("Rooms") and Workspace.Map.Rooms:FindFirstChild(room)
        local temp = roomObj and roomObj:GetAttribute("Temperature")
        if temp ~= nil then
            notify("Room Temperature", tostring(room) .. " temperature: " .. tostring(temp) .. "°C", 4)
        else
            notify("Room Temperature", "Could not read current room temperature.", 3)
        end
    end
})

RoomTab:CreateToggle({
    Name = "Alert When Ghost Room < 0°C",
    CurrentValue = false,
    Flag = "GhostRoomTemp",
    Callback = function(v) setGhostRoomTempAlert(v) end
})

RoomTab:CreateToggle({
    Name = "Door Noclip",
    CurrentValue = false,
    Flag = "DoorNoclip",
    Callback = function(v) setDoorNoclip(v) end
})

-- VISUALS TAB
VisualTab:CreateSection("Lighting")
VisualTab:CreateToggle({
    Name = "Max Brightness / Fullbright",
    CurrentValue = false,
    Flag = "MaxBrightness",
    Callback = function(v) setMaxBrightness(v) end
})

-- TROLL TAB
TrollTab:CreateSection("Chaos & Troll")
TrollTab:CreateToggle({
    Name = "Spam Doors",
    CurrentValue = false,
    Flag = "SpamDoors",
    Callback = function(v) State.SpamDoors = v end
})

TrollTab:CreateToggle({
    Name = "Spam Light Switches",
    CurrentValue = false,
    Flag = "SpamLights",
    Callback = function(v) State.SpamLights = v end
})

TrollTab:CreateToggle({
    Name = "Send All Items Into Void",
    CurrentValue = false,
    Flag = "VanishItems",
    Callback = function(v) State.VanishItems = v end
})

notify("BrN Hub", "Loaded successfully!", 4)
