-- RollBreaker v4.0  —  Roll for Cars
-- Drag-race PvP: precision-boost (fires ONCE per perfect zone entry), auto-collect, auto-draw
-- Load: loadstring(game:HttpGet("https://raw.githubusercontent.com/Vayrox/shootingstar/main/RollBreaker.lua"))()

--[[
  GAME MECHANICS (observed from gameplay):
  - Race is best-of-3 drag rounds (~14.5 s each)
  - Bottom-left: RPM gauge 1–8k, star sweet-spot ≈ 6–7k
  - Bottom-center: 8-segment boost bar fills on PERFEKT clicks
  - Clicking in the sweet-spot zone fires "PERFEKT!" and fills the most segments
  - Wins are decided by 0.01–0.02 s margins
  - Main lobby: floor pickups (clovers, money, gears) + "Ziehen" draw button
]]

local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TeleportService  = game:GetService("TeleportService")
local HttpService      = game:GetService("HttpService")

local lp   = Players.LocalPlayer
local char = lp.Character or lp.CharacterAdded:Wait()
local root = char:WaitForChild("HumanoidRootPart", 10)
local hum  = char:WaitForChild("Humanoid", 10)

local httpRequest = (typeof(request)  =="function" and request)
    or (typeof(http_request)=="function" and http_request)
    or (syn and syn.request) or nil

-- ═══════════════════════════════════════════════════
--  Rayfield
-- ═══════════════════════════════════════════════════
-- Visible error helper (shows on screen, not just F9)
local function showError(msg)
    warn("[RollBreaker] "..msg)
    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", {
            Title    = "RollBreaker ERROR",
            Text     = msg,
            Duration = 15,
        })
    end)
end

-- Try multiple Rayfield mirrors
local Rayfield
local mirrors = {
    "https://sirius.menu/rayfield",
    "https://raw.githubusercontent.com/SiriusSoftwareLtd/Rayfield/main/source.lua",
}
for _, url in ipairs(mirrors) do
    local ok, result = pcall(function()
        return loadstring(game:HttpGet(url, true))()
    end)
    if ok and result then
        Rayfield = result
        break
    end
end

if not Rayfield then
    showError("Rayfield failed to load.\nCheck: 1) HTTP enabled in executor\n2) Allow sirius.menu in executor settings")
    return
end

local Window = Rayfield:CreateWindow({
    Name              = "RollBreaker  v4",
    LoadingTitle      = "RollBreaker",
    LoadingSubtitle   = "Roll for Cars — Precision Boost",
    ConfigurationSaving = { Enabled = false },
    Discord           = { Enabled = false },
    KeySystem         = false,
})

-- ═══════════════════════════════════════════════════
--  Remote detection
-- ═══════════════════════════════════════════════════
local R = {}   -- R.Boost, R.Draw, R.Collect, R.Sell …

local BOOST_KW   = {"boost","click","rev","gas","nitro","rpm","race","accel","gear","shift"}
local DRAW_KW    = {"draw","zieh","roll","pull","spin","gacha","pack","card"}
local COLLECT_KW = {"collect","pickup","claim","daily","free","reward","coin","cash","money","clover"}
local SELL_KW    = {"sell","delete","remove","discard"}

local function matchKW(str, kws)
    local s = str:lower()
    for _, k in ipairs(kws) do if s:find(k,1,true) then return true end end
    return false
end

local function scanRemotes()
    R = {}
    local function walk(parent, depth)
        if depth > 8 then return end
        for _, v in ipairs(parent:GetChildren()) do
            if v:IsA("RemoteEvent") or v:IsA("RemoteFunction") then
                local n = v.Name
                if matchKW(n, BOOST_KW)   then R.Boost   = R.Boost   or v end
                if matchKW(n, DRAW_KW)    then R.Draw     = R.Draw    or v end
                if matchKW(n, COLLECT_KW) then R.Collect  = R.Collect or v end
                if matchKW(n, SELL_KW)    then R.Sell     = R.Sell    or v end
            end
            walk(v, depth + 1)
        end
    end
    walk(game, 0)
end
pcall(scanRemotes)

