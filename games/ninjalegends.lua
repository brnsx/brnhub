-- BrN Hub — Ninja Legends
local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Window = Rayfield:CreateWindow({
    Name = "BrN Hub",
    Icon = 0,
    LoadingTitle = "BrN Hub",
    LoadingSubtitle = "Ninja Legends",
    Theme = "Default",
    DisableRayfieldPrompts = false,
    DisableBuildWarnings = false,
    ConfigurationSaving = {
        Enabled = true,
        FolderName = "BrNHub_NinjaLegends",
        FileName = "Config"
    }
})

local get = cloneref or function(x) return x end
local Players = get(game:GetService("Players"))
local ReplicatedStorage = get(game:GetService("ReplicatedStorage"))
local RunService = get(game:GetService("RunService"))
local Workspace = get(game:GetService("Workspace"))
local player = Players.LocalPlayer

local function notify(title, content, duration)
    Rayfield:Notify({
        Title = title or "BrN Hub",
        Content = content,
        Duration = duration or 3,
        Image = 0
    })
end

local function getCharacter()
    return player.Character or player.CharacterAdded:Wait()
end

local function getRootPart()
    local char = player.Character
    return char and char:FindFirstChild("HumanoidRootPart")
end

-- =====================================================================
-- STATE & CONFIGURATION
-- =====================================================================
local State = {
    AutoTrain = false,
    Swing = false,
    Sell = false,
    Chi = false,
    Boss = false,
    EBoss = false,
    ABoss = false,
    SBoss = false,
    AllBosses = false,
    AutoRank = false,
    AutoSword = false,
    AutoBelt = false,
    AutoSkill = false,
    AutoShurikens = false,
    TEgg = false,
    Hoops = false,
    Evolve = false,
    Eternalise = false,
    Immortalize = false,
    Legend = false,
    Elemental = false,
    SBasic = false,
    SAdvanced = false,
    SRare = false,
    SEpic = false,
    SUnique = false,
    SOmega = false,
    SElite = false,
    SInfinity = false,
    S1 = false,
    S2 = false,
    S3 = false,
    S4 = false,
    S5 = false,
    GK = false,
    BK = false,
    Fast = false,
    Slow = false,
    Invis = false,
    JumpLoop = false,
    Crystal = "Crystal 1",
    TrainValues = {1, 2, 3, 4, 5, 6},
    PacketDelay = 0.02
}

local trainCycleConn = nil

-- =====================================================================
-- 1. AUTO TRAIN, SWING, SELL & CHI
-- =====================================================================
local function sendTrainPacket(value)
    local remote = ReplicatedStorage:FindFirstChild("shared")
    remote = remote and remote:FindFirstChild("Remotes")
    remote = remote and remote:FindFirstChild("RemoteEvent")
    if remote then
        pcall(function()
            remote:FireServer("Train", value)
        end)
    end
end

local function stopTrainCycle()
    if trainCycleConn then
        trainCycleConn:Disconnect()
        trainCycleConn = nil
    end
end

local function startTrainCycle()
    stopTrainCycle()
    trainCycleConn = RunService.Heartbeat:Connect(function()
        if not State.AutoTrain then return end
        for i, value in ipairs(State.TrainValues) do
            if not State.AutoTrain then break end
            task.spawn(function()
                sendTrainPacket(value)
            end)
            if i < #State.TrainValues then
                task.wait(State.PacketDelay)
            end
        end
    end)
end

task.spawn(function()
    while true do
        if State.Swing then
            local ninjaEvent = player:FindFirstChild("ninjaEvent")
            if ninjaEvent then
                pcall(function() ninjaEvent:FireServer("swingKatana") end)
            end
            task.wait()
        else
            task.wait(0.25)
        end
    end
end)

