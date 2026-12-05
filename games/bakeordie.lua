-- BrN Hub — Bake or Die
local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Window = Rayfield:CreateWindow({
    Name = "BrN Hub",
    Icon = 0,
    LoadingTitle = "BrN Hub",
    LoadingSubtitle = "Bake or Die",
    Theme = "Default",
    DisableRayfieldPrompts = false,
    DisableBuildWarnings = false,
    ConfigurationSaving = {
        Enabled = true,
        FolderName = "BrNHub_BakeOrDie",
        FileName = "Config"
    }
})

local get = cloneref or function(x) return x end
local Players = get(game:GetService("Players"))
local RunService = get(game:GetService("RunService"))
local Workspace = get(game:GetService("Workspace"))
local VirtualInputManager = get(game:GetService("VirtualInputManager"))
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

local function getRootPart(model)
    if not model or not model:IsA("Model") then return nil end
    return model:FindFirstChild("HumanoidRootPart")
        or model:FindFirstChild("Root")
        or model:FindFirstChild("Hitbox")
        or model.PrimaryPart
        or model:FindFirstChildWhichIsA("BasePart", true)
end

-- =====================================================================
-- ITEM CATEGORIES & COLLECTION HELPERS
-- =====================================================================
local CATEGORIES = {
    {
        name = "Medical",
        items = {
            { "First Aid Kit", "FirstAidKit" },
            { "Bandage", "Bandage" },
            { "Revive Kit", "ReviveKit" },
        },
    },
    {
        name = "Food",
        items = {
            { "Meat", "Meat" },
            { "Cactus Meat", "CactusMeat" },
            { "Explosive Meat", "ExplosiveMeat" },
            { "Rat Meat", "RatMeat" },
            { "Radioactive Rat Meat", "RadioactiveRatMeat" },
        },
    },
    {
        name = "Scrap",
        items = {
            { "Crushed Can", "CrushedCan" },
            { "Old Can", "OldCan" },
            { "Metal Gear", "MetalGear" },
            { "Gear", "Gear" },
            { "Nail", "Nail" },
            { "Nut", "Nut" },
            { "Broken Lantern", "BrokenLantern" },
            { "Broken Test Tube", "BrokenTestTube" },
            { "Metal Barrel", "MetalBarrel" },
            { "Wheel", "Wheel" },
            { "Wheelbarrow", "WheelBarrow" },
        },
    },
    {
        name = "Weapons",
        items = {
            { "Pistol", "Pistol" },
            { "Revolver", "Revolver" },
            { "SMG", "SMG" },
            { "Pump Shotgun", "PumpShotgun" },
            { "M4A1", "M4A1" },
            { "Exo Rifle", "ExoRifle" },
            { "Minigun", "Minigun" },
            { "Butcher Knife", "ButcherKnife" },
            { "Gladiator Sword", "GladiatorSword" },
            { "Explosive Launcher", "ExplosiveLauncher" },
        },
    },
    {
        name = "Furniture",
        items = {
            { "Wood Stool", "WoodStool" },
            { "Lamp", "Lamp" },
            { "Wood Chair", "WoodChair" },
            { "Rocking Chair", "RockingChair" },
            { "Vintage TV", "VintageTV" },
            { "Painting", "Painting" },
            { "Toaster", "Toaster" },
            { "Teapot", "Teapot" },
            { "Cracked Bell", "CrackedBell" },
            { "Skull", "Skull" },
        },
    },
}

local function collectByPatterns(patterns)
    local list = {}
    local folder = Workspace:FindFirstChild("Interactables")
    if folder then
        for _, obj in ipairs(folder:GetChildren()) do
            if obj:IsA("Model") then
                for _, pat in ipairs(patterns) do
                    if string.find(obj.Name, pat) then
                        if getRootPart(obj) then
                            table.insert(list, obj)
                        end
                        break
                    end
                end
            end
        end
    end
    return list
end

local function collectAllItems()
    local list = {}
    local folder = Workspace:FindFirstChild("Interactables")
    if folder then
        for _, obj in ipairs(folder:GetChildren()) do
            if obj:IsA("Model") and getRootPart(obj) then
                table.insert(list, obj)
            end
        end
    end
    return list
