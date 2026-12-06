-- RollBreaker v5.1  --  Roll for Cars
-- Self-contained GUI (no Rayfield), precision boost, Velocity/Zynova compatible
-- loadstring(game:HttpGet("https://raw.githubusercontent.com/Vayrox/shootingstar/main/RollBreaker.lua"))()

local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService     = game:GetService("TweenService")

local lp   = Players.LocalPlayer
local char = lp.Character or lp.CharacterAdded:Wait()
local root = char:WaitForChild("HumanoidRootPart", 10)
local hum  = char:WaitForChild("Humanoid", 10)

-- ===================================================
--  SELF-CONTAINED GUI  (pure Roblox API, no library)
-- ===================================================
local C = {
    bg      = Color3.fromRGB(18,  18,  28),
    panel   = Color3.fromRGB(26,  26,  40),
    accent  = Color3.fromRGB(124, 58, 237),
    btnBg   = Color3.fromRGB(38,  38,  56),
    btnHov  = Color3.fromRGB(50,  50,  72),
    text    = Color3.fromRGB(230, 230, 240),
    dim     = Color3.fromRGB(140, 140, 160),
    on      = Color3.fromRGB( 52, 211, 153),
    off     = Color3.fromRGB( 80,  80,  96),
    danger  = Color3.fromRGB(239,  68,  68),
}

local sg = Instance.new("ScreenGui")
sg.Name = "RollBreaker"
sg.ResetOnSpawn = false
sg.DisplayOrder = 999
sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
pcall(function()
    if syn and syn.protect_gui then syn.protect_gui(sg) end
    sg.Parent = game:GetService("CoreGui")
end)
if not sg.Parent then sg.Parent = lp.PlayerGui end

local function new(cls, props, parent)
    local i = Instance.new(cls)
    for k, v in pairs(props or {}) do i[k] = v end
    if parent then i.Parent = parent end
    return i
end
local function corner(r, p) new("UICorner",{CornerRadius=UDim.new(0,r)},p) end

-- toast
local toastFrame = new("Frame",{
    Size=UDim2.new(0,280,0,56), Position=UDim2.new(1,-296,1,-72),
    BackgroundColor3=C.panel, BackgroundTransparency=1,
}, sg)
corner(8, toastFrame)
local toastTitle = new("TextLabel",{
    Size=UDim2.new(1,-12,0,18), Position=UDim2.new(0,12,0,8),
    BackgroundTransparency=1, Font=Enum.Font.GothamBold,
    TextColor3=C.text, TextSize=13, TextXAlignment=Enum.TextXAlignment.Left,
    Text="", ZIndex=2,
}, toastFrame)
local toastBody = new("TextLabel",{
    Size=UDim2.new(1,-12,0,22), Position=UDim2.new(0,12,0,28),
    BackgroundTransparency=1, Font=Enum.Font.Gotham,
    TextColor3=C.dim, TextSize=11, TextXAlignment=Enum.TextXAlignment.Left,
    Text="", ZIndex=2, TextWrapped=true,
}, toastFrame)
local notifyId = 0
local function notify(title, body, dur)
    notifyId = notifyId + 1
    local myId = notifyId
    toastTitle.Text = title or ""
    toastBody.Text  = body  or ""
    TweenService:Create(toastFrame,TweenInfo.new(0.2),{BackgroundTransparency=0}):Play()
    task.delay(dur or 4, function()
        if notifyId == myId then
            TweenService:Create(toastFrame,TweenInfo.new(0.3),{BackgroundTransparency=1}):Play()
        end
    end)
end

-- main window
local win = new("Frame",{
    Size=UDim2.new(0,420,0,500), Position=UDim2.new(0.5,-210,0.5,-250),
    BackgroundColor3=C.bg, ClipsDescendants=true,
}, sg)
corner(10, win)
new("UIStroke",{Color=Color3.fromRGB(50,50,70),Thickness=1},win)

-- drag
local dragging, dStart, dPos
local titleBar = new("Frame",{
    Size=UDim2.new(1,0,0,36), BackgroundColor3=C.panel, ZIndex=2,
}, win)
corner(10, titleBar)
new("Frame",{Size=UDim2.new(1,0,0,10),Position=UDim2.new(0,0,1,-10),
    BackgroundColor3=C.panel,BorderSizePixel=0,ZIndex=2},titleBar)
