-- BrN Hub — The Battle Bricks
local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

local Window = Rayfield:CreateWindow({
    Name = "BrN Hub",
    Icon = 0,
    LoadingTitle = "BrN Hub",
    LoadingSubtitle = "The Battle Bricks",
    Theme = "Default",
    DisableRayfieldPrompts = false,
    DisableBuildWarnings = false,
    ConfigurationSaving = {
        Enabled = true,
        FolderName = "BrNHub_BattleBricks",
        FileName = "Config"
    }
})

local get = cloneref or function(x) return x end
local Players = get(game:GetService("Players"))
local ReplicatedStorage = get(game:GetService("ReplicatedStorage"))
local player = Players.LocalPlayer

local function notify(title, content, duration)
    Rayfield:Notify({
        Title = title or "BrN Hub",
        Content = content,
        Duration = duration or 3,
        Image = 0
    })
end

-- =====================================================================
-- REMOTES & REFERENCES
-- =====================================================================
local Events = ReplicatedStorage:WaitForChild("Events", 10)
local RF = Events and Events:WaitForChild("RemoteFunction", 10)
local RE = Events and Events:WaitForChild("RemoteEvents", 10)

local PlayerSpawnRF = RF and RF:FindFirstChild("PlayerSpawn")
local PlayerSpawnRE = RE and RE:FindFirstChild("PlayerSpawn")
local SandboxSpawnRF = RF and RF:FindFirstChild("SandboxSpawn")
local StartBattleRF = RF and RF:FindFirstChild("StartBattle")
local PurchaseUpgradeRF = RF and RF:FindFirstChild("PurchaseUpgrade")
local GetDailyBonusRF = RF and RF:FindFirstChild("GetDailyBonus")
local GetDateSinceClaimedRF = RF and RF:FindFirstChild("GetDateSinceClaimed")
local BadgeRewardClaimRF = RF and RF:FindFirstChild("BadgeRewardClaim")

local Slots = {"Slot1", "Slot2", "Slot3", "Slot4", "Slot5", "Slot6", "Slot7", "Slot8"}

local State = {
    AutoSpawn = false,
    SandboxSpam = false,
    AutoStart = false,
    AutoUpgrade = false,
    AutoDaily = false
}

-- =====================================================================
-- 1. AUTO SPAWN & SANDBOX SPAWN LOOPS
-- =====================================================================
task.spawn(function()
    while true do
        if State.AutoSpawn then
            for _, slot in ipairs(Slots) do
                if PlayerSpawnRF then
                    pcall(function() PlayerSpawnRF:InvokeServer(slot) end)
                end
                if PlayerSpawnRE then
                    pcall(function() PlayerSpawnRE:FireServer(slot) end)
                end
            end
        end
        if State.SandboxSpam and SandboxSpawnRF then
            for _, slot in ipairs(Slots) do
                pcall(function() SandboxSpawnRF:InvokeServer(slot) end)
            end
        end
        task.wait(0.05)
    end
end)

task.spawn(function()
    while true do
        if State.AutoSpawn then
            local gui = player.PlayerGui:FindFirstChildOfClass("ScreenGui")
            if gui then
                for _, menuName in ipairs({"SpawnMenu", "MobileSpawnMenu"}) do
                    local menu = gui:FindFirstChild(menuName)
                    if menu then
                        for _, barName in ipairs({"Bar1", "Bar2"}) do
                            local bar = menu:FindFirstChild(barName)
                            if bar then
                                for _, btn in ipairs(bar:GetChildren()) do
                                    if btn:IsA("ImageButton") then
                                        btn.Active = true
                                    end
                                end
                            end
                        end
                    end
                end
            end
            task.wait(0.3)
        else
            task.wait(0.3)
        end
    end
end)

-- =====================================================================
-- 2. AUTO START BATTLE, AUTO UPGRADE & AUTO DAILY
-- =====================================================================
task.spawn(function()
    while true do
        if State.AutoStart and StartBattleRF then
            pcall(function() StartBattleRF:InvokeServer() end)
            task.wait(1)
        else
            task.wait(0.5)
        end
    end
end)

