-- Evade helper by BrN Hub (Rayfield UI)
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local LP = Players.LocalPlayer
local isPhone = UIS.TouchEnabled and not UIS.KeyboardEnabled

local cfg = {
  bhop = true, hopMode = "OnlyGround", speedMult = 1.19, botCham = false, plrCham = false,
  helpCham = false, farmExp = false, farmY = 12000, shield = false, autoRevive = false
}
local farmCX, farmCZ, savedGrav = nil, nil, nil
local FARM_X, FARM_Z = 21753, 8094

local RAYFIELD_URL = "https://sirius.menu/rayfield"

local genv0 = getgenv()
if genv0.__brnEvadeUI and type(genv0.__brnEvadeUI.Destroy) == "function" then
  pcall(function() genv0.__brnEvadeUI:Destroy() end)
end
if genv0.__evadeUI and type(genv0.__evadeUI.Destroy) == "function" then
  pcall(function() genv0.__evadeUI:Destroy() end)
end

local Rayfield = loadstring(game:HttpGet(RAYFIELD_URL))()
genv0.__brnEvadeUI = Rayfield
genv0.__evadeUI = Rayfield

local function extractOption(v, fallback)
  if type(v) == "table" then
    return v[1] or fallback
  end
  return v or fallback
end

local Window = Rayfield:CreateWindow({
  Name = "BrN Hub",
  Icon = 0,
  LoadingTitle = "BrN Hub",
  LoadingSubtitle = "Evade Helper",
  Theme = "Default",
  DisableRayfieldPrompts = false,
  DisableBuildWarnings = false,
  ConfigurationSaving = {
    Enabled = false,
    FolderName = "BrNHub",
    FileName = "EvadeConfig",
  },
  Discord = {
    Enabled = false,
    Invite = "GgshjzxxFS",
    RememberJoins = true,
  },
  KeySystem = false,
})

local Tabs = {
  Info = Window:CreateTab("Info", 0),
  Main = Window:CreateTab("Main", 0),
}

local function copyToClipboard(text)
  local g = getgenv and getgenv() or {}
  for _, name in ipairs({ "setclipboard", "toclipboard", "writeclipboard" }) do
    local v = g[name] or rawget(_G, name)
    if typeof(v) == "function" then if pcall(v, text) then return true end end
  end
  return false
end

local function notify(title, content, duration)
  Rayfield:Notify({
    Title = title,
    Content = content,
    Duration = duration or 3,
    Image = 0,
  })
end

-- Info ------------------------------------------------------------------
Tabs.Info:CreateSection("About")
Tabs.Info:CreateParagraph({
  Title = "BrN Hub - Evade Helper",
  Content = "Helper for Evade\nBrN Hub\n\n- BunnyHop (WASD + Space, jump every 0.082s)\n- Speedhack dropdown\n- Bots / Players / NeedHelp chams\n- Auto Farm EXP (anchor at farm Y, bots can't reach)",
})

Tabs.Info:CreateButton({
  Name = "Our Discord Server",
  Callback = function()
    local ok = copyToClipboard("https://discord.gg/GgshjzxxFS")
    notify("BrN Hub", ok and "Discord link copied" or "No clipboard API", 3)
  end,
})

-- Main ------------------------------------------------------------------
local function clearChams()
  for _, d in ipairs(workspace:GetDescendants()) do
    if d.Name == "EVADEcham" or d.Name == "EVADEchamH" then pcall(function() d:Destroy() end) end
  end
end

Tabs.Main:CreateSection("Movement")
local bhopTog = Tabs.Main:CreateToggle({
  Name = "BunnyHop",
  CurrentValue = true,
  Flag = "BrN_Bhop",
  Callback = function(v) cfg.bhop = v end,
})
local hopDrop = Tabs.Main:CreateDropdown({
  Name = "Bhop mode",
  Options = { "OnlyGround", "Any" },
  CurrentOption = { "OnlyGround" },
  MultipleOptions = false,
  Flag = "BrN_BhopMode",
  Callback = function(v)
    cfg.hopMode = extractOption(v, "OnlyGround")
  end,
})
local speedDrop = Tabs.Main:CreateDropdown({
  Name = "Speedhack",
  Options = { "x1.0", "x1.05", "x1.10", "x1.11", "x1.14", "x1.18", "x1.19+" },
  CurrentOption = { "x1.19+" },
  MultipleOptions = false,
  Flag = "BrN_Speedhack",
  Callback = function(v)
    local chosen = tostring(extractOption(v, "x1.19+"))
    if chosen:sub(-1) == "+" then
      cfg.speedMult = tonumber(chosen:sub(2, -2)) or 1.0
    else
      cfg.speedMult = tonumber(chosen:sub(2)) or 1.0
    end
  end,
})