task.spawn(function()
    while true do
        if State.Sell then
            local hrp = getRootPart()
            local sellCircle = Workspace:FindFirstChild("sellAreaCircles") and Workspace.sellAreaCircles:FindFirstChild("sellAreaCircle7")
            if hrp and sellCircle and sellCircle:FindFirstChild("circleInner") then
                pcall(function()
                    sellCircle.circleInner.CFrame = hrp.CFrame
                end)
                task.wait(0.1)
                if Workspace:FindFirstChild("Part") then
                    pcall(function()
                        sellCircle.circleInner.CFrame = Workspace.Part.CFrame
                    end)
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
        if State.Chi then
            local hrp = getRootPart()
            if hrp then
                hrp.CFrame = CFrame.new(299.758484, 30383.0957, -90.1542206)
                local ninjaEvent = player:FindFirstChild("ninjaEvent")
                if ninjaEvent then
                    pcall(function() ninjaEvent:FireServer("swingKatana") end)
                end
            end
            task.wait(0.1)
        else
            task.wait(0.25)
        end
    end
end)

-- =====================================================================
-- 2. BOSSES, HOOPS, CRYSTALS & AUTO BUY
-- =====================================================================
local function farmBossByName(bossName)
    local hrp = getRootPart()
    local boss = Workspace:FindFirstChild("bossFolder") and Workspace.bossFolder:FindFirstChild(bossName)
    if hrp and boss and boss:FindFirstChild("HumanoidRootPart") then
        hrp.CFrame = boss.HumanoidRootPart.CFrame
        local ninjaEvent = player:FindFirstChild("ninjaEvent")
        if ninjaEvent then
            pcall(function() ninjaEvent:FireServer("swingKatana") end)
        end
    end
end

task.spawn(function()
    while true do
        if State.Boss then farmBossByName("RobotBoss") end
        if State.EBoss then farmBossByName("EternalBoss") end
        if State.ABoss then farmBossByName("AncientMagmaBoss") end
        if State.SBoss then farmBossByName("SantaBoss") end
        if State.AllBosses then
            local hrp = getRootPart()
            local bossFolder = Workspace:FindFirstChild("bossFolder")
            if hrp and bossFolder then
                for _, boss in ipairs(bossFolder:GetChildren()) do
                    if not State.AllBosses then break end
                    if boss:FindFirstChild("HumanoidRootPart") then
                        hrp.CFrame = boss.HumanoidRootPart.CFrame
                        local ninjaEvent = player:FindFirstChild("ninjaEvent")
                        if ninjaEvent then
                            pcall(function() ninjaEvent:FireServer("swingKatana") end)
                        end
                        task.wait(0.5)
                    end
                end
            end
        end
        if State.Boss or State.EBoss or State.ABoss or State.SBoss or State.AllBosses then
            task.wait(0.1)
        else
            task.wait(0.25)
        end
    end
end)

task.spawn(function()
    while true do
        if State.Hoops then
            local hrp = getRootPart()
            if hrp then
                for _, v in ipairs(Workspace:GetDescendants()) do
                    if v.Name == "Hoops" or v:FindFirstChild("touchPart") then
                        local touch = v:FindFirstChild("touchPart") or v
                        if touch:IsA("BasePart") then
                            pcall(function() touch.CFrame = hrp.CFrame end)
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
    while true do
        if State.TEgg then
            local remote = ReplicatedStorage:FindFirstChild("rEvents") and ReplicatedStorage.rEvents:FindFirstChild("openCrystalRemote")
            if remote then
                pcall(function() remote:InvokeServer("openCrystal", State.Crystal) end)
            end
            task.wait(0.1)
        else
            task.wait(0.25)
        end
    end
end)

local function fireREvent(name)
    local remote = ReplicatedStorage:FindFirstChild("rEvents") and ReplicatedStorage.rEvents:FindFirstChild(name)
    if remote then
        pcall(function() remote:FireServer() end)
    end
end

task.spawn(function()
    while true do
        if State.AutoRank then fireREvent("buyRank") end
        if State.AutoSword then fireREvent("buySword") end
        if State.AutoBelt then fireREvent("buyBelt") end
        if State.AutoSkill then fireREvent("buySkill") end
        if State.AutoShurikens then fireREvent("buyShuriken") end
        if State.AutoRank or State.AutoSword or State.AutoBelt or State.AutoSkill or State.AutoShurikens then
            task.wait(0.5)
        else
            task.wait(0.25)
        end
    end
end)