-- GUI button cache (race HUD boost button)
local boostGuiBtn = nil
local function findBoostGuiBtn()
    for _, v in ipairs(lp.PlayerGui:GetDescendants()) do
        if (v:IsA("TextButton") or v:IsA("ImageButton")) then
            if matchKW(v.Name, BOOST_KW) or
               (v:IsA("TextButton") and matchKW(v.Text, BOOST_KW)) then
                boostGuiBtn = v
                return v
            end
        end
    end
    return nil
end
pcall(findBoostGuiBtn)

-- ═══════════════════════════════════════════════════
--  BOOST FIRE
-- ═══════════════════════════════════════════════════
local boostCount = 0
local lastMethod = "none"

local function fireBoost()
    local fired = false

    -- 1) RemoteEvent
    if R.Boost then
        pcall(function()
            if R.Boost:IsA("RemoteEvent") then R.Boost:FireServer()
            else R.Boost:InvokeServer() end
        end)
        lastMethod = "Remote:"..R.Boost.Name
        fired = true
    end

    -- 2) GUI button (race HUD)
    if not boostGuiBtn then pcall(findBoostGuiBtn) end
    if boostGuiBtn and boostGuiBtn.Parent then
        pcall(function() boostGuiBtn.MouseButton1Click:Fire() end)
        lastMethod = "GUI:"..boostGuiBtn.Name
        fired = true
    end

    -- 3) ProximityPrompts matching boost keywords
    if not fired then
        for _, v in ipairs(workspace:GetDescendants()) do
            if v:IsA("ProximityPrompt") and matchKW(v.ActionText..v.ObjectText, BOOST_KW) then
                pcall(fireproximityprompt, v)
                lastMethod = "Prompt:"..v.ObjectText
                fired = true
                break
            end
        end
    end

    -- 4) ClickDetectors matching boost keywords
    if not fired then
        for _, v in ipairs(workspace:GetDescendants()) do
            if v:IsA("ClickDetector") and v.Parent and matchKW(v.Parent.Name, BOOST_KW) then
                pcall(fireclickdetector, v)
                lastMethod = "Click:"..v.Parent.Name
                fired = true
                break
            end
        end
    end

    if fired then boostCount = boostCount + 1 end
    return fired
end

-- ═══════════════════════════════════════════════════
--  DRAW (Ziehen / gacha roll)
-- ═══════════════════════════════════════════════════
local drawCount = 0

local function fireDraw()
    if R.Draw then
        pcall(function()
            if R.Draw:IsA("RemoteEvent") then R.Draw:FireServer()
            else R.Draw:InvokeServer() end
        end)
        drawCount = drawCount + 1
        return true
    end
    -- Try GUI button "Ziehen" / "Roll"
    for _, v in ipairs(lp.PlayerGui:GetDescendants()) do
        if (v:IsA("TextButton") or v:IsA("ImageButton")) and matchKW(v.Name, DRAW_KW) then
            pcall(function() v.MouseButton1Click:Fire() end)
            drawCount = drawCount + 1
            return true
        end
    end
    return false
end

-- ═══════════════════════════════════════════════════
--  PICKUP COLLECT (floor clovers / money / gears)
-- ═══════════════════════════════════════════════════
local function collectPickups()
    if not root then return 0 end
    local count = 0

    -- Method 1: proximity prompts on floor items
    for _, v in ipairs(workspace:GetDescendants()) do
        if v:IsA("ProximityPrompt") and matchKW(v.ActionText..v.ObjectText, COLLECT_KW) then
            pcall(fireproximityprompt, v)
            count = count + 1
        end
        if v:IsA("ClickDetector") and v.Parent then
            local n = v.Parent.Name:lower()
            if n:find("clover") or n:find("money") or n:find("cash") or n:find("pickup")
               or n:find("coin") or n:find("gear") or n:find("collect") then
                pcall(fireclickdetector, v)
                count = count + 1
            end
        end
    end

    -- Method 2: collect remote
    if R.Collect then
        pcall(function()
            if R.Collect:IsA("RemoteEvent") then R.Collect:FireServer()
            else R.Collect:InvokeServer() end
        end)
        count = count + 1
    end

    return count
end

-- ═══════════════════════════════════════════════════
--  RACE STATE DETECTION
-- ═══════════════════════════════════════════════════
-- The game shows the RPM gauge / boost bar only during a race.
-- We detect "in race" by looking for the RPM gauge Frame in PlayerGui.
local inRace = false