new("TextLabel",{
    Size=UDim2.new(1,-40,1,0), Position=UDim2.new(0,12,0,0),
    BackgroundTransparency=1, Font=Enum.Font.GothamBold,
    TextColor3=C.text, TextSize=14, TextXAlignment=Enum.TextXAlignment.Left,
    Text="RollBreaker v5", ZIndex=3,
}, titleBar)
local closeBtn = new("TextButton",{
    Size=UDim2.new(0,24,0,24), Position=UDim2.new(1,-30,0.5,-12),
    BackgroundColor3=C.danger, Font=Enum.Font.GothamBold,
    TextColor3=Color3.fromRGB(255,255,255), Text="X", TextSize=12, ZIndex=3,
}, titleBar)
corner(6, closeBtn)
closeBtn.MouseButton1Click:Connect(function() win.Visible = false end)

local minimized = false
local minBtn = new("TextButton",{
    Size=UDim2.new(0,24,0,24), Position=UDim2.new(1,-58,0.5,-12),
    BackgroundColor3=C.btnBg, Font=Enum.Font.GothamBold,
    TextColor3=C.text, Text="-", TextSize=16, ZIndex=3,
}, titleBar)
corner(6, minBtn)
minBtn.MouseButton1Click:Connect(function()
    minimized = not minimized
    local targetH = minimized and 36 or 500
    minBtn.Text = minimized and "+" or "-"
    TweenService:Create(win, TweenInfo.new(0.2, Enum.EasingStyle.Quad), {
        Size = UDim2.new(0, 420, 0, targetH)
    }):Play()
end)

titleBar.InputBegan:Connect(function(inp)
    if inp.UserInputType==Enum.UserInputType.MouseButton1 then
        dragging=true; dStart=inp.Position; dPos=win.Position
    end
end)
titleBar.InputEnded:Connect(function(inp)
    if inp.UserInputType==Enum.UserInputType.MouseButton1 then dragging=false end
end)
UserInputService.InputChanged:Connect(function(inp)
    if dragging and inp.UserInputType==Enum.UserInputType.MouseMovement then
        local d=inp.Position-dStart
        win.Position=UDim2.new(dPos.X.Scale,dPos.X.Offset+d.X,dPos.Y.Scale,dPos.Y.Offset+d.Y)
    end
end)

-- tab system
local tabBar = new("Frame",{
    Size=UDim2.new(1,0,0,32), Position=UDim2.new(0,0,0,36),
    BackgroundColor3=C.panel, ZIndex=2,
}, win)
new("UIListLayout",{FillDirection=Enum.FillDirection.Horizontal,SortOrder=Enum.SortOrder.LayoutOrder},tabBar)

local contentHolder = new("Frame",{
    Size=UDim2.new(1,0,1,-68), Position=UDim2.new(0,0,0,68),
    BackgroundTransparency=1,
}, win)

local TABS = {}
local activeTab = nil

local function makeTab(name)
    local scroll = new("ScrollingFrame",{
        Size=UDim2.new(1,0,1,0), BackgroundTransparency=1,
        ScrollBarThickness=3, ScrollBarImageColor3=C.accent,
        CanvasSize=UDim2.new(0,0,0,0), Visible=false,
    }, contentHolder)
    local layout = new("UIListLayout",{SortOrder=Enum.SortOrder.LayoutOrder,Padding=UDim.new(0,4)}, scroll)
    new("UIPadding",{PaddingTop=UDim.new(0,8),PaddingBottom=UDim.new(0,8),PaddingLeft=UDim.new(0,10),PaddingRight=UDim.new(0,10)}, scroll)

    local btn = new("TextButton",{
        Size=UDim2.new(0,84,1,0), BackgroundTransparency=1,
        Font=Enum.Font.GothamSemibold, TextColor3=C.dim,
        TextSize=11, Text=name, ZIndex=3,
    }, tabBar)
    local indicator = new("Frame",{
        Size=UDim2.new(0,0,0,2), Position=UDim2.new(0.5,0,1,-2),
        AnchorPoint=Vector2.new(0.5,0), BackgroundColor3=C.accent, ZIndex=4,
    }, btn)

    local tab = {scroll=scroll, btn=btn, indicator=indicator, layout=layout, layoutY=0}

    btn.MouseButton1Click:Connect(function()
        if activeTab then
            activeTab.scroll.Visible = false
            TweenService:Create(activeTab.indicator,TweenInfo.new(0.15),{Size=UDim2.new(0,0,0,2)}):Play()
            activeTab.btn.TextColor3 = C.dim
        end
        activeTab = tab
        scroll.Visible = true
        TweenService:Create(indicator,TweenInfo.new(0.15),{Size=UDim2.new(0.7,0,0,2)}):Play()
        btn.TextColor3 = C.text
    end)

    TABS[name] = tab
    return tab
end