-- =====================================================================
-- 3. KARMA LOADERS, INVISIBILITY & MULTI-JUMP
-- =====================================================================
task.spawn(function()
    while true do
        if State.GK then
            local ok = pcall(function()
                loadstring(game:HttpGet("https://pastebin.com/raw/AaqHqPyw", true))()
            end)
            if not ok then
                pcall(function()
                    loadstring(game:HttpGet("https://raw.githubusercontent.com/User/Scripts/main/goodkarma.lua", true))()
                end)
            end
        end
        if State.BK then
            local ok = pcall(function()
                loadstring(game:HttpGet("https://pastebin.com/raw/wEEB3nQt", true))()
            end)
            if not ok then
                pcall(function()
                    loadstring(game:HttpGet("https://raw.githubusercontent.com/User/Scripts/main/badkarma.lua", true))()
                end)
            end
        end
        if State.GK or State.BK then
            task.wait(2)
        else
            task.wait(0.5)
        end
    end
end)

task.spawn(function()
    while true do
        if State.Invis then
            local ninjaEvent = player:FindFirstChild("ninjaEvent")
            if ninjaEvent then
                pcall(function() ninjaEvent:FireServer("goInvisible") end)
            end
            task.wait(0.1)
        else
            task.wait(0.25)
        end
    end
end)

RunService.Heartbeat:Connect(function()
    if State.JumpLoop and getRootPart() then
        pcall(function()
            player.multiJumpCount.Value = "50"
        end)
    end
end)

-- =====================================================================
-- 4. CHESTS, ISLANDS & TELEPORTS
-- =====================================================================
local allChests = {
    "mythicalChest", "goldenChest", "enchantedChest", "magmaChest",
    "legendsChest", "eternalChest", "saharaChest", "thunderChest",
    "ancientChest", "midnightShadowChest", "groupRewardsCircle",
    "Daily Chest", "wonderChest"
}

local function collectChestList(chestNames, waitSec)
    local hrp = getRootPart()
    if not hrp then return end
    for _, chestName in ipairs(chestNames) do
        local obj = Workspace:FindFirstChild(chestName)
        if obj and obj:FindFirstChild("circleInner") then
            pcall(function()
                obj.circleInner.CFrame = hrp.CFrame
            end)
            task.wait(waitSec)
            if Workspace:FindFirstChild("Part") then
                pcall(function()
                    obj.circleInner.CFrame = Workspace.Part.CFrame
                end)
            end
        end
    end
    notify("Chests", "Chest collection finished!", 3)
end

local function unlockAllIslands()
    local islands = Workspace:FindFirstChild("islandUnlockParts")
    local hrp = getRootPart()
    if not islands or not hrp then return end
    for _, v in ipairs(islands:GetChildren()) do
        if v and v:FindFirstChild("islandSignPart") then
            hrp.CFrame = v.islandSignPart.CFrame
            task.wait(0.5)
        end
    end
    notify("Islands", "Unlocked all islands!", 3)
end

-- =====================================================================
-- RAYFIELD TABS & UI ELEMENTS
-- =====================================================================
local InfoTab = Window:CreateTab("Info", "info")
local MainTab = Window:CreateTab("Main", "swords")
local FarmTab = Window:CreateTab("Farm & Buy", "zap")
local PetsTab = Window:CreateTab("Pets & Karma", "sparkles")
local TpTab = Window:CreateTab("Teleports", "map-pin")

-- INFO TAB
InfoTab:CreateSection("Hub Information")
InfoTab:CreateLabel("BrN Hub — Ninja Legends")
InfoTab:CreateButton({
    Name = "Unload BrN Hub",
    Callback = function()
        for k in pairs(State) do
            if type(State[k]) == "boolean" then State[k] = false end
        end
        stopTrainCycle()
        Rayfield:Destroy()
    end
})