local function checkRaceState()
    for _, v in ipairs(lp.PlayerGui:GetDescendants()) do
        local n = v.Name:lower()
        if n:find("rpm") or n:find("boost") or n:find("race") or n:find("round") or n:find("runde") then
            if v:IsA("Frame") or v:IsA("ScreenGui") then
                if v.Visible then return true end
            end
        end
    end
    return false
end

-- ═══════════════════════════════════════════════════
--  RPM GAUGE READER
--  Tries to find the needle's current value so we can
--  fire exactly once when it enters the perfect zone.
-- ═══════════════════════════════════════════════════

-- Needle rotation mapping:
--   The gauge is a half-circle (180°).  Numbers 1–8 on the dial
--   map roughly to rotations -90° (left/low) → +90° (right/high).
--   Perfect zone ≈ numbers 6–7  →  rotation ≈ +35° to +70°
--   Adjust RPM_ROT_MIN / RPM_ROT_MAX after running "Find RPM Needle" below.
local RPM_ROT_MIN = 35    -- rotation degrees: enter perfect zone
local RPM_ROT_MAX = 72    -- rotation degrees: exit perfect zone

-- Direct value thresholds (if the game stores RPM as a plain number 1–8)
local RPM_VAL_MIN = 5.5
local RPM_VAL_MAX = 7.2

local rpmNeedle   = nil   -- Frame/ImageLabel whose .Rotation = needle angle
local rpmValue    = nil   -- NumberValue/IntValue whose .Value = RPM 1–8

local function findRpmObjects()
    rpmNeedle = nil; rpmValue = nil
    local NEEDLE_KW = {"needle","arrow","indicator","pointer","hand","zeiger","rpm","rev"}
    local VALUE_KW  = {"rpm","rev","speed","boost","gear"}
    for _, v in ipairs(lp.PlayerGui:GetDescendants()) do
        local n = v.Name:lower()
        if not rpmNeedle and (v:IsA("ImageLabel") or v:IsA("Frame")) then
            if matchKW(n, NEEDLE_KW) then rpmNeedle = v end
        end
        if not rpmValue and (v:IsA("NumberValue") or v:IsA("IntValue")) then
            if matchKW(n, VALUE_KW) then rpmValue = v end
        end
    end
end
pcall(findRpmObjects)

-- Returns true when the gauge is in the perfect zone
local function inPerfectZone()
    -- Method 1: direct value
    if rpmValue then
        local v = rpmValue.Value
        return v >= RPM_VAL_MIN and v <= RPM_VAL_MAX
    end
    -- Method 2: needle rotation
    if rpmNeedle then
        local r = rpmNeedle.Rotation
        return r >= RPM_ROT_MIN and r <= RPM_ROT_MAX
    end
    -- Method 3: no gauge found — return nil so caller can fallback
    return nil
end

-- ═══════════════════════════════════════════════════
--  STATE
-- ═══════════════════════════════════════════════════
local S = {
    autoBoost       = false,
    boostOnlyInRace = true,
    -- precision mode: fires ONCE on zone entry, waits for exit before next fire
    precisionMode   = true,
    -- fallback timed mode: used when RPM gauge can't be read
    -- empirically ≈0.22 s hits the sweet spot on a typical oscillating gauge
    fallbackInterval = 0.22,
    autoDraw        = false,
    drawDelay       = 0.5,
    autoCollect     = false,
    collectDelay    = 2,
    flying          = false,
    noclip          = false,
    infJump         = false,
    speedMult       = 1,
    jumpPower       = 50,
}

-- precision state
local wasInZone      = false   -- true while needle is inside the perfect band
local zoneFired      = false   -- we already fired this entry — don't fire again
local fallbackTimer  = 0

-- ═══════════════════════════════════════════════════
--  MAIN LOOPS
-- ═══════════════════════════════════════════════════
local timers = { draw=0, collect=0 }

