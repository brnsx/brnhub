-- BrN Hub — 99 Nights in the Forest
local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Window = Rayfield:CreateWindow({
    Name = "BrN Hub",
    Icon = 0,
    LoadingTitle = "BrN Hub",
    LoadingSubtitle = "99 Nights in the Forest",
    Theme = "Default",
    DisableRayfieldPrompts = false,
    DisableBuildWarnings = false,
    ConfigurationSaving = {
        Enabled = true,
        FolderName = "BrNHub_99Nights",
        FileName = "Config"
    }
})

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local LP = Players.LocalPlayer
local Character = LP.Character or LP.CharacterAdded:Wait()
local Humanoid = Character:WaitForChild("Humanoid")
local HRP = Character:WaitForChild("HumanoidRootPart")

-- States & Configurations
local KillAura = {Enabled = false, Range = 50, Method = "Range"}
local ChopAura = {Enabled = false, Range = 30, Interval = 0.1, DamageMulti = 3}
local AutoFeed = {Enabled = false, Foods = {}, Threshold = 75}
local AutoCook = {Enabled = false, Items = {}}
local AutoCraft = {Enabled = false, ItemName = "Shelf", Interval = 5}
local AutoPlant = {Enabled = false, Shape = "square", Size = 80, Height = 3, Spacing = 1, Delay = 1}
local FunPattern = {Enabled = false, Pattern = "sphere", Speed = 5, Radius = 75}
local CollisionBox = {Show = false, Wolf = false, Bunny = false, Cultist = false, All = false, Size = 10}
local Fishing = {Auto = false, NoDelay = false, Instant = false}

local AutoStunDeer = false
local GodMode = false
local AutoPullRawMeat = false
local AutoSaveChild = false
local AutoOpenChest = false
local ChestAura = false
local ChestAuraRange = 50
local AutoEquipBest = false
local AutoEquipSelected = false
local SelectedWeapon = "Strong Axe"
local AutoToolSwitch = false
local BearTrapEnabled = false
local BearTrapTarget = "None"
local InstantInteract = false
local AntiAFKEnabled = false
local InfiniteJumpEnabled = false
local NightVisionEnabled = false
local FullbrightEnabled = false
local DisableFogEnabled = false
local DisableCampfireEffect = false
local KidESPEnabled = false
local mapLoadRunning = false
local MapLoadSpeed = 0.8
local SpeedEnabled = false
local SpeedValue = 16
local NoclipEnabled = false
local FlySpeed = 1
local IgnoreMobs = false
local godModeSpamActive = false

local PullConfig = {
    Enabled = false,
    Speed = 0.5,
    Target = "Self",
    SelectedFuel = {},
    SelectedScrap = {},
    SelectedEquip = {},
    SelectedFood = {},
    SelectedMed = {},
}

local ESP = {ItemsEnabled = false, MobsEnabled = false, SelectedItems = {}, SelectedMobs = {}}
local originalSizes = {}
local kidESPData = {}
local originalCharParent = nil

local ToolsDamageIDs = {
    ["Old Axe"] = "3_7367831688",
    ["Good Axe"] = "112_7367831688",
    ["Strong Axe"] = "116_7367831688",
    ["Chainsaw"] = "647_8992824875",
    ["Infernal Sword"] = "2_4340578793",
    ["Spear"] = "196_8999010016"
}

local PlantShapeMap = {["Square"] = "square", ["Circle"] = "circle", ["In Place"] = "original"}
local PatternMap = {["Sphere"] = "sphere", ["Star / Necklace"] = "star", ["Meteor"] = "meteor"}

local chopCount = 0
local chopStartTime = 0
local lastChopNotifyTime = 0
local lastNoToolNotifyTime = 0
local ignoreMobsConn = nil
local infiniteJumpConn = nil
local antiAFKConn = nil

local function notify(title, content, duration)
    Rayfield:Notify({
        Title = title or "BrN Hub",
        Content = content,
        Duration = duration or 3,
        Image = 0
    })
end

-- Helper Functions
local function getHRP()
    local c = LP.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function getAnyTool(isChop)
    for name, _ in pairs(ToolsDamageIDs) do
        if isChop and name ~= "Old Axe" and name ~= "Good Axe" and name ~= "Strong Axe" and name ~= "Chainsaw" then continue end
        local inv = LP:FindFirstChild("Inventory")
        if inv and inv:FindFirstChild(name) then return inv[name] end
        local bp = LP:FindFirstChild("Backpack")
        if bp and bp:FindFirstChild(name) then return bp[name] end
        local char = LP.Character
        if char then
            local t = char:FindFirstChild(name)
            if t and t:IsA("Tool") then return t end
        end
    end
    return nil
end

local function equipTool(tool)
    if tool then
        pcall(function()
            ReplicatedStorage.RemoteEvents.EquipItemHandle:FireServer("FireAllClients", tool)
        end)
    end
end

local function unequipTool(tool)
    if tool then
        pcall(function()
            ReplicatedStorage.RemoteEvents.UnequipItemHandle:FireServer("FireAllClients", tool)
        end)
    end
end

local PullDelay = 0.1
local function moveItemToPos(item, pos)
    if not item or not item:IsDescendantOf(Workspace) then return end
    pcall(function()
        local hrp = getHRP()
        if hrp then
            if item:IsA("Model") then
                item:PivotTo(hrp.CFrame * CFrame.new(0, 0, -3))
            elseif item:IsA("BasePart") then
                item.CFrame = hrp.CFrame * CFrame.new(0, 0, -3)
            end
            task.wait(PullDelay)
        end
        ReplicatedStorage.RemoteEvents.RequestStartDraggingItem:FireServer(item)
        task.wait(0.1)
        if item:IsA("Model") then
            item:PivotTo(CFrame.new(pos))
        elseif item:IsA("BasePart") then
            item.CFrame = CFrame.new(pos)
        end
        task.wait(0.05)
        ReplicatedStorage.RemoteEvents.StopDraggingItem:FireServer(item)
    end)
end

local function getPullPos()
    if PullConfig.Target == "Campfire" then
        return Vector3.new(-0.0967, 12, -0.178)
    elseif PullConfig.Target == "Crafting Bench" then
        return Vector3.new(21.67, 6.34, -4.05)
    else
        local hrp = getHRP()
        return hrp and (hrp.Position + Vector3.new(0, 2, 0)) or Vector3.new(0, 20, 0)
    end
end

local function getChildrenList()
    local list, names = {}, {}
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("Model") and (obj.Name:match("^Lost Child") or obj.Name:match("Dino Kid") or obj.Name:match("kraken kid") or obj.Name:match("Squid kid") or obj.Name:match("Koala")) then
            table.insert(list, obj)
            table.insert(names, obj.Name)
        end
    end
    if #names == 0 then table.insert(names, "None") end
    return list, names
end

local function loadAnimationTool()
    pcall(function()
        local name = "Emote (R15)"
        for _, c in ipairs({LP.Backpack, LP.Character}) do
            if c then
                local old = c:FindFirstChild(name)
                if old then old:Destroy() end
            end
        end
        if Workspace:FindFirstChild("animationContainer") then Workspace.animationContainer:Destroy() end
        local anim = Instance.new("Animation")
        anim.Name = "animationContainer"
        anim.AnimationId = "rbxassetid://507770453"
        anim.Parent = Workspace
        local tool = Instance.new("Tool")
        tool.Name = name
        tool.RequiresHandle = false
        tool.Parent = LP:WaitForChild("Backpack")
        task.delay(0.5, function()
            local c = LP.Character
            if c and c:FindFirstChild("Humanoid") then
                pcall(function() c.Humanoid:EquipTool(tool) end)
            end
        end)
        local active, track = false, nil
        tool.Equipped:Connect(function()
            local c = LP.Character
            local hum = c and c:FindFirstChild("Humanoid")
            local animator = hum and (hum:FindFirstChildOfClass("Animator") or hum:WaitForChild("Animator"))
            if not animator then return end
            active = true
            while active do
                if not track then track = animator:LoadAnimation(anim) end
                track:Play()
                track:AdjustSpeed(0.7)
                track.TimePosition = 0.6
                task.wait(0.1)
                while active and track and track.TimePosition < 0.7 do task.wait(0.05) end
                if track then track:Stop(); track:Destroy(); track = nil end
            end
        end)
        tool.Unequipped:Connect(function()
            active = false
            if track then track:Stop(); track:Destroy(); track = nil end
        end)
    end)