local function switchTab(tab)
    if activeTab then
        activeTab.scroll.Visible = false
        TweenService:Create(activeTab.indicator,TweenInfo.new(0.15),{Size=UDim2.new(0,0,0,2)}):Play()
        activeTab.btn.TextColor3 = C.dim
    end
    activeTab = tab
    tab.scroll.Visible = true
    TweenService:Create(tab.indicator,TweenInfo.new(0.15),{Size=UDim2.new(0.7,0,0,2)}):Play()
    tab.btn.TextColor3 = C.text
end

local function updateCanvas(tab)
    tab.scroll.CanvasSize = UDim2.new(0,0,0,tab.layout.AbsoluteContentSize.Y+16)
end

local function addLabel(tab, text)
    local f = new("TextLabel",{
        Size=UDim2.new(1,-20,0,18), BackgroundTransparency=1,
        Font=Enum.Font.GothamSemibold, TextColor3=C.accent,
        TextSize=11, TextXAlignment=Enum.TextXAlignment.Left,
        Text="  "..string.upper(text), LayoutOrder=tab.layoutY,
    }, tab.scroll)
    tab.layoutY = tab.layoutY + 1
    updateCanvas(tab)
    return f
end

local function addButton(tab, text, cb)
    local btn = new("TextButton",{
        Size=UDim2.new(1,-20,0,32), BackgroundColor3=C.btnBg,
        Font=Enum.Font.GothamSemibold, TextColor3=C.text,
        TextSize=12, Text=text, LayoutOrder=tab.layoutY,
    }, tab.scroll)
    corner(6, btn)
    btn.MouseEnter:Connect(function() btn.BackgroundColor3=C.btnHov end)
    btn.MouseLeave:Connect(function() btn.BackgroundColor3=C.btnBg end)
    btn.MouseButton1Click:Connect(cb)
    tab.layoutY = tab.layoutY + 1
    updateCanvas(tab)
    return btn
end

local function addToggle(tab, text, default, cb)
    local row = new("Frame",{
        Size=UDim2.new(1,-20,0,32), BackgroundColor3=C.btnBg,
        LayoutOrder=tab.layoutY,
    }, tab.scroll)
    corner(6, row)
    new("TextLabel",{
        Size=UDim2.new(1,-54,1,0), Position=UDim2.new(0,10,0,0),
        BackgroundTransparency=1, Font=Enum.Font.Gotham,
        TextColor3=C.text, TextSize=12,
        TextXAlignment=Enum.TextXAlignment.Left, Text=text,
    }, row)

    local state = default or false
    local pill = new("TextButton",{
        Size=UDim2.new(0,42,0,22), Position=UDim2.new(1,-52,0.5,-11),
        BackgroundColor3=state and C.on or C.off, Text="", BorderSizePixel=0,
    }, row)
    corner(11, pill)
    local knob = new("Frame",{
        Size=UDim2.new(0,16,0,16), Position=UDim2.new(0, state and 22 or 4, 0.5,-8),
        BackgroundColor3=Color3.fromRGB(255,255,255),
    }, pill)
    corner(8, knob)

    local function setState(v)
        state = v
        TweenService:Create(pill,TweenInfo.new(0.15),{BackgroundColor3=v and C.on or C.off}):Play()
        TweenService:Create(knob,TweenInfo.new(0.15),{Position=UDim2.new(0,v and 22 or 4,0.5,-8)}):Play()
        cb(v)
    end
    pill.MouseButton1Click:Connect(function() setState(not state) end)
    row.InputBegan:Connect(function(inp)
        if inp.UserInputType==Enum.UserInputType.MouseButton1 then setState(not state) end
    end)
    tab.layoutY = tab.layoutY + 1
    updateCanvas(tab)
    return setState
end