RunService.Heartbeat:Connect(function(dt)

    -- ── BOOST ────────────────────────────────────
    if S.autoBoost then
        if S.boostOnlyInRace then
            inRace = checkRaceState()
            if not inRace then goto skipBoost end
        end

        local inZone = inPerfectZone()

        if inZone == nil then
            -- Can't read gauge → fallback timed mode
            fallbackTimer = fallbackTimer + dt
            if fallbackTimer >= S.fallbackInterval then
                fallbackTimer = 0
                fireBoost()
            end
        else
            -- Precision mode: fire exactly once per zone entry
            if inZone then
                if not wasInZone then
                    -- just entered the zone
                    wasInZone = true
                    zoneFired = false
                end
                if not zoneFired then
                    zoneFired = true
                    fireBoost()
                end
            else
                -- outside zone — reset so next entry fires again
                wasInZone = false
                zoneFired = false
            end
        end
        ::skipBoost::
    end

    -- ── AUTO DRAW ────────────────────────────────
    if S.autoDraw then
        timers.draw = timers.draw + dt
        if timers.draw >= S.drawDelay then
            timers.draw = 0
            fireDraw()
        end
    end

    -- ── AUTO COLLECT ─────────────────────────────
    if S.autoCollect then
        timers.collect = timers.collect + dt
        if timers.collect >= S.collectDelay then
            timers.collect = 0
            collectPickups()
        end
    end

    -- ── NOCLIP ───────────────────────────────────
    if S.noclip and char then
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") then p.CanCollide = false end
        end
    end
end)

-- ═══════════════════════════════════════════════════
--  MOVEMENT
-- ═══════════════════════════════════════════════════
local function applySpeed() if hum then hum.WalkSpeed = 16 * S.speedMult end end
local function applyJump()  if hum then hum.JumpPower  = S.jumpPower  end end

UserInputService.JumpRequest:Connect(function()
    if S.infJump and hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
end)

local flyBody, flyBG, flyConn
local FLY_SPEED = 80

local function startFly()
    if not root then return end
    flyBody = Instance.new("BodyVelocity")
    flyBody.Velocity  = Vector3.zero
    flyBody.MaxForce  = Vector3.new(1e9,1e9,1e9)
    flyBody.Parent    = root
    flyBG = Instance.new("BodyGyro")
    flyBG.MaxTorque   = Vector3.new(1e9,1e9,1e9)
    flyBG.P           = 1e4
    flyBG.Parent      = root
    if hum then hum.PlatformStand = true end
    flyConn = RunService.RenderStepped:Connect(function()
        if not S.flying then return end
        local cam = workspace.CurrentCamera
        local d = Vector3.zero
        if UserInputService:IsKeyDown(Enum.KeyCode.W)           then d = d + cam.CFrame.LookVector  end
        if UserInputService:IsKeyDown(Enum.KeyCode.S)           then d = d - cam.CFrame.LookVector  end
        if UserInputService:IsKeyDown(Enum.KeyCode.A)           then d = d - cam.CFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.D)           then d = d + cam.CFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.Space)       then d = d + Vector3.yAxis          end
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then d = d - Vector3.yAxis          end
        if d.Magnitude > 0 then d = d.Unit end
        flyBody.Velocity = d * FLY_SPEED
        flyBG.CFrame     = cam.CFrame
    end)
end

local function stopFly()
    if flyConn then flyConn:Disconnect(); flyConn=nil end
    if flyBody then flyBody:Destroy(); flyBody=nil end
    if flyBG   then flyBG:Destroy();   flyBG=nil   end
    if hum     then hum.PlatformStand = false       end
end

lp.CharacterAdded:Connect(function(c)
    char = c
    root = c:WaitForChild("HumanoidRootPart", 10)
    hum  = c:WaitForChild("Humanoid", 10)
    task.wait(0.5)
    applySpeed(); applyJump()
    if S.flying then task.wait(0.2); startFly() end
end)

-- ═══════════════════════════════════════════════════
--  UI
-- ═══════════════════════════════════════════════════

-- ─── BOOST (main tab) ─────────────────────────────
local TabBoost = Window:CreateTab("Race Boost", "zap")

TabBoost:CreateSection("Precision Boost")