end

local saplingPositions = {}
local currentSaplingIndex = 1
local isPlanting = false

local function genPlantPos()
    local t = {}
    local half = AutoPlant.Size / 2
    local hrp = getHRP()
    local center = hrp and hrp.Position or Vector3.new(0, AutoPlant.Height, 0)
    local y = center.Y + AutoPlant.Height
    if AutoPlant.Shape == "square" then
        for x = -half, half, AutoPlant.Spacing do
            table.insert(t, Vector3.new(center.X + x, y, center.Z + half))
        end
        for z = half, -half, -AutoPlant.Spacing do
            table.insert(t, Vector3.new(center.X + half, y, center.Z + z))
        end
        for x = half, -half, -AutoPlant.Spacing do
            table.insert(t, Vector3.new(center.X + x, y, center.Z - half))
        end
        for z = -half, half, AutoPlant.Spacing do
            table.insert(t, Vector3.new(center.X - half, y, center.Z + z))
        end
    elseif AutoPlant.Shape == "circle" then
        local r = half
        local n = math.floor(2 * math.pi * r / AutoPlant.Spacing)
        for i = 1, n do
            local a = (i / n) * 2 * math.pi
            table.insert(t, Vector3.new(center.X + r * math.cos(a), y, center.Z + r * math.sin(a)))
        end
    else
        table.insert(t, Vector3.new(center.X, y, center.Z))
    end
    return t
end

local function doPlant()
    if isPlanting then return false end
    isPlanting = true
    local ok = false
    local sap = ReplicatedStorage:FindFirstChild("TempStorage") and ReplicatedStorage.TempStorage:FindFirstChild("Sapling")
    if not sap then
        sap = Workspace:FindFirstChild("Items") and Workspace.Items:FindFirstChild("Sapling")
    end
    if sap then
        local pos = saplingPositions[currentSaplingIndex]
        pcall(function()
            ReplicatedStorage.RemoteEvents.StopDraggingItem:FireServer(sap)
            task.wait(0.1)
            ReplicatedStorage.RemoteEvents.RequestPlantItem:InvokeServer(sap, pos)
            ok = true
        end)
        currentSaplingIndex += 1
        if currentSaplingIndex > #saplingPositions then currentSaplingIndex = 1 end
    end
    isPlanting = false
    return ok
end

local patternAngle = 0
local function genPattern(count)
    local t = {}
    patternAngle += FunPattern.Speed * 0.01
    local c = Vector3.new(0.649, 100, -3.8)
    local r = FunPattern.Radius
    if FunPattern.Pattern == "sphere" then
        for i = 1, count do
            local phi = math.acos(-1 + (2 * i - 1) / count)
            local theta = math.sqrt(count * math.pi) * phi
            t[i] = c + Vector3.new(
                r * math.cos(theta + patternAngle) * math.sin(phi),
                r * math.sin(theta + patternAngle) * math.sin(phi),
                r * math.cos(phi)
            )
        end
    elseif FunPattern.Pattern == "star" then
        for i = 1, count do
            local a = (i / count) * math.pi * 2 * 5 + patternAngle
            local rad = r * (i % 2 == 0 and 0.5 or 1)
            t[i] = c + Vector3.new(rad * math.cos(a), 0, rad * math.sin(a))
        end
    elseif FunPattern.Pattern == "meteor" then
        for i = 1, count do
            local a = (i / count) * math.pi * 2 + patternAngle
            t[i] = c + Vector3.new(
                r * math.cos(a),
                r * 0.5 * math.sin(a * 2),
                r * math.sin(a)
            )
        end
    end
    return t
end

local function updateHitbox(model)
    local root = model:FindFirstChild("HumanoidRootPart")
    if not root then return end
    local n = model.Name:lower()
    if not originalSizes[model] then originalSizes[model] = root.Size end
    local should = CollisionBox.All or
        (CollisionBox.Wolf and (n:find("wolf") or n:find("alpha"))) or
        (CollisionBox.Bunny and n:find("bunny")) or
        (CollisionBox.Cultist and (n:find("cultist") or n:find("cross")))
    if should and CollisionBox.Show then
        root.Size = Vector3.new(CollisionBox.Size, CollisionBox.Size, CollisionBox.Size)
        root.Transparency = 0.5
        root.Color = Color3.new(1, 1, 1)
        root.Material = Enum.Material.Neon
        root.CanCollide = false
    else
        if originalSizes[model] then root.Size = originalSizes[model] end
        root.Transparency = 1
        root.Material = Enum.Material.Plastic
        root.CanCollide = true
    end
end

local function getChests()
    local c, n = {}, {}
    local idx = 1
    local itemsFolder = Workspace:FindFirstChild("Items")
    if not itemsFolder then return c, n end
    for _, item in ipairs(itemsFolder:GetChildren()) do
        if item.Name:match("^Item Chest") and not item:GetAttribute("Opened") then
            table.insert(c, item)
            table.insert(n, "Chest " .. idx)
            idx += 1
        end
    end
    return c, n
end

local function chestPrompts(model)
    local t = {}
    for _, d in ipairs(model:GetDescendants()) do
        if d:IsA("ProximityPrompt") then table.insert(t, d) end
    end
    return t
end

local function updateKidESP()
    local hrp = getHRP()
    if not hrp then return end
    local pos = hrp.Position
    for _, child in ipairs(Workspace:GetDescendants()) do
        if child:IsA("Model") and (child.Name:match("^Lost Child") or child.Name:match("Dino Kid") or child.Name:match("kraken") or child.Name:match("Squid") or child.Name:match("Koala")) then
            local part = child:FindFirstChild("HumanoidRootPart") or child.PrimaryPart
            if part and not kidESPData[child] then
                local gui = Instance.new("BillboardGui")
                gui.Name = "KidESP"
                gui.Adornee = part
                gui.Size = UDim2.new(0, 120, 0, 40)
                gui.AlwaysOnTop = true
                gui.MaxDistance = 10000
                local lbl = Instance.new("TextLabel", gui)
                lbl.Size = UDim2.new(1, 0, 1, 0)
                lbl.BackgroundTransparency = 1
                lbl.TextColor3 = Color3.fromRGB(0, 255, 255)
                lbl.Font = Enum.Font.GothamBold
                lbl.TextSize = 16
                lbl.TextStrokeTransparency = 0.2
                gui.Parent = part
                kidESPData[child] = gui
                child.AncestryChanged:Connect(function(_, p)
                    if not p then
                        local g = part:FindFirstChild("KidESP")
                        if g then g:Destroy() end
                        kidESPData[child] = nil
                    end
                end)
            end
            if kidESPData[child] and part then
                local dist = math.floor((pos - part.Position).Magnitude)
                kidESPData[child].TextLabel.Text = "Child " .. dist .. "m"
            end
        end
    end
end

local function mapLoadLoop()
    task.spawn(function()
        local hrp = getHRP()
        if not hrp then return end
        local center = Vector3.new(-0.0967, 7.937, -0.178)
        local angle, radius, height = 0, 10, 400
        while mapLoadRunning do
            angle += 0.15 * MapLoadSpeed
            radius = math.min(radius + 2 * MapLoadSpeed, 4000)
            local p = Vector3.new(
                center.X + math.cos(angle) * radius,
                height + math.sin(angle * 0.3) * 60,
                center.Z + math.sin(angle) * radius
            )
            hrp.CFrame = CFrame.new(p)
            hrp.AssemblyLinearVelocity = Vector3.zero
            task.wait(0.03 / MapLoadSpeed)
        end
        hrp.CFrame = CFrame.new(center + Vector3.new(0, 5, 0))
    end)
end

local function autoFishingLoop()
    task.spawn(function()
        while Fishing.Auto do
            local gui = LP:FindFirstChild("PlayerGui") and LP.PlayerGui:FindFirstChild("Interface") and LP.PlayerGui.Interface:FindFirstChild("FishingCatchFrame")
            if gui and gui.Visible then
                local bar = gui:FindFirstChild("TimingBar") and gui.TimingBar:FindFirstChild("SuccessArea")
                local cur = gui.TimingBar and gui.TimingBar:FindFirstChild("Bar")
                local btn = LP.PlayerGui:FindFirstChild("MobileButtons") and LP.PlayerGui.MobileButtons:FindFirstChild("Frame") and LP.PlayerGui.MobileButtons.Frame:FindFirstChild("Button3")
                if bar and cur and btn then
                    local function overlap(f1, f2)
                        local p1, s1 = f1.AbsolutePosition, f1.AbsoluteSize
                        local p2, s2 = f2.AbsolutePosition, f2.AbsoluteSize
                        return not (p1.X + s1.X < p2.X or p2.X + s2.X < p1.X or p1.Y + s1.Y < p2.Y or p2.Y + s2.Y < p1.Y)
                    end
                    if overlap(bar, cur) then
                        for _, c in ipairs(getconnections(btn.MouseButton1Down)) do
                            pcall(function() c:Fire() end)
                        end
                    end
                end
            end
            task.wait(0.05)
        end
    end)
