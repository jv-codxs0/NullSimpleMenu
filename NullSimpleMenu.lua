--[[
    NullSimpleMenu  v0.0.1
    Movement: Fly (Normal), Speed 1-100%, Jump 1-100%
    Body:     No Arms, No Legs, No Head, Invisible (client-side visuals)

    Load from GitHub:
    loadstring(game:HttpGet("https://raw.githubusercontent.com/<user>/<repo>/main/NullSimpleMenu.lua"))()
]]

local NAME, VERSION = "NullSimpleMenu", "0.0.1"

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local lp = Players.LocalPlayer

-- ================= Parent GUI =================
local function getParent()
    if gethui then
        local ok, h = pcall(gethui)
        if ok and h then return h end
    end
    local ok, cg = pcall(function() return game:GetService("CoreGui") end)
    if ok and cg then return cg end
    return lp:WaitForChild("PlayerGui")
end

local parent = getParent()
local oldGui = parent:FindFirstChild("NullSimpleMenuGui")
if oldGui then oldGui:Destroy() end

-- ================= State =================
local state = { Fly = false, Speed = false, Jump = false, NoArms = false, NoLegs = false, NoHead = false, Invisible = false }
local values = { Speed = 30, Jump = 30 } -- percent 1-100
local FLY_SPEED = 60
local defaults = { WalkSpeed = 16, JumpPower = 50 }
local upHeld, downHeld = false, false
local conns = {}
local alive = true

local function connect(sig, fn)
    local c = sig:Connect(fn)
    table.insert(conns, c)
    return c
end

local function speedFromPct(p) return 16 + (p - 1) / 99 * 184 end   -- 16 -> 200
local function jumpFromPct(p) return 50 + (p - 1) / 99 * 250 end    -- 50 -> 300

-- ================= Theme + helpers =================
local C = {
    bg = Color3.fromRGB(18, 18, 26),
    card = Color3.fromRGB(28, 28, 40),
    cardHover = Color3.fromRGB(36, 36, 52),
    accent = Color3.fromRGB(120, 95, 255),
    accent2 = Color3.fromRGB(70, 200, 255),
    off = Color3.fromRGB(60, 60, 82),
    text = Color3.fromRGB(240, 240, 252),
    sub = Color3.fromRGB(140, 140, 168),
    danger = Color3.fromRGB(255, 85, 105),
}

local function tween(obj, props, t, style)
    local tw = TweenService:Create(obj, TweenInfo.new(t or 0.2, style or Enum.EasingStyle.Quint, Enum.EasingDirection.Out), props)
    tw:Play()
    return tw
end

local function new(class, props, par)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    if par then o.Parent = par end
    return o
end

local function corner(obj, r)
    return new("UICorner", { CornerRadius = UDim.new(0, r or 12) }, obj)
end

local function pressFx(btn)
    local sc = new("UIScale", { Scale = 1 }, btn)
    connect(btn.InputBegan, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            tween(sc, { Scale = 0.94 }, 0.1)
        end
    end)
    connect(btn.InputEnded, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            tween(sc, { Scale = 1 }, 0.25, Enum.EasingStyle.Back)
        end
    end)
end

local function isPress(i)
    return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch
end

local function isMove(i)
    return i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch
end

local function makeDraggable(handle, target, onClick)
    local dragging, moved, startIn, startPos = false, false, nil, nil
    connect(handle.InputBegan, function(i)
        if isPress(i) then
            dragging, moved, startIn, startPos = true, false, i.Position, target.Position
        end
    end)
    connect(UIS.InputChanged, function(i)
        if dragging and isMove(i) then
            local d = i.Position - startIn
            if d.Magnitude > 6 then moved = true end
            if moved then
                target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
            end
        end
    end)
    connect(UIS.InputEnded, function(i)
        if dragging and isPress(i) then
            dragging = false
            if not moved and onClick then onClick() end
        end
    end)
end

-- ================= Character helpers =================
local function getHum()
    local c = lp.Character
    return c and c:FindFirstChildOfClass("Humanoid"), c and c:FindFirstChild("HumanoidRootPart")
end

-- ================= Fly =================
local bv, bg
local function stopFly()
    if bv then bv:Destroy() bv = nil end
    if bg then bg:Destroy() bg = nil end
    local hum = getHum()
    if hum then hum.PlatformStand = false end
end