-- MAIN TAB: FARMING & BOSSES
MainTab:CreateSection("Training & Money Farm")
MainTab:CreateToggle({
    Name = "Auto Train",
    CurrentValue = false,
    Flag = "AutoTrain",
    Callback = function(v)
        State.AutoTrain = v
        if v then startTrainCycle() else stopTrainCycle() end
    end
})

MainTab:CreateToggle({
    Name = "Auto Swing Katana",
    CurrentValue = false,
    Flag = "Swing",
    Callback = function(v) State.Swing = v end
})

MainTab:CreateToggle({
    Name = "Auto Sell",
    CurrentValue = false,
    Flag = "Sell",
    Callback = function(v) State.Sell = v end
})

MainTab:CreateToggle({
    Name = "Auto Chi Farm",
    CurrentValue = false,
    Flag = "Chi",
    Callback = function(v) State.Chi = v end
})

MainTab:CreateSection("Auto Bosses")
MainTab:CreateToggle({
    Name = "Auto Robot Boss",
    CurrentValue = false,
    Flag = "Boss",
    Callback = function(v) State.Boss = v end
})

MainTab:CreateToggle({
    Name = "Auto Eternal Boss",
    CurrentValue = false,
    Flag = "EBoss",
    Callback = function(v) State.EBoss = v end
})

MainTab:CreateToggle({
    Name = "Auto Ancient Magma Boss",
    CurrentValue = false,
    Flag = "ABoss",
    Callback = function(v) State.ABoss = v end
})

MainTab:CreateToggle({
    Name = "Auto Santa Boss",
    CurrentValue = false,
    Flag = "SBoss",
    Callback = function(v) State.SBoss = v end
})

MainTab:CreateToggle({
    Name = "Auto All Bosses",
    CurrentValue = false,
    Flag = "AllBosses",
    Callback = function(v) State.AllBosses = v end
})

MainTab:CreateSection("Misc & Chests")
MainTab:CreateToggle({
    Name = "Invisible",
    CurrentValue = false,
    Flag = "Invis",
    Callback = function(v) State.Invis = v end
})

MainTab:CreateToggle({
    Name = "Max Multi-Jump (50)",
    CurrentValue = false,
    Flag = "JumpLoop",
    Callback = function(v) State.JumpLoop = v end
})

MainTab:CreateToggle({
    Name = "Auto Hoops",
    CurrentValue = false,
    Flag = "Hoops",
    Callback = function(v) State.Hoops = v end
})

MainTab:CreateButton({
    Name = "Collect All Chests",
    Callback = function() collectChestList(allChests, 3.5) end
})

MainTab:CreateButton({
    Name = "Collect Light Karma Chest",
    Callback = function() collectChestList({"lightKarmaChest"}, 5) end
})

MainTab:CreateButton({
    Name = "Collect Evil Karma Chest",
    Callback = function() collectChestList({"evilKarmaChest"}, 5) end
})

MainTab:CreateButton({
    Name = "Unlock All Islands",
    Callback = function() unlockAllIslands() end
})

MainTab:CreateButton({
    Name = "Hide Name Tag",
    Callback = function()
        local char = getCharacter()
        if char and char:FindFirstChild("Head") and char.Head:FindFirstChild("nameGui") then
            char.Head.nameGui:Destroy()
            notify("Misc", "Name tag hidden!", 2)
        end
    end
})

MainTab:CreateButton({
    Name = "Toggle Popups (Stats & Hoops)",
    Callback = function()
        local gui = player:FindFirstChild("PlayerGui")
        if gui then
            if gui:FindFirstChild("statEffectsGui") then
                gui.statEffectsGui.Enabled = not gui.statEffectsGui.Enabled
            end
            if gui:FindFirstChild("hoopGui") then
                gui.hoopGui.Enabled = not gui.hoopGui.Enabled
            end
        end
    end
})