end

local function noDelayFishingLoop()
    task.spawn(function()
        while Fishing.NoDelay do
            local btn = LP.PlayerGui:FindFirstChild("MobileButtons") and LP.PlayerGui.MobileButtons:FindFirstChild("Frame") and LP.PlayerGui.MobileButtons.Frame:FindFirstChild("Button3")
            local gui = LP.PlayerGui:FindFirstChild("Interface") and LP.PlayerGui.Interface:FindFirstChild("FishingCatchFrame")
            if gui and gui.Visible and btn then
                for _, c in ipairs(getconnections(btn.MouseButton1Down)) do
                    pcall(function() c:Fire() end)
                end
            end
            task.wait(0)
        end
    end)
end

local function instantFishingLoop()
    task.spawn(function()
        while Fishing.Instant do
            pcall(function()
                local r = ReplicatedStorage:FindFirstChild("RemoteEvents") and ReplicatedStorage.RemoteEvents:FindFirstChild("FinishFishing")
                if r then r:FireServer(true) end
            end)
            task.wait(0.1)
        end
    end)
end

-- =====================================================================
-- TABS & UI ELEMENTS (RAYFIELD)
-- =====================================================================

local InfoTab = Window:CreateTab("Info", "info")
local CombatTab = Window:CreateTab("Combat", "sword")
local AutoTab = Window:CreateTab("Automation", "cog")
local TeleportTab = Window:CreateTab("Teleport", "map-pin")
local PullTab = Window:CreateTab("Item Pull", "truck")
local PlayerTab = Window:CreateTab("Player", "user")
local VisualTab = Window:CreateTab("Visuals", "eye")
local FunTab = Window:CreateTab("Fun", "sparkles")
local MapTab = Window:CreateTab("Map Loader", "globe")

-- INFO TAB
InfoTab:CreateSection("Hub Information")
InfoTab:CreateLabel("BrN Hub — 99 Nights in the Forest")
InfoTab:CreateButton({
    Name = "Unload BrN Hub",
    Callback = function()
        Rayfield:Destroy()
    end
})

-- COMBAT TAB
CombatTab:CreateSection("Attack & God Mode")
CombatTab:CreateToggle({
    Name = "Kill Aura",
    CurrentValue = false,
    Flag = "KillAuraToggle",
    Callback = function(v) KillAura.Enabled = v end
})
CombatTab:CreateDropdown({
    Name = "Kill Aura Method",
    Options = {"Range", "Full Map"},
    CurrentOption = {"Range"},
    MultipleOptions = false,
    Flag = "KillAuraMethod",
    Callback = function(v) KillAura.Method = v[1] or "Range" end
})
CombatTab:CreateSlider({
    Name = "Kill Aura Range",
    Range = {0, 500},
    Increment = 5,
    Suffix = " studs",
    CurrentValue = 50,
    Flag = "KillAuraRange",
    Callback = function(v) KillAura.Range = v end
})
CombatTab:CreateButton({
    Name = "Show Current Weapon",
    Callback = function()
        local tool = getAnyTool(false)
        notify("Weapon Check", "Current weapon: " .. (tool and tool.Name or "None"), 3)
    end
})
CombatTab:CreateToggle({
    Name = "God Mode (Health Loop)",
    CurrentValue = false,
    Flag = "GodMode",
    Callback = function(v) GodMode = v end
})
CombatTab:CreateToggle({
    Name = "Ignore Mobs (Undetectable God Mode)",
    CurrentValue = false,
    Flag = "IgnoreMobs",
    Callback = function(v)
        IgnoreMobs = v
        godModeSpamActive = v
        if v then
            notify("God Mode", "Ignore Mobs enabled", 3)
            local char = LP.Character
            if char and char.Parent then
                originalCharParent = char.Parent
                pcall(function() char.Parent = Workspace end)
            end
            if ignoreMobsConn then ignoreMobsConn:Disconnect() end
            ignoreMobsConn = RunService.Heartbeat:Connect(function()
                if not IgnoreMobs then return end
                local char = LP.Character
                if char and char.Parent ~= Workspace then
                    originalCharParent = char.Parent
                    pcall(function() char.Parent = Workspace end)
                end
                local charsFolder = Workspace:FindFirstChild("Characters")
                if charsFolder then
                    for _, mob in ipairs(charsFolder:GetChildren()) do
                        if mob ~= LP.Character and mob:IsA("Model") then
                            pcall(function()
                                for _, desc in ipairs(mob:GetDescendants()) do
                                    if desc:IsA("NumberValue") then
                                        local n = desc.Name:lower()
                                        if n:find("range") or n:find("distance") or n:find("aggro") or n:find("vision") or n:find("radius") or n:find("reach") or n:find("sight") or n:find("aware") then
                                            desc.Value = -999999
                                        end
                                    end
                                    if desc:IsA("ObjectValue") then
                                        local n = desc.Name:lower()
                                        if n:find("target") or n:find("focus") or n:find("enemy") or n:find("player") or n:find("victim") or n:find("prey") then
                                            if desc.Value == LP.Character or desc.Value == LP or (desc.Value and desc.Value:IsDescendantOf(LP.Character)) then
                                                desc.Value = nil
                                            end
                                        end
                                    end
                                end
                            end)
                        end
                    end
                end
            end)
        else
            notify("God Mode", "Ignore Mobs disabled", 3)
            if ignoreMobsConn then
                ignoreMobsConn:Disconnect()
                ignoreMobsConn = nil
            end
            local char = LP.Character
            if char and originalCharParent then
                pcall(function() char.Parent = originalCharParent end)
                originalCharParent = nil
            end
        end
    end
})

CombatTab:CreateSection("Hitbox Expander")
CombatTab:CreateToggle({
    Name = "Enable Hitboxes",
    CurrentValue = false,
    Flag = "CollisionShow",
    Callback = function(v) CollisionBox.Show = v end
})
CombatTab:CreateToggle({
    Name = "Wolf Hitbox",
    CurrentValue = false,
    Flag = "CollisionWolf",
    Callback = function(v) CollisionBox.Wolf = v end
})
CombatTab:CreateToggle({
    Name = "Bunny Hitbox",
    CurrentValue = false,
    Flag = "CollisionBunny",
    Callback = function(v) CollisionBox.Bunny = v end
})
CombatTab:CreateToggle({
    Name = "Cultist Hitbox",
    CurrentValue = false,
    Flag = "CollisionCultist",
    Callback = function(v) CollisionBox.Cultist = v end
})
CombatTab:CreateToggle({
    Name = "All Mobs Hitbox",
    CurrentValue = false,
    Flag = "CollisionAll",
    Callback = function(v) CollisionBox.All = v end
})
CombatTab:CreateSlider({
    Name = "Hitbox Size",
    Range = {2, 250},
    Increment = 1,
    Suffix = " studs",
    CurrentValue = 10,
    Flag = "CollisionSize",
    Callback = function(v) CollisionBox.Size = v end
})