local function startFly()
    stopFly()
    local hum, hrp = getHum()
    if not (hum and hrp) then return end
    hum.PlatformStand = true
    bv = new("BodyVelocity", { MaxForce = Vector3.new(9e9, 9e9, 9e9), Velocity = Vector3.zero }, hrp)
    bg = new("BodyGyro", { MaxTorque = Vector3.new(9e9, 9e9, 9e9), P = 9e4, CFrame = hrp.CFrame }, hrp)
end

-- ================= Body (client-side visuals) =================
local orig = setmetatable({}, { __mode = "k" })

local armN = {
    ["Left Arm"] = true, ["Right Arm"] = true,
    LeftUpperArm = true, LeftLowerArm = true, LeftHand = true,
    RightUpperArm = true, RightLowerArm = true, RightHand = true,
}
local legN = {
    ["Left Leg"] = true, ["Right Leg"] = true,
    LeftUpperLeg = true, LeftLowerLeg = true, LeftFoot = true,
    RightUpperLeg = true, RightLowerLeg = true, RightFoot = true,
}

local function isHeadAccessory(inst)
    local acc = inst:FindFirstAncestorOfClass("Accessory")
    if not acc then return false end
    local h = acc:FindFirstChild("Handle")
    if not h then return false end
    for _, a in ipairs(h:GetChildren()) do
        if a:IsA("Attachment") and (a.Name:find("Hat") or a.Name:find("Hair") or a.Name:find("Face")) then
            return true
        end
    end
    return false
end

local function shouldHide(inst)
    if inst.Name == "HumanoidRootPart" then return false end
    if inst:FindFirstAncestorOfClass("Tool") then return false end
    if state.Invisible then return true end
    if state.NoArms and armN[inst.Name] then return true end
    if state.NoLegs and legN[inst.Name] then return true end
    if state.NoHead then
        if inst.Name == "Head" then return true end
        if inst.Parent and inst.Parent.Name == "Head" and (inst:IsA("Decal") or inst:IsA("Texture")) then return true end
        if isHeadAccessory(inst) then return true end
    end
    return false
end

local function applyBody()
    local char = lp.Character
    if not char then return end
    for _, inst in ipairs(char:GetDescendants()) do
        if inst:IsA("BasePart") or inst:IsA("Decal") or inst:IsA("Texture") then
            if shouldHide(inst) then
                if orig[inst] == nil then orig[inst] = inst.Transparency end
                inst.Transparency = 1
            elseif orig[inst] ~= nil then
                inst.Transparency = orig[inst]
                orig[inst] = nil
            end
        end
    end
end

-- ================= Root GUI =================
local gui = new("ScreenGui", {
    Name = "NullSimpleMenuGui", ResetOnSpawn = false,
    IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, parent)

local W, H = 310, 440
local main = new("Frame", {
    Size = UDim2.fromOffset(0, 0),
    Position = UDim2.new(0.5, 0, 0.5, 0),
    BackgroundColor3 = C.bg, BorderSizePixel = 0, ClipsDescendants = true,
}, gui)
corner(main, 20)
local stroke = new("UIStroke", { Thickness = 2.2, Color = Color3.new(1, 1, 1), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, main)
local grad = new("UIGradient", {
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, C.accent),
        ColorSequenceKeypoint.new(0.5, C.accent2),
        ColorSequenceKeypoint.new(1, C.accent),
    }),
}, stroke)

tween(main, { Size = UDim2.fromOffset(W, H), Position = UDim2.new(0.5, -W / 2, 0.5, -H / 2) }, 0.55, Enum.EasingStyle.Back)

-- ----- Header -----
local header = new("Frame", { Size = UDim2.new(1, 0, 0, 50), BackgroundTransparency = 1 }, main)
local logo = new("TextLabel", {
    Size = UDim2.fromOffset(32, 32), Position = UDim2.fromOffset(12, 9),
    BackgroundColor3 = C.accent, Text = "N", TextColor3 = C.text,
    Font = Enum.Font.GothamBlack, TextSize = 18,
}, header)
corner(logo, 10)
new("UIGradient", {
    Color = ColorSequence.new(C.accent, C.accent2), Rotation = 45,
}, logo)

new("TextLabel", {
    Size = UDim2.new(1, -150, 0, 22), Position = UDim2.fromOffset(52, 6),
    BackgroundTransparency = 1, Text = NAME, TextColor3 = C.text,
    Font = Enum.Font.GothamBold, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left,
}, header)
new("TextLabel", {
    Size = UDim2.new(1, -150, 0, 16), Position = UDim2.fromOffset(52, 27),
    BackgroundTransparency = 1, Text = "v" .. VERSION, TextColor3 = C.sub,
    Font = Enum.Font.Gotham, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
}, header)