-- FARM & BUY TAB
FarmTab:CreateSection("Auto Buy Upgrades")
FarmTab:CreateToggle({
    Name = "Auto Buy Rank",
    CurrentValue = false,
    Flag = "AutoRank",
    Callback = function(v) State.AutoRank = v end
})

FarmTab:CreateToggle({
    Name = "Auto Buy Sword",
    CurrentValue = false,
    Flag = "AutoSword",
    Callback = function(v) State.AutoSword = v end
})

FarmTab:CreateToggle({
    Name = "Auto Buy Belt",
    CurrentValue = false,
    Flag = "AutoBelt",
    Callback = function(v) State.AutoBelt = v end
})

FarmTab:CreateToggle({
    Name = "Auto Buy Skill",
    CurrentValue = false,
    Flag = "AutoSkill",
    Callback = function(v) State.AutoSkill = v end
})

FarmTab:CreateToggle({
    Name = "Auto Buy Shurikens",
    CurrentValue = false,
    Flag = "AutoShurikens",
    Callback = function(v) State.AutoShurikens = v end
})

-- PETS & KARMA TAB
PetsTab:CreateSection("Crystals & Pet Toggles")
PetsTab:CreateInput({
    Name = "Crystal Name",
    CurrentValue = "Crystal 1",
    PlaceholderText = "Crystal 1",
    RemoveTextAfterFocusLost = false,
    Flag = "CrystalName",
    Callback = function(txt)
        if txt and txt ~= "" then State.Crystal = txt end
    end
})

PetsTab:CreateToggle({
    Name = "Auto Open Crystal",
    CurrentValue = false,
    Flag = "TEgg",
    Callback = function(v) State.TEgg = v end
})

PetsTab:CreateToggle({ Name = "Auto Evolve", CurrentValue = false, Flag = "Evolve", Callback = function(v) State.Evolve = v end })
PetsTab:CreateToggle({ Name = "Auto Eternalise", CurrentValue = false, Flag = "Eternalise", Callback = function(v) State.Eternalise = v end })
PetsTab:CreateToggle({ Name = "Auto Immortalize", CurrentValue = false, Flag = "Immortalize", Callback = function(v) State.Immortalize = v end })
PetsTab:CreateToggle({ Name = "Auto Legend", CurrentValue = false, Flag = "Legend", Callback = function(v) State.Legend = v end })
PetsTab:CreateToggle({ Name = "Auto Elemental", CurrentValue = false, Flag = "Elemental", Callback = function(v) State.Elemental = v end })

PetsTab:CreateSection("Auto Sell Pets (Rarity)")
PetsTab:CreateToggle({ Name = "Sell Basic", CurrentValue = false, Flag = "SBasic", Callback = function(v) State.SBasic = v end })
PetsTab:CreateToggle({ Name = "Sell Advanced", CurrentValue = false, Flag = "SAdvanced", Callback = function(v) State.SAdvanced = v end })
PetsTab:CreateToggle({ Name = "Sell Rare", CurrentValue = false, Flag = "SRare", Callback = function(v) State.SRare = v end })
PetsTab:CreateToggle({ Name = "Sell Epic", CurrentValue = false, Flag = "SEpic", Callback = function(v) State.SEpic = v end })
PetsTab:CreateToggle({ Name = "Sell Unique", CurrentValue = false, Flag = "SUnique", Callback = function(v) State.SUnique = v end })
PetsTab:CreateToggle({ Name = "Sell Omega", CurrentValue = false, Flag = "SOmega", Callback = function(v) State.SOmega = v end })
PetsTab:CreateToggle({ Name = "Sell Elite", CurrentValue = false, Flag = "SElite", Callback = function(v) State.SElite = v end })
PetsTab:CreateToggle({ Name = "Sell Infinity", CurrentValue = false, Flag = "SInfinity", Callback = function(v) State.SInfinity = v end })