CombatTab:CreateSection("Auto Equipment")
CombatTab:CreateToggle({
    Name = "Auto Equip Best Weapon",
    CurrentValue = false,
    Flag = "AutoEquipBest",
    Callback = function(v)
        AutoEquipBest = v
        if v then
            task.spawn(function()
                while AutoEquipBest do
                    local c = LP.Character
                    if c then
                        local best, bestDmg = nil, 0
                        for name, id in pairs(ToolsDamageIDs) do
                            local t = LP:FindFirstChild("Inventory") and LP.Inventory:FindFirstChild(name)
                            if t then
                                local dmg = tonumber(id:match("^(%d+)_")) or 0
                                if dmg > bestDmg then bestDmg = dmg; best = t end
                            end
                        end
                        if best then equipTool(best) end
                    end
                    task.wait(0.5)
                end
                local t = getAnyTool(false); unequipTool(t)
            end)
        end
    end
})
CombatTab:CreateDropdown({
    Name = "Select Weapon",
    Options = {"Old Axe", "Good Axe", "Strong Axe", "Chainsaw", "Infernal Sword", "Spear"},
    CurrentOption = {"Strong Axe"},
    MultipleOptions = false,
    Flag = "SelectedWeapon",
    Callback = function(v) SelectedWeapon = v[1] or "Strong Axe" end
})
CombatTab:CreateToggle({
    Name = "Auto Equip Selected Weapon",
    CurrentValue = false,
    Flag = "AutoEquipSelected",
    Callback = function(v)
        AutoEquipSelected = v
        if v then
            task.spawn(function()
                while AutoEquipSelected do
                    local c = LP.Character
                    if c then
                        local t = LP:FindFirstChild("Inventory") and LP.Inventory:FindFirstChild(SelectedWeapon)
                        if t then equipTool(t) else
                            notify("Warning", "Weapon not found: " .. SelectedWeapon, 3)
                            AutoEquipSelected = false
                            break
                        end
                    end
                    task.wait(0.5)
                end
                local t = LP:FindFirstChild("Inventory") and LP.Inventory:FindFirstChild(SelectedWeapon); unequipTool(t)
            end)
        end
    end
})
CombatTab:CreateToggle({
    Name = "Smart Tool Switch (Enemy / Tree)",
    CurrentValue = false,
    Flag = "AutoToolSwitch",
    Callback = function(v)
        AutoToolSwitch = v
        if v then
            task.spawn(function()
                while AutoToolSwitch do
                    local hrp = getHRP()
                    if not hrp then task.wait(1); continue end
                    local hasEnemy = false
                    for _, mob in ipairs(Workspace.Characters:GetChildren()) do
                        if mob:IsA("Model") then
                            local p = mob:FindFirstChildWhichIsA("BasePart")
                            if p and (p.Position - hrp.Position).Magnitude <= 50 then hasEnemy = true; break end
                        end
                    end
                    local hasTree = false
                    local map = Workspace:FindFirstChild("Map")
                    if map then
                        for _, folder in ipairs({map:FindFirstChild("Foliage"), map:FindFirstChild("Landmarks")}) do
                            if folder then
                                for _, obj in ipairs(folder:GetChildren()) do
                                    if obj:IsA("Model") and obj.Name:match("Tree") then
                                        local trunk = obj:FindFirstChild("Trunk")
                                        if trunk and (trunk.Position - hrp.Position).Magnitude <= 50 then hasTree = true; break end
                                    end
                                end
                            end
                        end
                    end
                    if hasEnemy then
                        for _, n in ipairs({"Infernal Sword", "Spear", "Chainsaw", "Strong Axe", "Good Axe"}) do
                            local t = LP:FindFirstChild("Inventory") and LP.Inventory:FindFirstChild(n)
                            if t then equipTool(t); break end
                        end
                    elseif hasTree then
                        for _, n in ipairs({"Chainsaw", "Strong Axe", "Good Axe", "Old Axe"}) do
                            local t = LP:FindFirstChild("Inventory") and LP.Inventory:FindFirstChild(n)
                            if t then equipTool(t); break end
                        end
                    else
                        local best, bestDmg = nil, 0
                        for name, id in pairs(ToolsDamageIDs) do
                            local t = LP:FindFirstChild("Inventory") and LP.Inventory:FindFirstChild(name)
                            if t then
                                local dmg = tonumber(id:match("^(%d+)_")) or 0
                                if dmg > bestDmg then bestDmg = dmg; best = t end
                            end
                        end
                        if best then equipTool(best) end
                    end
                    task.wait(1)
                end
                local t = getAnyTool(false); unequipTool(t)
            end)
        end
    end
})