Tabs.Main:CreateSection("Protection")
local shieldTog = Tabs.Main:CreateToggle({
  Name = "Bot Shield",
  CurrentValue = false,
  Flag = "BrN_BotShield",
  Callback = function(v) cfg.shield = v end,
})

Tabs.Main:CreateSection("Visuals")
local botTog = Tabs.Main:CreateToggle({
  Name = "Bots Chams",
  CurrentValue = false,
  Flag = "BrN_BotsChams",
  Callback = function(v)
    cfg.botCham = v
    clearChams()
  end,
})
local plrTog = Tabs.Main:CreateToggle({
  Name = "Player's Chams",
  CurrentValue = false,
  Flag = "BrN_PlayersChams",
  Callback = function(v)
    cfg.plrCham = v
    clearChams()
  end,
})
local helpTog = Tabs.Main:CreateToggle({
  Name = "NeedHelpPlayers Chams",
  CurrentValue = false,
  Flag = "BrN_HelpChams",
  Callback = function(v)
    cfg.helpCham = v
    clearChams()
  end,
})

Tabs.Main:CreateSection("Farming")
local farmTog = Tabs.Main:CreateToggle({
  Name = "Auto Farm EXP",
  CurrentValue = false,
  Flag = "BrN_FarmExp",
  Callback = function(v)
    cfg.farmExp = v
    local ch = LP.Character
    local me = ch and ch:FindFirstChild("HumanoidRootPart")
    if cfg.farmExp then
      farmCX, farmCZ = FARM_X, FARM_Z
      if savedGrav == nil then savedGrav = workspace.Gravity end
      pcall(function() workspace.Gravity = 0 end)
    else
      if savedGrav ~= nil then
        pcall(function() workspace.Gravity = savedGrav end)
        savedGrav = nil
      end
      if me then pcall(function() me.Anchored = false end) end
    end
  end,
})
local farmYDrop = Tabs.Main:CreateDropdown({
  Name = "Farm height",
  Options = { "300", "500", "900", "1500", "2000", "7000", "12000" },
  CurrentOption = { "12000" },
  MultipleOptions = false,
  Flag = "BrN_FarmHeight",
  Callback = function(v)
    local chosen = extractOption(v, "12000")
    local n = tonumber(chosen)
    if n and n >= 100 then
      cfg.farmY = math.clamp(math.floor(n), 100, 15000)
    end
  end,
})

local genv = getgenv()
genv.__evadeGen = (genv.__evadeGen or 0) + 1
local myGen = genv.__evadeGen
STATE = STATE or {}
local running = true
if STATE.onCleanup then STATE.onCleanup(function() running = false end) end
local function alive()
  if genv.__evadeGen ~= myGen then return false end
  if not running then return false end
  if STATE.alive then return STATE.alive() end
  return true
end

local function hum() local c = LP.Character return c and c:FindFirstChildOfClass("Humanoid") end
local function hrp() local c = LP.Character return c and c:FindFirstChild("HumanoidRootPart") end
local baseWS = 16
local function refreshBase()
  local h = hum()
  if h and h.WalkSpeed > 0 then baseWS = h.WalkSpeed end
end
refreshBase()
LP.CharacterAdded:Connect(function()
  task.wait(2)
  refreshBase()
end)

local function isCarrying()
  local c = LP.Character
  if not c then return false end
  for _, w in ipairs(c:GetDescendants()) do
    if w:IsA("Weld") or w:IsA("WeldConstraint") or w:IsA("Motor6D") then
      local p1 = w.Part1 or w.Part0
      if p1 then
        local m = p1:FindFirstAncestorOfClass("Model")
        if m and m ~= c then
          if Players:GetPlayerFromCharacter(m) then return true end
          for _, p in ipairs(Players:GetPlayers()) do
            if p.Character == m then return true end
          end
        end
      end
    end
  end
  if c:GetAttribute("Carrying") == true then return true end
  return false
