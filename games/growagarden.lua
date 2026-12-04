-- BrN Hub — Grow a Garden
local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Window = Rayfield:CreateWindow({
    Name = "BrN Hub",
    Icon = 0,
    LoadingTitle = "BrN Hub",
    LoadingSubtitle = "Grow a Garden",
    Theme = "Default",
    DisableRayfieldPrompts = false,
    DisableBuildWarnings = false,
    ConfigurationSaving = {
        Enabled = true,
        FolderName = "BrNHub_GrowAGarden",
        FileName = "Config"
    }
})

local get = cloneref or function(x) return x end
local Players = get(game:GetService("Players"))
local ReplicatedStorage = get(game:GetService("ReplicatedStorage"))
local Workspace = get(game:GetService("Workspace"))
local LocalPlayer = Players.LocalPlayer

local function notify(title, content, duration)
    Rayfield:Notify({
        Title = title or "BrN Hub",
        Content = content,
        Duration = duration or 3,
        Image = 0
    })
end

local function getCharacter()
    return LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
end

local function getHRP()
    local char = LocalPlayer.Character
    return char and char:FindFirstChild("HumanoidRootPart")
end

local function getHumanoid()
    local char = LocalPlayer.Character
    return char and char:FindFirstChildOfClass("Humanoid")
end

-- =====================================================================
-- LUCK HOOKS (BEST EFFORT)
-- =====================================================================
pcall(function()
    local modulesFolder = ReplicatedStorage:FindFirstChild("Modules")
    local dataFolder = ReplicatedStorage:FindFirstChild("Data")

    if modulesFolder and modulesFolder:FindFirstChild("PlayerLuck") then
        local playerLuck = require(modulesFolder.PlayerLuck)
        if hookfunction and playerLuck.GetLuck then
            hookfunction(playerLuck.GetLuck, function()
                return math.huge
            end)
        end
        if hookfunction and playerLuck.GetModifiers then
            hookfunction(playerLuck.GetModifiers, function()
                return {{ Name = "BrN_Luck", Modifier = math.huge }}
            end)
        end
    end

    if dataFolder and dataFolder:FindFirstChild("SessionTimeLuckData") then
        local luckData = require(dataFolder.SessionTimeLuckData)
        if luckData and luckData.Timer then
            for _, item in ipairs(luckData.Timer) do
                if type(item) == "table" and item.Luck then
                    item.Luck = math.huge
                end
            end
        end
    end

    if modulesFolder and modulesFolder:FindFirstChild("SessionTimeLuckController") then
        local luckController = require(modulesFolder.SessionTimeLuckController)
        if hookfunction and luckController.GetCurrentLuck then
            hookfunction(luckController.GetCurrentLuck, function()
                return math.huge
            end)
        end
    end
end)

-- =====================================================================
-- SHOP ITEMS (SEEDS & GEAR)
-- =====================================================================
local seedList = {}
local gearList = {}
local selectedSeed = ""
local selectedGear = ""

local playerGui = LocalPlayer:FindFirstChild("PlayerGui")
if playerGui then
    pcall(function()
        local seedShop = playerGui:FindFirstChild("Seed_Shop")
        local scroll = seedShop and seedShop:FindFirstChild("Frame") and seedShop.Frame:FindFirstChild("ScrollingFrame")
        if scroll then
            for _, item in ipairs(scroll:GetChildren()) do
                if item:IsA("Frame") and not string.find(item.Name, "Padding") then
                    table.insert(seedList, item.Name)
                end
            end
        end
    end)

    pcall(function()
        local gearShop = playerGui:FindFirstChild("Gear_Shop")
        local scroll = gearShop and gearShop:FindFirstChild("Frame") and gearShop.Frame:FindFirstChild("ScrollingFrame")
        if scroll then
            for _, item in ipairs(scroll:GetChildren()) do
                if item:IsA("Frame") and not string.find(item.Name, "_") then
                    table.insert(gearList, item.Name)
                end
            end
        end
    end)
end

if #seedList == 0 then table.insert(seedList, "No Seeds Found") end
if #gearList == 0 then table.insert(gearList, "No Gear Found") end

selectedSeed = seedList[1] ~= "No Seeds Found" and seedList[1] or ""
selectedGear = gearList[1] ~= "No Gear Found" and gearList[1] or ""

-- =====================================================================
-- STATES & LOOPS
-- =====================================================================
local autoCollect = false
local autoSell = false
local autoPlant = false
local autoBuySeed = false
local autoBuyGear = false