local MoneyUpgrades = {"BankIncome", "EnemyBounty", "EarlyEconomy"}
local UpgradePatterns = {
    function(name) return PurchaseUpgradeRF:InvokeServer("Base", name) end,
    function(name) return PurchaseUpgradeRF:InvokeServer(name) end,
}
local WorkingPattern = nil

local function GetUpgradeLevel(name)
    local ok, val = pcall(function()
        return player.PlayerData.Upgrades.Base[name].Value
    end)
    if ok then return val end
    return nil
end

task.spawn(function()
    while true do
        if State.AutoUpgrade and PurchaseUpgradeRF then
            for _, name in ipairs(MoneyUpgrades) do
                local before = GetUpgradeLevel(name)
                if before then
                    if WorkingPattern then
                        pcall(WorkingPattern, name)
                    else
                        for _, pattern in ipairs(UpgradePatterns) do
                            pcall(pattern, name)
                            task.wait(0.2)
                            local after = GetUpgradeLevel(name)
                            if after and after > before then
                                WorkingPattern = pattern
                                break
                            end
                        end
                    end
                end
                task.wait(0.5)
            end
            task.wait(1)
        else
            task.wait(0.5)
        end
    end
end)

task.spawn(function()
    while true do
        if State.AutoDaily and GetDateSinceClaimedRF and GetDailyBonusRF then
            pcall(function()
                local days = GetDateSinceClaimedRF:InvokeServer()
                if days and tonumber(days) and tonumber(days) >= 1 then
                    GetDailyBonusRF:InvokeServer()
                end
            end)
            task.wait(5)
        else
            task.wait(1)
        end
    end
end)

-- =====================================================================
-- RAYFIELD TABS & UI ELEMENTS
-- =====================================================================
local InfoTab = Window:CreateTab("Info", "info")
local MainTab = Window:CreateTab("Main", "swords")

-- INFO TAB
InfoTab:CreateSection("Hub Information")
InfoTab:CreateLabel("BrN Hub — The Battle Bricks")
InfoTab:CreateButton({
    Name = "Unload BrN Hub",
    Callback = function()
        for k in pairs(State) do
            State[k] = false
        end
        Rayfield:Destroy()
    end
})

-- MAIN TAB: UNIT SPAWNING
MainTab:CreateSection("Unit Spawning")
MainTab:CreateToggle({
    Name = "Auto Spawn Units (No Cooldown Bypass)",
    CurrentValue = false,
    Flag = "AutoSpawn",
    Callback = function(v) State.AutoSpawn = v end
})

MainTab:CreateToggle({
    Name = "Sandbox Spawn Spam (Ignore Cost)",
    CurrentValue = false,
    Flag = "SandboxSpam",
    Callback = function(v) State.SandboxSpam = v end
})

MainTab:CreateLabel("Tip: Both spawn toggles can be enabled at the same time.")

-- MAIN TAB: BATTLE & UPGRADES
MainTab:CreateSection("Battle & Base Upgrades")
MainTab:CreateToggle({
    Name = "Auto Start Battle",
    CurrentValue = false,
    Flag = "AutoStart",
    Callback = function(v) State.AutoStart = v end
})

MainTab:CreateToggle({
    Name = "Auto Upgrade Base (Money Priority)",
    CurrentValue = false,
    Flag = "AutoUpgrade",
    Callback = function(v) State.AutoUpgrade = v end
})

MainTab:CreateLabel("Order: Bank Income > Enemy Bounty > Early Economy")

-- MAIN TAB: REWARDS
MainTab:CreateSection("Rewards")
MainTab:CreateToggle({
    Name = "Auto Claim Daily Bonus",
    CurrentValue = false,
    Flag = "AutoDaily",
    Callback = function(v) State.AutoDaily = v end
})

MainTab:CreateButton({
    Name = "Claim Daily Bonus Now",
    Callback = function()
        if GetDailyBonusRF then
            pcall(function() GetDailyBonusRF:InvokeServer() end)
            notify("Rewards", "Sent daily bonus claim request!", 2)
        end
    end
})

MainTab:CreateButton({
    Name = "Claim Badge Rewards",
    Callback = function()
        if BadgeRewardClaimRF then
            pcall(function() BadgeRewardClaimRF:InvokeServer() end)
            notify("Rewards", "Sent badge reward claim request!", 2)
        end
    end
})

notify("BrN Hub", "Loaded successfully!", 4)