TabBoost:CreateToggle({
    Name         = "Auto Boost  (fires ONCE per perfect zone entry)",
    CurrentValue = false,
    Flag         = "AutoBoost",
    Callback     = function(v)
        S.autoBoost   = v
        wasInZone     = false
        zoneFired     = false
        fallbackTimer = 0
        if v then
            local mode = (rpmNeedle or rpmValue)
                and "PRECISION — gauge detected"
                or  "TIMED FALLBACK ("..S.fallbackInterval.."s) — run Find RPM Needle in Admin tab"
            Rayfield:Notify({ Title="Auto Boost ON", Content=mode, Duration=6 })
        end
    end,
})

TabBoost:CreateToggle({
    Name         = "Only fire during Race  (recommended)",
    CurrentValue = true,
    Flag         = "OnlyInRace",
    Callback     = function(v) S.boostOnlyInRace = v end,
})

TabBoost:CreateSection("Perfect Zone Calibration")

TabBoost:CreateLabel("After 'Find RPM Needle' works, use these sliders to\nset where PERFEKT starts and ends on the gauge (degrees).")

TabBoost:CreateSlider({
    Name         = "Zone Enter — needle rotation MIN (°)",
    Range        = {-90, 90},
    Increment    = 1,
    CurrentValue = 35,
    Flag         = "ZoneRotMin",
    Callback     = function(v) RPM_ROT_MIN = v end,
})

TabBoost:CreateSlider({
    Name         = "Zone Exit  — needle rotation MAX (°)",
    Range        = {-90, 90},
    Increment    = 1,
    CurrentValue = 72,
    Flag         = "ZoneRotMax",
    Callback     = function(v) RPM_ROT_MAX = v end,
})

TabBoost:CreateSlider({
    Name         = "Fallback Interval (s)  — when gauge unreadable",
    Range        = {0.10, 1.0},
    Increment    = 0.01,
    CurrentValue = 0.22,
    Flag         = "FallbackInterval",
    Callback     = function(v) S.fallbackInterval = v end,
})

TabBoost:CreateSection("Debug")

TabBoost:CreateButton({
    Name     = "Check Needle State Now",
    Callback = function()
        local inZone = inPerfectZone()
        local rot    = rpmNeedle and string.format("%.1f°", rpmNeedle.Rotation) or "not found"
        local val    = rpmValue  and string.format("%.2f",  rpmValue.Value)     or "not found"
        local msg    = "In zone: "..tostring(inZone)
            .."\nNeedle rot: "..rot
            .."\nRPM val: "..val
            .."\nTotal fires: "..boostCount
        print("[RollBreaker] "..msg)
        Rayfield:Notify({Title="Needle State", Content=msg, Duration=6})
    end,
})

TabBoost:CreateButton({
    Name     = "Boost Once  (manual test)",
    Callback = function()
        local f = fireBoost()
        Rayfield:Notify({Title="Boost", Content=f and "Fired: "..lastMethod or "No remote — scan in Admin tab first", Duration=4})
    end,
})

-- ─── DRAW (Ziehen / gacha) ────────────────────────
local TabDraw = Window:CreateTab("Auto Draw", "circle-dollar-sign")

TabDraw:CreateSection("Auto Draw Cars")

TabDraw:CreateToggle({
    Name         = "Auto Draw  (Ziehen)",
    CurrentValue = false,
    Flag         = "AutoDraw",
    Callback     = function(v)
        S.autoDraw = v
        if v then Rayfield:Notify({Title="Auto Draw ON", Content="Drawing every "..S.drawDelay.."s", Duration=4}) end
    end,
})

TabDraw:CreateSlider({
    Name         = "Draw Delay (seconds)",
    Range        = {0.3, 5},
    Increment    = 0.1,
    CurrentValue = 0.5,
    Flag         = "DrawDelay",
    Callback     = function(v) S.drawDelay = v end,
})

TabDraw:CreateButton({
    Name     = "Draw Once",
    Callback = function()
        local f = fireDraw()
        Rayfield:Notify({Title="Draw", Content=f and "Drew! Total: "..drawCount or "No draw remote found", Duration=4})
    end,
})

-- ─── COLLECT (floor pickups) ──────────────────────
local TabCollect = Window:CreateTab("Collect", "leaf")

TabCollect:CreateSection("Floor Pickups  (clovers / money / gears)")