local function addSlider(tab, text, min, max, default, cb)
    local row = new("Frame",{
        Size=UDim2.new(1,-20,0,46), BackgroundColor3=C.btnBg,
        LayoutOrder=tab.layoutY,
    }, tab.scroll)
    corner(6, row)
    local valLbl = new("TextLabel",{
        Size=UDim2.new(0,50,0,16), Position=UDim2.new(1,-58,0,8),
        BackgroundTransparency=1, Font=Enum.Font.GothamBold,
        TextColor3=C.accent, TextSize=12,
        TextXAlignment=Enum.TextXAlignment.Right, Text=tostring(default),
    }, row)
    new("TextLabel",{
        Size=UDim2.new(1,-68,0,16), Position=UDim2.new(0,10,0,8),
        BackgroundTransparency=1, Font=Enum.Font.Gotham,
        TextColor3=C.text, TextSize=12,
        TextXAlignment=Enum.TextXAlignment.Left, Text=text,
    }, row)
    local track = new("Frame",{
        Size=UDim2.new(1,-20,0,6), Position=UDim2.new(0,10,0,30),
        BackgroundColor3=C.off,
    }, row)
    corner(3, track)
    local fill = new("Frame",{
        Size=UDim2.new((default-min)/(max-min),0,1,0),
        BackgroundColor3=C.accent,
    }, track)
    corner(3, fill)
    local handle = new("Frame",{
        Size=UDim2.new(0,12,0,12),
        Position=UDim2.new((default-min)/(max-min),-6,0.5,-6),
        BackgroundColor3=Color3.fromRGB(255,255,255), ZIndex=2,
    }, track)
    corner(6, handle)

    local val = default
    local sliding = false
    local function setVal(x)
        local abs = track.AbsoluteSize.X
        if abs == 0 then return end
        local rel = math.clamp((x - track.AbsolutePosition.X) / abs, 0, 1)
        val = math.floor(min + (max-min)*rel + 0.5)
        valLbl.Text = tostring(val)
        fill.Size = UDim2.new(rel,0,1,0)
        handle.Position = UDim2.new(rel,-6,0.5,-6)
        cb(val)
    end
    track.InputBegan:Connect(function(inp)
        if inp.UserInputType==Enum.UserInputType.MouseButton1 then
            sliding=true; setVal(inp.Position.X)
        end
    end)
    track.InputEnded:Connect(function(inp)
        if inp.UserInputType==Enum.UserInputType.MouseButton1 then sliding=false end
    end)
    UserInputService.InputChanged:Connect(function(inp)
        if sliding and inp.UserInputType==Enum.UserInputType.MouseMovement then
            setVal(inp.Position.X)
        end
    end)
    tab.layoutY = tab.layoutY + 1
    updateCanvas(tab)
end

-- ===================================================
--  REMOTE DETECTION
-- ===================================================
local R = {}
local BOOST_KW   = {"drag","boost","click","nitro","rev","gas","rpm","race","press","accel"}
local DRAW_KW    = {"roll","draw","spin","gacha","pack","drum"}
local COLLECT_KW = {"collect","pickup","claim","daily","clover","coin","reward","free"}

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
                if matchKW(n,BOOST_KW)   then R.Boost   = R.Boost   or v end
                if matchKW(n,DRAW_KW)    then R.Draw     = R.Draw    or v end
                if matchKW(n,COLLECT_KW) then R.Collect  = R.Collect or v end
            end
            walk(v, depth+1)
        end
    end
    walk(game, 0)
end
pcall(scanRemotes)

-- Hardcoded lookup for confirmed Roll for Cars remotes
-- (overrides keyword scan with exact names from the game)
local function findKnown(name)
    local rs = game:GetService("ReplicatedStorage")
    local rem = rs:FindFirstChild("Remotes")
    return rem and rem:FindFirstChild(name) or nil
end
R.Boost   = findKnown("PressUpdate")  or R.Boost
R.Draw    = findKnown("RollRequest")  or R.Draw
R.Collect = findKnown("IndexCollect") or findKnown("DailyClaim") or R.Collect

local boostGuiBtn = nil
local function findBoostGuiBtn()
    for _, v in ipairs(lp.PlayerGui:GetDescendants()) do
        if (v:IsA("TextButton") or v:IsA("ImageButton")) and matchKW(v.Name, BOOST_KW) then
            boostGuiBtn = v; return v
        end
    end
end
pcall(findBoostGuiBtn)

-- ===================================================
--  BOOST FIRE
-- ===================================================
local boostCount = 0
local lastMethod = "none"
local firstBoostFired = false

local function fireBoost()
    local fired = false
    if R.Boost then
        pcall(function()
            if R.Boost:IsA("RemoteEvent") then R.Boost:FireServer()
            else R.Boost:InvokeServer() end
        end)
        lastMethod = "Remote:"..R.Boost.Name; fired = true
    end
    if not boostGuiBtn then pcall(findBoostGuiBtn) end
    if boostGuiBtn and boostGuiBtn.Parent then
        lastMethod = "GUI:"..boostGuiBtn.Name; fired = true
    end
    if not fired then
        for _, v in ipairs(workspace:GetDescendants()) do
            if v:IsA("ProximityPrompt") and matchKW(v.ActionText..v.ObjectText, BOOST_KW) then
                pcall(function() fireproximityprompt(v) end)
                lastMethod = "Prompt"; fired = true; break
            end
        end
    end
    if fired then
        boostCount = boostCount + 1
        if not firstBoostFired then
            firstBoostFired = true
            notify("BOOST FIRED!", "Method: "..lastMethod, 3)
        end
    end
    return fired