PetsTab:CreateSection("Auto Sell Special Pets")
PetsTab:CreateToggle({ Name = "Sell Winter Kitty", CurrentValue = false, Flag = "S1", Callback = function(v) State.S1 = v end })
PetsTab:CreateToggle({ Name = "Sell Polar Bear", CurrentValue = false, Flag = "S2", Callback = function(v) State.S2 = v end })
PetsTab:CreateToggle({ Name = "Sell Reindeer", CurrentValue = false, Flag = "S3", Callback = function(v) State.S3 = v end })
PetsTab:CreateToggle({ Name = "Sell Black Penguin", CurrentValue = false, Flag = "S4", Callback = function(v) State.S4 = v end })
PetsTab:CreateToggle({ Name = "Sell Sleigh Master", CurrentValue = false, Flag = "S5", Callback = function(v) State.S5 = v end })

PetsTab:CreateSection("Auto Karma")
PetsTab:CreateToggle({ Name = "Auto Good Karma", CurrentValue = false, Flag = "GK", Callback = function(v) State.GK = v end })
PetsTab:CreateToggle({ Name = "Auto Bad Karma", CurrentValue = false, Flag = "BK", Callback = function(v) State.BK = v end })

-- TELEPORTS TAB
TpTab:CreateSection("Key Locations")
local function tpHRP(cf)
    local hrp = getRootPart()
    if hrp then hrp.CFrame = cf end
end

TpTab:CreateButton({
    Name = "Shop",
    Callback = function()
        local circle = Workspace:FindFirstChild("shopAreaCircles") and Workspace.shopAreaCircles:FindFirstChild("shopAreaCircle11")
        if circle and circle:FindFirstChild("circleInner") then tpHRP(circle.circleInner.CFrame) end
    end
})
TpTab:CreateButton({
    Name = "Skill Shop",
    Callback = function()
        local circle = Workspace:FindFirstChild("skillAreaCircles") and Workspace.skillAreaCircles:FindFirstChild("skillsAreaCircle11")
        if circle and circle:FindFirstChild("circleInner") then tpHRP(circle.circleInner.CFrame) end
    end
})
TpTab:CreateButton({ Name = "Light Skills", Callback = function() tpHRP(CFrame.new(-116.49514, 3.24800324, 0.0838552266)) end })
TpTab:CreateButton({ Name = "Dark Skills", Callback = function() tpHRP(CFrame.new(-116.549767, 3.24800324, 58.087841)) end })
TpTab:CreateButton({
    Name = "KOTH",
    Callback = function()
        if Workspace:FindFirstChild("kingOfTheHillPart") then tpHRP(Workspace.kingOfTheHillPart.CFrame) end
    end
})
TpTab:CreateButton({ Name = "Mystical Waters (Good)", Callback = function() tpHRP(CFrame.new(347.74881, 8824.53809, 114.271019)) end })
TpTab:CreateButton({ Name = "Legendary Sword (Good)", Callback = function() tpHRP(CFrame.new(1834.15967, 38.704483, -141.375641)) end })
TpTab:CreateButton({ Name = "Elemental Tornado (Good)", Callback = function() tpHRP(CFrame.new(299.758484, 30383.0957, -90.1542206)) end })
TpTab:CreateButton({ Name = "Magma Pit (Evil)", Callback = function() tpHRP(CFrame.new(-116.631485, 12952.5381, 271.14624)) end })
TpTab:CreateButton({ Name = "Tornado (Evil)", Callback = function() tpHRP(CFrame.new(325.641174, 16872.0938, -9.9906435)) end })
TpTab:CreateButton({ Name = "Ancient Sword (Evil)", Callback = function() tpHRP(CFrame.new(648.365662, 38.704483, 2409.72266)) end })

TpTab:CreateSection("Islands")
local islandsFolder = Workspace:FindFirstChild("islandUnlockParts")
if islandsFolder then
    for _, v in ipairs(islandsFolder:GetChildren()) do
        if v and v:FindFirstChild("islandSignPart") then
            TpTab:CreateButton(v.Name, function()
                tpHRP(v.islandSignPart.CFrame)
            end)
        end
    end
end

notify("BrN Hub", "Loaded successfully!", 4)