end
local function moving()
  return UIS:IsKeyDown(Enum.KeyCode.W) or UIS:IsKeyDown(Enum.KeyCode.A)
    or UIS:IsKeyDown(Enum.KeyCode.S) or UIS:IsKeyDown(Enum.KeyCode.D)
end
local function wantBhop()
  return UIS:IsKeyDown(Enum.KeyCode.Space) and moving()
end

local function botsFolder()
  local g = workspace:FindFirstChild("Game")
  local gp = g and g:FindFirstChild("Players")
  if gp then return gp end
  return workspace:FindFirstChild("Players")
end
local function isBot(m)
  if m:GetAttribute("AI") == true then return true end
  if m:GetAttribute("Team") == "Nextbot" then return true end
  for _, p in ipairs(Players:GetPlayers()) do
    if p.Name == m.Name or (p.Character == m) then return false end
  end
  return Players:GetPlayerFromCharacter(m) == nil and m:FindFirstChildOfClass("Humanoid") ~= nil
end
local function isDown(m)
  if m:GetAttribute("Downed") == true then return true end
  local h = m:FindFirstChildOfClass("Humanoid")
  if h and h:GetAttribute("Downed") == true then return true end
  local rigs = workspace:FindFirstChild("Rigs")
  local rig = rigs and rigs:FindFirstChild(m.Name)
  if rig then
    if rig:GetAttribute("Downed") == true then return true end
    local rh = rig:FindFirstChildOfClass("Humanoid")
    if rh and rh:GetAttribute("Downed") == true then return true end
  end
  return false
end
local function makeTag(hrp2, text, color)
  local ts = game:GetService("TextService")
  local sz = ts:GetTextSize(text, 14, Enum.Font.GothamBold, Vector2.new(1000, 24))
  local w = math.max(120, math.ceil(sz.X) + 16)
  local bb = Instance.new("BillboardGui")
  bb.Name = "EVADEcham"
  bb.Size = UDim2.fromOffset(w, 24)
  bb.StudsOffset = Vector3.new(0, 4, 0)
  bb.AlwaysOnTop = true
  bb.Adornee = hrp2
  bb:SetAttribute("C", tostring(color))
  local tl = Instance.new("TextLabel")
  tl.Size = UDim2.fromScale(1, 1)
  tl.BackgroundColor3 = color
  tl.BackgroundTransparency = 0.3
  tl.Text = text
  tl.TextColor3 = Color3.new(1, 1, 1)
  tl.TextSize = 14
  tl.Font = Enum.Font.GothamBold
  tl.Parent = bb
  local oc = Instance.new("UICorner") oc.CornerRadius = UDim.new(0, 4) oc.Parent = tl
  local ow = Instance.new("UIStroke") ow.Color = Color3.new(1, 1, 1) ow.Thickness = 1 ow.Parent = tl
  bb.Parent = hrp2
end
local function chamModel(m, color, force, tag)
  local target = m
  local rigs = workspace:FindFirstChild("Rigs")
  local rig = rigs and rigs:FindFirstChild(m.Name)
  if rig and rig:IsA("Model") then target = rig end
  local old = target:FindFirstChild("EVADEcham")
  if old then
    if not force and old:GetAttribute("C") == tostring(color) then return end
    pcall(function() old:Destroy() end)
  end
  if tag then
    local hrp2 = target:FindFirstChild("HumanoidRootPart")
    if hrp2 then makeTag(hrp2, m.Name, color) end
    return
  end
  if target:GetAttribute("AI") == true or m:GetAttribute("AI") == true then
    local hrp2 = target:FindFirstChild("HumanoidRootPart")
    if not hrp2 then return end
    makeTag(hrp2, m.Name, color)
    local nparts = 0
    for _, v in ipairs(target:GetDescendants()) do
      if v:IsA("BasePart") then nparts = nparts + 1 end
    end
    if nparts > 2 then
      local h = Instance.new("Highlight")
      h.Name = "EVADEchamH"
      h.FillColor = color
      h.FillTransparency = 0.4
      h.OutlineColor = color
      h.OutlineTransparency = 0
      h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
      h.Adornee = target
      h.Parent = target
    end
    return
  end
  local h = Instance.new("Highlight")
  h.Name = "EVADEcham"
  h:SetAttribute("C", tostring(color))
  h.FillColor = color
  h.FillTransparency = 0.3
  h.OutlineColor = color
  h.OutlineTransparency = 0
  h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
  local parts = {}
  for _, v in ipairs(target:GetDescendants()) do
    if v:IsA("BasePart") then table.insert(parts, v) end
  end
  if #parts == 0 then return end
  if #parts <= 2 then h.Adornee = parts[1]
  else h.Adornee = target end
  h.Parent = target