end

-- ===================================================
--  DRAW
-- ===================================================
local drawCount = 0
local function fireDraw()
    if R.Draw then
        pcall(function()
            if R.Draw:IsA("RemoteEvent") then R.Draw:FireServer()
            else R.Draw:InvokeServer() end
        end)
        drawCount = drawCount + 1; return true
    end
    for _, v in ipairs(lp.PlayerGui:GetDescendants()) do
        if (v:IsA("TextButton") or v:IsA("ImageButton")) and matchKW(v.Name, DRAW_KW) then
            drawCount = drawCount + 1; return true
        end
    end
    return false
end

-- ===================================================
--  COLLECT
-- ===================================================
local function collectPickups()
    local n = 0
    for _, v in ipairs(workspace:GetDescendants()) do
        if v:IsA("ProximityPrompt") and matchKW(v.ActionText..v.ObjectText, COLLECT_KW) then
            pcall(function() fireproximityprompt(v) end); n=n+1
        end
    end
    if R.Collect then
        pcall(function()
            if R.Collect:IsA("RemoteEvent") then R.Collect:FireServer()
            else R.Collect:InvokeServer() end
        end); n=n+1
    end
    return n
end

-- ===================================================
--  RACE STATE
-- ===================================================
local function checkRaceState()
    -- DragRaceHud exists in lobby but only Enabled during active races
    local hud = lp.PlayerGui:FindFirstChild("DragRaceHud")
    if hud and hud:IsA("ScreenGui") then
        return hud.Enabled == true
    end
    -- Fallback: any race-named ScreenGui
    for _, v in ipairs(lp.PlayerGui:GetChildren()) do
        local n = v.Name:lower()
        if v:IsA("ScreenGui") and (n:find("race") or n:find("drag") or n:find("rpm")) and v.Enabled then
            return true
        end
    end
    return false
end

-- ===================================================
--  RPM / FLASH DETECTOR
-- ===================================================
local RPM_ROT_MIN = -6
local RPM_ROT_MAX = 20
local rpmNeedle, rpmValue, flashElement = nil, nil, nil

local function getTach()
    local hud = lp.PlayerGui:FindFirstChild("DragRaceHud")
    local kit = hud and hud:FindFirstChild("Kit")
    local inner = kit and kit:FindFirstChild("DragRaceHud")
    local left = inner and inner:FindFirstChild("Left")
    return left and left:FindFirstChild("Tach") or nil
end

local function findRpmObjects()
    rpmNeedle=nil; rpmValue=nil; flashElement=nil
    local tach = getTach()
    if tach then
        rpmNeedle   = tach:FindFirstChild("Needle")
        flashElement = tach:FindFirstChild("Flash")
    end
    -- NO keyword fallback: Disc.Arrow (rot=0.0) always looks like it's in zone
end
pcall(findRpmObjects)

local function inPerfectZone()
    -- Flash.Visible is the definitive PERFEKT indicator (confirmed from watcher)
    if flashElement and flashElement.Parent then
        return flashElement.Visible
    end
    if rpmNeedle and rpmNeedle.Parent then
        local r = rpmNeedle.Rotation
        return r >= RPM_ROT_MIN and r <= RPM_ROT_MAX
    end
    return nil
end

-- ===================================================
--  STATE
-- ===================================================
local S = {
    autoBoost=true, boostOnlyInRace=true,
    fallbackInterval=0.22,
    autoDraw=false, drawDelay=0.5,
    autoCollect=false, collectDelay=2,
    flying=false, noclip=false, infJump=false,
    speedMult=1, jumpPower=50,
}
local wasInZone=false; local zoneFired=false; local fallbackTimer=0
local timers={draw=0,collect=0}
local needleRetryTimer=0

-- ===================================================
--  MAIN LOOPS
-- ===================================================
RunService.Heartbeat:Connect(function(dt)
    -- Auto-find: Tach only accessible when DragRaceHud is active
    if not flashElement or not flashElement.Parent then
        needleRetryTimer = needleRetryTimer + dt
        if needleRetryTimer >= 1.5 then
            needleRetryTimer = 0
            local prevFlash = flashElement
            pcall(findRpmObjects)
            if flashElement and flashElement ~= prevFlash then
                notify("Race gauge found!","Flash detector active", 4)
            end
        end
    else
        needleRetryTimer = 0
    end
    if S.autoBoost then
        if not S.boostOnlyInRace or checkRaceState() then
            local inZone = inPerfectZone()
            if inZone == nil then
                fallbackTimer = fallbackTimer + dt
                if fallbackTimer >= S.fallbackInterval then
                    fallbackTimer=0; fireBoost()
                end
            else
                if inZone then
                    if not wasInZone then wasInZone=true; zoneFired=false end
                    if not zoneFired then zoneFired=true; fireBoost() end
                else
                    wasInZone=false; zoneFired=false
                end
            end
        end
    end
    if S.autoDraw then
        timers.draw=timers.draw+dt
        if timers.draw>=S.drawDelay then timers.draw=0; fireDraw() end
    end
    if S.autoCollect then
        timers.collect=timers.collect+dt
        if timers.collect>=S.collectDelay then timers.collect=0; collectPickups() end
    end
    if S.noclip and char then
        for _,p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") then p.CanCollide=false end
        end
    end
end)