CombatTab:CreateSection("Trolling")
local bearTrapDropdown = CombatTab:CreateDropdown({
    Name = "Select Target Player",
    Options = {"None"},
    CurrentOption = {"None"},
    MultipleOptions = false,
    Flag = "BearTrapTarget",
    Callback = function(v) BearTrapTarget = v[1] or "None" end
})
CombatTab:CreateButton({
    Name = "Refresh Player List",
    Callback = function()
        local list = {"None"}
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP then table.insert(list, p.Name) end
        end
        bearTrapDropdown:Refresh(list, true)
        notify("Players", "Refreshed: " .. (#list - 1) .. " players found", 2)
    end
})
CombatTab:CreateToggle({
    Name = "Auto Bear Trap Target",
    CurrentValue = false,
    Flag = "BearTrapToggle",
    Callback = function(v) BearTrapEnabled = v end
})

-- AUTOMATION TAB
AutoTab:CreateSection("Woodcutting & Fishing")
AutoTab:CreateLabel("Hold an axe or chainsaw to use Chop Aura")
AutoTab:CreateToggle({
    Name = "Chop Aura",
    CurrentValue = false,
    Flag = "ChopAuraToggle",
    Callback = function(v) ChopAura.Enabled = v end
})
AutoTab:CreateSlider({
    Name = "Chop Range",
    Range = {5, 500},
    Increment = 5,
    Suffix = " studs",
    CurrentValue = 30,
    Flag = "ChopAuraRange",
    Callback = function(v) ChopAura.Range = v end
})
AutoTab:CreateSlider({
    Name = "Chop Interval",
    Range = {0.01, 1},
    Increment = 0.01,
    Suffix = " s",
    CurrentValue = 0.1,
    Flag = "ChopAuraInterval",
    Callback = function(v) ChopAura.Interval = v end
})
AutoTab:CreateSlider({
    Name = "Damage Multiplier",
    Range = {1, 50},
    Increment = 1,
    Suffix = "x",
    CurrentValue = 3,
    Flag = "ChopAuraDamage",
    Callback = function(v) ChopAura.DamageMulti = v end
})
AutoTab:CreateToggle({
    Name = "Auto Fishing (Legit)",
    CurrentValue = false,
    Flag = "FishingAuto",
    Callback = function(v) Fishing.Auto = v; if v then autoFishingLoop() end end
})
AutoTab:CreateToggle({
    Name = "No-Delay Fishing",
    CurrentValue = false,
    Flag = "FishingNoDelay",
    Callback = function(v) Fishing.NoDelay = v; if v then noDelayFishingLoop() end end
})
AutoTab:CreateToggle({
    Name = "Instant Fishing",
    CurrentValue = false,
    Flag = "FishingInstant",
    Callback = function(v) Fishing.Instant = v; if v then instantFishingLoop() end end
})

AutoTab:CreateSection("Food & Cooking")
AutoTab:CreateToggle({
    Name = "Auto Feed",
    CurrentValue = false,
    Flag = "AutoFeedToggle",
    Callback = function(v) AutoFeed.Enabled = v end
})
AutoTab:CreateDropdown({
    Name = "Select Foods",
    Options = {"Apple", "Berry", "Carrot", "Cake", "Chili", "Cooked Morsel", "Cooked Steak"},
    CurrentOption = {},
    MultipleOptions = true,
    Flag = "AutoFeedFoods",
    Callback = function(v) AutoFeed.Foods = v end
})
AutoTab:CreateSlider({
    Name = "Hunger Threshold",
    Range = {0, 100},
    Increment = 1,
    Suffix = "%",
    CurrentValue = 75,
    Flag = "AutoFeedThreshold",
    Callback = function(v) AutoFeed.Threshold = v end
})
AutoTab:CreateDropdown({
    Name = "Items to Cook",
    Options = {"Morsel", "Steak", "Ribs", "Salmon", "Mackerel"},
    CurrentOption = {},
    MultipleOptions = true,
    Flag = "AutoCookItems",
    Callback = function(v) AutoCook.Items = v end
})
AutoTab:CreateToggle({
    Name = "Auto Cook",
    CurrentValue = false,
    Flag = "AutoCookToggle",
    Callback = function(v) AutoCook.Enabled = v end
})
AutoTab:CreateToggle({
    Name = "Auto Bring Raw Meat to Campfire",
    CurrentValue = false,
    Flag = "AutoPullRawMeat",
    Callback = function(v) AutoPullRawMeat = v end
})

AutoTab:CreateSection("Crafting & Chests")
AutoTab:CreateInput({
    Name = "Craft Item Name",
    CurrentValue = "Shelf",
    PlaceholderText = "Enter item name...",
    RemoveTextAfterFocusLost = false,
    Flag = "CraftItemName",
    Callback = function(v) AutoCraft.ItemName = v end
})
AutoTab:CreateSlider({
    Name = "Craft Interval",
    Range = {1, 60},
    Increment = 1,
    Suffix = " s",
    CurrentValue = 5,
    Flag = "CraftInterval",
    Callback = function(v) AutoCraft.Interval = v end
})
AutoTab:CreateButton({
    Name = "Craft Once",
    Callback = function()
        pcall(function()
            ReplicatedStorage.RemoteEvents.CraftItem:InvokeServer(AutoCraft.ItemName)
            notify("Crafting", "Crafted: " .. AutoCraft.ItemName, 2)
        end)
    end
})
AutoTab:CreateToggle({
    Name = "Auto Craft",
    CurrentValue = false,
    Flag = "AutoCraftToggle",
    Callback = function(v) AutoCraft.Enabled = v end
})
AutoTab:CreateToggle({
    Name = "Auto Open All Chests",
    CurrentValue = false,
    Flag = "AutoOpenChest",
    Callback = function(v) AutoOpenChest = v end
})
AutoTab:CreateToggle({
    Name = "Chest Aura",
    CurrentValue = false,
    Flag = "ChestAura",
    Callback = function(v) ChestAura = v end
})
AutoTab:CreateSlider({
    Name = "Chest Aura Range",
    Range = {1, 200},
    Increment = 1,
    Suffix = " studs",
    CurrentValue = 50,
    Flag = "ChestAuraRange",
    Callback = function(v) ChestAuraRange = v end
})

AutoTab:CreateSection("Miscellaneous")
AutoTab:CreateToggle({
    Name = "Auto Stun Deer",
    CurrentValue = false,
    Flag = "AutoStunDeerToggle",
    Callback = function(v) AutoStunDeer = v end
})
AutoTab:CreateToggle({
    Name = "Auto Rescue All Children (Experimental)",
    CurrentValue = false,
    Flag = "AutoSaveChild",
    Callback = function(v) AutoSaveChild = v end
})

-- TELEPORT TAB
TeleportTab:CreateSection("Locations")
TeleportTab:CreateButton({
    Name = "Teleport to Campfire",
    Callback = function()
        local hrp = getHRP()
        if hrp then hrp.CFrame = CFrame.new(0.431, 15.776, -1.886) end
    end
})
TeleportTab:CreateButton({
    Name = "Teleport to Safe Zone (Sky)",
    Callback = function()
        local part = Workspace:FindFirstChild("SafeZonePart") or Instance.new("Part")
        part.Name = "SafeZonePart"
        part.Anchored = true; part.Size = Vector3.new(30, 3, 30); part.Position = Vector3.new(0, 350, 0)
        part.Parent = Workspace
        local hrp = getHRP()
        if hrp then hrp.CFrame = CFrame.new(0, 360, 0) end
    end
})
TeleportTab:CreateButton({
    Name = "Teleport to Merchant",
    Callback = function()
        local hrp = getHRP()
        if hrp then hrp.CFrame = CFrame.new(-37.08, 3.98, -16.33) end
    end
})
TeleportTab:CreateButton({
    Name = "Teleport Next to Fire",
    Callback = function()
        local hrp = getHRP()
        if hrp then hrp.CFrame = CFrame.new(-0.0967, 7.937, -0.178) end
    end
})
TeleportTab:CreateButton({
    Name = "Teleport to Random Tree",
    Callback = function()
        local hrp = getHRP()
        if not hrp then return end
        local map = Workspace:FindFirstChild("Map")
        if not map then return end
        local trees = {}
        for _, f in ipairs({map:FindFirstChild("Foliage"), map:FindFirstChild("Landmarks")}) do
            if f then
                for _, obj in ipairs(f:GetChildren()) do
                    if obj:IsA("Model") and obj.Name == "Small Tree" then
                        local trunk = obj:FindFirstChild("Trunk") or obj.PrimaryPart
                        if trunk then table.insert(trees, trunk) end
                    end
                end
            end
        end
        if #trees > 0 then
            local t = trees[math.random(1, #trees)]
            hrp.CFrame = CFrame.new(t.Position + Vector3.new(3, 0, 3))
        end
    end
})

TeleportTab:CreateSection("Entities & Chests")
local _, initialChildNames = getChildrenList()
local selectedChildName = initialChildNames[1] or "None"
local childDropdown = TeleportTab:CreateDropdown({
    Name = "Select Lost Child",
    Options = initialChildNames,
    CurrentOption = {selectedChildName},
    MultipleOptions = false,
    Flag = "ChildSelect",
    Callback = function(v) selectedChildName = v[1] or "None" end
})
TeleportTab:CreateButton({
    Name = "Refresh Children List",
    Callback = function()
        local _, names = getChildrenList()
        childDropdown:Refresh(names, true)
        notify("Children", "Found " .. (#names == 1 and names[1] == "None" and 0 or #names) .. " children", 2)
    end
})
TeleportTab:CreateButton({
    Name = "Teleport to Selected Child",
    Callback = function()
        if not selectedChildName or selectedChildName == "None" then
            notify("Warning", "Please select a child first", 3)
            return
        end
        local list, names = getChildrenList()
        for i, name in ipairs(names) do
            if name == selectedChildName then
                local part = list[i] and (list[i]:FindFirstChild("HumanoidRootPart") or list[i].PrimaryPart)
                if part then
                    local hrp = getHRP()
                    if hrp then hrp.CFrame = part.CFrame + Vector3.new(0, 5, 0) end
                end
                break
            end
        end
    end
})
TeleportTab:CreateButton({
    Name = "Teleport to Nearest Chest",
    Callback = function()
        local chests = getChests()
        local hrp = getHRP()
        if not hrp or #chests == 0 then notify("Chests", "No unopened chests nearby", 2); return end
        local nearest, minDist = nil, math.huge
        for _, chest in ipairs(chests) do
            local part = chest.PrimaryPart or chest:FindFirstChildWhichIsA("BasePart")
            if part then
                local dist = (hrp.Position - part.Position).Magnitude
                if dist < minDist then minDist = dist; nearest = part end
            end
        end
        if nearest then hrp.CFrame = nearest.CFrame + Vector3.new(0, 5, 0) end
    end
})

-- ITEM PULL TAB
PullTab:CreateSection("Pull Settings")
PullTab:CreateLabel("Tip: Do not stand directly inside the fire while pulling items")
PullTab:CreateSlider({
    Name = "Item Hold Delay",
    Range = {0.01, 0.3},
    Increment = 0.01,
    Suffix = " s",
    CurrentValue = 0.1,
    Flag = "PullDelaySlider",
    Callback = function(v) PullDelay = v end
})
PullTab:CreateDropdown({
    Name = "Pull Destination",
    Options = {"Self", "Campfire", "Crafting Bench"},
    CurrentOption = {"Self"},
    MultipleOptions = false,
    Flag = "PullTarget",
    Callback = function(v) PullConfig.Target = v[1] or "Self" end
})
PullTab:CreateSlider({
    Name = "Pull Interval",
    Range = {0.1, 5},
    Increment = 0.1,
    Suffix = " s",
    CurrentValue = 0.5,
    Flag = "PullSpeed",
    Callback = function(v) PullConfig.Speed = v end
})
PullTab:CreateToggle({
    Name = "Start Pulling Items",
    CurrentValue = false,
    Flag = "PullToggle",
    Callback = function(v)
        PullConfig.Enabled = v
        notify("Item Pull", v and "Pulling started" or "Pulling stopped", 3)
    end
})

PullTab:CreateSection("Select Items to Pull")
PullTab:CreateDropdown({
    Name = "Fuel Items",
    Options = {"Log", "Coal", "Fuel Canister", "Chair", "Biofuel"},
    CurrentOption = {},
    MultipleOptions = true,
    Flag = "PullFuel",
    Callback = function(v) PullConfig.SelectedFuel = v end
})
PullTab:CreateDropdown({
    Name = "Scrap Items",
    Options = {"Bolt", "Broken Fan", "Broken Microwave", "Old Radio", "Washing Machine", "Old Car Engine", "Tyre", "Sheet Metal"},
    CurrentOption = {},
    MultipleOptions = true,
    Flag = "PullScrap",
    Callback = function(v) PullConfig.SelectedScrap = v end
})
PullTab:CreateDropdown({
    Name = "Equipment & Weapons",
    Options = {"Revolver", "Rifle", "Leather Body", "Iron Body", "Revolver Ammo", "Rifle Ammo", "Giant Sack", "Good Sack", "Strong Axe", "Good Axe"},
    CurrentOption = {},
    MultipleOptions = true,
    Flag = "PullEquip",
    Callback = function(v) PullConfig.SelectedEquip = v end
})
PullTab:CreateDropdown({
    Name = "Food Items",
    Options = {"Apple", "Berry", "Carrot", "Cake", "Chili", "Cooked Morsel", "Cooked Steak", "Morsel", "Steak"},
    CurrentOption = {},
    MultipleOptions = true,
    Flag = "PullFood",
    Callback = function(v) PullConfig.SelectedFood = v end
})
PullTab:CreateDropdown({
    Name = "Medical Items",
    Options = {"Bandage", "MedKit"},
    CurrentOption = {},
    MultipleOptions = true,
    Flag = "PullMed",
    Callback = function(v) PullConfig.SelectedMed = v end
})

-- PLAYER TAB
PlayerTab:CreateSection("Movement & Utilities")
PlayerTab:CreateToggle({
    Name = "Enable WalkSpeed",
    CurrentValue = false,
    Flag = "SpeedToggle",
    Callback = function(v)
        SpeedEnabled = v
        if not v and Humanoid then Humanoid.WalkSpeed = 16 end
    end
})
PlayerTab:CreateSlider({
    Name = "WalkSpeed Value",
    Range = {1, 150},
    Increment = 1,
    Suffix = " ws",
    CurrentValue = 16,
    Flag = "SpeedSlider",
    Callback = function(v) SpeedValue = v end
})
PlayerTab:CreateToggle({
    Name = "Infinite Jump",
    CurrentValue = false,
    Flag = "InfiniteJump",
    Callback = function(v)
        InfiniteJumpEnabled = v
        if v then
            if infiniteJumpConn then infiniteJumpConn:Disconnect() end
            infiniteJumpConn = UIS.JumpRequest:Connect(function()
                if not InfiniteJumpEnabled then return end
                local c = LP.Character
                if c then
                    local r = c:FindFirstChild("HumanoidRootPart")
                    if r then r.AssemblyLinearVelocity = Vector3.new(r.AssemblyLinearVelocity.X, 50, r.AssemblyLinearVelocity.Z) end
                end
            end)
        else
            if infiniteJumpConn then infiniteJumpConn:Disconnect(); infiniteJumpConn = nil end
        end
    end
})
PlayerTab:CreateToggle({
    Name = "Noclip",
    CurrentValue = false,
    Flag = "NoclipToggle",
    Callback = function(v) NoclipEnabled = v end
})
PlayerTab:CreateToggle({
    Name = "Instant Interact",
    CurrentValue = false,
    Flag = "InstantInteract",
    Callback = function(v) InstantInteract = v end
})
PlayerTab:CreateToggle({
    Name = "Anti-AFK",
    CurrentValue = false,
    Flag = "AntiAFK",
    Callback = function(v)
        AntiAFKEnabled = v
        if v then
            if antiAFKConn then antiAFKConn:Disconnect() end
            antiAFKConn = LP.Idled:Connect(function()
                if not AntiAFKEnabled then return end
                local vu = game:GetService("VirtualUser")
                vu:Button2Down(Vector2.new(0, 0), workspace.CurrentCamera.CFrame)
                task.wait(1)
                vu:Button2Up(Vector2.new(0, 0), workspace.CurrentCamera.CFrame)
            end)
        else
            if antiAFKConn then antiAFKConn:Disconnect(); antiAFKConn = nil end
        end
    end
})

PlayerTab:CreateSection("Flight")
PlayerTab:CreateSlider({
    Name = "Fly Speed",
    Range = {1, 20},
    Increment = 1,
    CurrentValue = 1,
    Flag = "FlySpeed",
    Callback = function(v) FlySpeed = v end
})
PlayerTab:CreateButton({
    Name = "Load External Fly Script",
    Callback = function()
        pcall(function()
            loadstring(game:HttpGet("https://raw.githubusercontent.com/kongbaNB/9178/refs/heads/main/fly.lua"))()
        end)
        notify("Flight", "Attempted to load external fly script", 2)
    end
})

-- VISUALS TAB
VisualTab:CreateSection("ESP")
VisualTab:CreateToggle({
    Name = "Item ESP",
    CurrentValue = false,
    Flag = "ESPItemsToggle",
    Callback = function(v) ESP.ItemsEnabled = v end
})
VisualTab:CreateDropdown({
    Name = "Select ESP Items",
    Options = {"Log", "Bolt", "Coal", "Chest", "Rifle", "Bandage", "Chair", "Tyre"},
    CurrentOption = {},
    MultipleOptions = true,
    Flag = "ESPItems",
    Callback = function(v)
        ESP.SelectedItems = {}
        for _, item in ipairs(v) do
            ESP.SelectedItems[item] = true
        end
    end
})
VisualTab:CreateToggle({
    Name = "Children ESP",
    CurrentValue = false,
    Flag = "KidESP",
    Callback = function(v)
        KidESPEnabled = v
        ESP.MobsEnabled = v
        if not v then
            for _, gui in pairs(kidESPData) do if gui then gui:Destroy() end end
            kidESPData = {}
        end
    end
})

VisualTab:CreateSection("Environment")
VisualTab:CreateToggle({
    Name = "Fullbright",
    CurrentValue = false,
    Flag = "Fullbright",
    Callback = function(v)
        FullbrightEnabled = v
        if v then
            Lighting.Brightness = 2; Lighting.Ambient = Color3.new(1, 1, 1); Lighting.OutdoorAmbient = Color3.new(1, 1, 1)
            Lighting.ShadowSoftness = 0; Lighting.GlobalShadows = false
        else
            Lighting.Brightness = 1; Lighting.Ambient = Color3.new(0, 0, 0); Lighting.OutdoorAmbient = Color3.new(0.7, 0.7, 0.7)
            Lighting.GlobalShadows = true
        end
    end
})
VisualTab:CreateToggle({
    Name = "Disable Fog",
    CurrentValue = false,
    Flag = "DisableFog",
    Callback = function(v)
        DisableFogEnabled = v
        Lighting.FogEnd = v and 100000 or 1000
    end
})
VisualTab:CreateToggle({
    Name = "Disable Campfire Night Effect",
    CurrentValue = false,
    Flag = "DisableCampfireEffect",
    Callback = function(v)
        DisableCampfireEffect = v
        local cc = Lighting:FindFirstChild("ColorCorrection")
        if cc then cc.Enabled = not v end
    end
})
VisualTab:CreateToggle({
    Name = "Night Vision",
    CurrentValue = false,
    Flag = "NightVision",
    Callback = function(v)
        NightVisionEnabled = v
        if v then
            Lighting.Ambient = Color3.new(1, 1, 1); Lighting.ColorShift_Bottom = Color3.new(1, 1, 1); Lighting.ColorShift_Top = Color3.new(1, 1, 1)
            Lighting.FogEnd = 100000; Lighting.FogStart = 100000; Lighting.Brightness = 1; Lighting.GlobalShadows = false; Lighting.OutdoorAmbient = Color3.new(1, 1, 1); Lighting.ClockTime = 12
        else
            Lighting.Ambient = Color3.new(0, 0, 0); Lighting.ColorShift_Bottom = Color3.new(0, 0, 0); Lighting.ColorShift_Top = Color3.new(0, 0, 0)
            Lighting.FogEnd = 1000; Lighting.FogStart = 0; Lighting.Brightness = 1; Lighting.GlobalShadows = true; Lighting.OutdoorAmbient = Color3.new(0.7, 0.7, 0.7)
        end
    end
})

-- FUN TAB
FunTab:CreateSection("Auto Planting")
FunTab:CreateDropdown({
    Name = "Planting Shape",
    Options = {"Square", "Circle", "In Place"},
    CurrentOption = {"Square"},
    MultipleOptions = false,
    Flag = "PlantShape",
    Callback = function(v) AutoPlant.Shape = PlantShapeMap[v[1]] or "square" end
})
FunTab:CreateSlider({
    Name = "Planting Size",
    Range = {10, 500},
    Increment = 5,
    Suffix = " studs",
    CurrentValue = 80,
    Flag = "PlantSize",
    Callback = function(v) AutoPlant.Size = v end
})
FunTab:CreateSlider({
    Name = "Planting Height",
    Range = {0, 50},
    Increment = 1,
    Suffix = " studs",
    CurrentValue = 3,
    Flag = "PlantHeight",
    Callback = function(v) AutoPlant.Height = v end
})
FunTab:CreateSlider({
    Name = "Sapling Spacing",
    Range = {0.5, 10},
    Increment = 0.5,
    Suffix = " studs",
    CurrentValue = 1,
    Flag = "PlantSpacing",
    Callback = function(v) AutoPlant.Spacing = v end
})
FunTab:CreateSlider({
    Name = "Planting Delay",
    Range = {0.1, 10},
    Increment = 0.1,
    Suffix = " s",
    CurrentValue = 1,
    Flag = "PlantDelay",
    Callback = function(v) AutoPlant.Delay = v end
})
FunTab:CreateToggle({
    Name = "Auto Plant Saplings",
    CurrentValue = false,
    Flag = "AutoPlantToggle",
    Callback = function(v)
        AutoPlant.Enabled = v
        if v then saplingPositions = genPlantPos(); currentSaplingIndex = 1 end
    end
})

FunTab:CreateSection("Log Patterns & Emotes")
FunTab:CreateDropdown({
    Name = "Pattern Shape",
    Options = {"Sphere", "Star / Necklace", "Meteor"},
    CurrentOption = {"Sphere"},
    MultipleOptions = false,
    Flag = "PatternType",
    Callback = function(v) FunPattern.Pattern = PatternMap[v[1]] or "sphere" end
})
FunTab:CreateSlider({
    Name = "Pattern Radius",
    Range = {10, 500},
    Increment = 5,
    Suffix = " studs",
    CurrentValue = 75,
    Flag = "PatternRadius",
    Callback = function(v) FunPattern.Radius = v end
})
FunTab:CreateSlider({
    Name = "Rotation Speed",
    Range = {1, 20},
    Increment = 1,
    CurrentValue = 5,
    Flag = "PatternSpeed",
    Callback = function(v) FunPattern.Speed = v end
})
FunTab:CreateToggle({
    Name = "Enable Log Pattern",
    CurrentValue = false,
    Flag = "AutoPatternToggle",
    Callback = function(v) FunPattern.Enabled = v end
})
FunTab:CreateButton({
    Name = "Give R15 Emote Tool",
    Callback = function()
        notify("Emote", "Equipping tool...", 2)
        loadAnimationTool()
    end
})

-- MAP LOADER TAB
MapTab:CreateSection("Spiral Map Scanner")
MapTab:CreateLabel("Scans the map in an expanding aerial spiral from the campfire")
MapTab:CreateLabel("Automatically loads all unrendered chunks/regions")
MapTab:CreateSlider({
    Name = "Scan Speed",
    Range = {0.1, 3},
    Increment = 0.1,
    CurrentValue = 0.8,
    Flag = "MapLoadSpeedSlider",
    Callback = function(v) MapLoadSpeed = v end
})
MapTab:CreateButton({
    Name = "Start Map Scan",
    Callback = function()
        if mapLoadRunning then notify("Map Loader", "Already scanning!", 2); return end
        mapLoadRunning = true
        mapLoadLoop()
        notify("Map Loader", "Started aerial spiral scan", 3)
    end
})
MapTab:CreateButton({
    Name = "Stop Scan & Return to Campfire",
    Callback = function()
        mapLoadRunning = false
        notify("Map Loader", "Stopped, returning to campfire", 2)
    end
})

-- =====================================================================
-- BACKGROUND LOOPS
-- =====================================================================

-- Kill Aura Loop
task.spawn(function()
    while true do
        if KillAura.Enabled then
            local char = LP.Character
            if char then
                local hrp = char:FindFirstChild("HumanoidRootPart")
                if hrp then
                    local tool = nil
                    for _, child in ipairs(char:GetChildren()) do
                        if child:IsA("Tool") then
                            tool = child
                            break
                        end
                    end
                    if not tool then
                        tool = getAnyTool(false)
                        if tool then
                            equipTool(tool)
                            task.wait(0.15)
                        end
                    end
                    if tool and Workspace:FindFirstChild("Characters") then
                        for _, target in ipairs(Workspace.Characters:GetChildren()) do
                            if target:IsA("Model") and target:FindFirstChild("HumanoidRootPart") and target:FindFirstChild("HitRegisters") and target ~= char then
                                local dist = (hrp.Position - target.HumanoidRootPart.Position).Magnitude
                                if KillAura.Method == "Full Map" or dist <= KillAura.Range then
                                    for i = 1, ChopAura.DamageMulti do
                                        pcall(function()
                                            ReplicatedStorage.RemoteEvents.ToolDamageObject:InvokeServer(target, tool, true, hrp.CFrame)
                                        end)
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
        task.wait(0.05)
    end
end)

-- Chop Aura Loop
task.spawn(function()
    while true do
        if ChopAura.Enabled then
            local char = LP.Character
            if char then
                local hrp = char:FindFirstChild("HumanoidRootPart")
                local toolHandle = char:FindFirstChild("ToolHandle")
                if hrp and toolHandle then
                    local tool = toolHandle:FindFirstChild("OriginalItem") and toolHandle.OriginalItem.Value
                    if tool and ({["Old Axe"] = true, ["Good Axe"] = true, ["Strong Axe"] = true, ["Chainsaw"] = true, ["Stone Axe"] = true, ["Iron Axe"] = true})[tool.Name] then
                        if chopStartTime == 0 then chopStartTime = tick() end
                        local function chopFolder(folder)
                            if not folder then return end
                            for _, tree in next, folder:GetChildren() do
                                if tree:IsA("Model") and ({["Small Tree"] = true, ["TreeBig1"] = true, ["TreeBig2"] = true, ["TreeBig3"] = true})[tree.Name] and tree:FindFirstChild("HitRegisters") then
                                    local trunk = tree:FindFirstChild("Trunk") or tree:FindFirstChild("HumanoidRootPart") or tree.PrimaryPart
                                    if trunk and (hrp.Position - trunk.Position).Magnitude <= ChopAura.Range then
                                        for i = 1, ChopAura.DamageMulti do
                                            pcall(function()
                                                ReplicatedStorage:WaitForChild("RemoteEvents"):WaitForChild("ToolDamageObject"):InvokeServer(tree, tool, true, hrp.CFrame)
                                            end)
                                        end
                                    end
                                end
                            end
                        end
                        local map = Workspace:FindFirstChild("Map")
                        if map then
                            chopFolder(map:FindFirstChild("Foliage"))
                            chopFolder(map:FindFirstChild("Landmarks"))
                        end
                        chopCount = chopCount + 1
                        local now = tick()
                        if now - lastChopNotifyTime >= 2 then
                            notify("Chop Aura", "Chopped " .. chopCount .. " times", 2)
                            lastChopNotifyTime = now
                        end
                    end
                else
                    local now = tick()
                    if now - lastNoToolNotifyTime >= 3 then
                        notify("Chop Aura", "Please equip a woodcutting tool!", 3)
                        lastNoToolNotifyTime = now
                    end
                    chopCount = 0
                    chopStartTime = 0
                end
            end
        else
            if chopCount > 0 then
                notify("Chop Aura", "Total chops: " .. chopCount, 3)
                chopCount = 0
                chopStartTime = 0
            end
        end
        task.wait(ChopAura.Interval)
    end
end)

-- Heartbeat Loop
RunService.Heartbeat:Connect(function()
    local char = LP.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if SpeedEnabled and hum then hum.WalkSpeed = SpeedValue end
    if GodMode then
        pcall(function()
            ReplicatedStorage.RemoteEvents.DamagePlayer:FireServer(-math.huge)
        end)
    end
    if CollisionBox.Show then
        for _, m in ipairs(Workspace:GetDescendants()) do
            if m:IsA("Model") and m:FindFirstChild("HumanoidRootPart") then updateHitbox(m) end
        end
    end
    if ESP.MobsEnabled or KidESPEnabled then updateKidESP() end
end)

-- Main Automation Loop
task.spawn(function()
    while true do
        if AutoFeed.Enabled then
            local function getHunger()
                local gui = LP:FindFirstChild("PlayerGui") and LP.PlayerGui:FindFirstChild("Interface") and LP.PlayerGui.Interface:FindFirstChild("StatBars") and LP.PlayerGui.Interface.StatBars:FindFirstChild("HungerBar")
                return gui and math.floor(gui.Bar.Size.X.Scale * 100) or 100
            end
            if getHunger() <= AutoFeed.Threshold and Workspace:FindFirstChild("Items") then
                for _, food in ipairs(AutoFeed.Foods) do
                    for _, item in ipairs(Workspace.Items:GetChildren()) do
                        if item.Name == food then
                            pcall(function()
                                ReplicatedStorage.RemoteEvents.RequestConsumeItem:InvokeServer(item)
                            end)
                            break
                        end
                    end
                end
            end
        end
        if AutoCook.Enabled and Workspace:FindFirstChild("Items") then
            for _, item in ipairs(Workspace.Items:GetChildren()) do
                if table.find(AutoCook.Items, item.Name) then
                    moveItemToPos(item, Vector3.new(1.4, 25.9, -0.9))
                end
            end
        end
        if AutoCraft.Enabled then
            pcall(function()
                ReplicatedStorage.RemoteEvents.CraftItem:InvokeServer(AutoCraft.ItemName)
            end)
            task.wait(AutoCraft.Interval)
        end
        if PullConfig.Enabled and Workspace:FindFirstChild("Items") then
            notify("Item Pull", "Starting item pull...", 3)
            local all = {}
            local function gather(list)
                for _, en in ipairs(list) do
                    for _, item in ipairs(Workspace.Items:GetChildren()) do
                        if item.Name == en then table.insert(all, item) end
                    end
                end
            end
            gather(PullConfig.SelectedFuel)
            gather(PullConfig.SelectedScrap)
            gather(PullConfig.SelectedEquip)
            gather(PullConfig.SelectedFood)
            gather(PullConfig.SelectedMed)
            local total = #all
            local pulled = 0
            for _, item in ipairs(all) do
                if not PullConfig.Enabled then break end
                local target = getPullPos()
                moveItemToPos(item, target)
                pulled += 1
                if pulled % 10 == 0 then
                    notify("Item Pull", "Progress: " .. pulled .. " / " .. total .. " items", 3)
                end
                task.wait(math.max(0.05, PullConfig.Speed))
            end
            if total > 0 then
                notify("Item Pull", "Completed: Pulled " .. total .. " items", 3)
            end
            task.wait(1)
        end
        if AutoPullRawMeat and Workspace:FindFirstChild("Items") then
            for _, item in ipairs(Workspace.Items:GetChildren()) do
                if item.Name == "Morsel" or item.Name == "Steak" then
                    moveItemToPos(item, Vector3.new(1.4, 25.9, -0.9))
                end
            end
        end
        if AutoPlant.Enabled then
            if doPlant() then task.wait(AutoPlant.Delay) else task.wait(1) end
        end
        if FunPattern.Enabled and Workspace:FindFirstChild("Items") then
            local logs = {}
            for _, item in ipairs(Workspace.Items:GetChildren()) do
                if item.Name:lower():find("log") and item:IsA("Model") then
                    table.insert(logs, item)
                end
            end
            if #logs > 0 then
                local poses = genPattern(#logs)
                for i, log in ipairs(logs) do
                    local main = log:FindFirstChildWhichIsA("BasePart")
                    if main then
                        pcall(function()
                            main.CFrame = CFrame.new(poses[i] or poses[1])
                            main.AssemblyLinearVelocity = Vector3.zero
                        end)
                    end
                end
            end
        end
        if InstantInteract then
            for _, obj in ipairs(Workspace:GetDescendants()) do
                if obj:IsA("ProximityPrompt") then obj.HoldDuration = 0 end
            end
        end
        if AutoStunDeer then
            pcall(function()
                local remote = ReplicatedStorage:FindFirstChild("RemoteEvents") and ReplicatedStorage.RemoteEvents:FindFirstChild("DeerHitByTorch")
                local deer = Workspace:FindFirstChild("Characters") and Workspace.Characters:FindFirstChild("Deer")
                if remote and deer then remote:InvokeServer(deer) end
            end)
        end
        if Fishing.Instant then
            pcall(function()
                local r = ReplicatedStorage:FindFirstChild("RemoteEvents") and ReplicatedStorage.RemoteEvents:FindFirstChild("FinishFishing")
                if r then r:FireServer(true) end
            end)
        end
        if NoclipEnabled then
            local c = LP.Character
            if c then
                for _, p in ipairs(c:GetDescendants()) do
                    if p:IsA("BasePart") then p.CanCollide = false end
                end
            end
        end
        if AutoSaveChild then
            local hrp = getHRP()
            if hrp then
                for _, child in ipairs(Workspace:GetDescendants()) do
                    if not AutoSaveChild then break end
                    if child:IsA("Model") and (child.Name:match("^Lost Child") or child.Name:match("Dino Kid") or child.Name:match("kraken") or child.Name:match("Squid") or child.Name:match("Koala")) then
                        local part = child:FindFirstChild("HumanoidRootPart") or child.PrimaryPart
                        if part then
                            hrp.CFrame = part.CFrame + Vector3.new(0, 5, 0)
                            task.wait(2)
                        end
                    end
                end
            end
        end
        if AutoOpenChest then
            local hrp = getHRP()
            if hrp then
                local original = hrp.CFrame
                local chests = getChests()
                for _, chest in ipairs(chests) do
                    if not AutoOpenChest then break end
                    local part = chest.PrimaryPart or chest:FindFirstChildWhichIsA("BasePart")
                    if part then
                        hrp.CFrame = part.CFrame + Vector3.new(0, 6, 0)
                        for _, prompt in ipairs(chestPrompts(chest)) do
                            pcall(function() fireproximityprompt(prompt, math.huge) end)
                        end
                        local t = tick()
                        while AutoOpenChest and tick() - t < 3 do task.wait() end
                    end
                end
                hrp.CFrame = original
            end
        end
        if ChestAura then
            local hrp = getHRP()
            if hrp then
                for _, obj in ipairs(Workspace:GetDescendants()) do
                    if obj:IsA("Model") and obj.Name:match("^Item Chest") then
                        local part = obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart")
                        if part and (hrp.Position - part.Position).Magnitude <= ChestAuraRange then
                            for _, prompt in ipairs(obj:GetDescendants()) do
                                if prompt:IsA("ProximityPrompt") then
                                    pcall(function() fireproximityprompt(prompt, math.huge) end)
                                end
                            end
                        end
                    end
                end
            end
        end
        if BearTrapEnabled then
            if BearTrapTarget == "None" then
                BearTrapEnabled = false
            else
                local target = Players:FindFirstChild(BearTrapTarget)
                if target and target.Character and target.Character:FindFirstChild("HumanoidRootPart") then
                    local tPos = target.Character.HumanoidRootPart.Position + Vector3.new(0, 1, 0)
                    local traps = {}
                    if Workspace:FindFirstChild("Structures") then
                        for _, s in ipairs(Workspace.Structures:GetChildren()) do
                            if s.Name:find("Bear Trap") then table.insert(traps, s) end
                        end
                    end
                    if Workspace:FindFirstChild("Items") then
                        for _, i in ipairs(Workspace.Items:GetChildren()) do
                            if i.Name:find("Bear Trap") then table.insert(traps, i) end
                        end
                    end
                    for _, trap in ipairs(traps) do
                        if not BearTrapEnabled then break end
                        if not trap.PrimaryPart then
                            for _, p in ipairs(trap:GetChildren()) do
                                if p:IsA("BasePart") then trap.PrimaryPart = p; break end
                            end
                        end
                        if trap.PrimaryPart then
                            pcall(function()
                                ReplicatedStorage.RemoteEvents.RequestStartDraggingItem:FireServer(trap)
                                trap:PivotTo(CFrame.new(tPos))
                                ReplicatedStorage.RemoteEvents.StopDraggingItem:FireServer(trap)
                                ReplicatedStorage.RemoteEvents.RequestSetTrap:FireServer(trap)
                            end)
                        end
                    end
                end
            end
        end
        task.wait(0.1)
    end
end)

-- God Mode Spams
task.spawn(function()
    while true do
        if godModeSpamActive then
            pcall(function()
                ReplicatedStorage.RemoteEvents.DamagePlayer:FireServer(0/0)
            end)
        end
        task.wait(0.1)
    end
end)

task.spawn(function()
    while true do
        if godModeSpamActive then
            pcall(function()
                ReplicatedStorage.RemoteEvents.AnalyticsTimeFirstPerson:FireServer(0, 60)
            end)
        end
        task.wait(1)
    end
end)

notify("BrN Hub", "Loaded successfully!", 5)