end

local function pullModels(targets)
    local hrp = getHRP()
    if not hrp then
        notify("Pull Items", "Character not found!", 3)
        return
    end
    if #targets == 0 then
        notify("Pull Items", "No matching items found!", 3)
        return
    end
    local basePos = hrp.Position + hrp.CFrame.LookVector * 4
    for i, model in ipairs(targets) do
        local root = getRootPart(model)
        if root then
            local angle = (i / #targets) * math.pi * 2
            local offset = Vector3.new(math.cos(angle) * 3, 0, math.sin(angle) * 3)
            pcall(function()
                model:PivotTo(CFrame.new(basePos + offset))
            end)
        end
    end
    notify("Pull Items", "Pulled " .. tostring(#targets) .. " items!", 3)
end

-- =====================================================================
-- ESP, PROMPTS & CRATE ACTIONS
-- =====================================================================
local lootEspEnabled = false
local lootEspConn = nil
local lootDrawings = {}

local function clearLootDrawings()
    for _, d in ipairs(lootDrawings) do
        pcall(function() d:Remove() end)
    end
    lootDrawings = {}
end

local function setLootESP(state)
    lootEspEnabled = state
    if state then
        if lootEspConn then lootEspConn:Disconnect() end
        lootEspConn = RunService.RenderStepped:Connect(function()
            for _, d in ipairs(lootDrawings) do
                pcall(function() d.Visible = false end)
            end
            if not lootEspEnabled then return end
            local hrp = getHRP()
            local cam = Workspace.CurrentCamera
            if not hrp or not cam then return end

            local i = 0
            for _, model in ipairs(collectAllItems()) do
                local root = getRootPart(model)
                if root then
                    local pos, onScreen = cam:WorldToViewportPoint(root.Position)
                    if onScreen then
                        i += 1
                        local d = lootDrawings[i]
                        if not d then
                            d = Drawing.new("Text")
                            d.Size = 16
                            d.Center = true
                            d.Outline = true
                            d.Color = Color3.fromRGB(255, 255, 255)
                            lootDrawings[i] = d
                        end
                        local dist = (hrp.Position - root.Position).Magnitude
                        d.Text = model.Name .. " [" .. tostring(math.floor(dist)) .. "m]"
                        d.Position = Vector2.new(pos.X, pos.Y)
                        d.Visible = true
                    end
                end
            end
        end)
    else
        if lootEspConn then lootEspConn:Disconnect(); lootEspConn = nil end
        clearLootDrawings()
    end
end

local function getScanRoot()
    local runtime = Workspace:FindFirstChild("Runtime")
    if runtime and runtime:FindFirstChild("LootPoints") then
        return runtime:FindFirstChild("LootPoints")
    end
    return Workspace
end

local function firePromptSafe(prompt)
    pcall(function()
        if prompt.HoldDuration and prompt.HoldDuration > 0 then
            prompt.HoldDuration = 0
        end
    end)
    if fireproximityprompt then
        pcall(function() fireproximityprompt(prompt) end)
        pcall(function() fireproximityprompt(prompt, 1) end)
    end
end

local function fireAllPrompts(filterFunc)
    local count = 0
    for _, obj in ipairs(getScanRoot():GetDescendants()) do
        if obj:IsA("ProximityPrompt") then
            if not filterFunc or filterFunc(obj) then
                count += 1
                firePromptSafe(obj)
            end
        end
    end
    return count
end

local autoInteractEnabled = false
local interactSpeed = 0.5
local autoInteractAcc = 0

RunService.Heartbeat:Connect(function(dt)
    if not autoInteractEnabled then return end
    autoInteractAcc += dt
    if autoInteractAcc < interactSpeed then return end
    autoInteractAcc = 0
    pcall(function()
        VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.E, false, game)
        VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.E, false, game)
    end)
end)

local instantInteractEnabled = false
local holdOriginals = {}
local instantConn = nil

local function applyInstantPrompt(obj)
    if obj:IsA("ProximityPrompt") and obj.HoldDuration > 0 then
        if holdOriginals[obj] == nil then
            holdOriginals[obj] = obj.HoldDuration
        end
        pcall(function() obj.HoldDuration = 0 end)
    end
end

local function setInstantInteract(state)
    instantInteractEnabled = state
    if state then
        for _, obj in ipairs(Workspace:GetDescendants()) do
            applyInstantPrompt(obj)
        end
        instantConn = Workspace.DescendantAdded:Connect(function(obj)
            if instantInteractEnabled then
                task.defer(applyInstantPrompt, obj)
            end
        end)
    else
        if instantConn then instantConn:Disconnect(); instantConn = nil end
        for obj, dur in pairs(holdOriginals) do
            pcall(function()
                if obj and obj.Parent then
                    obj.HoldDuration = dur
                end
            end)
        end
        table.clear(holdOriginals)
    end
end

local crateOpening = false

local function openCratesSequentially(filterFunc, label)
    if crateOpening then
        notify("Crates", "Already opening crates, please wait!", 3)
        return
    end
    local hrp = getHRP()
    if not hrp then
        notify("Crates", "Character not found!", 3)
        return
    end

    local prompts = {}
    for _, obj in ipairs(getScanRoot():GetDescendants()) do
        if obj:IsA("ProximityPrompt") and filterFunc(obj) then
            local model = obj:FindFirstAncestorOfClass("Model")
            local root = model and getRootPart(model)
            if root then
                table.insert(prompts, { prompt = obj, root = root })
            end
        end
    end

    if #prompts == 0 then
        notify("Crates", "No " .. label .. " found!", 3)
        return
    end

    crateOpening = true
    local prevInstant = instantInteractEnabled
    setInstantInteract(true)
    local origin = hrp.CFrame
    local cam = Workspace.CurrentCamera
    local oldCamType = cam and cam.CameraType
    local oldCamCFrame = cam and cam.CFrame

    task.spawn(function()
        local count = 0
        for _, entry in ipairs(prompts) do
            local curHRP = getHRP()
            if not curHRP then break end
            pcall(function()
                curHRP.CFrame = entry.root.CFrame + Vector3.new(0, 2, 0)
            end)
            task.wait(0.1)
            pcall(function()
                local curCam = Workspace.CurrentCamera
                if curCam then
                    curCam.CameraType = Enum.CameraType.Scriptable
                    local eyePos = entry.root.Position + Vector3.new(0, 6, 0)
                    curCam.CFrame = CFrame.lookAt(eyePos, entry.root.Position)
                end
            end)
            task.wait(0.1)
            firePromptSafe(entry.prompt)
            count += 1
            task.wait(1)
        end

        pcall(function()
            local curCam = Workspace.CurrentCamera
            if curCam and oldCamType then
                curCam.CameraType = oldCamType
                if oldCamCFrame then curCam.CFrame = oldCamCFrame end
            end
        end)
        pcall(function()
            local curHRP = getHRP()
            if curHRP then curHRP.CFrame = origin end
        end)
        setInstantInteract(prevInstant)
        crateOpening = false
        notify("Crates", "Opened " .. tostring(count) .. " " .. label .. " and returned!", 3)
    end)
end

local function tpNearestWeaponCrate()
    local hrp = getHRP()
    if not hrp then
        notify("Weapon Crate", "Character not found!", 3)
        return
    end
    local nearest, nearestDist = nil, math.huge
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("Model") and string.find(obj.Name, "WeaponCrate") then
            local root = getRootPart(obj)
            if root then
                local dist = (root.Position - hrp.Position).Magnitude
                if dist < nearestDist then
                    nearestDist = dist
                    nearest = root
                end
            end
        end
    end
    if not nearest then
        notify("Weapon Crate", "No WeaponCrate found!", 3)
        return
    end
    hrp.CFrame = nearest.CFrame + Vector3.new(0, 3, 0)
    notify("Weapon Crate", "Teleported to nearest WeaponCrate!", 3)
end

-- =====================================================================
-- RAYFIELD TABS & ELEMENTS
-- =====================================================================
local InfoTab = Window:CreateTab("Info", "info")
local MainTab = Window:CreateTab("Main", "package")
local ItemsTab = Window:CreateTab("Items", "layers")

-- INFO TAB
InfoTab:CreateSection("Hub Information")
InfoTab:CreateLabel("BrN Hub — Bake or Die")
InfoTab:CreateButton({
    Name = "Unload BrN Hub",
    Callback = function()
        autoInteractEnabled = false
        setLootESP(false)
        setInstantInteract(false)
        Rayfield:Destroy()
    end
})

-- MAIN TAB
MainTab:CreateSection("Visuals & Pull")
MainTab:CreateToggle({
    Name = "Loot ESP (Interactables)",
    CurrentValue = false,
    Flag = "LootESPToggle",
    Callback = function(v)
        setLootESP(v)
        notify("Loot ESP", v and "Enabled" or "Disabled", 2)
    end
})

MainTab:CreateButton({
    Name = "Pull All Items",
    Callback = function()
        pullModels(collectAllItems())
    end
})

MainTab:CreateSection("Interactions & Crates")
MainTab:CreateToggle({
    Name = "Auto Interact (Press E)",
    CurrentValue = false,
    Flag = "AutoInteractToggle",
    Callback = function(v)
        autoInteractEnabled = v
        notify("Auto Interact", v and "Enabled" or "Disabled", 2)
    end
})

MainTab:CreateSlider({
    Name = "Interact Speed",
    Range = {0.1, 5},
    Increment = 0.1,
    Suffix = "s",
    CurrentValue = 0.5,
    Flag = "InteractSpeedSlider",
    Callback = function(v)
        interactSpeed = v
    end
})

MainTab:CreateToggle({
    Name = "Instant Interact (Zero Hold)",
    CurrentValue = false,
    Flag = "InstantInteractToggle",
    Callback = function(v)
        if not v and crateOpening then
            notify("Instant Interact", "Cannot disable while opening crates!", 3)
            return
        end
        setInstantInteract(v)
        notify("Instant Interact", v and "Enabled" or "Disabled", 2)
    end
})

MainTab:CreateButton({
    Name = "Fire All Prompts Once",
    Callback = function()
        local count = fireAllPrompts()
        notify("Interact", "Triggered " .. tostring(count) .. " prompts!", 3)
    end
})

MainTab:CreateButton({
    Name = "Open All Supply Crates",
    Callback = function()
        openCratesSequentially(function(prompt)
            local model = prompt:FindFirstAncestorOfClass("Model")
            return model ~= nil and string.find(model.Name, "Crate") ~= nil
        end, "crates")
    end
})

MainTab:CreateButton({
    Name = "Open All Weapon Crates",
    Callback = function()
        openCratesSequentially(function(prompt)
            local model = prompt:FindFirstAncestorOfClass("Model")
            return model ~= nil and string.find(model.Name, "WeaponCrate") ~= nil
        end, "weapon crates")
    end
})

MainTab:CreateButton({
    Name = "Teleport to Nearest Weapon Crate",
    Callback = tpNearestWeaponCrate
})

-- ITEMS TAB (CATEGORIES)
for idx, category in ipairs(CATEGORIES) do
    ItemsTab:CreateSection(category.name .. " Items")
    local displayList = {}
    local nameMap = {}
    local selectedItems = {}

    for _, pair in ipairs(category.items) do
        table.insert(displayList, pair[1])
        nameMap[pair[1]] = pair[2]
    end

    ItemsTab:CreateDropdown({
        Name = "Select " .. category.name .. " Items",
        Options = displayList,
        CurrentOption = {},
        MultipleOptions = true,
        Flag = "CategoryDropdown_" .. tostring(idx),
        Callback = function(options)
            selectedItems = options or {}
        end
    })

    ItemsTab:CreateButton({
        Name = "Pull Selected " .. category.name,
        Callback = function()
            local patterns = {}
            for _, display in ipairs(selectedItems) do
                if nameMap[display] then
                    table.insert(patterns, nameMap[display])
                end
            end
            if #patterns == 0 then
                notify("Pull Items", "Select at least one item first!", 3)
                return
            end
            pullModels(collectByPatterns(patterns))
        end
    })
end

notify("BrN Hub", "Loaded successfully!", 4)