-- ===================================================
--  MOVEMENT
-- ===================================================
local function applySpeed() if hum then hum.WalkSpeed=16*S.speedMult end end
local function applyJump()  if hum then hum.JumpPower=S.jumpPower end end

UserInputService.JumpRequest:Connect(function()
    if S.infJump and hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
end)

local flyBody,flyBG,flyConn; local FLY_SPEED=80
local function startFly()
    if not root then return end
    flyBody=Instance.new("BodyVelocity"); flyBody.Velocity=Vector3.zero
    flyBody.MaxForce=Vector3.new(1e9,1e9,1e9); flyBody.Parent=root
    flyBG=Instance.new("BodyGyro"); flyBG.MaxTorque=Vector3.new(1e9,1e9,1e9)
    flyBG.P=1e4; flyBG.Parent=root
    if hum then hum.PlatformStand=true end
    flyConn=RunService.RenderStepped:Connect(function()
        if not S.flying then return end
        local cam=workspace.CurrentCamera; local d=Vector3.zero
        if UserInputService:IsKeyDown(Enum.KeyCode.W) then d=d+cam.CFrame.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.S) then d=d-cam.CFrame.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.A) then d=d-cam.CFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.D) then d=d+cam.CFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.Space) then d=d+Vector3.yAxis end
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then d=d-Vector3.yAxis end
        if d.Magnitude>0 then d=d.Unit end
        flyBody.Velocity=d*FLY_SPEED; flyBG.CFrame=cam.CFrame
    end)
end
local function stopFly()
    if flyConn then flyConn:Disconnect(); flyConn=nil end
    if flyBody then flyBody:Destroy(); flyBody=nil end
    if flyBG   then flyBG:Destroy(); flyBG=nil end
    if hum then hum.PlatformStand=false end
end

lp.CharacterAdded:Connect(function(c)
    char=c; root=c:WaitForChild("HumanoidRootPart",10)
    hum=c:WaitForChild("Humanoid",10)
    task.wait(0.5); applySpeed(); applyJump()
    if S.flying then task.wait(0.2); startFly() end
end)

-- ===================================================
--  BUILD TABS
-- ===================================================

-- BOOST
local tBoost = makeTab("BOOST")
addLabel(tBoost, "Precision Boost")

addToggle(tBoost,"Auto Boost (perfect zone only)",true,function(v)
    S.autoBoost=v; wasInZone=false; zoneFired=false; fallbackTimer=0
    if v then
        local mode=(rpmNeedle or rpmValue) and "Precision (gauge found)" or "Timed fallback"
        notify("Auto Boost ON", mode)
    end
end)

addToggle(tBoost,"Only fire during Race",true,function(v) S.boostOnlyInRace=v end)

addLabel(tBoost, "Fallback Interval (x0.01s)")
addSlider(tBoost,"Interval when gauge unreadable",10,100,22,function(v)
    S.fallbackInterval = v/100
end)

addLabel(tBoost, "Perfect Zone (needle rotation deg)")
addSlider(tBoost,"Zone Enter deg",-90,90,-6,function(v) RPM_ROT_MIN=v end)
addSlider(tBoost,"Zone Exit deg",-90,90,20,function(v) RPM_ROT_MAX=v end)

addLabel(tBoost, "Debug")
addButton(tBoost,"Check Needle Now",function()
    local iz=inPerfectZone()
    local rot=rpmNeedle and string.format("%.1f deg",rpmNeedle.Rotation) or "not found"
    local val=rpmValue and string.format("%.2f",rpmValue.Value) or "not found"
    notify("Needle","zone="..tostring(iz).." rot="..rot.." fires="..boostCount,6)
    print("[RB] zone="..tostring(iz).." rot="..rot.." val="..val)
end)
addButton(tBoost,"Boost Once",function()
    local f=fireBoost()
    notify("Boost Once", f and "Fired: "..lastMethod or "No remote found")
end)