end

task.spawn(function()
  local lastJump = 0
  local landT = 0
  local wasAir = false
  while alive() do
    local h = hum()
    if h and cfg.bhop and wantBhop() then
      local grounded = true
      pcall(function() grounded = h.FloorMaterial ~= Enum.Material.Air end)
      if not grounded then wasAir = true end
      if grounded and wasAir then landT = os.clock() wasAir = false end
      local carry = false
      pcall(function() carry = isCarrying() end)
      local rate = carry and 0.3 or 0.082
      local groundWait = (cfg.hopMode == "OnlyGround" and not carry) and (os.clock() - landT >= 0.1) or true
      if (cfg.hopMode == "Any" or grounded) and groundWait and os.clock() - lastJump >= rate then
        lastJump = os.clock()
        pcall(function() h:ChangeState(Enum.HumanoidStateType.Jumping) end)
      end
    else
      wasAir = false
    end
    task.wait()
  end
end)

task.spawn(function()
  local shields = {}
  game:GetService("RunService").Heartbeat:Connect(function()
    if genv.__evadeGen ~= myGen then return end
    if not cfg.shield then
      for _, s in pairs(shields) do pcall(function() s:Destroy() end) end
      shields = {}
      return
    end
    local seen = {}
    local bf = botsFolder()
    if bf then
      for _, m in ipairs(bf:GetChildren()) do
        if m:IsA("Model") and isBot(m) then
          seen[m] = true
          local hrp2 = m:FindFirstChild("HumanoidRootPart")
          if hrp2 then
            local s = shields[m]
            if not s or s.Parent == nil then
              s = Instance.new("Part")
              s.Name = "EVADEshield"
              s.Size = Vector3.new(14, 14, 14)
              s.Shape = Enum.PartType.Ball
              s.Transparency = 1
              s.CanCollide = true
              s.Anchored = false
              s.CanQuery = false
              s.Massless = true
              s.Parent = workspace
              local w = Instance.new("WeldConstraint")
              w.Part0 = s
              w.Part1 = hrp2
              w.Parent = s
              shields[m] = s
            end
          end
        end
      end
    end
    for m, s in pairs(shields) do
      if not seen[m] then pcall(function() s:Destroy() end) shields[m] = nil end
    end
  end)
end)