task.spawn(function()
    while true do
        if autoCollect then
            pcall(function()
                local farmFolder = Workspace:FindFirstChild("Farm")
                local hum = getHumanoid()
                if farmFolder and hum then
                    for _, plot in ipairs(farmFolder:GetChildren()) do
                        local important = plot:FindFirstChild("Important")
                        local ownerVal = important and important:FindFirstChild("Data") and important.Data:FindFirstChild("Owner")
                        if ownerVal and ownerVal.Value == LocalPlayer.Name then
                            local plantsPhysical = important:FindFirstChild("Plants_Physical")
                            if plantsPhysical then
                                for _, prompt in ipairs(plantsPhysical:GetDescendants()) do
                                    if not autoCollect then break end
                                    if prompt:IsA("ProximityPrompt") and prompt.Parent and prompt.Parent:IsA("BasePart") then
                                        hum:MoveTo(prompt.Parent.Position)
                                        if fireproximityprompt then
                                            fireproximityprompt(prompt)
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end)
        end
        task.wait(0.15)
    end
end)

task.spawn(function()
    while true do
        if autoSell then
            pcall(function()
                local backpack = LocalPlayer:FindFirstChild("Backpack")
                local hrp = getHRP()
                local gameEvents = ReplicatedStorage:FindFirstChild("GameEvents")
                if backpack and hrp and gameEvents and #backpack:GetChildren() > 20 then
                    local oldCF = hrp.CFrame
                    local npcs = Workspace:FindFirstChild("NPCS")
                    local sellStands = npcs and npcs:FindFirstChild("Sell Stands")
                    local shopStand = sellStands and sellStands:FindFirstChild("Shop Stand")
                    if shopStand and shopStand:IsA("BasePart") then
                        hrp.CFrame = shopStand.CFrame * CFrame.new(0, 0, 3)
                        task.wait(0.5)
                    end
                    if gameEvents:FindFirstChild("Sell_Item") then
                        gameEvents.Sell_Item:FireServer()
                    end
                    if gameEvents:FindFirstChild("Sell_Inventory") then
                        gameEvents.Sell_Inventory:FireServer()
                    end
                    task.wait(1)
                    if getHRP() then
                        getHRP().CFrame = oldCF
                    end
                end
            end)
        end
        task.wait(0.5)
    end
end)

task.spawn(function()
    while true do
        if autoPlant then
            pcall(function()
                local char = LocalPlayer.Character
                local hrp = getHRP()
                local hum = getHumanoid()
                local backpack = LocalPlayer:FindFirstChild("Backpack")
                local gameEvents = ReplicatedStorage:FindFirstChild("GameEvents")
                if char and hrp and hum and backpack and gameEvents and gameEvents:FindFirstChild("Plant_RE") then
                    local seedName, tool
                    for _, container in ipairs({char, backpack}) do
                        for _, item in ipairs(container:GetChildren()) do
                            if item:IsA("Tool") and string.find(item.Name, "Seed") then
                                seedName = item.Name:match("^(.-) Seed")
                                tool = item
                                break
                            end
                        end
                        if tool then break end
                    end
                    if tool and seedName then
                        if tool.Parent == backpack then
                            hum:EquipTool(tool)
                        end
                        local pos = Vector3.new(math.floor(hrp.Position.X), 0.1, math.floor(hrp.Position.Z))
                        gameEvents.Plant_RE:FireServer(pos, seedName)
                    end
                end
            end)
        end
        task.wait(0.1)
    end
end)

task.spawn(function()
    while true do
        if autoBuySeed and selectedSeed ~= "" then
            pcall(function()
                local gameEvents = ReplicatedStorage:FindFirstChild("GameEvents")
                if gameEvents and gameEvents:FindFirstChild("BuySeedStock") then
                    gameEvents.BuySeedStock:FireServer("Tier 1", selectedSeed)
                end
            end)
        end
        task.wait(0.15)
    end
end)

task.spawn(function()
    while true do
        if autoBuyGear and selectedGear ~= "" then
            pcall(function()
                local gameEvents = ReplicatedStorage:FindFirstChild("GameEvents")
                if gameEvents and gameEvents:FindFirstChild("BuyGearStock") then
                    gameEvents.BuyGearStock:FireServer(selectedGear)
                end
            end)
        end
        task.wait(0.15)
    end
end)

-- =====================================================================
-- RAYFIELD TABS & ELEMENTS
-- =====================================================================
local InfoTab = Window:CreateTab("Info", "info")
local MainTab = Window:CreateTab("Main", "sprout")
local TeleportTab = Window:CreateTab("Teleports", "map-pin")

-- INFO TAB
InfoTab:CreateSection("Hub Information")
InfoTab:CreateLabel("BrN Hub — Grow a Garden")
InfoTab:CreateButton({
    Name = "Unload BrN Hub",
    Callback = function()
        autoCollect = false
        autoSell = false
        autoPlant = false
        autoBuySeed = false
        autoBuyGear = false
        Rayfield:Destroy()
    end
})

-- MAIN TAB: FARMING
MainTab:CreateSection("Auto Farming")
MainTab:CreateToggle({
    Name = "Auto Collect Crops",
    CurrentValue = false,
    Flag = "AutoCollectToggle",
    Callback = function(v)
        autoCollect = v
        notify("Auto Collect", v and "Enabled" or "Disabled", 2)
    end
})