-- DRAW
local tDraw = makeTab("DRAW")
addLabel(tDraw,"Auto Draw (RollDrumRoll)")

addToggle(tDraw,"Auto Draw Cars",false,function(v)
    S.autoDraw=v
    if v then notify("Auto Draw ON","Every "..S.drawDelay.."s") end
end)
addSlider(tDraw,"Draw Delay (x0.1 s)",1,30,5,function(v) S.drawDelay=v/10 end)
addButton(tDraw,"Draw Once",function()
    local f=fireDraw()
    notify("Draw",f and "Drew! Total: "..drawCount or "No draw remote found")
end)

addLabel(tDraw,"Collect Pickups")
addToggle(tDraw,"Auto Collect (clovers / money)",false,function(v)
    S.autoCollect=v
    if v then notify("Auto Collect ON","Every "..S.collectDelay.."s") end
end)
addSlider(tDraw,"Collect Interval (s)",1,20,2,function(v) S.collectDelay=v end)
addButton(tDraw,"Collect Now",function()
    local n=collectPickups()
    notify("Collect","Triggered "..n.." pickup(s)")
end)

-- MOVE
local tMove = makeTab("MOVE")
addLabel(tMove,"Speed & Jump")
addSlider(tMove,"Speed Multiplier",1,15,1,function(v) S.speedMult=v; applySpeed() end)
addSlider(tMove,"Jump Power",50,400,50,function(v) S.jumpPower=v; applyJump() end)
addToggle(tMove,"Infinite Jump",false,function(v) S.infJump=v end)

addLabel(tMove,"Fly (WASD + Space / LCtrl)")
addToggle(tMove,"Fly",false,function(v)
    S.flying=v
    if v then startFly() else stopFly() end
end)
addSlider(tMove,"Fly Speed",20,400,80,function(v) FLY_SPEED=v end)
addToggle(tMove,"Noclip",false,function(v)
    S.noclip=v
    if not v then
        for _,p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") then p.CanCollide=true end
        end
    end
end)

-- ADMIN
local tAdmin = makeTab("ADMIN")
addLabel(tAdmin,"Remote Scanner")

addButton(tAdmin,"Find RPM Needle (run in race)",function()
    pcall(findRpmObjects)
    local msg=""
    msg=msg.."Needle: "..(rpmNeedle and rpmNeedle:GetFullName() or "NOT FOUND").."\n"
    msg=msg.."RPM val: "..(rpmValue and rpmValue:GetFullName() or "NOT FOUND")
    if rpmNeedle then msg=msg.."\nRot now: "..string.format("%.1f",rpmNeedle.Rotation).."deg" end
    print("[RollBreaker RPM]\n"..msg)
    notify("RPM Scan", msg, 8)
end)