local function headerBtn(text, x, color)
    local b = new("TextButton", {
        Size = UDim2.fromOffset(28, 28), Position = UDim2.new(1, x, 0, 11),
        BackgroundColor3 = color, Text = text, TextColor3 = C.text,
        Font = Enum.Font.GothamBold, TextSize = 16, AutoButtonColor = false,
    }, header)
    corner(b, 14)
    pressFx(b)
    return b
end
local minBtn = headerBtn("-", -72, C.off)
local closeBtn = headerBtn("x", -40, C.danger)

-- ----- Tabs -----
local tabNames = { "Move", "Body", "About" }
local tabBar = new("Frame", {
    Size = UDim2.new(1, -20, 0, 36), Position = UDim2.fromOffset(10, 54),
    BackgroundColor3 = C.card, BorderSizePixel = 0,
}, main)
corner(tabBar, 12)

local indicator = new("Frame", {
    Size = UDim2.new(1 / #tabNames, -6, 1, -6), Position = UDim2.new(0, 3, 0, 3),
    BackgroundColor3 = C.accent, BorderSizePixel = 0,
}, tabBar)
corner(indicator, 9)
new("UIGradient", { Color = ColorSequence.new(C.accent, C.accent2), Rotation = 20 }, indicator)

local pagesBox = new("Frame", {
    Size = UDim2.new(1, -20, 1, -140), Position = UDim2.fromOffset(10, 98),
    BackgroundTransparency = 1, ClipsDescendants = true,
}, main)

local pages, tabButtons = {}, {}
local currentTab = 1

local function setTab(idx)
    currentTab = idx
    tween(indicator, { Position = UDim2.new((idx - 1) / #tabNames, 3, 0, 3) }, 0.35, Enum.EasingStyle.Back)
    for k, p in ipairs(pages) do
        tween(p, { Position = UDim2.new(k - idx, 0, 0, 0) }, 0.4)
        tween(tabButtons[k], { TextColor3 = (k == idx) and C.text or C.sub }, 0.2)
    end
end

for i, n in ipairs(tabNames) do
    local b = new("TextButton", {
        Size = UDim2.new(1 / #tabNames, 0, 1, 0), Position = UDim2.new((i - 1) / #tabNames, 0, 0, 0),
        BackgroundTransparency = 1, Text = n, TextColor3 = C.sub,
        Font = Enum.Font.GothamSemibold, TextSize = 13, ZIndex = 2, AutoButtonColor = false,
    }, tabBar)
    tabButtons[i] = b
    b.MouseButton1Click:Connect(function() setTab(i) end)

    local page = new("ScrollingFrame", {
        Size = UDim2.new(1, 0, 1, 0), Position = UDim2.new(i - 1, 0, 0, 0),
        BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3,
        ScrollBarImageColor3 = C.accent, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, pagesBox)
    new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, page)
    new("UIPadding", { PaddingRight = UDim.new(0, 4), PaddingBottom = UDim.new(0, 6) }, page)
    pages[i] = page
end

-- ----- Footer / status -----
local status = new("TextLabel", {
    Size = UDim2.new(1, -20, 0, 24), Position = UDim2.new(0, 10, 1, -30),
    BackgroundColor3 = C.card, Text = "Ready", TextColor3 = C.sub,
    Font = Enum.Font.Gotham, TextSize = 12,
}, main)
corner(status, 10)

local statusToken = 0
local function setStatus(txt, good)
    statusToken += 1
    local my = statusToken
    status.Text = txt
    status.TextColor3 = good and C.accent2 or C.sub
    status.TextTransparency = 0
    task.delay(2.2, function()
        if my == statusToken and status.Parent then
            tween(status, { TextTransparency = 0.45 }, 0.5)
        end
    end)
end

-- ================= Card builders =================
local function sectionLabel(page, text, order)
    new("TextLabel", {
        Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, Text = string.upper(text),
        TextColor3 = C.sub, Font = Enum.Font.GothamBold, TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = order,
    }, page)
end

local switchSetters = {}

local function buildCard(page, key, title, desc, order, withSlider, onToggle, onValue)
    local h = withSlider and 88 or 58
    local card = new("Frame", {
        Size = UDim2.new(1, 0, 0, h), BackgroundColor3 = C.card, BorderSizePixel = 0, LayoutOrder = order,
    }, page)
    corner(card, 14)
    local cs = new("UIStroke", { Color = C.accent, Thickness = 1.5, Transparency = 1 }, card)

    connect(card.MouseEnter, function() tween(card, { BackgroundColor3 = C.cardHover }, 0.15) end)
    connect(card.MouseLeave, function() tween(card, { BackgroundColor3 = C.card }, 0.2) end)

    new("TextLabel", {
        Size = UDim2.new(1, -120, 0, 20), Position = UDim2.fromOffset(14, 9),
        BackgroundTransparency = 1, Text = title, TextColor3 = C.text,
        Font = Enum.Font.GothamSemibold, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left,
    }, card)
    local descLbl = new("TextLabel", {
        Size = UDim2.new(1, -120, 0, 16), Position = UDim2.fromOffset(14, 29),
        BackgroundTransparency = 1, Text = desc, TextColor3 = C.sub,
        Font = Enum.Font.Gotham, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
    }, card)

    local valLbl
    if withSlider then
        valLbl = new("TextLabel", {
            Size = UDim2.fromOffset(46, 20), Position = UDim2.new(1, -112, 0, 9),
            BackgroundTransparency = 1, Text = values[key] .. "%", TextColor3 = C.accent2,
            Font = Enum.Font.GothamBold, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right,
        }, card)
    end

    local sw = new("TextButton", {
        Size = UDim2.fromOffset(46, 24), Position = UDim2.new(1, -60, 0, 10),
        BackgroundColor3 = C.off, Text = "", AutoButtonColor = false,
    }, card)
    corner(sw, 12)
    local dot = new("Frame", {
        Size = UDim2.fromOffset(18, 18), Position = UDim2.fromOffset(3, 3),
        BackgroundColor3 = C.text, BorderSizePixel = 0,
    }, sw)
    corner(dot, 9)
    pressFx(sw)

    local function setVisual(on)
        tween(sw, { BackgroundColor3 = on and C.accent or C.off }, 0.25)
        tween(dot, { Position = on and UDim2.fromOffset(25, 3) or UDim2.fromOffset(3, 3) }, 0.3, Enum.EasingStyle.Back)
        tween(cs, { Transparency = on and 0.15 or 1 }, 0.25)
    end

    local function setState(on, silent)
        state[key] = on
        setVisual(on)
        if onToggle then onToggle(on) end
        if not silent then setStatus(title .. (on and " enabled" or " disabled"), on) end
    end
    switchSetters[key] = setState
    sw.MouseButton1Click:Connect(function() setState(not state[key]) end)

    if withSlider then
        local hit = new("Frame", {
            Size = UDim2.new(1, -28, 0, 28), Position = UDim2.fromOffset(14, 52), BackgroundTransparency = 1,
        }, card)
        local track = new("Frame", {
            Size = UDim2.new(1, 0, 0, 8), Position = UDim2.new(0, 0, 0.5, -4),
            BackgroundColor3 = C.off, BorderSizePixel = 0,
        }, hit)
        corner(track, 4)
        local rel0 = (values[key] - 1) / 99
        local fill = new("Frame", { Size = UDim2.new(rel0, 0, 1, 0), BackgroundColor3 = C.accent, BorderSizePixel = 0 }, track)
        corner(fill, 4)
        new("UIGradient", { Color = ColorSequence.new(C.accent, C.accent2) }, fill)
        local knob = new("Frame", {
            Size = UDim2.fromOffset(18, 18), AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(rel0, 0, 0.5, 0), BackgroundColor3 = C.text, BorderSizePixel = 0,
        }, track)
        corner(knob, 9)

        local dragging = false
        local function update(input)
            local rel = math.clamp((input.Position.X - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
            local val = math.clamp(math.floor(1 + 99 * rel + 0.5), 1, 100)
            local r = (val - 1) / 99
            tween(fill, { Size = UDim2.new(r, 0, 1, 0) }, 0.08)
            tween(knob, { Position = UDim2.new(r, 0, 0.5, 0) }, 0.08)
            values[key] = val
            valLbl.Text = val .. "%"
            if onValue then onValue(val) end
        end
        connect(hit.InputBegan, function(i)
            if isPress(i) then
                dragging = true
                tween(knob, { Size = UDim2.fromOffset(26, 26) }, 0.15, Enum.EasingStyle.Back)
                update(i)
            end
        end)
        connect(UIS.InputChanged, function(i)
            if dragging and isMove(i) then update(i) end
        end)
        connect(UIS.InputEnded, function(i)
            if dragging and isPress(i) then
                dragging = false
                tween(knob, { Size = UDim2.fromOffset(18, 18) }, 0.2, Enum.EasingStyle.Back)
            end
        end)
    end

    return card
end

-- ================= Fly pad (UP / DOWN) =================
local flyPad = new("Frame", {
    Size = UDim2.fromOffset(70, 150), AnchorPoint = Vector2.new(1, 0.5),
    Position = UDim2.new(1, -16, 0.55, 0), BackgroundTransparency = 1, Visible = false,
}, gui)
new("UIListLayout", { Padding = UDim.new(0, 10), HorizontalAlignment = Enum.HorizontalAlignment.Center }, flyPad)

local function padBtn(text, setter)
    local b = new("TextButton", {
        Size = UDim2.fromOffset(64, 64), BackgroundColor3 = C.bg, Text = text, TextColor3 = C.text,
        Font = Enum.Font.GothamBold, TextSize = 13, AutoButtonColor = false,
    }, flyPad)
    corner(b, 32)
    new("UIStroke", { Color = C.accent, Thickness = 2 }, b)
    pressFx(b)
    connect(b.InputBegan, function(i)
        if isPress(i) then setter(true) tween(b, { BackgroundColor3 = C.accent }, 0.1) end
    end)
    connect(b.InputEnded, function(i)
        if isPress(i) then setter(false) tween(b, { BackgroundColor3 = C.bg }, 0.2) end
    end)
end
padBtn("UP", function(v) upHeld = v end)
padBtn("DOWN", function(v) downHeld = v end)

connect(UIS.InputBegan, function(i, gp)
    if gp then return end
    if i.KeyCode == Enum.KeyCode.E then upHeld = true end
    if i.KeyCode == Enum.KeyCode.Q then downHeld = true end
end)
connect(UIS.InputEnded, function(i)
    if i.KeyCode == Enum.KeyCode.E then upHeld = false end
    if i.KeyCode == Enum.KeyCode.Q then downHeld = false end
end)

-- ================= Page 1: Move =================
local mv = pages[1]
sectionLabel(mv, "Movement", 1)

buildCard(mv, "Fly", "Fly (Normal)", "Joystick moves, UP/DOWN to rise or fall", 2, false, function(on)
    flyPad.Visible = on
    if on then startFly() else stopFly() upHeld, downHeld = false, false end
end)

buildCard(mv, "Speed", "Speed", "Walk speed boost", 3, true, function(on)
    local hum = getHum()
    if hum then
        if on then defaults.WalkSpeed = hum.WalkSpeed else hum.WalkSpeed = defaults.WalkSpeed end
    end
end)

buildCard(mv, "Jump", "Jump", "Jump power boost", 4, true, function(on)
    local hum = getHum()
    if hum then
        hum.UseJumpPower = true
        if on then defaults.JumpPower = hum.JumpPower else hum.JumpPower = defaults.JumpPower end
    end
end)

-- ================= Page 2: Body =================
local bd = pages[2]
sectionLabel(bd, "Body (only you see this)", 1)
buildCard(bd, "NoArms", "No Arms", "Hide both arms", 2, false, applyBody)
buildCard(bd, "NoLegs", "No Legs", "Hide both legs", 3, false, applyBody)
buildCard(bd, "NoHead", "No Head", "Hide head, face and hats", 4, false, applyBody)
buildCard(bd, "Invisible", "Invisible", "Hide your whole character", 5, false, applyBody)

-- ================= Page 3: About =================
local ab = pages[3]
sectionLabel(ab, "Info", 1)

local info = new("Frame", { Size = UDim2.new(1, 0, 0, 112), BackgroundColor3 = C.card, BorderSizePixel = 0, LayoutOrder = 2 }, ab)
corner(info, 14)
new("TextLabel", {
    Size = UDim2.new(1, -24, 1, -16), Position = UDim2.fromOffset(12, 8), BackgroundTransparency = 1,
    Text = NAME .. "  v" .. VERSION .. "\nSpeed and Jump use 1-100% scales.\nBody cheats are client-side visuals.\nDrag the title bar to move the menu.\nPC keys: E = up, Q = down while flying.",
    TextColor3 = C.sub, Font = Enum.Font.Gotham, TextSize = 12, TextWrapped = true,
    TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
}, info)

local function actionBtn(text, order, color, fn)
    local b = new("TextButton", {
        Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = color, Text = text, TextColor3 = C.text,
        Font = Enum.Font.GothamBold, TextSize = 13, AutoButtonColor = false, LayoutOrder = order,
    }, ab)
    corner(b, 12)
    pressFx(b)
    b.MouseButton1Click:Connect(fn)
    return b
end

actionBtn("Reset all cheats", 3, C.off, function()
    for key, setter in pairs(switchSetters) do
        if state[key] then setter(false, true) end
    end
    setStatus("All cheats reset", true)
end)

-- ================= Minimize bubble =================
local bubble = new("TextButton", {
    Size = UDim2.fromOffset(48, 48), BackgroundColor3 = C.accent, Text = "N", TextColor3 = C.text,
    Font = Enum.Font.GothamBlack, TextSize = 22, AutoButtonColor = false, Visible = false,
}, gui)
corner(bubble, 24)
new("UIStroke", { Color = C.accent2, Thickness = 2 }, bubble)
new("UIGradient", { Color = ColorSequence.new(C.accent, C.accent2), Rotation = 45 }, bubble)
local bubbleScale = new("UIScale", { Scale = 1 }, bubble)

local function minimize()
    local ap = main.AbsolutePosition
    bubble.Position = UDim2.fromOffset(ap.X, ap.Y)
    bubble.Visible = true
    bubbleScale.Scale = 0
    tween(bubbleScale, { Scale = 1 }, 0.4, Enum.EasingStyle.Back)
    main.Visible = false
end

local function restore()
    local vp = workspace.CurrentCamera.ViewportSize
    local ap = bubble.AbsolutePosition
    local x = math.clamp(ap.X, 0, math.max(0, vp.X - W))
    local y = math.clamp(ap.Y, 0, math.max(0, vp.Y - H))
    bubble.Visible = false
    main.Size = UDim2.fromOffset(0, 0)
    main.Position = UDim2.fromOffset(x, y)
    main.Visible = true
    tween(main, { Size = UDim2.fromOffset(W, H) }, 0.4, Enum.EasingStyle.Back)
end

minBtn.MouseButton1Click:Connect(minimize)
makeDraggable(header, main)
makeDraggable(bubble, bubble, restore)

-- ================= Unload =================
local function unload()
    alive = false
    for key in pairs(state) do state[key] = false end
    stopFly()
    applyBody()
    local hum = getHum()
    if hum then
        hum.WalkSpeed = defaults.WalkSpeed
        hum.UseJumpPower = true
        hum.JumpPower = defaults.JumpPower
    end
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    tween(main, { Size = UDim2.fromOffset(0, 0), Position = UDim2.new(main.Position.X.Scale, main.Position.X.Offset + W / 2, main.Position.Y.Scale, main.Position.Y.Offset + H / 2) }, 0.3)
    task.delay(0.35, function() gui:Destroy() end)
end
closeBtn.MouseButton1Click:Connect(unload)

-- ================= Main loop =================
local acc = 0
connect(RunService.Heartbeat, function(dt)
    if not alive then return end
    grad.Rotation = (grad.Rotation + dt * 60) % 360

    local hum, hrp = getHum()
    if not hum then return end

    if state.Speed then hum.WalkSpeed = speedFromPct(values.Speed) end
    if state.Jump then
        hum.UseJumpPower = true
        hum.JumpPower = jumpFromPct(values.Jump)
    end

    if state.Fly and hrp then
        if not (bv and bv.Parent) then startFly() end
        local cam = workspace.CurrentCamera
        local vertical = (upHeld and 1 or 0) - (downHeld and 1 or 0)
        bv.Velocity = hum.MoveDirection * FLY_SPEED + Vector3.new(0, vertical * FLY_SPEED, 0)
        bg.CFrame = cam.CFrame
    end

    acc += dt
    if acc >= 0.3 then
        acc = 0
        if state.NoArms or state.NoLegs or state.NoHead or state.Invisible then applyBody() end
    end
end)

-- Re-apply on respawn
connect(lp.CharacterAdded, function()
    bv, bg = nil, nil
    task.wait(1)
    if state.Fly then startFly() end
    applyBody()
end)

setTab(1)
setStatus(NAME .. " v" .. VERSION .. " loaded", true)