MainTab:CreateToggle({
    Name = "Auto Sell (20+ Backpack Items)",
    CurrentValue = false,
    Flag = "AutoSellToggle",
    Callback = function(v)
        autoSell = v
        notify("Auto Sell", v and "Enabled" or "Disabled", 2)
    end
})

MainTab:CreateToggle({
    Name = "Auto Plant Seeds",
    CurrentValue = false,
    Flag = "AutoPlantToggle",
    Callback = function(v)
        autoPlant = v
        notify("Auto Plant", v and "Enabled" or "Disabled", 2)
    end
})

-- MAIN TAB: SEEDS
MainTab:CreateSection("Seed Shop")
local seedInfoLabel = MainTab:CreateLabel("Seed Info: Waiting for selection...")

MainTab:CreateDropdown({
    Name = "Select Seed",
    Options = seedList,
    CurrentOption = {seedList[1]},
    MultipleOptions = false,
    Flag = "SelectSeedDropdown",
    Callback = function(opt)
        local chosen = type(opt) == "table" and opt[1] or opt
        selectedSeed = (chosen ~= "No Seeds Found") and chosen or ""
    end
})

MainTab:CreateToggle({
    Name = "Auto Buy Selected Seed",
    CurrentValue = false,
    Flag = "AutoBuySeedToggle",
    Callback = function(v)
        autoBuySeed = v
        notify("Auto Buy Seed", v and "Enabled" or "Disabled", 2)
    end
})

-- MAIN TAB: GEAR
MainTab:CreateSection("Gear Shop")
local gearInfoLabel = MainTab:CreateLabel("Gear Info: Waiting for selection...")

MainTab:CreateDropdown({
    Name = "Select Gear",
    Options = gearList,
    CurrentOption = {gearList[1]},
    MultipleOptions = false,
    Flag = "SelectGearDropdown",
    Callback = function(opt)
        local chosen = type(opt) == "table" and opt[1] or opt
        selectedGear = (chosen ~= "No Gear Found") and chosen or ""
    end
})

MainTab:CreateToggle({
    Name = "Auto Buy Selected Gear",
    CurrentValue = false,
    Flag = "AutoBuyGearToggle",
    Callback = function(v)
        autoBuyGear = v
        notify("Auto Buy Gear", v and "Enabled" or "Disabled", 2)
    end
})

-- Live stock & price updater
task.spawn(function()
    while true do
        task.wait(1)
        pcall(function()
            local pg = LocalPlayer:FindFirstChild("PlayerGui")
            if not pg then return end

            if selectedSeed ~= "" then
                local seedScroll = pg:FindFirstChild("Seed_Shop") and pg.Seed_Shop:FindFirstChild("Frame") and pg.Seed_Shop.Frame:FindFirstChild("ScrollingFrame")
                local frame = seedScroll and seedScroll:FindFirstChild(selectedSeed)
                local costLbl = frame and frame:FindFirstChild("Main_Frame") and frame.Main_Frame:FindFirstChild("Cost_Text")
                local stockLbl = frame and frame:FindFirstChild("Main_Frame") and frame.Main_Frame:FindFirstChild("Stock_Text")
                if costLbl and stockLbl then
                    seedInfoLabel:Set("Seed Info: Cost " .. tostring(costLbl.Text) .. " | Stock " .. tostring(stockLbl.Text))
                end
            end

            if selectedGear ~= "" then
                local gearScroll = pg:FindFirstChild("Gear_Shop") and pg.Gear_Shop:FindFirstChild("Frame") and pg.Gear_Shop.Frame:FindFirstChild("ScrollingFrame")
                local frame = gearScroll and gearScroll:FindFirstChild(selectedGear)
                local costLbl = frame and frame:FindFirstChild("Main_Frame") and frame.Main_Frame:FindFirstChild("Cost_Text")
                local stockLbl = frame and frame:FindFirstChild("Main_Frame") and frame.Main_Frame:FindFirstChild("Stock_Text")
                if costLbl and stockLbl then
                    gearInfoLabel:Set("Gear Info: Cost " .. tostring(costLbl.Text) .. " | Stock " .. tostring(stockLbl.Text))
                end
            end
        end)
    end
end)

-- TELEPORTS TAB
TeleportTab:CreateSection("Shop Teleports")
local shopTeleports = {
    {"Teleport to Sell Shop", CFrame.new(36.6, 3.0, 0.4)},
    {"Teleport to Seed Shop", CFrame.new(38.0, 3.0, -26.7)},
    {"Teleport to Gear Shop", CFrame.new(-237.5, 3.0, -5.0)}
}

for _, tp in ipairs(shopTeleports) do
    TeleportTab:CreateButton({
        Name = tp[1],
        Callback = function()
            local hrp = getHRP()
            if hrp then
                hrp.CFrame = tp[2]
                notify("Teleport", tp[1] .. "!", 2)
            end
        end
    })
end

getCharacter()
notify("BrN Hub", "Loaded successfully!", 4)