addButton(tAdmin,"Print ALL Remotes (F9)",function()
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
    print("\n=== REMOTES ("..#list..") ===")
    for _,l in ipairs(list) do print(l) end
    print("============================\n")
    notify("Remotes",#list.." remotes printed to F9")
end)

addButton(tAdmin,"Print GUI Buttons (F9)",function()
    local list={}
    for _,v in ipairs(lp.PlayerGui:GetDescendants()) do
        if v:IsA("TextButton") or v:IsA("ImageButton") then
            list[#list+1]=v.ClassName.." "..v.Name
        end
    end
    print("\n=== GUI BUTTONS ("..#list..") ===")
    for _,l in ipairs(list) do print(l) end
    notify("GUI Buttons",#list.." buttons -> F9")
end)

addButton(tAdmin,"Re-scan Remotes",function()
    pcall(scanRemotes); pcall(findBoostGuiBtn)
    local n=0; for _ in pairs(R) do n=n+1 end
    local names={}; for k,v in pairs(R) do names[#names+1]=k..":"..v.Name end
    notify("Re-scanned",n.." remotes: "..table.concat(names,", "))
end)

addButton(tAdmin,"Fire Boost NOW (test)",function()
    local ok = fireBoost()
    if not ok then
        notify("Fire Boost","No remote found — check remotes")
    end
end)

addButton(tAdmin,"Race State Check (F9)",function()
    local inRace = checkRaceState()
    local needle = rpmNeedle and rpmNeedle.Parent and "FOUND rot="..string.format("%.1f",rpmNeedle.Rotation) or "nil"
    local flash = flashElement and flashElement.Parent and "FOUND vis="..tostring(flashElement.Visible) or "nil"
    local zone = inPerfectZone()
    print(string.format("[RB] inRace=%s needle=%s flash=%s zone=%s", tostring(inRace), needle, flash, tostring(zone)))
    notify("State", string.format("race=%s flash=%s zone=%s", tostring(inRace), flash, tostring(zone)), 6)
end)

addButton(tAdmin,"Print RPM Live 10s (F9)",function()
    if not rpmNeedle and not rpmValue then
        notify("RPM Live","Run Find RPM Needle first"); return
    end
    local done = false
    local startT = tick()
    RunService.Heartbeat:Connect(function()
        if done then return end
        if tick()-startT >= 10 then done=true; return end
        if rpmNeedle then
            print(string.format("rot=%.1f inZone=%s",rpmNeedle.Rotation,tostring(inPerfectZone())))
        elseif rpmValue then
            print(string.format("val=%.2f inZone=%s",rpmValue.Value,tostring(inPerfectZone())))
        end
    end)
    notify("RPM Live","Printing 10s to F9...")
end)

addButton(tAdmin,"Scan Gauge Structure (F9)",function()
    -- Find the Disc element (gauge parent) and print its full tree
    local disc = nil
    for _, v in ipairs(lp.PlayerGui:GetDescendants()) do
        if v.Name == "Disc" then disc = v; break end
    end
    if not disc then
        notify("Scan Gauge","Disc not found - open F9"); return
    end
    print("\n=== GAUGE STRUCTURE: "..disc:GetFullName().." ===")
    local function tree(obj, indent)
        indent = indent or ""
        for _, v in ipairs(obj:GetChildren()) do
            local line = indent..v.ClassName.." '"..v.Name.."'"
            if v:IsA("GuiObject") then
                line = line.." rot="..string.format("%.1f",v.Rotation)
                if v:IsA("Frame") then
                    local c = v.BackgroundColor3
                    line = line..string.format(" rgb(%d,%d,%d)",c.R*255,c.G*255,c.B*255)
                    line = line.." vis="..tostring(v.Visible)
                end
                if v:IsA("ImageLabel") then
                    line = line.." img="..v.Image.." vis="..tostring(v.Visible)
                end
            end
            print(line)
            tree(v, indent.."  ")
        end
    end
    tree(disc)
    print("=== END ===\n")
    notify("Gauge scan done","Check F9 for structure")
end)

addButton(tAdmin,"Watch GUI Changes 10s (F9)",function()
    local snapshots = {}
    for _, v in ipairs(lp.PlayerGui:GetDescendants()) do
        if v:IsA("GuiObject") then
            local ok, rot = pcall(function() return v.Rotation end)
            local ok2, vis = pcall(function() return v.Visible end)
            snapshots[v] = {
                rot = ok and rot or 0,
                vis = ok2 and vis or false,
            }
        end
    end
    local changeCount = 0
    local done = false
    local startT = tick()
    notify("GUI Watcher","Watching 10s — start a race now!")
    RunService.Heartbeat:Connect(function()
        if done then return end
        if tick()-startT >= 10 then
            done = true
            if changeCount == 0 then print("[RB Watch] No GUI changes detected in 10s") end
            print("[RB Watch] Watch ended")
            return
        end
        for _, v in ipairs(lp.PlayerGui:GetDescendants()) do
            if v:IsA("GuiObject") then
                local snap = snapshots[v]
                local ok, rot = pcall(function() return v.Rotation end)
                local ok2, vis = pcall(function() return v.Visible end)
                local curRot = ok and rot or 0
                local curVis = ok2 and vis or false
                if snap then
                    if math.abs(curRot - snap.rot) > 0.5 then
                        changeCount = changeCount + 1
                        print(string.format("[RB ROT] %s rot %.1f->%.1f", v:GetFullName(), snap.rot, curRot))
                        snap.rot = curRot
                    end
                    if curVis ~= snap.vis then
                        changeCount = changeCount + 1
                        print(string.format("[RB VIS] %s vis %s->%s", v:GetFullName(), tostring(snap.vis), tostring(curVis)))
                        snap.vis = curVis
                    end
                else
                    changeCount = changeCount + 1
                    print(string.format("[RB NEW] %s %s rot=%.1f vis=%s", v:GetFullName(), v.ClassName, curRot, tostring(curVis)))
                    snapshots[v] = {rot=curRot, vis=curVis}
                end
            end
        end
    end)
end)

-- activate first tab
switchTab(TABS["BOOST"])

-- startup notification
local nFound=0; for _ in pairs(R) do nFound=nFound+1 end
notify("RollBreaker v5.10 loaded",
    string.format("%d remotes | AutoBoost ON | Flash detector | Waiting for race",
        nFound),
    8)
print("[RollBreaker v5.10] PlaceID:", game.PlaceId)
for k,v in pairs(R) do print("  "..k.." -> "..v:GetFullName()) end