TabCollect:CreateToggle({
    Name         = "Auto Collect",
    CurrentValue = false,
    Flag         = "AutoCollect",
    Callback     = function(v)
        S.autoCollect = v
        if v then Rayfield:Notify({Title="Auto Collect ON", Content="Picking up every "..S.collectDelay.."s", Duration=4}) end
    end,
})

TabCollect:CreateSlider({
    Name         = "Collect Interval (seconds)",
    Range        = {0.5, 10},
    Increment    = 0.5,
    CurrentValue = 2,
    Flag         = "CollectDelay",
    Callback     = function(v) S.collectDelay = v end,
})

TabCollect:CreateButton({
    Name     = "Collect Now",
    Callback = function()
        local n = collectPickups()
        Rayfield:Notify({Title="Collect", Content="Triggered "..n.." pickup(s)", Duration=4})
    end,
})

-- ─── MOVEMENT ─────────────────────────────────────
local TabMove = Window:CreateTab("Movement", "gauge")

TabMove:CreateSection("Speed & Jump")

TabMove:CreateSlider({
    Name="Speed Multiplier", Range={1,15}, Increment=0.5, CurrentValue=1, Flag="SpeedMult",
    Callback=function(v) S.speedMult=v; applySpeed() end,
})
TabMove:CreateSlider({
    Name="Jump Power", Range={50,400}, Increment=10, CurrentValue=50, Flag="JumpPower",
    Callback=function(v) S.jumpPower=v; applyJump() end,
})
TabMove:CreateToggle({
    Name="Infinite Jump", CurrentValue=false, Flag="InfJump",
    Callback=function(v) S.infJump=v end,
})

TabMove:CreateSection("Fly & Clip")

TabMove:CreateToggle({
    Name="Fly  (WASD + Space / Ctrl)", CurrentValue=false, Flag="Fly",
    Callback=function(v)
        S.flying=v
        if v then startFly() else stopFly() end
    end,
})
TabMove:CreateSlider({
    Name="Fly Speed", Range={20,400}, Increment=10, CurrentValue=80, Flag="FlySpeed",
    Callback=function(v) FLY_SPEED=v end,
})
TabMove:CreateToggle({
    Name="Noclip", CurrentValue=false, Flag="Noclip",
    Callback=function(v)
        S.noclip=v
        if not v then
            for _,p in ipairs(char:GetDescendants()) do
                if p:IsA("BasePart") then p.CanCollide=true end
            end
        end
    end,
})

-- ─── TELEPORT ─────────────────────────────────────
local TabTp = Window:CreateTab("Teleport", "map-pin")