task.spawn(function()
  print("[BrN Hub] ready (Rayfield)")
  local revBusy = false
  local function downedList()
    local out = {}
    local bf = botsFolder()
    if bf then
      for _, m in ipairs(bf:GetChildren()) do
        if m:IsA("Model") and not isBot(m) and isDown(m) then
          local r = m:FindFirstChild("HumanoidRootPart")
          if r then table.insert(out, { m = m, pos = r.Position }) end
        end
      end
    end
    local me = hrp() and hrp().Position
    if me then
      table.sort(out, function(a, b)
        return (a.pos - me).Magnitude < (b.pos - me).Magnitude
      end)
    end
    return out
  end
  local function botDist(p)
    local bd = nil
    local bf = botsFolder()
    if bf then
      for _, m in ipairs(bf:GetChildren()) do
        if m:IsA("Model") and isBot(m) then
          local r = m:FindFirstChild("HumanoidRootPart")
          if r then
            local d = (r.Position - p).Magnitude
            if bd == nil or d < bd then bd = d end
          end
        end
      end
    end
    return bd or 1e9
  end
  local function safeSpot(from)
    local rp = RaycastParams.new()
    rp.FilterType = Enum.RaycastFilterType.Exclude
    local best, bestD = nil, -1
    for a = 0, 11 do
      local ang = a * (math.pi * 2 / 12)
      for _, dist in ipairs({ 80, 140, 200 }) do
        local cand = from + Vector3.new(math.cos(ang) * dist, 20, math.sin(ang) * dist)
        rp.FilterDescendantsInstances = { LP.Character }
        local hit = workspace:Raycast(cand, Vector3.new(0, -120, 0), rp)
        if hit and hit.Instance and hit.Instance.CanCollide then
          local p = hit.Position + Vector3.new(0, 4, 0)
          local bd = botDist(p)
          if bd > bestD then best, bestD = p, bd end
        end
      end
    end
    return best
  end
  local function aimAt(p)
    pcall(function()
      local cam = workspace.CurrentCamera
      cam.CFrame = CFrame.lookAt(cam.CFrame.Position, p)
    end)
  end
  local function holdE(sec)
    local VIM = game:GetService("VirtualInputManager")
    pcall(function() VIM:SendKeyEvent(true, Enum.KeyCode.E, false, game) end)
    task.wait(sec)
    pcall(function() VIM:SendKeyEvent(false, Enum.KeyCode.E, false, game) end)
  end
  local function doRevive(entry)
    local me = hrp()
    if not me then return end
    me.CFrame = CFrame.new(entry.pos + Vector3.new(0, 3, 0))
    task.wait(0.4)
    aimAt(entry.pos)
    holdE(3)
    task.wait(0.6)
    if not isDown(entry.m) then return true end
    local spot = safeSpot(entry.pos)
    if spot then
      me = hrp()
      if me then me.CFrame = CFrame.new(spot) end
      task.wait(0.5)
      aimAt(entry.pos)
      holdE(3)
      task.wait(1.0)
    end
    return not isDown(entry.m)
  end
  while alive() do
    local h = hum()
    if h then
      if cfg.speedMult <= 1.0 then baseWS = h.WalkSpeed
      else
        local eff = cfg.speedMult
        if math.abs(cfg.speedMult - 1.19) < 0.001 and (os.clock() % 0.24) < 0.11 then eff = 1.28 end
        pcall(function() h.WalkSpeed = baseWS * eff end)
      end
    end
    if cfg.botCham or cfg.plrCham or cfg.helpCham then
      local bf = botsFolder()
      if bf then
        for _, m in ipairs(bf:GetChildren()) do
          if m:IsA("Model") then
            local bot = isBot(m)
            local down = isDown(m)
            if down and cfg.helpCham then
              chamModel(m, Color3.fromRGB(60, 255, 90), true, true)
            elseif bot and cfg.botCham then
              chamModel(m, Color3.fromRGB(255, 40, 40))
            elseif not bot and not down and cfg.plrCham then
              chamModel(m, Color3.fromRGB(60, 140, 255))
            end
          end
        end
      end
    else
      clearChams()
    end
    if cfg.autoRevive and not revBusy then
      local list = downedList()
      if list[1] then
        revBusy = true
        task.spawn(function()
          for _, e in ipairs(list) do
            if not alive() or not cfg.autoRevive then break end
            if isDown(e.m) then
              pcall(function() doRevive(e) end)
              task.wait(1)
            end
          end
          revBusy = false
        end)
      end
    end
    if cfg.farmExp then
      task.wait(0.5)
    else
      task.wait(0.1)
    end
  end
end)

task.spawn(function()
  local ang = 0
  game:GetService("RunService").Heartbeat:Connect(function()
    if genv.__evadeGen ~= myGen then return end
    if not cfg.farmExp then return end
    local me = hrp()
    if not me then return end
    if farmCX == nil then farmCX, farmCZ = FARM_X, FARM_Z end
    ang = ang + 0.03
    local r = 6
    pcall(function()
      if not me.Anchored then me.Anchored = true end
      me.CFrame = CFrame.new(farmCX + math.cos(ang) * r, cfg.farmY, farmCZ + math.sin(ang) * r)
      me.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
      me.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
    end)
  end)
end)