TabTp:CreateSection("Players")
TabTp:CreateDropdown({
    Name="Teleport to Player",
    Options=(function()
        local t={}
        for _,p in ipairs(Players:GetPlayers()) do if p~=lp then t[#t+1]=p.Name end end
        return t
    end)(),
    CurrentOption={}, Flag="TpPlayer",
    Callback=function(v)
        local n=v[1]; if not n then return end
        local t=Players:FindFirstChild(n)
        if t and t.Character and root then
            local r=t.Character:FindFirstChild("HumanoidRootPart")
            if r then root.CFrame=r.CFrame+Vector3.new(2,0,0) end
            Rayfield:Notify({Title="Teleport",Content="→ "..n,Duration=3})
        end
    end,
})

local tX,tY,tZ=0,5,0
TabTp:CreateSection("Coordinates")
TabTp:CreateInput({Name="X",PlaceholderText="0",RemoveTextAfterFocusLost=false,Flag="TpX",Callback=function(v) tX=tonumber(v) or 0 end})
TabTp:CreateInput({Name="Y",PlaceholderText="5",RemoveTextAfterFocusLost=false,Flag="TpY",Callback=function(v) tY=tonumber(v) or 5 end})
TabTp:CreateInput({Name="Z",PlaceholderText="0",RemoveTextAfterFocusLost=false,Flag="TpZ",Callback=function(v) tZ=tonumber(v) or 0 end})
TabTp:CreateButton({
    Name="Go to Coords",
    Callback=function()
        if root then root.CFrame=CFrame.new(tX,tY,tZ) end
        Rayfield:Notify({Title="Teleport",Content=string.format("%.0f / %.0f / %.0f",tX,tY,tZ),Duration=3})
    end,
})

-- ─── MISC ─────────────────────────────────────────
local TabMisc = Window:CreateTab("Misc", "shield")

TabMisc:CreateSection("Protections")
TabMisc:CreateToggle({
    Name="Anti-Kick", CurrentValue=false, Flag="AntiKick",
    Callback=function(v)
        if not v then return end
        local mt=getrawmetatable(game)
        local old=mt.__namecall
        setreadonly(mt,false)
        mt.__namecall=newcclosure(function(self,...)
            if getnamecallmethod()=="Kick" and self==lp then return end
            return old(self,...)
        end)
        setreadonly(mt,true)
        Rayfield:Notify({Title="Anti-Kick",Content="Enabled",Duration=3})
    end,
})
TabMisc:CreateToggle({
    Name="Full Bright", CurrentValue=false, Flag="FullBright",
    Callback=function(v)
        if not v then return end
        local L=game:GetService("Lighting")
        L.Brightness=2; L.ClockTime=14; L.FogEnd=1e9
        L.GlobalShadows=false
        L.Ambient=Color3.fromRGB(255,255,255)
        L.OutdoorAmbient=Color3.fromRGB(255,255,255)
    end,
})

TabMisc:CreateSection("Server")
TabMisc:CreateButton({
    Name="Server Hop",
    Callback=function()
        if httpRequest then
            local ok2,res=pcall(function()
                return httpRequest({Url=string.format(
                    "https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Desc&limit=100",
                    game.PlaceId),Method="GET"})
            end)
            if ok2 and res and res.Body then
                local ok3,data=pcall(function() return HttpService:JSONDecode(res.Body) end)
                if ok3 and data and data.data then
                    for _,srv in ipairs(data.data) do
                        if srv.id~=game.JobId and srv.playing<srv.maxPlayers then
                            TeleportService:TeleportToPlaceInstance(game.PlaceId,srv.id,lp)
                            return
                        end
                    end
                end
            end
        end
        TeleportService:Teleport(game.PlaceId,lp)
    end,
})

-- ─── ADMIN ────────────────────────────────────────
local TabAdmin = Window:CreateTab("Admin Tools", "terminal")

TabAdmin:CreateSection("RPM Gauge Finder")

TabAdmin:CreateButton({
    Name = "Find RPM Needle  (run DURING a race)",
    Callback = function()
        pcall(findRpmObjects)
        local msg = ""
        if rpmNeedle then
            msg = msg.."NEEDLE: "..rpmNeedle:GetFullName().."\nRotation now: "..string.format("%.1f", rpmNeedle.Rotation).."°\n"
        else
            msg = msg.."Needle: not found\n"
        end
        if rpmValue then
            msg = msg.."VALUE: "..rpmValue:GetFullName().."\nValue now: "..tostring(rpmValue.Value).."\n"
        else
            msg = msg.."RPM value: not found\n"
        end
        msg = msg.."\n→ Click in-game, watch rotation change in F9 console.\nSet Zone MIN/MAX in Race Boost tab to match PERFEKT zone."
        print("[RollBreaker RPM]\n"..msg)
        Rayfield:Notify({Title="RPM Scan", Content=msg, Duration=10})
    end,
})

TabAdmin:CreateButton({
    Name = "Print Needle Rotation LIVE  (10 s, F9)",
    Callback = function()
        if not rpmNeedle and not rpmValue then
            Rayfield:Notify({Title="RPM Live", Content="No needle found — run Find RPM Needle first", Duration=4})
            return
        end
        task.spawn(function()
            print("[RollBreaker] === RPM LIVE (10 s) ===")
            local t = 0
            local conn = RunService.Heartbeat:Connect(function(dt)
                t = t + dt
                if rpmNeedle then
                    print(string.format("  rot=%.1f°  inZone=%s", rpmNeedle.Rotation, tostring(inPerfectZone())))
                elseif rpmValue then
                    print(string.format("  val=%.2f  inZone=%s", rpmValue.Value, tostring(inPerfectZone())))
                end
            end)
            task.wait(10)
            conn:Disconnect()
            print("[RollBreaker] === RPM LIVE END ===")
        end)
        Rayfield:Notify({Title="RPM Live", Content="Printing 10 s of needle readings to F9…", Duration=5})
    end,
})

TabAdmin:CreateSection("Remote Scanner")

TabAdmin:CreateButton({
    Name="Print ALL Remotes  (F9)",
    Callback=function()
        local list={}
        local function w(p,path,d)
            if d>7 then return end
            for _,v in ipairs(p:GetChildren()) do
                local np=path.."/"..v.Name
                if v:IsA("RemoteEvent") or v:IsA("RemoteFunction") then
                    list[#list+1]=v.ClassName.." | "..np
                end
                w(v,np,d+1)
            end
        end
        w(game,"game",0)
        print("\n=== ROLLBREAKER REMOTES ("..#list..") ===")
        for _,l in ipairs(list) do print(l) end
        print("====================================\n")
        Rayfield:Notify({Title="Remotes",Content=#list.." remotes → F9",Duration=5})
    end,
})

TabAdmin:CreateButton({
    Name="Print GUI Buttons  (F9)",
    Callback=function()
        local list={}
        for _,v in ipairs(lp.PlayerGui:GetDescendants()) do
            if v:IsA("TextButton") or v:IsA("ImageButton") then
                list[#list+1]=v.ClassName.." '"..v.Name.."' text='"..(v:IsA("TextButton") and v.Text or "").."' @ "..v:GetFullName()
            end
        end
        print("\n=== GUI BUTTONS ("..#list..") ===")
        for _,l in ipairs(list) do print(l) end
        print("====================================\n")
        Rayfield:Notify({Title="GUI Buttons",Content=#list.." buttons → F9",Duration=5})
    end,
})

TabAdmin:CreateButton({
    Name="Print ProximityPrompts  (F9)",
    Callback=function()
        local list={}
        for _,v in ipairs(workspace:GetDescendants()) do
            if v:IsA("ProximityPrompt") then
                list[#list+1]='"'..v.ActionText..'" | "'..v.ObjectText..'" @ '..v:GetFullName()
            end
        end
        print("\n=== PROMPTS ("..#list..") ===")
        for _,l in ipairs(list) do print(l) end
        print("====================================\n")
        Rayfield:Notify({Title="Prompts",Content=#list.." prompts → F9",Duration=5})
    end,
})

TabAdmin:CreateSection("Detected")

TabAdmin:CreateButton({
    Name="Show Detected Remotes",
    Callback=function()
        local msg=""
        for k,v in pairs(R) do msg=msg..k..": "..v:GetFullName().."\n" end
        if msg=="" then msg="None — use Print ALL Remotes above" end
        print("[RollBreaker] Detected:\n"..msg)
        Rayfield:Notify({Title="Detected",Content=msg,Duration=10})
    end,
})

TabAdmin:CreateButton({
    Name="Re-scan Everything",
    Callback=function()
        pcall(scanRemotes)
        pcall(findBoostGuiBtn)
        local n=0; for _ in pairs(R) do n=n+1 end
        Rayfield:Notify({
            Title="Rescan done",
            Content=n.." remotes | BoostGUI: "..(boostGuiBtn and boostGuiBtn.Name or "none"),
            Duration=5,
        })
    end,
})

-- ═══════════════════════════════════════════════════
--  STARTUP
-- ═══════════════════════════════════════════════════
local nFound = (function() local n=0; for _ in pairs(R) do n=n+1 end; return n end)()

Rayfield:Notify({
    Title   = "RollBreaker v4 loaded",
    Content = string.format(
        "PlaceID %d | %d remotes\nNeedle: %s | RPM val: %s\n→ Race Boost tab to enable precision boost",
        game.PlaceId, nFound,
        rpmNeedle and rpmNeedle.Name or "not found",
        rpmValue  and rpmValue.Name  or "not found"
    ),
    Duration = 8,
})

print("[RollBreaker v4]  PlaceID:", game.PlaceId)
for k,v in pairs(R) do print("  "..k.." -> "..v:GetFullName()) end
if boostGuiBtn then print("  BoostGUI -> "..boostGuiBtn:GetFullName()) end
if rpmNeedle   then print("  RPM needle -> "..rpmNeedle:GetFullName().." rot="..rpmNeedle.Rotation) end
if rpmValue    then print("  RPM value  -> "..rpmValue:GetFullName().."  val="..rpmValue.Value)     end
