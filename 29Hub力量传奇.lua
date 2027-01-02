local CONFIG = {
    Title = "29HUB",
    Subtitle = "力量传奇 · 请输入卡密使用脚本",
    BadgeText = "29HUB",
    VersionTag = "29HUB",
    QQGroup = "1126433096",
    AuthorQQ = "3648743257",
    GetKeyText = "1126433096",
    SaveFile = "29Hub_LiquidKey.txt",
    LogoAsset = "rbxthumb://type=Asset&id=116535138668798&w=420&h=420",
    LogoFile = "29Hub_Logo.png",
    BgAsset = "rbxthumb://type=Asset&id=136079882269443&w=768&h=432",
    BgFile = "29Hub_Bg.png",

    ValidKeys = {
        ["29nb"] = true,
        ["29NB"] = true,
    },

    CustomVerify = nil,

    OnSuccess = function(verifiedKey)
        print("[29Hub] Verified:", verifiedKey)
    end,
}

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local CoreGui = game:GetService("CoreGui")
local Lighting = game:GetService("Lighting")

local LocalPlayer = Players.LocalPlayer

if getgenv and getgenv().Hub29LiquidKeyCleanup then
    pcall(getgenv().Hub29LiquidKeyCleanup)
end

local function getGuiParent()
    if gethui then
        local ok, h = pcall(gethui)
        if ok and h then return h end
    end
    local okCore = pcall(function()
        return CoreGui.Name
    end)
    if okCore then
        return CoreGui
    end
    return LocalPlayer:WaitForChild("PlayerGui")
end

local function copyToClipboard(text)
    local ok = pcall(function()
        if setclipboard then
            setclipboard(tostring(text))
        elseif toclipboard then
            toclipboard(tostring(text))
        else
            error("no clipboard")
        end
    end)
    return ok
end

local function saveKey(key)
    pcall(function()
        if writefile then
            writefile(CONFIG.SaveFile, tostring(key))
        end
    end)
end

local function loadSavedKey()
    local ok, data = pcall(function()
        if isfile and readfile and isfile(CONFIG.SaveFile) then
            return readfile(CONFIG.SaveFile)
        end
        return ""
    end)
    if ok and type(data) == "string" then
        return data:match("^%s*(.-)%s*$") or ""
    end
    return ""
end

local function deleteSavedKey()
    pcall(function()
        if isfile and delfile and isfile(CONFIG.SaveFile) then
            delfile(CONFIG.SaveFile)
        end
    end)
end

local function resolveImage(assetId, fileName)
    if type(assetId) == "string" and assetId ~= "" then
        return assetId
    end
    local ok, custom = pcall(function()
        if fileName and isfile and isfile(fileName) then
            if getcustomasset then return getcustomasset(fileName) end
            if getsynasset then return getsynasset(fileName) end
        end
        return ""
    end)
    if ok and type(custom) == "string" then
        return custom
    end
    return ""
end

local LOGO_IMG = resolveImage(CONFIG.LogoAsset, CONFIG.LogoFile)
local BG_IMG = resolveImage(CONFIG.BgAsset, CONFIG.BgFile)
if BG_IMG == "" then
    BG_IMG = LOGO_IMG
end

local COLORS = {
    Backdrop = Color3.fromRGB(4, 4, 6),
    GlassDark = Color3.fromRGB(10, 10, 13),
    GlassPanel = Color3.fromRGB(6, 6, 9),
    GlassInner = Color3.fromRGB(255, 255, 255),
    InputFill = Color3.fromRGB(7, 7, 10),
    TextPrimary = Color3.fromRGB(248, 248, 250),
    TextSecondary = Color3.fromRGB(182, 184, 194),
    TextMuted = Color3.fromRGB(122, 124, 134),
    Silver = Color3.fromRGB(238, 240, 246),
    Titanium = Color3.fromRGB(188, 193, 204),
    Slate = Color3.fromRGB(120, 124, 136),
    Success = Color3.fromRGB(72, 224, 148),
    Error = Color3.fromRGB(248, 96, 108),
    Warning = Color3.fromRGB(242, 202, 110),
}

local function tween(obj, info, props)
    local ok, t = pcall(function()
        local tw = TweenService:Create(obj, info, props)
        tw:Play()
        return tw
    end)
    return ok and t or nil
end

local function make(className, props, parent)
    local inst = Instance.new(className)
    if props then
        for k, v in pairs(props) do
            inst[k] = v
        end
    end
    if parent then
        inst.Parent = parent
    end
    return inst
end

local function addCorner(parent, radius)
    return make("UICorner", { CornerRadius = UDim.new(0, radius) }, parent)
end

local function addStroke(parent, color, thickness, transparency)
    return make("UIStroke", {
        Color = color,
        Thickness = thickness or 1,
        Transparency = transparency or 0,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, parent)
end

local function addGradient(parent, colorSeq, rotation, transSeq)
    local g = make("UIGradient", {
        Color = colorSeq,
        Rotation = rotation or 0,
    }, parent)
    if transSeq then
        g.Transparency = transSeq
    end
    return g
end

local connections = {}
local alive = true
local phase = "key"
local keyCardVisible = true
local mainVisible = false
local verifying = false
local bootActive = false
local draggingMain = false
local wrongAttempts = 0
local MAX_WRONG_ATTEMPTS = 3
local blurTargetSize = 20
local dynamicBgEnabled = true
local userScaleMult = 1.0

local function bind(signal, fn)
    local conn = signal:Connect(fn)
    table.insert(connections, conn)
    return conn
end

local function triggerFlash(target)
    if not target or not target.Parent then return end
    local flash = make("Frame", {
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = Color3.fromRGB(255, 255, 255),
        BackgroundTransparency = 0.78,
        BorderSizePixel = 0,
        ZIndex = (target.ZIndex or 10) + 1,
    }, target)
    local cr = target:FindFirstChildOfClass("UICorner")
    if cr then
        addCorner(flash, cr.CornerRadius.Offset)
    end
    tween(flash, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { BackgroundTransparency = 1 })
    task.delay(0.30, function()
        if flash and flash.Parent then
            flash:Destroy()
        end
    end)
end

local function addPressFeedback(btn, strokeObj, baseTrans, hoverTrans, pressScale, targetFrame)
    if not btn then return end
    local vis = targetFrame or btn
    local uiScale = vis:FindFirstChildOfClass("UIScale") or make("UIScale", { Scale = 1 }, vis)
    local pScale = pressScale or 0.955
    local bTrans = baseTrans or vis.BackgroundTransparency
    local hTrans = hoverTrans or math.max(0, bTrans - 0.08)
    local baseStrokeTrans = strokeObj and strokeObj.Transparency or nil
    local hovering = false
    bind(btn.MouseEnter, function()
        hovering = true
        tween(uiScale, TweenInfo.new(0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Scale = 1.018 })
        tween(vis, TweenInfo.new(0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { BackgroundTransparency = hTrans })
        if strokeObj and baseStrokeTrans then
            tween(strokeObj, TweenInfo.new(0.16, Enum.EasingStyle.Quint), { Transparency = math.max(0.08, baseStrokeTrans - 0.24) })
        end
    end)
    bind(btn.MouseLeave, function()
        hovering = false
        tween(uiScale, TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Scale = 1 })
        tween(vis, TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { BackgroundTransparency = bTrans })
        if strokeObj and baseStrokeTrans then
            tween(strokeObj, TweenInfo.new(0.22, Enum.EasingStyle.Quint), { Transparency = baseStrokeTrans })
        end
    end)
    bind(btn.InputBegan, function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            tween(uiScale, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = pScale })
            tween(vis, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = math.max(0, hTrans - 0.07) })
            if strokeObj and baseStrokeTrans then
                tween(strokeObj, TweenInfo.new(0.08, Enum.EasingStyle.Quad), { Transparency = math.max(0.04, baseStrokeTrans - 0.34) })
            end
        end
    end)
    bind(btn.InputEnded, function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            tween(uiScale, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = hovering and 1.018 or 1 })
            tween(vis, TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { BackgroundTransparency = hovering and hTrans or bTrans })
            if strokeObj and baseStrokeTrans then
                tween(strokeObj, TweenInfo.new(0.22, Enum.EasingStyle.Quint), { Transparency = hovering and math.max(0.08, baseStrokeTrans - 0.24) or baseStrokeTrans })
            end
            triggerFlash(vis)
        end
    end)
end

local function animateLiquidThumb(thumb, on)
    local targetPos = on and UDim2.new(0, 22, 0.5, 0) or UDim2.new(0, 3, 0.5, 0)
    tween(thumb, TweenInfo.new(0.11, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        Size = UDim2.fromOffset(24, 18),
    })
    tween(thumb, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
        Position = targetPos,
    })
    task.delay(0.09, function()
        if thumb and thumb.Parent then
            tween(thumb, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
                Size = UDim2.fromOffset(18, 18),
            })
        end
    end)
end


local Gui = make("ScreenGui", {
    Name = "Hub29_iOS27_LiquidGlass_Suite",
    IgnoreGuiInset = true,
    ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    DisplayOrder = 9999,
}, getGuiParent())

local Backdrop = make("Frame", {
    Name = "Backdrop",
    Size = UDim2.fromScale(1, 1),
    BackgroundColor3 = COLORS.Backdrop,
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ZIndex = 0,
}, Gui)

local BlurObj
pcall(function()
    local oldBlur = Lighting:FindFirstChild("Hub29LiquidGlassBlur")
    if oldBlur then
        oldBlur:Destroy()
    end
    BlurObj = Instance.new("BlurEffect")
    BlurObj.Name = "Hub29LiquidGlassBlur"
    BlurObj.Size = 0
    BlurObj.Parent = Lighting
end)

local Stage = make("Frame", {
    Name = "KeyStage",
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(420, 440),
    BackgroundTransparency = 1,
    ZIndex = 2,
}, Gui)

local IslandScale
local MainScale
local AdaptiveScale = make("UIScale", { Scale = 1 }, Stage)

local function updateScale()
    local cam = workspace.CurrentCamera
    if not cam then return end
    local vp = cam.ViewportSize
    local sKey = math.min((vp.X - 32) / 420, (vp.Y - 32) / 450, 1.08)
    local finalKey = math.clamp(sKey, 0.58, 1.08)
    AdaptiveScale.Scale = finalKey
    if IslandScale then
        IslandScale.Scale = math.clamp(finalKey, 0.84, 1.12)
    end
    if MainScale then
        local sMain = math.min((vp.X - 36) / 560, (vp.Y - 96) / 380, 1.06)
        MainScale.Scale = math.clamp(sMain * userScaleMult, 0.55, 1.18)
    end
end
updateScale()

if workspace.CurrentCamera then
    bind(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"), updateScale)
end

local function createGlowOrb(parent, size, colorA, colorB, pos, transparency, zIdx)
    local orb = make("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = pos,
        Size = UDim2.fromOffset(size, size),
        BackgroundColor3 = colorA,
        BackgroundTransparency = transparency,
        BorderSizePixel = 0,
        ZIndex = zIdx or 1,
    }, parent)
    addCorner(orb, math.floor(size / 2))
    addGradient(
        orb,
        ColorSequence.new({
            ColorSequenceKeypoint.new(0, colorA),
            ColorSequenceKeypoint.new(0.55, colorB),
            ColorSequenceKeypoint.new(1, colorA),
        }),
        45,
        NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.25),
            NumberSequenceKeypoint.new(0.65, 0.65),
            NumberSequenceKeypoint.new(1, 0.95),
        })
    )
    return orb
end

local OrbA = createGlowOrb(Stage, 250, Color3.fromRGB(255, 255, 255), Color3.fromRGB(185, 190, 202), UDim2.new(0.24, 0, 0.24, 0), 0.84, 1)
local OrbB = createGlowOrb(Stage, 220, Color3.fromRGB(205, 210, 220), Color3.fromRGB(130, 134, 146), UDim2.new(0.78, 0, 0.34, 0), 0.86, 1)
local OrbC = createGlowOrb(Stage, 190, Color3.fromRGB(235, 238, 245), Color3.fromRGB(160, 165, 178), UDim2.new(0.50, 0, 0.80, 0), 0.88, 1)

local function calcIslandWidth(text)
    local w = 0
    local i = 1
    local len = #text
    while i <= len do
        local b = string.byte(text, i)
        if b < 128 then
            w = w + 7.8
            i = i + 1
        elseif b < 224 then
            w = w + 11.5
            i = i + 2
        elseif b < 240 then
            w = w + 13.8
            i = i + 3
        else
            w = w + 14.2
            i = i + 4
        end
    end
    return math.clamp(math.floor(w + 80), 158, 326)
end

local ISLAND_DEFAULT_TEXT = CONFIG.Title .. " · 卡密验证"
local ISLAND_MAIN_TEXT = CONFIG.Title .. " · 已解锁"
local ISLAND_DEFAULT_W = calcIslandWidth(ISLAND_DEFAULT_TEXT)
local ISLAND_DEFAULT_H = 34
local ISLAND_LOADING_H = 50
local ISLAND_LOADING_W = 292

local IslandWrap = make("Frame", {
    Name = "DynamicIslandWrap",
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 8),
    Size = UDim2.fromOffset(ISLAND_DEFAULT_W, ISLAND_DEFAULT_H),
    BackgroundTransparency = 1,
    ZIndex = 30,
}, Gui)

IslandScale = make("UIScale", { Scale = AdaptiveScale.Scale > 0 and math.clamp(AdaptiveScale.Scale, 0.84, 1.12) or 1 }, IslandWrap)

local IslandShadow = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.new(0.5, 0, 0.5, 5),
    Size = UDim2.new(1, 14, 1, 10),
    BackgroundColor3 = Color3.fromRGB(0, 0, 0),
    BackgroundTransparency = 0.50,
    BorderSizePixel = 0,
    ZIndex = 29,
}, IslandWrap)
local IslandShadowCorner = addCorner(IslandShadow, 22)

local Island = make("Frame", {
    Name = "DynamicIsland",
    Size = UDim2.fromScale(1, 1),
    BackgroundColor3 = Color3.fromRGB(0, 0, 0),
    BackgroundTransparency = 0,
    BorderSizePixel = 0,
    ClipsDescendants = true,
    ZIndex = 30,
}, IslandWrap)
local IslandCorner = addCorner(Island, 17)

addGradient(
    Island,
    ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(0.45, Color3.fromRGB(205, 208, 218)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 154, 164)),
    }),
    95,
    NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.94),
        NumberSequenceKeypoint.new(0.45, 0.985),
        NumberSequenceKeypoint.new(1, 1),
    })
)

local IslandStroke = addStroke(Island, Color3.fromRGB(215, 224, 240), 1.15, 0.42)
local IslandRimGrad = addGradient(
    IslandStroke,
    ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(0.20, Color3.fromRGB(150, 165, 195)),
        ColorSequenceKeypoint.new(0.48, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(0.74, Color3.fromRGB(120, 128, 145)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255)),
    }),
    25,
    NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.02),
        NumberSequenceKeypoint.new(0.26, 0.78),
        NumberSequenceKeypoint.new(0.50, 0.06),
        NumberSequenceKeypoint.new(0.78, 0.72),
        NumberSequenceKeypoint.new(1, 0.02),
    })
)

local IslandTopGloss = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 0),
    Size = UDim2.new(0, 0, 0, 0),
    BackgroundTransparency = 1,
    Visible = false,
    ZIndex = 31,
}, Island)

local ISLAND_ACCENT_IDLE = Color3.fromRGB(232, 236, 244)
local IslandDotGlow = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.new(0, 19, 0.5, 0),
    Size = UDim2.fromOffset(24, 24),
    BackgroundColor3 = ISLAND_ACCENT_IDLE,
    BackgroundTransparency = 0.80,
    BorderSizePixel = 0,
    ZIndex = 31,
}, Island)
addCorner(IslandDotGlow, 12)
local IslandDotRing = addStroke(IslandDotGlow, ISLAND_ACCENT_IDLE, 1.1, 0.45)

local IslandDot = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.new(0, 19, 0.5, 0),
    Size = UDim2.fromOffset(20, 20),
    BackgroundColor3 = Color3.fromRGB(0, 0, 0),
    BorderSizePixel = 0,
    ZIndex = 32,
}, Island)
addCorner(IslandDot, 10)
local IslandLogo = make("ImageLabel", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(20, 20),
    BackgroundTransparency = 1,
    Image = LOGO_IMG,
    ScaleType = Enum.ScaleType.Crop,
    ZIndex = 33,
}, IslandDot)
addCorner(IslandLogo, 10)

local IslandSpinner = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.new(0, 23, 0.5, -5),
    Size = UDim2.fromOffset(18, 18),
    BackgroundTransparency = 1,
    Visible = false,
    ZIndex = 32,
}, Island)
addCorner(IslandSpinner, 9)
local IslandSpinnerStroke = addStroke(IslandSpinner, Color3.fromRGB(255, 255, 255), 2, 0.1)
local IslandSpinnerGrad = addGradient(
    IslandSpinnerStroke,
    ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(160, 165, 178)),
    0,
    NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0),
        NumberSequenceKeypoint.new(0.65, 0.75),
        NumberSequenceKeypoint.new(1, 1),
    })
)

local IslandLens = make("Frame", {
    AnchorPoint = Vector2.new(1, 0.5),
    Position = UDim2.new(1, -35, 0.5, 0),
    Size = UDim2.fromOffset(1, 1),
    BackgroundTransparency = 1,
    Visible = false,
    ZIndex = 31,
}, Island)
addCorner(IslandLens, 5)
addStroke(IslandLens, Color3.fromRGB(68, 78, 106), 1, 0.55)
local IslandLensCore = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.new(0.5, -1, 0.5, -1),
    Size = UDim2.fromOffset(4, 4),
    BackgroundColor3 = Color3.fromRGB(84, 118, 188),
    BackgroundTransparency = 0.25,
    BorderSizePixel = 0,
    ZIndex = 32,
}, IslandLens)
addCorner(IslandLensCore, 2)

local IslandSensor = make("Frame", {
    AnchorPoint = Vector2.new(1, 0.5),
    Position = UDim2.new(1, -12, 0.5, 0),
    Size = UDim2.fromOffset(18, 16),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ZIndex = 31,
}, Island)
local IslandWaveBars = {}
for wb = 1, 4 do
    local bar = make("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0, (wb - 1) * 4.8 + 2, 0.5, 0),
        Size = UDim2.fromOffset(2.5, 5 + (wb % 2) * 5),
        BackgroundColor3 = Color3.fromRGB(235, 240, 255),
        BackgroundTransparency = 0.14,
        BorderSizePixel = 0,
        ZIndex = 32,
    }, IslandSensor)
    addCorner(bar, 2)
    IslandWaveBars[wb] = bar
end

local IslandPercent = make("TextLabel", {
    AnchorPoint = Vector2.new(1, 0.5),
    Position = UDim2.new(1, -16, 0.5, -5),
    Size = UDim2.fromOffset(44, 20),
    BackgroundTransparency = 1,
    Font = Enum.Font.GothamBold,
    Text = "0%",
    TextColor3 = COLORS.TextPrimary,
    TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Right,
    Visible = false,
    ZIndex = 32,
}, Island)

local IslandToggleBtn = make("TextButton", {
    Name = "IslandToggleBtn",
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    Text = "",
    AutoButtonColor = false,
    ZIndex = 35,
}, Island)

local IslandLabel = make("TextLabel", {
    AnchorPoint = Vector2.new(0, 0.5),
    Position = UDim2.new(0, 36, 0.5, 0),
    Size = UDim2.new(1, -72, 1, 0),
    BackgroundTransparency = 1,
    Font = Enum.Font.SourceSansSemibold,
    Text = ISLAND_DEFAULT_TEXT,
    TextColor3 = Color3.fromRGB(244, 246, 250),
    TextSize = 14,
    TextXAlignment = Enum.TextXAlignment.Center,
    TextTruncate = Enum.TextTruncate.AtEnd,
    ZIndex = 32,
}, Island)

local IslandProgTrack = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 1),
    Position = UDim2.new(0.5, 0, 1, -9),
    Size = UDim2.new(1, -36, 0, 3),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ZIndex = 32,
}, Island)
addCorner(IslandProgTrack, 2)

local IslandProgFill = make("Frame", {
    Size = UDim2.new(0, 0, 1, 0),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BorderSizePixel = 0,
    ZIndex = 33,
}, IslandProgTrack)
addCorner(IslandProgFill, 2)

local islandLoadingMode = false
local islandResetToken = 0

local function getIdleIslandText()
    return phase == "main" and ISLAND_MAIN_TEXT or ISLAND_DEFAULT_TEXT
end

local function setIslandProgressMode(active)
    islandLoadingMode = active
    IslandSpinner.Visible = active
    IslandPercent.Visible = active
    IslandDot.Visible = not active
    IslandDotGlow.Visible = not active
    IslandSensor.Visible = not active
    IslandLens.Visible = false
    if active then
        IslandLabel.TextXAlignment = Enum.TextXAlignment.Left
        tween(IslandCorner, TweenInfo.new(0.36, Enum.EasingStyle.Quint), { CornerRadius = UDim.new(0, 26) })
        tween(IslandShadowCorner, TweenInfo.new(0.36, Enum.EasingStyle.Quint), { CornerRadius = UDim.new(0, 31) })
        tween(IslandLabel, TweenInfo.new(0.28, Enum.EasingStyle.Quint), {
            Position = UDim2.new(0, 40, 0.5, -5),
            Size = UDim2.new(1, -104, 1, -14),
        })
        tween(IslandProgTrack, TweenInfo.new(0.28, Enum.EasingStyle.Quint), { BackgroundTransparency = 0.84 })
        tween(IslandWrap, TweenInfo.new(0.42, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
            Size = UDim2.fromOffset(ISLAND_LOADING_W, ISLAND_LOADING_H),
            Position = UDim2.new(0.5, 0, 0, 8),
        })
    else
        IslandLabel.TextXAlignment = Enum.TextXAlignment.Center
        tween(IslandCorner, TweenInfo.new(0.34, Enum.EasingStyle.Quint), { CornerRadius = UDim.new(0, 17) })
        tween(IslandShadowCorner, TweenInfo.new(0.34, Enum.EasingStyle.Quint), { CornerRadius = UDim.new(0, 22) })
        tween(IslandLabel, TweenInfo.new(0.25, Enum.EasingStyle.Quint), {
            Position = UDim2.new(0, 40, 0.5, 0),
            Size = UDim2.new(1, -74, 1, 0),
        })
        tween(IslandProgTrack, TweenInfo.new(0.2), { BackgroundTransparency = 1 })
        IslandProgFill.Size = UDim2.new(0, 0, 1, 0)
        IslandProgFill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        IslandPercent.Text = "0%"
        IslandSpinnerStroke.Color = Color3.fromRGB(255, 255, 255)
    end
end

local function setIslandProgress(pct, text, barColor)
    pct = math.clamp(pct, 0, 100)
    if text then
        IslandLabel.Text = text
    end
    IslandPercent.Text = tostring(math.floor(pct + 0.5)) .. "%"
    local targetColor = barColor or Color3.fromRGB(255, 255, 255)
    tween(IslandProgFill, TweenInfo.new(0.20, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
        Size = UDim2.new(pct / 100, 0, 1, 0),
        BackgroundColor3 = targetColor,
    })
    if barColor then
        tween(IslandSpinnerStroke, TweenInfo.new(0.20), { Color = barColor })
    end
end

local setIslandVisible

local function setIsland(text, dotColor, autoResetSeconds)
    islandResetToken = islandResetToken + 1
    local myToken = islandResetToken
    if islandLoadingMode then
        setIslandProgressMode(false)
    end
    local wasHidden = not IslandWrap.Visible
    if wasHidden and setIslandVisible then
        setIslandVisible(true)
    end
    local targetW = calcIslandWidth(text)
    local color = dotColor or COLORS.Silver
    IslandLabel.Text = text
    tween(IslandDot, TweenInfo.new(0.24, Enum.EasingStyle.Quint), { BackgroundColor3 = Color3.fromRGB(0, 0, 0) })
    tween(IslandDotGlow, TweenInfo.new(0.24, Enum.EasingStyle.Quint), { BackgroundColor3 = color })
    tween(IslandDotRing, TweenInfo.new(0.24, Enum.EasingStyle.Quint), { Color = color })
    tween(IslandCorner, TweenInfo.new(0.34, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
        CornerRadius = UDim.new(0, 22),
    })
    tween(IslandShadowCorner, TweenInfo.new(0.34, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
        CornerRadius = UDim.new(0, 27),
    })
    tween(IslandWrap, TweenInfo.new(0.42, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
        Size = UDim2.fromOffset(targetW + 14, ISLAND_DEFAULT_H + 6),
        Position = UDim2.new(0.5, 0, 0, 10),
    })
    task.delay(0.18, function()
        if alive and myToken == islandResetToken and not islandLoadingMode then
            tween(IslandCorner, TweenInfo.new(0.28, Enum.EasingStyle.Quint), { CornerRadius = UDim.new(0, 17) })
            tween(IslandShadowCorner, TweenInfo.new(0.28, Enum.EasingStyle.Quint), { CornerRadius = UDim.new(0, 22) })
            tween(IslandWrap, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
                Size = UDim2.fromOffset(targetW, ISLAND_DEFAULT_H),
                Position = UDim2.new(0.5, 0, 0, 8),
            })
        end
    end)
    local hideAfter = autoResetSeconds or ((phase == "main" and mainVisible) and 1.9 or nil)
    if hideAfter then
        task.delay(hideAfter, function()
            if alive and myToken == islandResetToken and not islandLoadingMode and not draggingMain then
                if phase == "main" and mainVisible and setIslandVisible then
                    setIslandVisible(false)
                else
                    local defText = getIdleIslandText()
                    local defColor = phase == "main" and COLORS.Success or COLORS.Silver
                    IslandLabel.Text = defText
                    tween(IslandDot, TweenInfo.new(0.3), { BackgroundColor3 = defColor })
                    tween(IslandDotGlow, TweenInfo.new(0.3), { BackgroundColor3 = defColor })
                    tween(IslandWrap, TweenInfo.new(0.36, Enum.EasingStyle.Quint), {
                        Size = UDim2.fromOffset(calcIslandWidth(defText), ISLAND_DEFAULT_H),
                        Position = UDim2.new(0.5, 0, 0, 8),
                    })
                end
            end
        end)
    end
end

local CardWrap = make("Frame", {
    Name = "CardWrap",
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.new(0.5, 0, 0.5, 24),
    Size = UDim2.fromOffset(576, 304),
    BackgroundTransparency = 1,
    ZIndex = 3,
}, Stage)

local CardScale = make("UIScale", { Scale = 0.88 }, CardWrap)

for i = 1, 3 do
    local pad = i * 8
    local sh = make("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0.5, i * 4),
        Size = UDim2.new(1, pad, 1, pad),
        BackgroundColor3 = Color3.fromRGB(0, 0, 0),
        BackgroundTransparency = 0.72 + (i * 0.065),
        BorderSizePixel = 0,
        ZIndex = 2,
    }, CardWrap)
    addCorner(sh, 30 + i * 3)
end

local Card = make("Frame", {
    Name = "GlassCard",
    Size = UDim2.fromScale(1, 1),
    BackgroundColor3 = COLORS.GlassDark,
    BackgroundTransparency = 0.10,
    BorderSizePixel = 0,
    ClipsDescendants = true,
    ZIndex = 4,
}, CardWrap)
addCorner(Card, 30)

if BG_IMG ~= "" then
    local keyBgImg = make("ImageLabel", {
        Name = "KeyBgImage",
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Image = BG_IMG,
        ImageTransparency = 0.54,
        ScaleType = Enum.ScaleType.Crop,
        ZIndex = 4,
    }, Card)
    addCorner(keyBgImg, 30)
    local keyBgFrost = make("Frame", {
        Name = "KeyBgFrost",
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = Color3.fromRGB(8, 9, 12),
        BackgroundTransparency = 0.34,
        BorderSizePixel = 0,
        ZIndex = 4,
    }, Card)
    addCorner(keyBgFrost, 30)
end

addGradient(
    Card,
    ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(0.38, Color3.fromRGB(215, 218, 225)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 154, 162)),
    }),
    130,
    NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.88),
        NumberSequenceKeypoint.new(0.42, 0.93),
        NumberSequenceKeypoint.new(1, 0.96),
    })
)

local CardRim = addStroke(Card, Color3.fromRGB(255, 255, 255), 1.4, 0.25)
local RimGradient = addGradient(
    CardRim,
    ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(0.25, Color3.fromRGB(190, 194, 204)),
        ColorSequenceKeypoint.new(0.52, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(0.78, Color3.fromRGB(155, 160, 170)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(240, 242, 248)),
    }),
    35,
    NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.10),
        NumberSequenceKeypoint.new(0.32, 0.62),
        NumberSequenceKeypoint.new(0.65, 0.28),
        NumberSequenceKeypoint.new(1, 0.18),
    })
)

local TopSheen = make("Frame", {
    Position = UDim2.new(0, -24, 0, -48),
    Size = UDim2.new(1, 48, 0, 148),
    BackgroundColor3 = COLORS.GlassInner,
    BackgroundTransparency = 0.88,
    BorderSizePixel = 0,
    ZIndex = 5,
}, Card)
addCorner(TopSheen, 90)
addGradient(
    TopSheen,
    ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(210, 214, 224)),
    90,
    NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.18),
        NumberSequenceKeypoint.new(0.55, 0.72),
        NumberSequenceKeypoint.new(1, 1),
    })
)

local BottomGlow = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 1),
    Position = UDim2.new(0.5, 0, 1, 24),
    Size = UDim2.new(0.85, 0, 0, 64),
    BackgroundColor3 = COLORS.Champagne or COLORS.Silver,
    BackgroundTransparency = 0.88,
    BorderSizePixel = 0,
    ZIndex = 5,
}, Card)
addCorner(BottomGlow, 32)
addGradient(
    BottomGlow,
    ColorSequence.new({
        ColorSequenceKeypoint.new(0, COLORS.Silver),
        ColorSequenceKeypoint.new(0.5, COLORS.Titanium),
        ColorSequenceKeypoint.new(1, COLORS.Slate),
    }),
    0,
    NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.8),
        NumberSequenceKeypoint.new(0.5, 0.35),
        NumberSequenceKeypoint.new(1, 0.8),
    })
)

local TopLine = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 1),
    Size = UDim2.new(0.72, 0, 0, 1),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BackgroundTransparency = 0.42,
    BorderSizePixel = 0,
    ZIndex = 6,
}, Card)
addGradient(
    TopLine,
    ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 255, 255)),
    0,
    NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.5, 0),
        NumberSequenceKeypoint.new(1, 1),
    })
)

local CardSheen = make("Frame", {
    Name = "SheenSweep",
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.new(-0.35, 0, 0.5, 0),
    Size = UDim2.new(0.32, 0, 1.8, 0),
    Rotation = 22,
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BackgroundTransparency = 0.94,
    BorderSizePixel = 0,
    ZIndex = 6,
}, Card)
addGradient(
    CardSheen,
    ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 255, 255)),
    0,
    NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.5, 0.45),
        NumberSequenceKeypoint.new(1, 1),
    })
)
task.spawn(function()
    while alive do
        if phase == "key" and Stage.Visible then
            CardSheen.Position = UDim2.new(-0.35, 0, 0.5, 0)
            tween(CardSheen, TweenInfo.new(2.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
                Position = UDim2.new(1.35, 0, 0.5, 0),
            })
        end
        task.wait(4.6)
    end
end)

local Content = make("Frame", {
    Name = "Content",
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    ZIndex = 7,
}, Card)

local CloseBtn = make("TextButton", {
    AnchorPoint = Vector2.new(1, 0),
    Position = UDim2.new(1, -18, 0, 18),
    Size = UDim2.fromOffset(30, 30),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BackgroundTransparency = 0.88,
    BorderSizePixel = 0,
    Text = "×",
    TextColor3 = COLORS.TextSecondary,
    TextSize = 20,
    Font = Enum.Font.GothamMedium,
    AutoButtonColor = false,
    ZIndex = 9,
}, Content)
addCorner(CloseBtn, 15)
local CloseBtnStroke = addStroke(CloseBtn, Color3.fromRGB(255, 255, 255), 1, 0.72)
addPressFeedback(CloseBtn, CloseBtnStroke, 0.88, 0.74, 0.90)

local VerPill = make("Frame", {
    Position = UDim2.new(0, 22, 0, 21),
    Size = UDim2.fromOffset(88, 24),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BackgroundTransparency = 0.90,
    BorderSizePixel = 0,
    ZIndex = 8,
}, Content)
addCorner(VerPill, 12)
addStroke(VerPill, Color3.fromRGB(255, 255, 255), 1, 0.76)

make("TextLabel", {
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    Text = CONFIG.VersionTag,
    Font = Enum.Font.GothamMedium,
    TextSize = 11,
    TextColor3 = COLORS.TextPrimary,
    ZIndex = 9,
}, VerPill)

local KeyDivider = make("Frame", {
    Position = UDim2.new(0, 240, 0, 64),
    Size = UDim2.new(0, 1, 0, 198),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BackgroundTransparency = 0.86,
    BorderSizePixel = 0,
    ZIndex = 7,
}, Content)
addGradient(
    KeyDivider,
    ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 255, 255)),
    90,
    NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.25, 0.25),
        NumberSequenceKeypoint.new(0.75, 0.25),
        NumberSequenceKeypoint.new(1, 1),
    })
)

local EmblemOuter = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0, 121, 0, 68),
    Size = UDim2.fromOffset(82, 82),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BackgroundTransparency = 0.84,
    BorderSizePixel = 0,
    ZIndex = 8,
}, Content)
addCorner(EmblemOuter, 22)
local EmblemStroke = addStroke(EmblemOuter, COLORS.Titanium, 1.4, 0.25)
addGradient(
    EmblemStroke,
    ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(0.5, COLORS.Titanium),
        ColorSequenceKeypoint.new(1, COLORS.Silver),
    }),
    45
)
addGradient(
    EmblemOuter,
    ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(0.55, Color3.fromRGB(195, 200, 210)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 124, 134)),
    }),
    135,
    NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.72),
        NumberSequenceKeypoint.new(1, 0.88),
    })
)

local EmblemScale = make("UIScale", { Scale = 1 }, EmblemOuter)
if LOGO_IMG ~= "" then
    EmblemOuter.ClipsDescendants = true
    EmblemOuter.BackgroundTransparency = 0.08
    local logoImg = make("ImageLabel", {
        Name = "LogoImage",
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Image = LOGO_IMG,
        ScaleType = Enum.ScaleType.Crop,
        ZIndex = 9,
    }, EmblemOuter)
    addCorner(logoImg, 21)
else
    make("TextLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Text = CONFIG.BadgeText,
        Font = Enum.Font.GothamBold,
        TextSize = #CONFIG.BadgeText > 3 and 16 or 24,
        TextColor3 = COLORS.TextPrimary,
        ZIndex = 9,
    }, EmblemOuter)
end
task.spawn(function()
    local grow = true
    while alive do
        if phase == "key" and Stage.Visible and not bootActive then
            tween(EmblemScale, TweenInfo.new(2.0, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
                Scale = grow and 1.045 or 0.99,
            })
            tween(EmblemStroke, TweenInfo.new(2.0, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
                Transparency = grow and 0.06 or 0.42,
            })
            grow = not grow
        end
        task.wait(2.05)
    end
end)

local KeyTitleLbl = make("TextLabel", {
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0, 121, 0, 166),
    Size = UDim2.fromOffset(196, 30),
    BackgroundTransparency = 1,
    Text = CONFIG.Title .. " 卡密验证",
    Font = Enum.Font.GothamBold,
    TextSize = 21,
    TextColor3 = COLORS.TextPrimary,
    ZIndex = 8,
}, Content)

local KeySubLbl = make("TextLabel", {
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0, 121, 0, 198),
    Size = UDim2.fromOffset(196, 22),
    BackgroundTransparency = 1,
    Text = CONFIG.Subtitle,
    Font = Enum.Font.Gotham,
    TextSize = 12,
    TextColor3 = COLORS.TextSecondary,
    ZIndex = 8,
}, Content)

local InputBoxFrame = make("Frame", {
    AnchorPoint = Vector2.new(0, 0),
    Position = UDim2.new(0, 266, 0, 68),
    Size = UDim2.fromOffset(284, 50),
    BackgroundColor3 = COLORS.InputFill,
    BackgroundTransparency = 0.34,
    BorderSizePixel = 0,
    ZIndex = 8,
}, Content)
addCorner(InputBoxFrame, 16)
local InputStroke = addStroke(InputBoxFrame, Color3.fromRGB(255, 255, 255), 1.1, 0.72)

local keyIconWrap = make("Frame", {
    AnchorPoint = Vector2.new(0, 0.5),
    Position = UDim2.new(0, 16, 0.5, 0),
    Size = UDim2.fromOffset(18, 18),
    BackgroundTransparency = 1,
    ZIndex = 9,
}, InputBoxFrame)
local keyRing = make("Frame", {
    Position = UDim2.fromOffset(1, 4),
    Size = UDim2.fromOffset(9, 9),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ZIndex = 9,
}, keyIconWrap)
addCorner(keyRing, 5)
addStroke(keyRing, COLORS.TextSecondary, 1.4, 0.15)
local keyStem = make("Frame", {
    Position = UDim2.fromOffset(9, 8),
    Size = UDim2.fromOffset(8, 2),
    BackgroundColor3 = COLORS.TextSecondary,
    BackgroundTransparency = 0.15,
    BorderSizePixel = 0,
    ZIndex = 9,
}, keyIconWrap)
addCorner(keyStem, 1)
make("Frame", {
    Position = UDim2.fromOffset(14, 10),
    Size = UDim2.fromOffset(2, 3),
    BackgroundColor3 = COLORS.TextSecondary,
    BackgroundTransparency = 0.15,
    BorderSizePixel = 0,
    ZIndex = 9,
}, keyIconWrap)

local KeyBox = make("TextBox", {
    AnchorPoint = Vector2.new(0, 0.5),
    Position = UDim2.new(0, 40, 0.5, 0),
    Size = UDim2.new(1, -54, 1, -8),
    BackgroundTransparency = 1,
    ClearTextOnFocus = false,
    Font = Enum.Font.GothamMedium,
    PlaceholderText = "输入卡密",
    PlaceholderColor3 = COLORS.TextMuted,
    Text = "",
    TextColor3 = COLORS.TextPrimary,
    TextSize = 14,
    TextXAlignment = Enum.TextXAlignment.Left,
    ZIndex = 9,
}, InputBoxFrame)

local RememberRow = make("Frame", {
    AnchorPoint = Vector2.new(0, 0),
    Position = UDim2.new(0, 266, 0, 128),
    Size = UDim2.fromOffset(284, 30),
    BackgroundTransparency = 1,
    ZIndex = 8,
}, Content)

make("TextLabel", {
    AnchorPoint = Vector2.new(0, 0.5),
    Position = UDim2.new(0, 2, 0.5, 0),
    Size = UDim2.new(0.7, 0, 1, 0),
    BackgroundTransparency = 1,
    Text = "记住卡密",
    Font = Enum.Font.Gotham,
    TextSize = 12,
    TextColor3 = COLORS.TextSecondary,
    TextXAlignment = Enum.TextXAlignment.Left,
    ZIndex = 9,
}, RememberRow)

local rememberEnabled = true
local SwitchTrack = make("TextButton", {
    AnchorPoint = Vector2.new(1, 0.5),
    Position = UDim2.new(1, 0, 0.5, 0),
    Size = UDim2.fromOffset(44, 24),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BackgroundTransparency = 0.22,
    BorderSizePixel = 0,
    Text = "",
    AutoButtonColor = false,
    ZIndex = 9,
}, RememberRow)
addCorner(SwitchTrack, 12)
addStroke(SwitchTrack, Color3.fromRGB(255, 255, 255), 1, 0.55)

local SwitchThumb = make("Frame", {
    AnchorPoint = Vector2.new(0, 0.5),
    Position = UDim2.new(0, 22, 0.5, 0),
    Size = UDim2.fromOffset(18, 18),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BorderSizePixel = 0,
    ZIndex = 10,
}, SwitchTrack)
addCorner(SwitchThumb, 9)

local function updateSwitchUI(instant)
    local trackTrans = rememberEnabled and 0.22 or 0.84
    local thumbPos = rememberEnabled and UDim2.new(0, 22, 0.5, 0) or UDim2.new(0, 3, 0.5, 0)
    if instant then
        SwitchTrack.BackgroundTransparency = trackTrans
        SwitchThumb.Position = thumbPos
    else
        tween(SwitchTrack, TweenInfo.new(0.24, Enum.EasingStyle.Quint), { BackgroundTransparency = trackTrans })
        animateLiquidThumb(SwitchThumb, rememberEnabled)
    end
end
updateSwitchUI(true)

bind(SwitchTrack.MouseButton1Click, function()
    rememberEnabled = not rememberEnabled
    updateSwitchUI(false)
    if not rememberEnabled then
        deleteSavedKey()
    end
end)

local VerifyBtn = make("TextButton", {
    AnchorPoint = Vector2.new(0, 0),
    Position = UDim2.new(0, 266, 0, 168),
    Size = UDim2.fromOffset(284, 46),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BackgroundTransparency = 0.08,
    BorderSizePixel = 0,
    Text = "验证卡密",
    Font = Enum.Font.GothamBold,
    TextSize = 14,
    TextColor3 = Color3.fromRGB(12, 16, 26),
    AutoButtonColor = false,
    ClipsDescendants = true,
    ZIndex = 9,
}, Content)
addCorner(VerifyBtn, 16)
local VerifyScale = make("UIScale", { Scale = 1 }, VerifyBtn)
addGradient(
    VerifyBtn,
    ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(0.55, Color3.fromRGB(238, 240, 245)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(214, 218, 226)),
    }),
    120
)
addStroke(VerifyBtn, Color3.fromRGB(255, 255, 255), 1, 0.2)

local BtnShimmer = make("Frame", {
    Position = UDim2.new(-0.35, 0, 0, 0),
    Size = UDim2.new(0.28, 0, 1, 0),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BackgroundTransparency = 0.62,
    BorderSizePixel = 0,
    Rotation = 18,
    ZIndex = 10,
}, VerifyBtn)
addGradient(
    BtnShimmer,
    ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 255, 255)),
    0,
    NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.5, 0.15),
        NumberSequenceKeypoint.new(1, 1),
    })
)

local FooterRow = make("Frame", {
    AnchorPoint = Vector2.new(0, 0),
    Position = UDim2.new(0, 266, 0, 224),
    Size = UDim2.fromOffset(284, 38),
    BackgroundTransparency = 1,
    ZIndex = 8,
}, Content)

local GetKeyGroupBtn = make("TextButton", {
    Size = UDim2.fromScale(1, 1),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BackgroundTransparency = 0.89,
    BorderSizePixel = 0,
    Text = "获得卡密 + 群聊 " .. CONFIG.QQGroup,
    Font = Enum.Font.GothamMedium,
    TextSize = 12,
    TextColor3 = COLORS.TextSecondary,
    AutoButtonColor = false,
    ZIndex = 9,
}, FooterRow)
addCorner(GetKeyGroupBtn, 12)
addStroke(GetKeyGroupBtn, Color3.fromRGB(255, 255, 255), 1, 0.78)
local GetKeyGroupScale = make("UIScale", { Scale = 1 }, GetKeyGroupBtn)

local LoadingOverlay = make("Frame", {
    AnchorPoint = Vector2.new(0, 0),
    Position = UDim2.new(0, 266, 0, 68),
    Size = UDim2.fromOffset(284, 194),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    Visible = false,
    ZIndex = 10,
}, Content)
addCorner(LoadingOverlay, 20)
local LoadingOverlayStroke = addStroke(LoadingOverlay, Color3.fromRGB(255, 255, 255), 1, 1)
local LoaderScale = make("UIScale", { Scale = 0.92 }, LoadingOverlay)

local RingGlow = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 24),
    Size = UDim2.fromOffset(72, 72),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BackgroundTransparency = 0.94,
    BorderSizePixel = 0,
    ZIndex = 11,
}, LoadingOverlay)
addCorner(RingGlow, 36)

local RingTrack = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(60, 60),
    BackgroundTransparency = 1,
    ZIndex = 12,
}, RingGlow)
addCorner(RingTrack, 30)
addStroke(RingTrack, Color3.fromRGB(255, 255, 255), 2.6, 0.84)

local RingArc = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(60, 60),
    BackgroundTransparency = 1,
    ZIndex = 13,
}, RingGlow)
addCorner(RingArc, 30)
local RingArcStroke = addStroke(RingArc, Color3.fromRGB(255, 255, 255), 2.8, 0.05)
local RingArcGrad = addGradient(
    RingArcStroke,
    ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(165, 170, 185)),
    0,
    NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0),
        NumberSequenceKeypoint.new(0.55, 0.65),
        NumberSequenceKeypoint.new(1, 1),
    })
)

local RingPctLabel = make("TextLabel", {
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    Font = Enum.Font.GothamBold,
    Text = "0%",
    TextColor3 = COLORS.TextPrimary,
    TextSize = 13,
    ZIndex = 14,
}, RingGlow)

local LoaderTitle = make("TextLabel", {
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 108),
    Size = UDim2.new(1, -24, 0, 26),
    BackgroundTransparency = 1,
    Font = Enum.Font.SourceSansSemibold,
    Text = "验证卡密",
    TextColor3 = COLORS.TextPrimary,
    TextSize = 18,
    ZIndex = 12,
}, LoadingOverlay)

local LoaderSub = make("TextLabel", {
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 134),
    Size = UDim2.new(1, -24, 0, 16),
    BackgroundTransparency = 1,
    Font = Enum.Font.SourceSans,
    Text = "",
    Visible = false,
    TextColor3 = COLORS.TextMuted,
    TextSize = 13,
    ZIndex = 12,
}, LoadingOverlay)

local CardProgTrack = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 1),
    Position = UDim2.new(0.5, 0, 1, -24),
    Size = UDim2.new(1, -44, 0, 5),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BackgroundTransparency = 0.86,
    BorderSizePixel = 0,
    ZIndex = 12,
}, LoadingOverlay)
addCorner(CardProgTrack, 2)

local CardProgFill = make("Frame", {
    Size = UDim2.new(0, 0, 1, 0),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BorderSizePixel = 0,
    ZIndex = 13,
}, CardProgTrack)
addCorner(CardProgFill, 2)

local ScriptBootOverlay = make("Frame", {
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    Visible = false,
    ZIndex = 15,
}, Content)
local BootScale = make("UIScale", { Scale = 0.92 }, ScriptBootOverlay)

local BootGlow = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 42),
    Size = UDim2.fromOffset(88, 88),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BackgroundTransparency = 0.92,
    BorderSizePixel = 0,
    ZIndex = 16,
}, ScriptBootOverlay)
addCorner(BootGlow, 44)

local BootBadge = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(64, 64),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BackgroundTransparency = 0.84,
    BorderSizePixel = 0,
    ZIndex = 17,
}, BootGlow)
addCorner(BootBadge, 20)
local BootBadgeStroke = addStroke(BootBadge, Color3.fromRGB(255, 255, 255), 1.4, 0.20)
local BootBadgeGrad = addGradient(
    BootBadgeStroke,
    ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(0.5, Color3.fromRGB(165, 170, 184)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255)),
    }),
    35
)
if LOGO_IMG ~= "" then
    local bootLogoImg = make("ImageLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Image = LOGO_IMG,
        ScaleType = Enum.ScaleType.Crop,
        ZIndex = 18,
    }, BootBadge)
    addCorner(bootLogoImg, 20)
else
    make("TextLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Text = CONFIG.BadgeText,
        Font = Enum.Font.SourceSansBold,
        TextSize = 18,
        TextColor3 = COLORS.TextPrimary,
        ZIndex = 18,
    }, BootBadge)
end

local BootPill = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 140),
    Size = UDim2.fromOffset(106, 24),
    BackgroundTransparency = 1,
    Visible = false,
    ZIndex = 16,
}, ScriptBootOverlay)

local BootPillText = make("TextLabel", {
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    Text = "",
    Visible = false,
    ZIndex = 17,
}, BootPill)

local BootSub = make("TextLabel", {
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 146),
    Size = UDim2.new(1, -48, 0, 28),
    BackgroundTransparency = 1,
    Font = Enum.Font.SourceSansSemibold,
    Text = "加载脚本",
    TextColor3 = COLORS.TextPrimary,
    TextSize = 20,
    ZIndex = 16,
}, ScriptBootOverlay)

local BootPct = make("TextLabel", {
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 180),
    Size = UDim2.fromOffset(80, 22),
    BackgroundTransparency = 1,
    Font = Enum.Font.SourceSansBold,
    Text = "0%",
    TextColor3 = COLORS.TextSecondary,
    TextSize = 15,
    ZIndex = 16,
}, ScriptBootOverlay)

local BootTrack = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 214),
    Size = UDim2.fromOffset(320, 6),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BackgroundTransparency = 0.86,
    BorderSizePixel = 0,
    ClipsDescendants = true,
    ZIndex = 16,
}, ScriptBootOverlay)
addCorner(BootTrack, 3)

local BootFill = make("Frame", {
    Size = UDim2.new(0, 0, 1, 0),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BorderSizePixel = 0,
    ClipsDescendants = true,
    ZIndex = 17,
}, BootTrack)
addCorner(BootFill, 3)

local BootFillShimmer = make("Frame", {
    Position = UDim2.new(-0.35, 0, 0, 0),
    Size = UDim2.new(0.32, 0, 1, 0),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BackgroundTransparency = 0.45,
    BorderSizePixel = 0,
    ZIndex = 18,
}, BootFill)



local savedKey = loadSavedKey()
if savedKey ~= "" then
    KeyBox.Text = savedKey
end

local function showLoadingOverlay(show)
    if show then
        InputBoxFrame.Visible = false
        RememberRow.Visible = false
        VerifyBtn.Visible = false
        FooterRow.Visible = false
        LoadingOverlay.Visible = true
        LoadingOverlay.BackgroundTransparency = 1
        LoadingOverlayStroke.Transparency = 1
        LoaderScale.Scale = 0.90
        CardProgFill.Size = UDim2.new(0, 0, 1, 0)
        CardProgFill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        RingArcStroke.Color = Color3.fromRGB(255, 255, 255)
        RingPctLabel.Text = "0%"
        RingPctLabel.TextColor3 = COLORS.TextPrimary
        tween(LoadingOverlay, TweenInfo.new(0.28, Enum.EasingStyle.Quint), { BackgroundTransparency = 0.92 })
        tween(LoadingOverlayStroke, TweenInfo.new(0.28, Enum.EasingStyle.Quint), { Transparency = 0.72 })
        tween(LoaderScale, TweenInfo.new(0.36, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
    else
        tween(LoaderScale, TweenInfo.new(0.20, Enum.EasingStyle.Quint), { Scale = 0.92 })
        tween(LoadingOverlay, TweenInfo.new(0.20, Enum.EasingStyle.Quint), { BackgroundTransparency = 1 })
        tween(LoadingOverlayStroke, TweenInfo.new(0.20, Enum.EasingStyle.Quint), { Transparency = 1 })
        task.delay(0.21, function()
            if not verifying and alive and phase == "key" then
                LoadingOverlay.Visible = false
                InputBoxFrame.Visible = true
                RememberRow.Visible = true
                VerifyBtn.Visible = true
                FooterRow.Visible = true
            end
        end)
    end
end

local function updateLoadingVisual(pct, titleText, subText, accentColor)
    pct = math.clamp(pct, 0, 100)
    local color = accentColor or Color3.fromRGB(255, 255, 255)
    RingPctLabel.Text = tostring(math.floor(pct + 0.5)) .. "%"
    if titleText then LoaderTitle.Text = titleText end
    if subText ~= nil then
        LoaderSub.Text = subText
        LoaderSub.Visible = (subText ~= "")
    end
    tween(CardProgFill, TweenInfo.new(0.20, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
        Size = UDim2.new(pct / 100, 0, 1, 0),
        BackgroundColor3 = color,
    })
    tween(RingArcStroke, TweenInfo.new(0.20), { Color = color })
    setIslandProgress(pct, titleText, accentColor)
end

local function showScriptBootScreen()
    bootActive = true
    LoadingOverlay.Visible = false
    InputBoxFrame.Visible = false
    RememberRow.Visible = false
    VerifyBtn.Visible = false
    FooterRow.Visible = false
    EmblemOuter.Visible = false
    VerPill.Visible = false
    KeyDivider.Visible = false
    KeyTitleLbl.Visible = false
    KeySubLbl.Visible = false
    ScriptBootOverlay.Visible = true
    BootScale.Scale = 0.90
    BootFill.Size = UDim2.new(0, 0, 1, 0)
    BootFill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    BootPct.Text = "0%"
    BootPct.TextColor3 = COLORS.TextPrimary
    BootPillText.Text = "LAUNCHING"
    tween(BootScale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
end

local function updateBootVisual(pct, statusText, accentColor)
    pct = math.clamp(pct, 0, 100)
    local col = accentColor or Color3.fromRGB(255, 255, 255)
    BootPct.Text = tostring(math.floor(pct + 0.5)) .. "%"
    if statusText then BootSub.Text = statusText end
    tween(BootFill, TweenInfo.new(0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
        Size = UDim2.new(pct / 100, 0, 1, 0),
        BackgroundColor3 = col,
    })
    setIslandProgress(pct, statusText, accentColor)
end

local function shakeCard()
    local basePos = CardWrap.Position
    local offsets = { -10, 10, -7, 7, -4, 4, 0 }
    task.spawn(function()
        for _, dx in ipairs(offsets) do
            if not alive then break end
            tween(CardWrap, TweenInfo.new(0.045, Enum.EasingStyle.Linear), {
                Position = UDim2.new(basePos.X.Scale, basePos.X.Offset + dx, basePos.Y.Scale, basePos.Y.Offset),
            })
            task.wait(0.048)
        end
    end)
end

local function destroyAll()
    if not alive then return end
    alive = false
    tween(Backdrop, TweenInfo.new(0.28, Enum.EasingStyle.Quint), { BackgroundTransparency = 1 })
    if BlurObj then
        pcall(function()
            tween(BlurObj, TweenInfo.new(0.28, Enum.EasingStyle.Quint), { Size = 0 })
        end)
    end
    tween(IslandWrap, TweenInfo.new(0.25, Enum.EasingStyle.Quint), { Position = UDim2.new(0.5, 0, 0, -56) })
    task.delay(0.30, function()
        for _, conn in ipairs(connections) do
            pcall(function() conn:Disconnect() end)
        end
        if BlurObj then
            pcall(function() BlurObj:Destroy() end)
            BlurObj = nil
        end
        if Gui then
            pcall(function() Gui:Destroy() end)
        end
        if getgenv then
            getgenv().Hub29LiquidKeyCleanup = nil
        end
    end)
end

if getgenv then
    getgenv().Hub29LiquidKeyCleanup = destroyAll
end


local function runMuscleLegends(Window, WindUI)
    local Camera = workspace.CurrentCamera
    local RS = game:GetService("ReplicatedStorage")
    local UIS = UserInputService
    local Stats = game:GetService("Stats")
    local VIM
    pcall(function() VIM = game:GetService("VirtualInputManager") end)
    local run = RunService
    local LP = LocalPlayer
    local HttpService = game:GetService("HttpService")

local function getChar() return LP.Character or LP.CharacterAdded:Wait() end
local function getHum(char) char = char or getChar(); return char and char:FindFirstChildOfClass("Humanoid") end
local function getRoot(char) char = char or getChar(); return char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso")) end

local function copyText(value)
	local success = pcall(function()
		if setclipboard then setclipboard(tostring(value))
		elseif toclipboard then toclipboard(tostring(value))
		else error("no clipboard") end
	end)
	if success then
		WindUI:Notify({ Title = "已复制", Content = tostring(value), Duration = 2 })
	else
		WindUI:Notify({ Title = "提示", Content = "执行器不能自动复制，请手动记录：" .. tostring(value), Duration = 4 })
	end
end

local muscleEvt = LP:WaitForChild("muscleEvent", 15)
local ls = LP:WaitForChild("leaderstats", 15)
local strength = ls and ls:FindFirstChild("Strength")
local rebirths = ls and ls:FindFirstChild("Rebirths")

_G.trainMultiplier = 1

LP.Idled:Connect(function()
	VIM:SendKeyEvent(true, Enum.KeyCode.Y, false, game)
	task.wait(0.05)
	VIM:SendKeyEvent(false, Enum.KeyCode.Y, false, game)
end)

local TpSpots = {
	{Name = "大厅", Pos = Vector3.new(-0.75, 90.61, 242.78)},
	{Name = "小岛", Pos = Vector3.new(-32.14, 8.51, 1904.41)},
	{Name = "冰霜健身房", Pos = Vector3.new(-2623.41, 6.99, -409.34)},
	{Name = "神话健身房", Pos = Vector3.new(2250.39, 6.99, 1072.77)},
	{Name = "永恒健身房", Pos = Vector3.new(-6758.39, 6.99, -1284.45)},
	{Name = "传奇健身房", Pos = Vector3.new(4603.4, 990.99, -3897.44)},
	{Name = "肌肉之王健身房", Pos = Vector3.new(-8625.4, 16.99, -5730.41)},
	{Name = "丛林健身房", Pos = Vector3.new(-8685.01, 5.99, 2392.06)},
	{Name = "工业健身房", Pos = Vector3.new(-5496.68, 59.04, 4927.74)},
	{Name = "零度健身房", Pos = Vector3.new(-5376.17, 46.93, 10653.47)},
	{Name = "无转盘岛", Pos = Vector3.new(1952.09, 1, 6179.98)},
	{Name = "熔岩争斗", Pos = Vector3.new(4472.53, 118.9, -8848.54)},
	{Name = "沙漠争斗", Pos = Vector3.new(973.62, 15.92, -7277.01)},
	{Name = "海滩争斗", Pos = Vector3.new(-1880.89, 15.87, -6137.75)},
	{Name = "boss战斗场", Pos = Vector3.new(-18.77, 47.41, -1232.43)},
}

local function TeleportTo(pos)
	pcall(function()
		local char = LP.Character or LP.CharacterAdded:Wait()
		local hrp = char:WaitForChild("HumanoidRootPart")
		hrp.CFrame = CFrame.new(pos)
	end)
end

local Deadlifts = {
	{Name="零度硬拉", CF=CFrame.new(-5347.95, 46.93, 10321.68)},
	{Name="工业硬拉", CF=CFrame.new(-5491.68945,81.2379913,4643.85791), Folder="Industrial Bar Lift"},
	{Name="丛林硬拉", CF=CFrame.new(-8642.26,22.04,2081.45)},
	{Name="肌肉之王硬拉", CF=CFrame.new(-8770.98,32.46,-5656.73)},
	{Name="传奇硬拉", CF=CFrame.new(4536.24,1006.79,-3999.40)},
	{Name="冰霜硬拉", CF=CFrame.new(-2915.28,22.61,-196.82)},
	{Name="普通硬拉", CF=CFrame.new(122.04,22.60,103.61)},
}

local Squats = {
	{Name="零度深蹲", CF=CFrame.new(-5094.40, 46.93, 11132.41)},
	{Name="工业深蹲", CF=CFrame.new(-5230.84,75.71,5421.33)},
	{Name="丛林深蹲", CF=CFrame.new(-8373.72,22.04,2861.65)},
	{Name="肌肉之王深蹲", CF=CFrame.new(-8757.36,32.46,-6046.31)},
	{Name="传奇深蹲", CF=CFrame.new(4446.44,1006.79,-4061.23)},
	{Name="冰霜深蹲", CF=CFrame.new(-2705.62,22.61,-571.14)},
	{Name="普通深蹲", CF=CFrame.new(-47.45,22.60,46.90)},
}

local Treadmills = {
	{Name="零度跑步机", CF=CFrame.new(-4865.09, 86.41, 11023.57)},
	{Name="工业跑步机", CF=CFrame.new(-4983.17,100.55,5329.25)},
	{Name="传奇跑步机", CF=CFrame.new(4365.28,1018.26,-3656.77)},
	{Name="永恒跑步机", CF=CFrame.new(-7035.30,48.57,-1475.36)},
	{Name="神话跑步机", CF=CFrame.new(2662.54,40.54,974.08)},
	{Name="冰霜跑步机", CF=CFrame.new(-2861.83,48.57,-595.96)},
	{Name="沙滩跑步机", CF=CFrame.new(-315.39,42.34,-507.44)},
	{Name="普通跑步机", CF=CFrame.new(-47.70,24.04,232.33)},
}

local activeLoops = {}
local lockedRun = nil

local function getSeat(machineFolder)
	local seat
	pcall(function() seat = workspace.machinesFolder[machineFolder].interactSeat end)
	return seat
end

local function findNearestSeat(pos)
	local best, bd = nil, 1e9
	local mf = workspace:FindFirstChild("machinesFolder")
	if mf then
		local function scan(p)
			for _, c in ipairs(p:GetChildren()) do
				if c:IsA("Model") then
					local s = c:FindFirstChildWhichIsA("Seat") or c:FindFirstChildWhichIsA("VehicleSeat")
					if s then
						local d = (s.Position - pos).Magnitude
						if d < bd then bd = d; best = s end
					end
				end
				scan(c)
			end
		end
		scan(mf)
	end
	return best
end

local function isOnMachine(m)
	local char = LP.Character
	if not char then return false end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum then return false end
	if hum.SeatPart then
		if not m._seat then return true end
		if hum.SeatPart == m._seat then return true end
	end
	local miu = LP:FindFirstChild("machineInUse")
	if miu and miu.Value ~= nil then return true end
	return false
end

local function tryMountMachine(m)
	local char = LP.Character
	if not char then return false end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then return false end
	pcall(function() hrp.CFrame = m.CF + Vector3.new(0, 0, 3) end)
	task.wait(0.15)
	VIM:SendKeyEvent(true, Enum.KeyCode.E, false, game)
	task.wait(0.05)
	VIM:SendKeyEvent(false, Enum.KeyCode.E, false, game)
	task.wait(0.4)
	return isOnMachine(m)
end

local function startMachine(m)
	if activeLoops[m.Name] then return end
	activeLoops[m.Name] = true
	task.spawn(function()
		pcall(function()
			if m.Folder then m._seat = getSeat(m.Folder) end
			if not m._seat then
				local char = LP.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart")
				if hrp then m._seat = findNearestSeat(hrp.Position) end
			end
			if not m._seat then m._seat = findNearestSeat(m.CF.Position) end
		end)
		while activeLoops[m.Name] do
			pcall(function()
				local char = LP.Character
				if not char then return end
				if not isOnMachine(m) then
					tryMountMachine(m)
				else
					if not m._seat or not m._seat.Parent then
						if m.Folder then m._seat = getSeat(m.Folder) end
					end
					if m._seat and m._seat.Parent then
						muscleEvt:FireServer("rep", m._seat)
					end
				end
			end)
			task.wait(0.1)
		end
		m._seat = nil
	end)
	WindUI:Notify({Title="器材", Content="已开启:"..m.Name, Duration=2})
end

local function stopMachine(m)
	activeLoops[m.Name] = nil
	WindUI:Notify({Title="器材", Content="已关闭:"..m.Name, Duration=2})
end

local function startTreadmill(m)
	if activeLoops[m.Name] then return end
	activeLoops[m.Name] = true
	lockedRun = m.CF
	task.spawn(function()
		pcall(function() m._seat = findNearestSeat(m.CF.Position) end)
		pcall(function()
			local char = LP.Character or LP.CharacterAdded:Wait()
			local hrp = char:WaitForChild("HumanoidRootPart")
			hrp.CFrame = m.CF
			task.wait(0.15)
			VIM:SendKeyEvent(true, Enum.KeyCode.E, false, game)
			task.wait(0.05)
			VIM:SendKeyEvent(false, Enum.KeyCode.E, false, game)
			task.wait(0.4)
		end)
		local conn
		conn = run.RenderStepped:Connect(function()
			if not activeLoops[m.Name] then
				if conn then conn:Disconnect() end
				return
			end
			pcall(function()
				local char = LP.Character
				if not char then return end
				local hrp = char:FindFirstChild("HumanoidRootPart")
				if hrp and lockedRun then hrp.CFrame = lockedRun end
			end)
		end)
		while activeLoops[m.Name] do
			pcall(function()
				local char = LP.Character
				if not char then return end
				local hum = char:FindFirstChildOfClass("Humanoid")
				if not hum then return end
				if not isOnMachine(m) then
					tryMountMachine(m)
				else
					hum.WalkSpeed = 10
					hum.PlatformStand = true
					hum:Move(Vector3.new(10000, 0, -1), true)
					if m._seat and m._seat.Parent then
						muscleEvt:FireServer("rep", m._seat)
					end
				end
			end)
			task.wait(0.1)
		end
		if conn then conn:Disconnect() end
		lockedRun = nil
		m._seat = nil
	end)
	WindUI:Notify({Title="跑步机", Content="已开启:"..m.Name, Duration=2})
end

local function stopTreadmill(m)
	activeLoops[m.Name] = nil
	lockedRun = nil
	pcall(function()
		local char = LP.Character
		if char then
			local hum = char:FindFirstChildOfClass("Humanoid")
			if hum then hum.WalkSpeed = 16; hum.PlatformStand = false end
		end
	end)
	WindUI:Notify({Title="跑步机", Content="已关闭:"..m.Name, Duration=2})
end

local toggleRefs = {}
local function mutex(group, m)
	for _, x in ipairs(group) do
		if x.Name ~= m.Name and activeLoops[x.Name] then
			local t = toggleRefs[x.Name]
			if t and t.Set then pcall(function() t:Set(false) end) end
			activeLoops[x.Name] = nil
		end
	end
end

local HomeTab = Window:Tab({ Title = "首页", Icon = "house", Locked = false })

HomeTab:Section({ Title = "简介", Icon = "info", Opened = true })
HomeTab:Paragraph({
	Title = "29HUB 力量传奇",
	Desc = "29Hub 力量传奇脚本\n需要更新内容请投稿\n作者 29 · 更新公告在群聊发布",
})

HomeTab:Section({ Title = "联系方式", Icon = "users", Opened = true })
HomeTab:Button({
	Title = "复制官方 QQ 群号",
	Desc = "1126433096",
	Callback = function() copyText("1126433096") end,
})
HomeTab:Button({
	Title = "复制作者 QQ",
	Desc = "29 : 3648743257",
	Callback = function() copyText("3648743257") end,
})
HomeTab:Paragraph({ Title = "注意", Desc = "脚本为免费 花钱买来说明被圈了" })
HomeTab:Paragraph({ Title = "投稿", Desc = "有需要的服务器脚本可以加入 QQ 群聊投稿" })

local MainTab = Window:Tab({ Title = "主要", Icon = "zap" })
local StatSection = MainTab:Section({ Title = "实时状态", Icon = "activity", Box = true, BoxBorder = true, Opened = true })
local StatPara = StatSection:Paragraph({ Title = "角色数据", Desc = "加载中...", Image = "user", ImageSize = 22 })

local function fmtNumMain(n)
	n = tonumber(n) or 0
	local units = {"", "K", "M", "B", "T", "Qa", "Qi"}
	local i = 1
	while math.abs(n) >= 1000 and i < #units do n = n / 1000; i = i + 1 end
	return (i == 1 and tostring(math.floor(n)) or string.format("%.2f", n)) .. units[i]
end

task.spawn(function()
	while true do
		pcall(function()
			local sv = strength and strength.Value or 0
			local rb = rebirths and rebirths.Value or 0
			local need = 5000 + rb * 2550
			local pct = math.clamp(sv / need * 100, 0, 100)
			StatPara:SetDesc(string.format("力量: %s\n重生: %s\n下次重生需要: %s  (进度 %d%%)", fmtNumMain(sv), fmtNumMain(rb), fmtNumMain(need), pct))
		end)
		task.wait(1)
	end
end)

local MainSection = MainTab:Section({ Title = "训练设置", Icon = "sliders-horizontal", Box = true, BoxBorder = true, Opened = true })

MainSection:Input({
	Title = "目标次数",
	Placeholder = "自定义目标",
	Value = "",
	Callback = function(input) _G.rbTarget = tonumber(input) or 0 end,
})

local rbActive = false
MainSection:Toggle({
	Title = "自动重生",
	Type = "Toggle",
	Value = false,
	Callback = function(v)
		rbActive = v
		if v then
			task.spawn(function()
				local target = tonumber(_G.rbTarget) or 0
				while rbActive do
					pcall(function()
						if strength and rebirths then
							local nextTarget = 5000 + rebirths.Value * 2550
							local burst = (LP.MembershipType == Enum.MembershipType.Premium) and 5 or 10
							while rbActive and strength.Value < nextTarget do
								for i = 1, burst do muscleEvt:FireServer("rep") end
								task.wait(0.05)
							end
							if rbActive and strength.Value >= nextTarget then
								RS.rEvents.rebirthRemote:InvokeServer("rebirthRequest")
								task.wait(0.5)
							end
						end
					end)
					if target > 0 and rebirths and rebirths.Value >= target then
						rbActive = false
						WindUI:Notify({ Title = "完成", Content = "已到达目标: "..target })
						break
					end
					task.wait(0.3)
				end
			end)
		end
	end,
})

MainSection:Input({
	Title = "倍率",
	Placeholder = "自己调节",
	Value = "1",
	Callback = function(input)
		local val = tonumber(input)
		if val and val > 0 then _G.trainMultiplier = val else _G.trainMultiplier = 1 end
	end,
})

local workType = "默认"
local autowork = false

MainSection:Dropdown({
	Title = "选择锻炼类型",
	Values = { "默认", "哑铃", "倒立", "仰卧起坐", "俯卧撑" },
	Value = "默认",
	Callback = function(val) workType = val end,
})

MainSection:Toggle({
	Title = "自动锻炼",
	Type = "Toggle",
	Value = false,
	Callback = function(state)
		autowork = state
		if state then
			task.spawn(function()
				while autowork do
					pcall(function()
						local char = LP.Character
						local backpack = LP.Backpack
						if not char then return end
						local mult = math.clamp(math.floor(_G.trainMultiplier or 1), 1, 30)
						for i = 1, mult do muscleEvt:FireServer("rep") end
						if workType ~= "默认" then
							local toolName = ""
							if workType == "哑铃" then toolName = "Weight"
							elseif workType == "倒立" then toolName = "Handstands"
							elseif workType == "仰卧起坐" then toolName = "Situps"
							elseif workType == "俯卧撑" then toolName = "Pushups" end
							if toolName ~= "" and backpack:FindFirstChild(toolName) then
								if not char:FindFirstChild(toolName) then
									char.Humanoid:EquipTool(backpack[toolName])
								end
							end
						end
					end)
					task.wait(0.1)
				end
			end)
		end
	end,
})

local trainActive = false
local trainRate = 200
MainSection:Toggle({
	Title = "快速锻炼",
	Type = "Toggle",
	Value = false,
	Callback = function(v)
		trainActive = v
		trainRate = 200
		if v then
			task.spawn(function()
				local lastStr = strength and strength.Value or 0
				local stallCount = 0
				while trainActive do
					pcall(function()
						local burst = math.clamp(math.floor(trainRate / 10), 5, 24)
						for i = 1, burst do muscleEvt:FireServer("rep") end
					end)
					if strength then
						local cur = strength.Value
						if cur > lastStr then stallCount = 0; trainRate = math.min(1200, trainRate + 20)
						else
							stallCount = stallCount + 1
							if stallCount >= 3 then trainRate = math.max(200, trainRate - 100); stallCount = 0 end
						end
						lastStr = cur
					end
					task.wait(0.1)
				end
			end)
		end
	end,
})

do
	local SwapSection = MainTab:Section({ Title = "换包锻炼", Icon = "package", Box = true, BoxBorder = true, Opened = true })

	local TRAIN_PRIORITY = {
		"Omega Overlord",
		"Swift Samurai",
		"Mythic Boss Pet",
		"Legendary Boss Pet",
	}
	local REBIRTH_PRIORITY = {
		"Titanium Hydra",
		"Tribal Overlord",
	}

	local swapAutoRebirth = false
	local swapRebirthThread = nil
	local swapMult = 500
	local lastPhase = nil
	local lastEquippedList = {}

	local function calcRequiredStrength()
		local rVal = (rebirths and rebirths.Value) or 0
		local baseRequired = 10000 + 5000 * rVal
		return math.max(1, math.floor(baseRequired * 0.5))
	end

	local function getEffectivePetLimit()
		local limit = 0
		local eq = LP:FindFirstChild("equippedPets")
		if eq then
			for _, child in ipairs(eq:GetChildren()) do
				if child:IsA("ValueBase") then
					limit = limit + 1
				end
			end
		end
		for _, attrName in ipairs({ "MaxPets", "maxPets", "maxPetSlots", "maxEquippedPets" }) do
			local a = LP:GetAttribute(attrName)
			if type(a) == "number" and a > limit then
				limit = a
			end
		end
		for _, objName in ipairs({ "maxPetSlots", "maxPets", "maxEquippedPets", "MaxPets", "petSlots" }) do
			local v = LP:FindFirstChild(objName)
			if v and v:IsA("ValueBase") then
				local n = tonumber(v.Value)
				if n and n > limit then
					limit = n
				end
			end
		end
		if limit < 20 then
			limit = 20
		end
		return limit
	end

	local function getEquippedInfo()
		local instances = {}
		local counts = {}
		local eq = LP:FindFirstChild("equippedPets")
		if not eq then return instances, counts end
		for _, slot in ipairs(eq:GetChildren()) do
			if slot:IsA("ValueBase") and slot.Value ~= nil then
				local val = slot.Value
				if typeof(val) == "Instance" then
					local nm = val.Name
					if nm and nm ~= "" and nm ~= "nil" and nm ~= "Instance" then
						instances[val] = true
						counts[nm] = (counts[nm] or 0) + 1
					end
				else
					local nm = tostring(val)
					if nm ~= "" and nm ~= "nil" and nm ~= "Instance" then
						counts[nm] = (counts[nm] or 0) + 1
					end
				end
			end
		end
		return instances, counts
	end

	local function buildTargetPets(priorityList)
		local folder = LP:FindFirstChild("petsFolder")
		local byName = {}
		if not folder then return {} end
		for _, child in ipairs(folder:GetDescendants()) do
			if child:IsA("Instance") and not child:IsA("Folder") then
				local nm = child.Name
				if nm and nm ~= "" then
					if not byName[nm] then byName[nm] = {} end
					table.insert(byName[nm], child)
				end
			end
		end
		local limit = getEffectivePetLimit()
		local selected = {}
		for _, name in ipairs(priorityList) do
			local list = byName[name]
			if list then
				for _, pet in ipairs(list) do
					if #selected >= limit then break end
					table.insert(selected, pet)
				end
			end
			if #selected >= limit then break end
		end
		return selected
	end

	local function unequipAllTracked(equipEvt)
		local eqInstances, eqCounts = getEquippedInfo()
		local seenInst = {}
		local uCount = 0

		for _, petInst in ipairs(lastEquippedList) do
			if petInst and petInst.Parent and not seenInst[petInst] then
				seenInst[petInst] = true
				pcall(function()
					equipEvt:FireServer("unequipPet", petInst)
				end)
				uCount = uCount + 1
				if uCount % 3 == 0 then task.wait(0.05) end
			end
		end

		for petInst in pairs(eqInstances) do
			if petInst and petInst.Parent and not seenInst[petInst] then
				seenInst[petInst] = true
				pcall(function()
					equipEvt:FireServer("unequipPet", petInst)
				end)
				uCount = uCount + 1
				if uCount % 3 == 0 then task.wait(0.05) end
			end
		end

		if uCount == 0 then
			local folder = LP:FindFirstChild("petsFolder")
			if folder then
				local seenName = {}
				for nm in pairs(eqCounts) do
					if not seenName[nm] then
						seenName[nm] = true
						for _, child in ipairs(folder:GetDescendants()) do
							if child.Name == nm and not child:IsA("Folder") then
								pcall(function()
									equipEvt:FireServer("unequipPet", child)
								end)
								uCount = uCount + 1
								if uCount % 3 == 0 then task.wait(0.05) end
							end
						end
					end
				end
			end
		end

		lastEquippedList = {}
		if uCount > 0 then
			task.wait(0.2)
		end
	end

	local function switchPetsByPriority(priorityList)
		local rEvents = RS:FindFirstChild("rEvents")
		local equipEvt = rEvents and rEvents:FindFirstChild("equipPetEvent")
		if not equipEvt then return end

		local targetPets = buildTargetPets(priorityList)
		if #targetPets == 0 then return end

		unequipAllTracked(equipEvt)

		local newEquipped = {}
		for i, pet in ipairs(targetPets) do
			pcall(function()
				equipEvt:FireServer("equipPet", pet)
			end)
			table.insert(newEquipped, pet)
			if i % 3 == 0 then task.wait(0.05) end
		end
		lastEquippedList = newEquipped
		task.wait(0.2)
	end

	SwapSection:Input({
		Title = "换包锻炼倍数",
		Placeholder = "500",
		Value = "500",
		Callback = function(v)
			local n = tonumber(v)
			if n and n >= 1 then
				swapMult = math.clamp(math.floor(n), 1, 2000)
			else
				swapMult = 500
			end
		end,
	})

	SwapSection:Toggle({
		Title = "换包重生",
		Type = "Toggle",
		Value = false,
		Callback = function(state)
			swapAutoRebirth = state
			lastPhase = nil
			lastEquippedList = {}
			if swapRebirthThread then
				pcall(task.cancel, swapRebirthThread)
				swapRebirthThread = nil
			end
			if state then
				swapRebirthThread = task.spawn(function()
					while swapAutoRebirth do
						pcall(function()
							if not strength or not rebirths or not muscleEvt then return end
							local required = calcRequiredStrength()
							local current = strength.Value
							local rEvents = RS:FindFirstChild("rEvents")
							local rbRemote = rEvents and rEvents:FindFirstChild("rebirthRemote")
							if current < required then
								if lastPhase ~= "train" then
									switchPetsByPriority(TRAIN_PRIORITY)
									lastPhase = "train"
								end
								local burst = math.clamp(math.floor(swapMult / 20), 5, 40)
								for i = 1, burst do
									muscleEvt:FireServer("rep")
								end
							else
								if lastPhase ~= "rebirth" then
									switchPetsByPriority(REBIRTH_PRIORITY)
									lastPhase = "rebirth"
								end
								if rbRemote then
									rbRemote:InvokeServer("rebirthRequest")
								end
								task.wait(0.25)
							end
						end)
						task.wait(0.05)
					end
				end)
			end
		end,
	})
end

local MachineTab = Window:Tab({ Title = "器材", Icon = "dumbbell" })

local DLSection = MachineTab:Section({ Title = "硬拉", Icon = "dumbbell", Box = true, BoxBorder = true, Opened = true })
for _, m in ipairs(Deadlifts) do
	toggleRefs[m.Name] = DLSection:Toggle({
		Title = m.Name, Type = "Toggle", Value = false,
		Callback = function(s) if s then mutex(Deadlifts, m); startMachine(m) else stopMachine(m) end end,
	})
end

local SQSection = MachineTab:Section({ Title = "深蹲", Icon = "chevrons-down", Box = true, BoxBorder = true, Opened = true })
for _, m in ipairs(Squats) do
	toggleRefs[m.Name] = SQSection:Toggle({
		Title = m.Name, Type = "Toggle", Value = false,
		Callback = function(s) if s then mutex(Squats, m); startMachine(m) else stopMachine(m) end end,
	})
end

local TMSection = MachineTab:Section({ Title = "跑步机", Icon = "footprints", Box = true, BoxBorder = true, Opened = true })
for _, m in ipairs(Treadmills) do
	toggleRefs[m.Name] = TMSection:Toggle({
		Title = m.Name, Type = "Toggle", Value = false,
		Callback = function(s) if s then mutex(Treadmills, m); startTreadmill(m) else stopTreadmill(m) end end,
	})
end

local TpTab = Window:Tab({ Title = "传送", Icon = "map-pin" })
local TpSection = TpTab:Section({ Title = "传送点", Icon = "map-pin", Box = true, BoxBorder = true, Opened = true })
for _, spot in ipairs(TpSpots) do
	TpSection:Button({ Title = spot.Name, Callback = function() TeleportTo(spot.Pos) end })
end

local PetTab = Window:Tab({ Title = "宠物商店", Icon = "cat" })

local petTransCache = {}
local petTransPending = {}
local petTransListeners = {}

local function httpGetText(url)
	local ok, body = pcall(function() return game:HttpGet(url) end)
	if ok and type(body) == "string" and body ~= "" then return body end
	local reqFn = request or http_request or (syn and syn.request)
	if reqFn then
		local ok2, res = pcall(reqFn, { Url = url, Method = "GET" })
		if ok2 and type(res) == "table" and type(res.Body) == "string" and res.Body ~= "" then
			return res.Body
		end
	end
	return nil
end

local function translateEnToCnAsync(en, callback)
	local raw = tostring(en or "")
	if raw == "" or raw == "无项目" then return end
	if petTransCache[raw] then
		if callback then pcall(callback, petTransCache[raw]) end
		return
	end
	if callback then
		petTransListeners[raw] = petTransListeners[raw] or {}
		table.insert(petTransListeners[raw], callback)
	end
	if petTransPending[raw] then return end
	petTransPending[raw] = true
	task.spawn(function()
		local query = raw:gsub("([a-z])([A-Z])", "%1 %2"):gsub("[_%-]", " ")
		local okEnc, encoded = pcall(function() return HttpService:UrlEncode(query) end)
		if okEnc and encoded then
			local url = "https://translate.googleapis.com/translate_a/single?client=gtx&sl=en&tl=zh-CN&dt=t&q=" .. encoded
			local body = httpGetText(url)
			if body then
				local okDec, data = pcall(function() return HttpService:JSONDecode(body) end)
				if okDec and type(data) == "table" and type(data[1]) == "table" then
					local parts = {}
					for _, seg in ipairs(data[1]) do
						if type(seg) == "table" and type(seg[1]) == "string" then
							table.insert(parts, seg[1])
						end
					end
					local cn = table.concat(parts, ""):gsub("^%s+", ""):gsub("%s+$", "")
					if cn ~= "" then
						petTransCache[raw] = cn
					end
				end
			end
		end
		petTransPending[raw] = nil
		local finalTxt = petTransCache[raw]
		local cbs = petTransListeners[raw]
		petTransListeners[raw] = nil
		if finalTxt and cbs then
			for _, fn in ipairs(cbs) do
				pcall(fn, finalTxt)
			end
		end
	end)
end

local function petCnName(en)
	local raw = tostring(en or "")
	if raw == "" then return "" end
	if petTransCache[raw] then return petTransCache[raw] end
	translateEnToCnAsync(raw)
	return raw
end


do
	local ShopSection = PetTab:Section({ Title = "宠物商店购买", Icon = "shopping-cart", Box = true, BoxBorder = true, Opened = true })

	local function findDeep(name)
		local ok2, r = pcall(function() return RS:FindFirstChild(name, true) end)
		return ok2 and r or nil
	end
	local function resolveBuyRemote()
		local r
		pcall(function() r = RS.rEvents.cPetShopRemote end)
		return r or findDeep("cPetShopRemote")
	end
	local function resolveShopFolder()
		local f
		pcall(function() f = RS.shared.runtime.cPetShopFolder end)
		return f or findDeep("cPetShopFolder")
	end

	local buyRemote = resolveBuyRemote()
	local petShopFolder = resolveShopFolder()

	local function tryBuyShopPet(entry)
		if not entry then return false, "未选择宠物" end
		if not buyRemote or not buyRemote.Parent then buyRemote = resolveBuyRemote() end
		if not petShopFolder or not petShopFolder.Parent then petShopFolder = resolveShopFolder() end
		if not buyRemote then return false, "找不到购买远程" end
		local petInst = petShopFolder and petShopFolder:FindFirstChild(entry.en) or entry.inst
		if not petInst then return false, "找不到宠物实例" end
		local ok2, res = pcall(function()
			if buyRemote:IsA("RemoteFunction") then return buyRemote:InvokeServer(petInst)
			else buyRemote:FireServer(petInst); return "已发送" end
		end)
		return ok2, res
	end

	local function curFromText(s)
		s = tostring(s):lower()
		if s:find("gem") then return "宝石" end
		if s:find("coin") or s:find("cash") or s:find("money") or s:find("gold") then return "金币" end
		if s:find("rebirth") then return "重生" end
		if s:find("strength") then return "力量" end
		if s:find("token") then return "代币" end
		if s:find("ticket") then return "门票" end
		if s:find("robux") then return "Robux" end
		if s:find("kill") then return "击杀" end
		return nil
	end

	local function fmtPetNum(n)
		if type(n) ~= "number" then return tostring(n) end
		local a = math.abs(n)
		if a >= 1e12 then return string.format("%.2fT", n / 1e12)
		elseif a >= 1e9 then return string.format("%.2fB", n / 1e9)
		elseif a >= 1e6 then return string.format("%.2fM", n / 1e6) end
		local s = tostring(math.floor(n + 0.5))
		while true do
			local r, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
			s = r
			if k == 0 then break end
		end
		return s
	end

	local function readPetPrice(inst, hintCur)
		local price, cur = nil, hintCur
		local function consider(name, value)
			local n = tostring(name):lower()
			if type(value) == "number" then
				local c = curFromText(n)
				if n:find("price") or n:find("cost") or c then
					if not price then price = value end
					if c and not cur then cur = c end
				end
			elseif type(value) == "string" then
				local c = curFromText(value)
				if c and not cur and (n:find("curr") or n:find("type") or n:find("pay") or n:find("price") or n:find("cost")) then cur = c end
			end
		end
		pcall(function()
			for k, v in pairs(inst:GetAttributes()) do consider(k, v) end
			if inst:IsA("ValueBase") then consider(inst.Name, inst.Value) end
			for _, d in ipairs(inst:GetDescendants()) do
				if d:IsA("ValueBase") then consider(d.Name, d.Value) end
				for k, v in pairs(d:GetAttributes()) do consider(k, v) end
			end
		end)
		if not price then
			pcall(function()
				for _, d in ipairs(inst:GetDescendants()) do
					if d:IsA("TextLabel") and d.Text ~= "" then
						local num, suf, word = d.Text:match("([%d%.,]+)%s*([KkMmBb]?)%s*(%a+)")
						local c = word and curFromText(word)
						local n = num and tonumber((num:gsub(",", "")))
						if n and c then
							local s = (suf or ""):lower()
							if s == "k" then n = n * 1e3 elseif s == "m" then n = n * 1e6 elseif s == "b" then n = n * 1e9 end
							price, cur = n, c
							break
						end
					end
				end
			end)
		end
		return price, cur
	end

	local shopEntries = {}
	local shopDisplayMap = {}

	local function buildShopList()
		if not petShopFolder or not petShopFolder.Parent then petShopFolder = resolveShopFolder() end
		local list = {}
		if not petShopFolder then return list end
		for _, child in ipairs(petShopFolder:GetChildren()) do
			local price, cur = readPetPrice(child, nil)
			table.insert(list, { en = child.Name, inst = child, price = price, cur = cur })
		end
		table.sort(list, function(a, b)
			if (a.price ~= nil) ~= (b.price ~= nil) then return a.price ~= nil end
			if a.price and b.price and a.price ~= b.price then return a.price < b.price end
			return a.en < b.en
		end)
		return list
	end

	local function refreshShopList()
		shopEntries = buildShopList()
		shopDisplayMap = {}
		local values = {}
		for _, e in ipairs(shopEntries) do
			local cn = petCnName(e.en)
			local priceText = e.price and (fmtPetNum(e.price) .. " " .. (e.cur or "")) or "价格未知"
			local display = cn .. " | " .. priceText
			if shopDisplayMap[display] then display = display .. " (" .. e.en .. ")" end
			e.display = display
			shopDisplayMap[display] = e
			table.insert(values, display)
		end
		return values
	end

	local shopValues = { "加载中..." }
	local selectedShopEntry = nil

	local shopDropdown = ShopSection:Dropdown({
		Title = "选择宠物",
		Values = shopValues,
		Value = shopValues[1],
		Callback = function(val) selectedShopEntry = shopDisplayMap[val] end,
	})

	ShopSection:Button({
		Title = "购买一次",
		Callback = function()
			local ok2, res = tryBuyShopPet(selectedShopEntry)
			WindUI:Notify({ Title = "购买", Content = (selectedShopEntry and selectedShopEntry.display or "") .. "\n" .. (ok2 and "已购买: " or "失败: ") .. tostring(res) })
		end,
	})

	local autoBuyPet = false
	ShopSection:Toggle({
		Title = "自动购买", Type = "Toggle", Value = false,
		Callback = function(s)
			autoBuyPet = s
			if s then
				task.spawn(function()
					while autoBuyPet do
						tryBuyShopPet(selectedShopEntry)
						task.wait(0.5)
					end
				end)
			end
		end,
	})

	
	task.spawn(function()
		task.wait(2)
		local ok2, vals = pcall(refreshShopList)
		if ok2 and #vals > 0 then
			selectedShopEntry = shopEntries[1]
			pcall(function() shopDropdown:Refresh(vals) end)
			if selectedShopEntry then pcall(function() shopDropdown:Select(selectedShopEntry.display) end) end
		end
		local lastSig = ok2 and table.concat(vals, "\n") or ""
		while true do
			task.wait(15)
			local ok3, newVals = pcall(refreshShopList)
			if ok3 and #newVals > 0 then
				local sig = table.concat(newVals, "\n")
				if sig ~= lastSig then
					lastSig = sig
					local keepName = selectedShopEntry and selectedShopEntry.en
					selectedShopEntry = nil
					for _, e in ipairs(shopEntries) do
						if e.en == keepName then selectedShopEntry = e break end
					end
					selectedShopEntry = selectedShopEntry or shopEntries[1]
					pcall(function() shopDropdown:Refresh(newVals) end)
					if selectedShopEntry then pcall(function() shopDropdown:Select(selectedShopEntry.display) end) end
				end
			end
		end
	end)
end

local ManageSection = PetTab:Section({ Title = "宠物管理", Icon = "paw-print", Box = true, BoxBorder = true, Opened = true })
local petFolders = { "Unique", "Rare", "Epic", "Basic", "Advanced" }
local auraFolders = { "Unique", "Rare", "Epic", "Basic", "Advanced" }

local function getStatsText()
	local lines = {}
	pcall(function()
		local pf = LP:FindFirstChild("petsFolder")
		if pf then
			for _, folderName in ipairs(petFolders) do
				local folder = pf:FindFirstChild(folderName)
				if folder then
					for _, pet in ipairs(folder:GetChildren()) do table.insert(lines, "[宠]" .. petCnName(pet.Name)) end
				end
			end
		end
	end)
	pcall(function()
		local af = LP:FindFirstChild("powerUpsFolder")
		if af then
			for _, folderName in ipairs(auraFolders) do
				local folder = af:FindFirstChild(folderName)
				if folder then
					for _, aura in ipairs(folder:GetChildren()) do table.insert(lines, "[环]" .. petCnName(aura.Name)) end
				end
			end
		end
	end)
	if #lines == 0 then return "暂无宠物与光环" end
	return table.concat(lines, "\n")
end

ManageSection:Paragraph({ Title = "宠物与光环统计", Desc = "点击下方按钮查看统计" })
ManageSection:Button({
	Title = "刷新统计", Color = Color3.fromHex("#C5A15A"),
	Callback = function() WindUI:Notify({ Title = "宠物与光环统计", Content = getStatsText() }) end,
})

local EvolveSection = PetTab:Section({ Title = "进化", Icon = "dna", Box = true, BoxBorder = true, Opened = true })
local selectedEvolveItem = ""
local autoEvolve = false

local function getEvolvableList()
	local list = {}
	pcall(function()
		local pf = LP:FindFirstChild("petsFolder")
		if pf then
			for _, folderName in ipairs(petFolders) do
				local folder = pf:FindFirstChild(folderName)
				if folder then
					for _, pet in ipairs(folder:GetChildren()) do
						local evolved = pet:FindFirstChild("evolved")
						if not evolved or (evolved:IsA("BoolValue") and evolved.Value == false) then
							table.insert(list, pet.Name)
						end
					end
				end
			end
		end
	end)
	if #list == 0 then table.insert(list, "无可进化项目") end
	return list
end

local evolveDropdown = EvolveSection:Dropdown({
	Title = "选择进化", Values = getEvolvableList(), Value = "",
	Callback = function(val) selectedEvolveItem = val end,
})

EvolveSection:Button({
	Title = "刷新进化列表", Color = Color3.fromHex("#C5A15A"),
	Callback = function()
		local list = getEvolvableList()
		local ok2 = pcall(function() evolveDropdown:Refresh(list, true) end)
		if not ok2 then WindUI:Notify({ Title = "进化列表", Content = table.concat(list, "\n") }) end
	end,
})

EvolveSection:Toggle({
	Title = "自动进化", Type = "Toggle", Value = false,
	Callback = function(state)
		autoEvolve = state
		if state and selectedEvolveItem ~= "" and selectedEvolveItem ~= "无可进化项目" then
			task.spawn(function()
				while autoEvolve do
					pcall(function() RS.rEvents.petEvolveEvent:FireServer("evolvePet", selectedEvolveItem) end)
					task.wait(0.5)
				end
			end)
		end
	end,
})

local SellSection = PetTab:Section({ Title = "售卖", Icon = "coins", Box = true, BoxBorder = true, Opened = true })
local selectedSellItem = ""
local sellDisplayToEn = {}
local autoSell = false

local function getSellList()
	local list = {}
	local counts = {}
	sellDisplayToEn = {}
	pcall(function()
		local pf = LP:FindFirstChild("petsFolder")
		if pf then
			for _, folderName in ipairs(petFolders) do
				local folder = pf:FindFirstChild(folderName)
				if folder then
					for _, pet in ipairs(folder:GetChildren()) do
						local en = pet.Name
						local cn = petCnName(en)
						counts[en] = (counts[en] or 0) + 1
						local disp = cn ~= en and (cn .. " [" .. counts[en] .. "]") or (en .. " [" .. counts[en] .. "]")
						sellDisplayToEn[disp] = en
						sellDisplayToEn[cn] = en
						table.insert(list, disp)
					end
				end
			end
		end
	end)
	if #list == 0 then table.insert(list, "无项目") end
	return list
end

local sellDropdown = SellSection:Dropdown({
	Title = "选择售卖", Values = getSellList(), Value = "",
	Callback = function(val) selectedSellItem = sellDisplayToEn[val] or val end,
})

local function refreshSellWithTranslate()
	local list = getSellList()
	pcall(function() sellDropdown:Refresh(list, true) end)
	task.delay(1.2, function()
		if not alive then return end
		local list2 = getSellList()
		pcall(function() sellDropdown:Refresh(list2, true) end)
	end)
end
task.delay(1.5, refreshSellWithTranslate)

SellSection:Button({
	Title = "刷新售卖列表", Color = Color3.fromHex("#C5A15A"),
	Callback = function()
		refreshSellWithTranslate()
	end,
})

SellSection:Toggle({
	Title = "自动售卖", Type = "Toggle", Value = false,
	Callback = function(state)
		autoSell = state
		if state and selectedSellItem ~= "" and selectedSellItem ~= "无项目" then
			task.spawn(function()
				while autoSell do
					pcall(function()
						local pf = LP:FindFirstChild("petsFolder")
						if pf then
							for _, folderName in ipairs(petFolders) do
								local folder = pf:FindFirstChild(folderName)
								if folder then
									for _, pet in ipairs(folder:GetChildren()) do
										if pet.Name == selectedSellItem then
											RS.rEvents.sellPetEvent:FireServer("sellPet", pet)
											return
										end
									end
								end
							end
						end
					end)
					task.wait(0.5)
				end
			end)
		end
	end,
})

local KillTab = Window:Tab({ Title = "击杀", Icon = "sword" })
local killActive = false
local lockKillActive = false
local whitelist = {}
local blacklist = {}

local function equipPunch()
	pcall(function()
		local backpack = LP:WaitForChild("Backpack")
		local char = LP.Character or LP.CharacterAdded:Wait()
		local humanoid = char:WaitForChild("Humanoid")
		if backpack:FindFirstChild("Punch") then humanoid:EquipTool(backpack.Punch) end
	end)
end

local function firePunch()
	pcall(function()
		local args = { "punch", "rightHand" }
		muscleEvt:FireServer(unpack(args))
	end)
end

local function getPlayerNames()
	local names = {}
	for _, p in pairs(Players:GetPlayers()) do
		if p ~= LP then table.insert(names, p.Name) end
	end
	if #names == 0 then table.insert(names, "（无人）") end
	return names
end

local KillSection1 = KillTab:Section({ Title = "玩家选择", Icon = "users", Box = true, BoxBorder = true, Opened = true })
local selectedPlayer = getPlayerNames()[1]
local playerDD = KillSection1:Dropdown({
	Title = "选择玩家", Desc = "先刷新列表再选择",
	Values = getPlayerNames(), Value = getPlayerNames()[1] or "（无人）",
	Callback = function(v) selectedPlayer = v end,
})

KillSection1:Button({
	Title = "刷新玩家列表", Color = Color3.fromHex("#C5A15A"),
	Callback = function()
		local names = getPlayerNames()
		if not table.find(names, selectedPlayer) then selectedPlayer = names[1] end
		local ok2 = pcall(function() playerDD:Refresh(names, true) end)
		if not ok2 then WindUI:Notify({ Title = "玩家列表", Content = table.concat(names, "\n") }) end
	end,
})

KillSection1:Button({
	Title = "查看白名单", Color = Color3.fromHex("#5CBE7A"),
	Callback = function()
		local wl = ""
		for name, _ in pairs(whitelist) do wl = wl .. name .. ", " end
		wl = wl:gsub(", $", "")
		if wl == "" then wl = "（空）" end
		WindUI:Notify({ Title = "白名单", Content = "当前: " .. wl })
	end,
})
KillSection1:Button({
	Title = "加入白名单", Color = Color3.fromHex("#5CBE7A"),
	Callback = function()
		pcall(function()
			local selected = selectedPlayer or playerDD.Value
			if selected and selected ~= "（无人）" then
				whitelist[selected] = true
				WindUI:Notify({ Title = "白名单", Content = "已添加: " .. selected })
			end
		end)
	end,
})
KillSection1:Button({
	Title = "从白名单移除",
	Callback = function()
		pcall(function()
			local selected = selectedPlayer or playerDD.Value
			if selected and whitelist[selected] then
				whitelist[selected] = nil
				WindUI:Notify({ Title = "白名单", Content = "已移除: " .. selected })
			end
		end)
	end,
})

KillSection1:Button({
	Title = "查看黑名单", Color = Color3.fromHex("#C5555A"),
	Callback = function()
		local bl = ""
		for name, _ in pairs(blacklist) do bl = bl .. name .. ", " end
		bl = bl:gsub(", $", "")
		if bl == "" then bl = "（空）" end
		WindUI:Notify({ Title = "黑名单", Content = "当前: " .. bl })
	end,
})
KillSection1:Button({
	Title = "加入黑名单", Color = Color3.fromHex("#C5555A"),
	Callback = function()
		pcall(function()
			local selected = selectedPlayer or playerDD.Value
			if selected and selected ~= "（无人）" then
				blacklist[selected] = true
				WindUI:Notify({ Title = "黑名单", Content = "已添加: " .. selected })
			end
		end)
	end,
})
KillSection1:Button({
	Title = "从黑名单移除",
	Callback = function()
		pcall(function()
			local selected = selectedPlayer or playerDD.Value
			if selected and blacklist[selected] then
				blacklist[selected] = nil
				WindUI:Notify({ Title = "黑名单", Content = "已移除: " .. selected })
			end
		end)
	end,
})
KillSection1:Button({
	Title = "清空黑名单", Color = Color3.fromHex("#C5555A"),
	Callback = function()
		blacklist = {}
		WindUI:Notify({ Title = "黑名单", Content = "已清空" })
	end,
})

local KillSection2 = KillTab:Section({ Title = "击杀模式", Icon = "swords", Box = true, BoxBorder = true, Opened = true })

KillSection2:Toggle({
	Title = "自动击杀全部", Color = Color3.fromHex("#C5A15A"), Type = "Toggle", Value = false,
	Callback = function(v)
		killActive = v
		if v then
			WindUI:Notify({ Title = "击杀", Content = "自动击杀已启动" })
			task.spawn(function()
				while killActive do
					pcall(function() equipPunch() end)
					local targets = {}
					for _, p in pairs(Players:GetPlayers()) do
						if p ~= LP and not whitelist[p.Name] and p.Character and p.Character:FindFirstChild("HumanoidRootPart") and p.Character:FindFirstChild("Humanoid") and p.Character.Humanoid.Health > 0 then
							table.insert(targets, p)
						end
					end
					if #targets > 0 then
						for _, target in pairs(targets) do
							if not killActive then break end
							pcall(function()
								local char = LP.Character or LP.CharacterAdded:Wait()
								char:WaitForChild("HumanoidRootPart").CFrame = target.Character.HumanoidRootPart.CFrame * CFrame.new(0, 0, 3)
							end)
							task.wait(0.3)
							for i = 1, 2 do
								if not killActive then break end
								pcall(function() equipPunch() firePunch() end)
								task.wait(0.15)
							end
						end
					else
						pcall(function() equipPunch() firePunch() end)
						task.wait(0.2)
					end
					task.wait(0.3)
				end
			end)
		else
			WindUI:Notify({ Title = "击杀", Content = "自动击杀已停止" })
		end
	end,
})

KillSection2:Toggle({
	Title = "锁定击杀黑名单", Color = Color3.fromHex("#C5555A"), Type = "Toggle", Value = false,
	Callback = function(v)
		lockKillActive = v
		if v then
			WindUI:Notify({ Title = "锁定击杀", Content = "已开启" })
			task.spawn(function()
				while lockKillActive do
					local blTargets = {}
					for name, _ in pairs(blacklist) do
						if not lockKillActive then break end
						for _, p in pairs(Players:GetPlayers()) do
							if p.Name == name and p.Character and p.Character:FindFirstChild("HumanoidRootPart") and p.Character:FindFirstChild("Humanoid") and p.Character.Humanoid.Health > 0 then
								table.insert(blTargets, p)
								break
							end
						end
					end
					if #blTargets > 0 then
						for _, target in pairs(blTargets) do
							if not lockKillActive then break end
							local lockTime = 0
							while lockKillActive and target and target.Character and target.Character:FindFirstChild("HumanoidRootPart") and target.Character.Humanoid.Health > 0 do
								pcall(function()
									local char = LP.Character or LP.CharacterAdded:Wait()
									local hrp = char:WaitForChild("HumanoidRootPart")
									hrp.CFrame = target.Character.HumanoidRootPart.CFrame * CFrame.new(0, 0, 3)
									equipPunch()
									firePunch()
								end)
								lockTime = lockTime + 1
								task.wait(0.1)
								if lockTime >= 10 then lockTime = 0; break end
							end
						end
					else
						pcall(function() equipPunch() firePunch() end)
						task.wait(0.3)
					end
					task.wait(0.2)
				end
			end)
		else
			WindUI:Notify({ Title = "锁定击杀", Content = "锁定击杀已停止" })
		end
	end,
})

local BossTab = Window:Tab({ Title = "自动打头目", Icon = "skull" })
local bossHeightOffset = 0
local cachedArena = nil
local lastDeepSearch = 0
local lastGlobalScan = 0
local globalBossCache = {}

local bossNameMap = {
	["Boss1"] = "普通头目", ["Boss2"] = "稀有头目", ["Boss3"] = "史诗头目",
	["Boss4"] = "传奇头目", ["Boss5"] = "神话头目", ["Boss6"] = "彩虹头目",
}

local lastDeepScanAny = 0
local function canDeepScan(cooldown)
	cooldown = cooldown or 5
	if tick() - lastDeepScanAny < cooldown then return false end
	lastDeepScanAny = tick()
	return true
end

local function getBossArena()
	if cachedArena and cachedArena.Parent then return cachedArena end
	cachedArena = nil
	local events = workspace:FindFirstChild("Events")
	if events then
		local arena = events:FindFirstChild("BossArena")
		if arena then cachedArena = arena return arena end
	end
	if canDeepScan(10) then cachedArena = workspace:FindFirstChild("BossArena", true) end
	return cachedArena
end

local function getRootPartBoss(inst)
	if not inst then return nil end
	if inst:IsA("BasePart") then return inst end
	if inst:IsA("Model") then return inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true) end
	return inst:FindFirstChildWhichIsA("BasePart", true)
end

local function getGuiTextsBoss(guiObj)
	local texts = {}
	if not guiObj then return texts end
	pcall(function()
		for _, d in ipairs(guiObj:GetDescendants()) do
			if d:IsA("TextLabel") and d.Text ~= "" then table.insert(texts, d.Text) end
		end
	end)
	return texts
end

local function extractNumbersBoss(text)
	local nums = {}
	if type(text) ~= "string" then return nums end
	for num, suffix in text:gmatch("([%d%.%,]+)%s*([KkMmBb]?)") do
		local clean = num:gsub("[%,]", "")
		local n = tonumber(clean)
		if n then
			local s = suffix and suffix:lower() or ""
			if s == "k" then n = n * 1000
			elseif s == "m" then n = n * 1000000
			elseif s == "b" then n = n * 1000000000 end
			table.insert(nums, n)
		end
	end
	return nums
end

local function isPlayerCharBoss(model)
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		if char and (char == model or model:IsDescendantOf(char)) then return true end
	end
	return false
end

local function resolveBossInfo(inst, source)
	local info = { name = nil, hp = nil, maxHp = nil, root = nil, alive = false }
	info.root = getRootPartBoss(inst)
	if not info.root or not info.root.Parent then return info end
	local container = inst:IsA("BasePart") and inst.Parent or inst
	local statsFolder = container and container:FindFirstChild("stats")
	local numbers = {}
	if statsFolder then
		for _, v in ipairs(statsFolder:GetChildren()) do
			if v:IsA("StringValue") and v.Value ~= "" and not info.name then info.name = v.Value
			elseif v:IsA("ValueBase") and typeof(v.Value) == "number" then table.insert(numbers, v.Value) end
		end
	end
	local healthGui = container and (container:FindFirstChild("bossHealthRuntime") or container:FindFirstChild("bossInfoRuntime"))
	local texts = getGuiTextsBoss(healthGui)
	if #texts > 0 then
		local parsed = extractNumbersBoss(table.concat(texts, "\n"))
		if #parsed >= 2 then
			local a, b = parsed[1], parsed[2]
			if b < a then a, b = b, a end
			info.hp, info.maxHp = a, b
		elseif #parsed == 1 then info.hp = parsed[1] end
		if not info.name then
			for _, t in ipairs(texts) do
				if not t:find("%d") and not t:find("时间") then info.name = t break end
			end
		end
	end
	if not info.hp and #numbers >= 2 then
		local a, b = numbers[1], numbers[2]
		if b < a then a, b = b, a end
		info.hp, info.maxHp = a, b
	elseif not info.hp and #numbers == 1 then info.hp = numbers[1] end
	if info.hp then info.alive = info.hp > 0
	elseif source == "Bosses" then info.alive = true
	elseif source == "Arena" then info.alive = #texts > 0
	else info.alive = true end
	local cn = container and container.Name or inst.Name
	if info.name and bossNameMap[info.name] then info.name = bossNameMap[info.name]
	elseif not info.name then info.name = bossNameMap[cn] or cn end
	return info
end

local function refreshGlobalBossCache()
	if not canDeepScan(5) then return end
	globalBossCache = {}
	for _, desc in ipairs(workspace:GetDescendants()) do
		if desc:IsA("Model") then
			local hum = desc:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 and not isPlayerCharBoss(desc) then
				local nl = desc.Name:lower()
				local pl = desc.Parent and desc.Parent.Name:lower() or ""
				if nl:find("boss") or nl:find("头目") or pl:find("boss") or pl:find("头目") then
					table.insert(globalBossCache, desc)
				end
			end
		end
	end
end

local function findAliveBosses()
	local bosses = {}; local seen = {}
	local function tryAdd(inst, source)
		if not inst or seen[inst] then return end
		seen[inst] = true
		local info = resolveBossInfo(inst, source)
		if not info.root or not info.alive then return end
		for _, e in ipairs(bosses) do
			if e.root and (e.root.Position - info.root.Position).Magnitude < 3 then return end
		end
		if not info.name or bossNameMap[info.name] then info.name = bossNameMap[info.name] or "BOSS" end
		table.insert(bosses, { root = info.root, name = info.name, hp = info.hp, maxHp = info.maxHp, inst = inst })
	end
	pcall(function()
		local ph = workspace:FindFirstChild("PlaceholderWorkspace")
		if ph then
			local folder = ph:FindFirstChild("Bosses")
			if folder then
				for _, child in ipairs(folder:GetChildren()) do
					if child:IsA("Model") or child:IsA("Folder") or child:IsA("BasePart") then tryAdd(child, "Bosses") end
				end
			end
		end
	end)
	local arena = getBossArena()
	if arena then
		for _, slot in ipairs(arena:GetChildren()) do
			local boss = slot:FindFirstChild("Boss")
			if boss and (boss:IsA("Model") or boss:IsA("BasePart") or boss:IsA("Folder")) then tryAdd(boss, "Arena") end
			for _, child in ipairs(slot:GetChildren()) do
				if child:IsA("Model") and child ~= boss then
					if child:FindFirstChildOfClass("Humanoid") or child:FindFirstChild("stats") then tryAdd(child, "Arena") end
				end
			end
		end
	end
	if #bosses == 0 and tick() - lastGlobalScan > 2 then lastGlobalScan = tick(); refreshGlobalBossCache() end
	if #bosses == 0 then
		for _, model in ipairs(globalBossCache) do
			if not seen[model] then
				seen[model] = true
				local hum = model:FindFirstChildOfClass("Humanoid")
				if hum and hum.Health > 0 then
					table.insert(bosses, { root = getRootPartBoss(model), name = bossNameMap[model.Name] or model.Name, hp = hum.Health, maxHp = hum.MaxHealth, inst = model })
				end
			end
		end
	end
	return bosses
end

local function getLocalCharBoss()
	local char = LP.Character
	if not char or not char.Parent then return nil end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	if not hum or not root or hum.Health <= 0 then return nil end
	return char, hum, root
end

local function getTopCFrameBoss(bossRoot, heightOffset)
	if not bossRoot then return nil end
	local bp = bossRoot.Position
	local bossBottom = bp.Y - bossRoot.Size.Y * 0.5
	local targetY = bossBottom + 70 + heightOffset
	local topPos = Vector3.new(bp.X, targetY, bp.Z)
	return CFrame.lookAt(topPos, bp)
end

local function equipPunchBoss()
	local char = LP.Character
	if not char then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	local punch = char:FindFirstChild("Punch")
	if punch and punch:IsA("Tool") then hum:EquipTool(punch) return end
	local bp = LP:FindFirstChildOfClass("Backpack")
	punch = bp and bp:FindFirstChild("Punch")
	if punch and punch:IsA("Tool") then hum:EquipTool(punch) end
end

local function doPunchBoss()
	pcall(function()
		if LP:FindFirstChild("muscleEvent") then
			LP.muscleEvent:FireServer("punch", "leftHand")
			LP.muscleEvent:FireServer("punch", "rightHand")
		end
	end)
	pcall(function()
		local char = LP.Character
		local punch = char and char:FindFirstChild("Punch")
		if punch and punch:IsA("Tool") then punch:Activate() end
	end)
end

local function attackBossEntry(entry)
	equipPunchBoss(); doPunchBoss()
	if firetouchinterest then
		local targets = {}; local inst = entry.inst
		if inst and inst:IsA("Model") then
			local head = inst:FindFirstChild("Head")
			if head and head:IsA("BasePart") then table.insert(targets, head) end
			local hb = inst:FindFirstChild("BossDamageHitbox")
			if hb and hb:IsA("BasePart") then table.insert(targets, hb) end
		elseif inst and inst:IsA("BasePart") then
			local hb = inst.Parent and inst.Parent:FindFirstChild("BossDamageHitbox")
			if hb and hb:IsA("BasePart") then table.insert(targets, hb) end
		end
		if entry.root and entry.root:IsA("BasePart") then table.insert(targets, entry.root) end
		local hands = {}; local char = LP.Character
		local lh = char:FindFirstChild("LeftHand") or char:FindFirstChild("Left Hand") or char:FindFirstChild("Left Arm")
		local rh = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Hand") or char:FindFirstChild("Right Arm")
		if lh then table.insert(hands, lh) end
		if rh then table.insert(hands, rh) end
		if #hands > 0 and #targets > 0 then
			for _, t in ipairs(targets) do
				for _, h in ipairs(hands) do pcall(function() firetouchinterest(t, h, 0) end) end
			end
			task.wait(0.01)
			for _, t in ipairs(targets) do
				for _, h in ipairs(hands) do pcall(function() firetouchinterest(t, h, 1) end) end
			end
		end
	end
end

local lockActive = false
local lockTarget = nil
local heartbeatConnBoss = nil

local function startLockHeartbeat()
	if heartbeatConnBoss then return end
	heartbeatConnBoss = run.Heartbeat:Connect(function()
		pcall(function()
			local char, hum, root = getLocalCharBoss()
			if not char then return end
			if lockActive and lockTarget then
				root.CFrame = lockTarget
				root.AssemblyLinearVelocity = Vector3.zero
				root.AssemblyAngularVelocity = Vector3.zero
			end
		end)
	end)
end

local function stopLockHeartbeat()
	if heartbeatConnBoss then heartbeatConnBoss:Disconnect(); heartbeatConnBoss = nil end
	lockActive = false
	lockTarget = nil
	pcall(function()
		local char = LP.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then hum.PlatformStand = false; hum.AutoRotate = true end
	end)
end

local autoBossKill = false
local autoBossThread = nil
local bossCurrentChar = nil

local function stopBossAutoKill()
	autoBossKill = false
	if autoBossThread then pcall(function() task.cancel(autoBossThread) end); autoBossThread = nil end
	stopLockHeartbeat()
	pcall(function()
		local char = LP.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then hum.PlatformStand = false; hum.AutoRotate = true end
	end)
end

local function startBossAutoKill()
	if autoBossKill then return end
	autoBossKill = true
	lockActive = false
	lockTarget = nil
	startLockHeartbeat()
	WindUI:Notify({ Title = "提示", Content = "自动打 boss 已开启" })
	autoBossThread = task.spawn(function()
		bossCurrentChar = nil
		local lastBossCount = 0
		local needsClaim = false
		local claimStart = 0
		while autoBossKill do
			local now = tick()
			pcall(function()
				local char, hum, root = getLocalCharBoss()
				if not char then lockActive = false; return end
				if char ~= bossCurrentChar then bossCurrentChar = char; lockActive = false; lastBossCount = 0; needsClaim = false end
				local bosses = findAliveBosses()
				local info = #bosses > 0 and bosses[1] or nil
				if info and info.root and info.root.Parent then
					if lastBossCount == 0 then needsClaim = false end
					lastBossCount = #bosses
					hum.PlatformStand = true; hum.AutoRotate = false
					root.AssemblyLinearVelocity = Vector3.zero; root.AssemblyAngularVelocity = Vector3.zero
					local ideal = getTopCFrameBoss(info.root, bossHeightOffset)
					if ideal then
						lockTarget = CFrame.lookAt(ideal.Position, info.root.Position)
						lockActive = true
						root.CFrame = lockTarget
					end
					attackBossEntry(info)
				else
					lockActive = false; lockTarget = nil
					hum.PlatformStand = false; hum.AutoRotate = true
					if lastBossCount > 0 then needsClaim = true; lastBossCount = 0; claimStart = now end
					if needsClaim then
						if now - claimStart > 15 then needsClaim = false
						else
							local safeCf = CFrame.new(-12.4676466, 32.9251251, -1246.85315, 0.188146308, 3.6376548e-08, -0.982141018, -9.79466819e-08, 1, 1.82746049e-08, 0.982141018, 9.27591586e-08, 0.188146308)
							root.CFrame = safeCf
							task.wait(0.2)
							local bc = workspace:FindFirstChild("BossChest")
							if bc then
								local cr = bc:FindFirstChild("Root")
								local pr = cr and cr:FindFirstChild("bossChestPrompt")
								if pr and pr:IsA("ProximityPrompt") then
									pcall(function() fireproximityprompt(pr) end)
									task.wait(0.5)
									if not bc.Parent or not bc:FindFirstChild("Root") then needsClaim = false end
								else task.wait(0.5) end
							else task.wait(0.5) end
						end
					end
				end
			end)
			task.wait(0.12)
		end
		lockActive = false; lockTarget = nil
		pcall(function()
			local char = LP.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum then hum.PlatformStand = false; hum.AutoRotate = true end
		end)
	end)
end

local function hpLine(hp, maxHp)
	if not hp then return "血量: 未知" end
	if not maxHp or maxHp <= 0 then return "血量: " .. math.floor(hp + 0.5) end
	return string.format("血量: %d/%d", math.floor(hp + 0.5), math.floor(maxHp + 0.5))
end

local function looksLikeTimer(t)
	if type(t) ~= "string" then return false end
	return t:find("%d+:%d%d") ~= nil or t:find("%d+%s*秒") ~= nil or t:find("%d+%s*分") ~= nil
end

local bossTimerLabel = nil
local bossTimerLastScan = 0

local function labelOk(lbl)
	return lbl and lbl.Parent and lbl:IsA("TextLabel") and looksLikeTimer(lbl.Text)
end

local function scanBossTimerLabel()
	local pg = LP:FindFirstChild("PlayerGui")
	if not pg then return nil end
	for _, d in ipairs(pg:GetDescendants()) do
		if d:IsA("TextLabel") and looksLikeTimer(d.Text) then
			local sg = d:FindFirstAncestorWhichIsA("ScreenGui")
			if not (sg and (sg.Name:lower():find("wind") or sg.Name:lower():find("29hub"))) then
				local p = d:GetFullName():lower()
				if (p:find("boss") or p:find("头目")) and not (p:find("alien") or p:find("外星")) then
					return d
				end
			end
		end
	end
	return nil
end

local function getBossTimerText()
	if not labelOk(bossTimerLabel) then
		bossTimerLabel = nil
		if tick() - bossTimerLastScan > 5 then
			bossTimerLastScan = tick()
			bossTimerLabel = scanBossTimerLabel()
		end
	end
	if bossTimerLabel then return (bossTimerLabel.Text:gsub("%s+", " ")) end
	return nil
end

local BossSection1 = BossTab:Section({ Title = "头目", Icon = "skull", Box = true, BoxBorder = true, Opened = true })
local bossStatusPara = BossSection1:Paragraph({ Title = "普通头目", Desc = "读取中..." })

BossSection1:Slider({
	Title = "攻击高度", Desc = "0~100，默认0",
	Value = { Min = 0, Max = 100, Default = 0 }, Step = 1,
	Callback = function(v) bossHeightOffset = v end,
})

BossSection1:Toggle({
	Title = "自动击杀BOSS", Type = "Toggle", Value = false,
	Callback = function(state)
		if state then startBossAutoKill()
		else stopBossAutoKill(); WindUI:Notify({ Title = "提示", Content = "BOSS自动击杀已关闭" }) end
	end,
})

local function setPara(p, title, desc)
	pcall(function() p:SetTitle(title) end)
	pcall(function() p:SetDesc(desc) end)
end

task.spawn(function()
	task.wait(2)  
	while true do
		pcall(function()
			local bosses = findAliveBosses()
			local lines = {}
			if #bosses > 0 then
				for i, b in ipairs(bosses) do
					local hp, maxHp = b.hp, b.maxHp
					local hum = b.inst and b.inst:FindFirstChildOfClass("Humanoid")
					if hum then hp, maxHp = hum.Health, hum.MaxHealth end
					table.insert(lines, string.format("[%d] %s\n%s", i, tostring(b.name), hpLine(hp, maxHp)))
				end
			else
				table.insert(lines, "当前没有头目")
			end
			local t = getBossTimerText()
			table.insert(lines, "下次刷新: " .. (t or "未检测到倒计时"))
			setPara(bossStatusPara, "普通头目 (" .. #bosses .. ")", table.concat(lines, "\n"))
		end)
		task.wait(1)
	end
end)

local OtherTab = Window:Tab({ Title = "其他", Icon = "settings" })
local OtherSection = OtherTab:Section({ Title = "其他功能", Icon = "wrench", Box = true, BoxBorder = true, Opened = true })

local spinActive = false
OtherSection:Toggle({
	Title = "自动转盘", Type = "Toggle", Value = false,
	Callback = function(v)
		spinActive = v
		if v then
			task.spawn(function()
				local ok2, r = pcall(function() return RS.rEvents.openFortuneWheelRemote end)
				local ok3, c = pcall(function() return RS.shared.catalogs.fortuneWheelChances["Fortune Wheel"] end)
				if ok2 and ok3 then
					while spinActive do
						pcall(function() r:InvokeServer("openFortuneWheel", c) end)
						task.wait(1)
					end
				end
			end)
		end
	end,
})

OtherSection:Button({
	Title = "防卡顿", Color = Color3.fromHex("#C5A15A"),
	Callback = function()
		pcall(function()
			Lighting.Brightness = 0
			Lighting.GlobalShadows = false
			for _, o in pairs(workspace:GetDescendants()) do
				if o:IsA("ParticleEmitter") or o:IsA("PointLight") or o:IsA("SpotLight") or o:IsA("Trail") then
					o:Destroy()
				end
			end
		end)
		WindUI:Notify({ Title = "防卡顿", Content = "已清理特效" })
	end,
})

LP.CharacterAdded:Connect(function()
	if not autoBossKill then
		pcall(function()
			local char = LP.Character
			if not char then return end
			local hum = char:FindFirstChildOfClass("Humanoid")
			local hrp = char:FindFirstChild("HumanoidRootPart")
			if hum then hum.PlatformStand = false end
			if hrp then
				hrp.AssemblyLinearVelocity = Vector3.zero
				hrp.AssemblyAngularVelocity = Vector3.zero
			end
		end)
	end
end)
end


local MainWrap
local MainRimGrad
local MainOrbA, MainOrbB

local function setBlurVisible(show)
    if not BlurObj then return end
    pcall(function()
        tween(BlurObj, TweenInfo.new(0.30, Enum.EasingStyle.Quint), { Size = show and blurTargetSize or 0 })
    end)
end

local keyAnimToken = 0
local mainAnimToken = 0

local islandVisToken = 0

setIslandVisible = function(visible)
    islandVisToken = islandVisToken + 1
    local myTok = islandVisToken
    local base = AdaptiveScale.Scale > 0 and math.clamp(AdaptiveScale.Scale, 0.84, 1.12) or 1
    local isToastMode = (phase == "main" and mainVisible)
    if visible then
        IslandToggleBtn.Active = not isToastMode
        IslandToggleBtn.Visible = not isToastMode
        if not IslandWrap.Visible then
            IslandWrap.Visible = true
            IslandScale.Scale = base * 0.62
            Island.BackgroundTransparency = 0.90
            IslandShadow.BackgroundTransparency = 1
            IslandStroke.Transparency = 0.95
            IslandLabel.TextTransparency = 0.92
            IslandDot.BackgroundTransparency = 0.92
            IslandLogo.ImageTransparency = 0.92
            IslandDotGlow.BackgroundTransparency = 1
            IslandDotRing.Transparency = 1
            for wb = 1, #IslandWaveBars do
                if IslandWaveBars[wb] then
                    IslandWaveBars[wb].BackgroundTransparency = 0.95
                end
            end
        end
        local bgT = isToastMode and 0.34 or 0
        local shT = isToastMode and 0.78 or 0.50
        local stT = isToastMode and 0.62 or 0.38
        local lblT = isToastMode and 0.14 or 0
        local dotT = isToastMode and 0.16 or 0
        local glowT = isToastMode and 0.80 or 0.68
        local waveT = isToastMode and 0.34 or 0.14
        tween(IslandScale, TweenInfo.new(0.40, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = isToastMode and (base * 0.94) or base })
        tween(Island, TweenInfo.new(0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { BackgroundTransparency = bgT })
        tween(IslandShadow, TweenInfo.new(0.34, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { BackgroundTransparency = shT })
        tween(IslandStroke, TweenInfo.new(0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Transparency = stT })
        tween(IslandLabel, TweenInfo.new(0.34, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { TextTransparency = lblT })
        tween(IslandDot, TweenInfo.new(0.30, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { BackgroundTransparency = dotT })
        tween(IslandLogo, TweenInfo.new(0.30, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { ImageTransparency = dotT })
        tween(IslandDotGlow, TweenInfo.new(0.36, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { BackgroundTransparency = glowT })
        tween(IslandDotRing, TweenInfo.new(0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Transparency = isToastMode and 0.72 or 0.50 })
        for wb = 1, #IslandWaveBars do
            if IslandWaveBars[wb] then
                tween(IslandWaveBars[wb], TweenInfo.new(0.34, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { BackgroundTransparency = waveT })
            end
        end
    else
        IslandToggleBtn.Active = false
        IslandToggleBtn.Visible = false
        tween(IslandScale, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = base * 0.54 })
        tween(Island, TweenInfo.new(0.24, Enum.EasingStyle.Quint, Enum.EasingDirection.In), { BackgroundTransparency = 1 })
        tween(IslandShadow, TweenInfo.new(0.24, Enum.EasingStyle.Quint, Enum.EasingDirection.In), { BackgroundTransparency = 1 })
        tween(IslandStroke, TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.In), { Transparency = 1 })
        tween(IslandLabel, TweenInfo.new(0.20, Enum.EasingStyle.Quint, Enum.EasingDirection.In), { TextTransparency = 1 })
        tween(IslandDot, TweenInfo.new(0.20, Enum.EasingStyle.Quint, Enum.EasingDirection.In), { BackgroundTransparency = 1 })
        tween(IslandLogo, TweenInfo.new(0.20, Enum.EasingStyle.Quint, Enum.EasingDirection.In), { ImageTransparency = 1 })
        tween(IslandDotGlow, TweenInfo.new(0.20, Enum.EasingStyle.Quint, Enum.EasingDirection.In), { BackgroundTransparency = 1 })
        tween(IslandDotRing, TweenInfo.new(0.20, Enum.EasingStyle.Quint, Enum.EasingDirection.In), { Transparency = 1 })
        for wb = 1, #IslandWaveBars do
            if IslandWaveBars[wb] then
                tween(IslandWaveBars[wb], TweenInfo.new(0.20, Enum.EasingStyle.Quint, Enum.EasingDirection.In), { BackgroundTransparency = 1 })
            end
        end
        task.delay(0.28, function()
            if alive and myTok == islandVisToken and phase == "main" and mainVisible then
                IslandWrap.Visible = false
            end
        end)
    end
end

local function pulseIslandScale()
    if not IslandWrap.Visible then return end
    local base = AdaptiveScale.Scale > 0 and math.clamp(AdaptiveScale.Scale, 0.84, 1.12) or 1
    tween(IslandScale, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = base * 1.07 })
    tween(IslandStroke, TweenInfo.new(0.12, Enum.EasingStyle.Quad), { Transparency = 0.04 })
    task.delay(0.12, function()
        if alive and IslandWrap.Visible then
            tween(IslandScale, TweenInfo.new(0.34, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = base })
            tween(IslandStroke, TweenInfo.new(0.28, Enum.EasingStyle.Quint), { Transparency = 0.24 })
        end
    end)
end

local function getIslandOriginOffset()
    local cam = workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
    local cx = IslandWrap.AbsolutePosition.X + IslandWrap.AbsoluteSize.X * 0.5
    local cy = IslandWrap.AbsolutePosition.Y + IslandWrap.AbsoluteSize.Y * 0.5
    if cx <= 0 and cy <= 0 then
        return 0, -(vp.Y * 0.5 - 28)
    end
    return cx - vp.X * 0.5, cy - vp.Y * 0.5
end

local function setKeyCardVisible(visible)
    if not alive or verifying or bootActive or phase ~= "key" then return end
    keyCardVisible = visible
    keyAnimToken = keyAnimToken + 1
    local myTok = keyAnimToken
    local ox, oy = getIslandOriginOffset()
    pulseIslandScale()
    if visible then
        Stage.Visible = true
        Backdrop.Visible = true
        CardWrap.Position = UDim2.new(0.5, ox, 0.5, oy)
        CardScale.Scale = 0.08
        tween(CardWrap, TweenInfo.new(0.52, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Position = UDim2.new(0.5, 0, 0.5, 24) })
        tween(Backdrop, TweenInfo.new(0.40, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { BackgroundTransparency = 0.44 })
        tween(CardScale, TweenInfo.new(0.56, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
        setBlurVisible(true)
    else
        tween(CardWrap, TweenInfo.new(0.34, Enum.EasingStyle.Quint, Enum.EasingDirection.In), { Position = UDim2.new(0.5, ox, 0.5, oy) })
        tween(Backdrop, TweenInfo.new(0.30, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { BackgroundTransparency = 1 })
        tween(CardScale, TweenInfo.new(0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.In), { Scale = 0.06 })
        setBlurVisible(false)
        task.delay(0.36, function()
            if alive and myTok == keyAnimToken and phase == "key" and not keyCardVisible then
                Stage.Visible = false
                Backdrop.Visible = false
            end
        end)
    end
end

local function setMainVisible(visible)
    if not alive or phase ~= "main" or not MainWrap then return end
    mainVisible = visible
    mainAnimToken = mainAnimToken + 1
    local myTok = mainAnimToken
    local tScale = MainScale:GetAttribute("TargetScale") or 1
    local ox, oy = getIslandOriginOffset()
    if visible then
        pulseIslandScale()
        MainWrap.Visible = true
        Backdrop.Visible = true
        MainWrap.Position = UDim2.new(0.5, ox, 0.5, oy)
        MainScale.Scale = tScale * 0.08
        tween(MainWrap, TweenInfo.new(0.50, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Position = UDim2.new(0.5, 0, 0.5, 16) })
        tween(Backdrop, TweenInfo.new(0.38, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { BackgroundTransparency = 0.50 })
        tween(MainScale, TweenInfo.new(0.54, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = tScale })
        setBlurVisible(true)
        task.delay(0.18, function()
            if alive and myTok == mainAnimToken and phase == "main" and mainVisible then
                setIslandVisible(false)
            end
        end)
    else
        setIslandVisible(true)
        tween(MainWrap, TweenInfo.new(0.34, Enum.EasingStyle.Quint, Enum.EasingDirection.In), { Position = UDim2.new(0.5, ox, 0.5, oy) })
        tween(Backdrop, TweenInfo.new(0.30, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { BackgroundTransparency = 1 })
        tween(MainScale, TweenInfo.new(0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.In), { Scale = tScale * 0.05 })
        setBlurVisible(false)
        task.delay(0.36, function()
            if alive and myTok == mainAnimToken and phase == "main" and not mainVisible and MainWrap then
                MainWrap.Visible = false
                Backdrop.Visible = false
            end
        end)
    end
end

local function openMainUI()
    phase = "main"
    bootActive = false
    verifying = false
    mainVisible = true

    tween(CardScale, TweenInfo.new(0.28, Enum.EasingStyle.Quint), { Scale = 0.88 })
    task.delay(0.26, function()
        Stage.Visible = false
    end)

    MainWrap = make("Frame", {
        Name = "MainWrap",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0.5, 16),
        Size = UDim2.fromOffset(560, 380),
        BackgroundTransparency = 1,
        ZIndex = 6,
    }, Gui)

    MainScale = make("UIScale", { Scale = 0.86 }, MainWrap)
    local cam = workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
    local targetS = math.clamp(math.min((vp.X - 36) / 560, (vp.Y - 96) / 380, 1.06) * userScaleMult, 0.55, 1.18)
    MainScale:SetAttribute("TargetScale", targetS)

    for i = 1, 3 do
        local pad = i * 8
        local sh = make("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0.5, 0, 0.5, i * 4),
            Size = UDim2.new(1, pad, 1, pad),
            BackgroundColor3 = Color3.fromRGB(0, 0, 0),
            BackgroundTransparency = 0.72 + (i * 0.06),
            BorderSizePixel = 0,
            ZIndex = 5,
        }, MainWrap)
        addCorner(sh, 26 + i * 3)
    end

    local MainCard = make("Frame", {
        Name = "MainCard",
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = COLORS.GlassDark,
        BackgroundTransparency = 0.12,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        ZIndex = 7,
    }, MainWrap)
    addCorner(MainCard, 26)

    if BG_IMG ~= "" then
        local bgImg = make("ImageLabel", {
            Name = "MainBgImage",
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            Image = BG_IMG,
            ImageTransparency = 0.50,
            ScaleType = Enum.ScaleType.Crop,
            ZIndex = 7,
        }, MainCard)
        addCorner(bgImg, 26)
        local bgTint = make("Frame", {
            Name = "MainBgFrost",
            Size = UDim2.fromScale(1, 1),
            BackgroundColor3 = Color3.fromRGB(7, 8, 11),
            BackgroundTransparency = 0.34,
            BorderSizePixel = 0,
            ZIndex = 7,
        }, MainCard)
        addCorner(bgTint, 26)
        addGradient(
            bgTint,
            ColorSequence.new({
                ColorSequenceKeypoint.new(0, Color3.fromRGB(0, 0, 0)),
                ColorSequenceKeypoint.new(0.55, Color3.fromRGB(10, 10, 14)),
                ColorSequenceKeypoint.new(1, Color3.fromRGB(0, 0, 0)),
            }),
            135,
            NumberSequence.new({
                NumberSequenceKeypoint.new(0, 0.26),
                NumberSequenceKeypoint.new(0.5, 0.56),
                NumberSequenceKeypoint.new(1, 0.22),
            })
        )
    end

    MainOrbA = createGlowOrb(MainCard, 260, Color3.fromRGB(255, 255, 255), Color3.fromRGB(170, 176, 190), UDim2.new(0.18, 0, 0.22, 0), 0.89, 7)
    MainOrbB = createGlowOrb(MainCard, 240, Color3.fromRGB(200, 206, 220), Color3.fromRGB(124, 130, 144), UDim2.new(0.84, 0, 0.78, 0), 0.90, 7)

    addGradient(
        MainCard,
        ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
            ColorSequenceKeypoint.new(0.4, Color3.fromRGB(215, 218, 225)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 154, 162)),
        }),
        130,
        NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.89),
            NumberSequenceKeypoint.new(0.42, 0.94),
            NumberSequenceKeypoint.new(1, 0.97),
        })
    )

    local MainRim = addStroke(MainCard, Color3.fromRGB(255, 255, 255), 1.3, 0.28)
    MainRimGrad = addGradient(
        MainRim,
        ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
            ColorSequenceKeypoint.new(0.28, Color3.fromRGB(185, 190, 200)),
            ColorSequenceKeypoint.new(0.55, Color3.fromRGB(255, 255, 255)),
            ColorSequenceKeypoint.new(0.82, Color3.fromRGB(150, 155, 165)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(240, 242, 248)),
        }),
        30,
        NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.14),
            NumberSequenceKeypoint.new(0.35, 0.64),
            NumberSequenceKeypoint.new(0.68, 0.26),
            NumberSequenceKeypoint.new(1, 0.20),
        })
    )

    local MainTopGloss = make("Frame", {
        AnchorPoint = Vector2.new(0.5, 0),
        Position = UDim2.new(0.5, 0, 0, 1),
        Size = UDim2.new(0.76, 0, 0, 1),
        BackgroundColor3 = Color3.fromRGB(255, 255, 255),
        BackgroundTransparency = 0.44,
        BorderSizePixel = 0,
        ZIndex = 10,
    }, MainCard)
    addGradient(
        MainTopGloss,
        ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 255, 255)),
        0,
        NumberSequence.new({
            NumberSequenceKeypoint.new(0, 1),
            NumberSequenceKeypoint.new(0.5, 0),
            NumberSequenceKeypoint.new(1, 1),
        })
    )

    local TopBar = make("Frame", {
        Name = "TopBar",
        Size = UDim2.new(1, 0, 0, 52),
        BackgroundColor3 = Color3.fromRGB(255, 255, 255),
        BackgroundTransparency = 0.94,
        BorderSizePixel = 0,
        ZIndex = 12,
    }, MainCard)

    make("Frame", {
        AnchorPoint = Vector2.new(0.5, 1),
        Position = UDim2.fromScale(0.5, 1),
        Size = UDim2.new(1, -24, 0, 1),
        BackgroundColor3 = Color3.fromRGB(255, 255, 255),
        BackgroundTransparency = 0.88,
        BorderSizePixel = 0,
        ZIndex = 13,
    }, TopBar)

    local BrandIcon = make("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 16, 0.5, 0),
        Size = UDim2.fromOffset(30, 30),
        BackgroundColor3 = Color3.fromRGB(255, 255, 255),
        BackgroundTransparency = 0.84,
        BorderSizePixel = 0,
        ZIndex = 13,
    }, TopBar)
    addCorner(BrandIcon, 10)
    addStroke(BrandIcon, Color3.fromRGB(255, 255, 255), 1, 0.55)
    if LOGO_IMG ~= "" then
        local topLogoImg = make("ImageLabel", {
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            Image = LOGO_IMG,
            ScaleType = Enum.ScaleType.Crop,
            ZIndex = 14,
        }, BrandIcon)
        addCorner(topLogoImg, 10)
    else
        make("TextLabel", {
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            Text = "29",
            Font = Enum.Font.SourceSansBold,
            TextSize = 15,
            TextColor3 = COLORS.TextPrimary,
            ZIndex = 14,
        }, BrandIcon)
    end

    make("TextLabel", {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 54, 0.5, 0),
        Size = UDim2.fromOffset(180, 20),
        BackgroundTransparency = 1,
        Text = CONFIG.Title,
        Font = Enum.Font.SourceSansBold,
        TextSize = 16,
        TextColor3 = COLORS.TextPrimary,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 13,
    }, TopBar)

    local MinBtn = make("TextButton", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -50, 0.5, 0),
        Size = UDim2.fromOffset(28, 28),
        BackgroundColor3 = Color3.fromRGB(255, 255, 255),
        BackgroundTransparency = 0.88,
        BorderSizePixel = 0,
        Text = "−",
        Font = Enum.Font.SourceSansSemibold,
        TextSize = 17,
        TextColor3 = COLORS.TextSecondary,
        AutoButtonColor = false,
        ZIndex = 15,
    }, TopBar)
    addCorner(MinBtn, 14)
    addStroke(MinBtn, Color3.fromRGB(255, 255, 255), 1, 0.74)

    local ExitBtn = make("TextButton", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -16, 0.5, 0),
        Size = UDim2.fromOffset(28, 28),
        BackgroundColor3 = Color3.fromRGB(255, 255, 255),
        BackgroundTransparency = 0.88,
        BorderSizePixel = 0,
        Text = "×",
        Font = Enum.Font.SourceSansSemibold,
        TextSize = 18,
        TextColor3 = COLORS.TextSecondary,
        AutoButtonColor = false,
        ZIndex = 15,
    }, TopBar)
    addCorner(ExitBtn, 14)
    addStroke(ExitBtn, Color3.fromRGB(255, 255, 255), 1, 0.74)
    addPressFeedback(MinBtn, MinBtn:FindFirstChildOfClass("UIStroke"), 0.88, 0.72, 0.88)
    addPressFeedback(ExitBtn, ExitBtn:FindFirstChildOfClass("UIStroke"), 0.88, 0.70, 0.88)

    bind(MinBtn.MouseButton1Click, function()
        setMainVisible(false)
        setIsland("已收起 · 点击灵动岛展开", COLORS.Silver, 2.2)
    end)
    bind(ExitBtn.MouseButton1Click, function()
        destroyAll()
    end)

    local dragStart, startPos
    bind(TopBar.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            draggingMain = true
            dragStart = input.Position
            startPos = MainWrap.Position
            setIsland("正在拖动界面…", COLORS.Silver, nil)
        end
    end)
    bind(UserInputService.InputChanged, function(input)
        if draggingMain and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            local sc = MainScale.Scale > 0 and MainScale.Scale or 1
            MainWrap.Position = UDim2.new(
                startPos.X.Scale,
                startPos.X.Offset + delta.X / sc,
                startPos.Y.Scale,
                startPos.Y.Offset + delta.Y / sc
            )
        end
    end)
    bind(UserInputService.InputEnded, function(input)
        if draggingMain and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
            draggingMain = false
            setIsland(ISLAND_MAIN_TEXT, COLORS.Success, 0.6)
        end
    end)

    local Sidebar = make("ScrollingFrame", {
        Name = "Sidebar",
        Position = UDim2.new(0, 14, 0, 66),
        Size = UDim2.new(0, 136, 1, -80),
        BackgroundColor3 = COLORS.GlassPanel,
        BackgroundTransparency = 0.56,
        BorderSizePixel = 0,
        ScrollBarThickness = 2,
        ScrollBarImageColor3 = Color3.fromRGB(220, 224, 232),
        ScrollBarImageTransparency = 0.65,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ZIndex = 11,
    }, MainCard)
    addCorner(Sidebar, 18)
    addStroke(Sidebar, Color3.fromRGB(255, 255, 255), 1, 0.80)

    local SideLayout = make("UIListLayout", {
        Padding = UDim.new(0, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
        HorizontalAlignment = Enum.HorizontalAlignment.Center,
    }, Sidebar)
    make("UIPadding", {
        PaddingTop = UDim.new(0, 10),
        PaddingBottom = UDim.new(0, 10),
        PaddingLeft = UDim.new(0, 8),
        PaddingRight = UDim.new(0, 8),
    }, Sidebar)

    local PageArea = make("Frame", {
        Name = "PageArea",
        Position = UDim2.new(0, 162, 0, 66),
        Size = UDim2.new(1, -176, 1, -80),
        BackgroundColor3 = COLORS.GlassPanel,
        BackgroundTransparency = 0.64,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        ZIndex = 11,
    }, MainCard)
    addCorner(PageArea, 18)
    addStroke(PageArea, Color3.fromRGB(255, 255, 255), 1, 0.82)

    local tabs = {}
    local activeTab

    local function selectTab(tab)
        if activeTab == tab then return end
        activeTab = tab
        for _, t in ipairs(tabs) do
            local isSel = (t == tab)
            if isSel then
                t.Page.Visible = true
                t.Page.Position = UDim2.new(0, 0, 0, 10)
                tween(t.Page, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
                    Position = UDim2.new(0, 0, 0, 0),
                })
            else
                t.Page.Visible = false
            end
            tween(t.Btn, TweenInfo.new(0.22, Enum.EasingStyle.Quint), {
                BackgroundTransparency = isSel and 0.80 or 1,
                TextColor3 = isSel and COLORS.TextPrimary or COLORS.TextSecondary,
            })
            tween(t.Stroke, TweenInfo.new(0.22, Enum.EasingStyle.Quint), {
                Transparency = isSel and 0.42 or 1,
            })
        end
    end

    local function createTab(title, order)
        local btn = make("TextButton", {
            Size = UDim2.new(1, 0, 0, 38),
            BackgroundColor3 = Color3.fromRGB(255, 255, 255),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Text = title,
            Font = Enum.Font.SourceSansSemibold,
            TextSize = 15,
            TextColor3 = COLORS.TextSecondary,
            TextXAlignment = Enum.TextXAlignment.Left,
            AutoButtonColor = false,
            LayoutOrder = order,
            ZIndex = 12,
        }, Sidebar)
        addCorner(btn, 12)
        local st = addStroke(btn, Color3.fromRGB(255, 255, 255), 1, 1)
        make("UIPadding", { PaddingLeft = UDim.new(0, 36), PaddingRight = UDim.new(0, 8) }, btn)
        if LOGO_IMG ~= "" then
            local tabIcon = make("ImageLabel", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, -26, 0.5, 0),
                Size = UDim2.fromOffset(18, 18),
                BackgroundTransparency = 1,
                Image = LOGO_IMG,
                ScaleType = Enum.ScaleType.Crop,
                ZIndex = 13,
            }, btn)
            addCorner(tabIcon, 9)
        end

        local page = make("ScrollingFrame", {
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            ScrollBarThickness = 2,
            ScrollBarImageColor3 = Color3.fromRGB(220, 224, 232),
            ScrollBarImageTransparency = 0.55,
            CanvasSize = UDim2.new(0, 0, 0, 0),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            Visible = false,
            ZIndex = 12,
        }, PageArea)
        make("UIPadding", {
            PaddingTop = UDim.new(0, 12),
            PaddingBottom = UDim.new(0, 12),
            PaddingLeft = UDim.new(0, 12),
            PaddingRight = UDim.new(0, 12),
        }, page)
        make("UIListLayout", {
            Padding = UDim.new(0, 8),
            SortOrder = Enum.SortOrder.LayoutOrder,
        }, page)

        local t = { Btn = btn, Stroke = st, Page = page }
        table.insert(tabs, t)
        local btnScale = make("UIScale", { Scale = 1 }, btn)
        bind(btn.InputBegan, function(inp)
            if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
                tween(btnScale, TweenInfo.new(0.08, Enum.EasingStyle.Quad), { Scale = 0.94 })
            end
        end)
        bind(btn.InputEnded, function(inp)
            if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
                tween(btnScale, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
            end
        end)
        bind(btn.MouseButton1Click, function()
            triggerFlash(btn)
            selectTab(t)
        end)
        return page, t
    end

    local function addCard(page, title, desc, order)
        local card = make("Frame", {
            Size = UDim2.new(1, 0, 0, desc and 58 or 42),
            BackgroundColor3 = Color3.fromRGB(255, 255, 255),
            BackgroundTransparency = 0.92,
            BorderSizePixel = 0,
            LayoutOrder = order,
            ZIndex = 13,
        }, page)
        addCorner(card, 14)
        addStroke(card, Color3.fromRGB(255, 255, 255), 1, 0.82)
        make("TextLabel", {
            Position = UDim2.new(0, 14, 0, desc and 10 or 0),
            Size = UDim2.new(1, -28, 0, desc and 20 or 42),
            BackgroundTransparency = 1,
            Text = title,
            Font = Enum.Font.SourceSansSemibold,
            TextSize = 15,
            TextColor3 = COLORS.TextPrimary,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 14,
        }, card)
        if desc then
            make("TextLabel", {
                Position = UDim2.new(0, 14, 0, 30),
                Size = UDim2.new(1, -28, 0, 18),
                BackgroundTransparency = 1,
                Text = desc,
                Font = Enum.Font.SourceSans,
                TextSize = 13,
                TextColor3 = COLORS.TextSecondary,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 14,
            }, card)
        end
        return card
    end

    local function addButton(page, title, desc, order, onClick)
        local btn = make("TextButton", {
            Size = UDim2.new(1, 0, 0, desc and 56 or 40),
            BackgroundColor3 = Color3.fromRGB(255, 255, 255),
            BackgroundTransparency = 0.89,
            BorderSizePixel = 0,
            Text = "",
            AutoButtonColor = false,
            LayoutOrder = order,
            ZIndex = 13,
        }, page)
        addCorner(btn, 14)
        local bStroke = addStroke(btn, Color3.fromRGB(255, 255, 255), 1, 0.78)
        make("TextLabel", {
            Position = UDim2.new(0, 14, 0, desc and 9 or 0),
            Size = UDim2.new(1, -28, 0, desc and 20 or 40),
            BackgroundTransparency = 1,
            Text = title,
            Font = Enum.Font.SourceSansSemibold,
            TextSize = 15,
            TextColor3 = COLORS.TextPrimary,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 14,
        }, btn)
        if desc then
            make("TextLabel", {
                Position = UDim2.new(0, 14, 0, 29),
                Size = UDim2.new(1, -28, 0, 18),
                BackgroundTransparency = 1,
                Text = desc,
                Font = Enum.Font.SourceSans,
                TextSize = 13,
                TextColor3 = COLORS.TextMuted,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 14,
            }, btn)
        end
        addPressFeedback(btn, bStroke, 0.89, 0.78, 0.96)
        bind(btn.MouseButton1Click, function()
            if onClick then onClick() end
        end)
        return btn
    end

    local function addToggle(page, title, desc, defaultVal, order, onChange)
        local state = defaultVal == true
        local row = make("Frame", {
            Size = UDim2.new(1, 0, 0, desc and 56 or 44),
            BackgroundColor3 = Color3.fromRGB(255, 255, 255),
            BackgroundTransparency = 0.92,
            BorderSizePixel = 0,
            LayoutOrder = order,
            ZIndex = 13,
        }, page)
        addCorner(row, 14)
        addStroke(row, Color3.fromRGB(255, 255, 255), 1, 0.82)
        make("TextLabel", {
            Position = UDim2.new(0, 14, 0, desc and 9 or 0),
            Size = UDim2.new(1, -76, 0, desc and 20 or 44),
            BackgroundTransparency = 1,
            Text = title,
            Font = Enum.Font.SourceSansSemibold,
            TextSize = 15,
            TextColor3 = COLORS.TextPrimary,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 14,
        }, row)
        if desc then
            make("TextLabel", {
                Position = UDim2.new(0, 14, 0, 29),
                Size = UDim2.new(1, -76, 0, 18),
                BackgroundTransparency = 1,
                Text = desc,
                Font = Enum.Font.SourceSans,
                TextSize = 13,
                TextColor3 = COLORS.TextMuted,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 14,
            }, row)
        end
        local track = make("TextButton", {
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -12, 0.5, 0),
            Size = UDim2.fromOffset(44, 24),
            BackgroundColor3 = Color3.fromRGB(255, 255, 255),
            BackgroundTransparency = state and 0.22 or 0.84,
            BorderSizePixel = 0,
            Text = "",
            AutoButtonColor = false,
            ZIndex = 14,
        }, row)
        addCorner(track, 12)
        local trackStroke = addStroke(track, Color3.fromRGB(255, 255, 255), 1.1, state and 0.22 or 0.62)
        local thumb = make("Frame", {
            AnchorPoint = Vector2.new(0, 0.5),
            Position = state and UDim2.new(0, 22, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
            Size = UDim2.fromOffset(18, 18),
            BackgroundColor3 = Color3.fromRGB(255, 255, 255),
            BorderSizePixel = 0,
            ZIndex = 15,
        }, track)
        addCorner(thumb, 9)
        local rowStroke = row:FindFirstChildOfClass("UIStroke")
        local hitBtn = make("TextButton", {
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            Text = "",
            AutoButtonColor = false,
            ZIndex = 16,
        }, row)
        local function flip()
            state = not state
            tween(track, TweenInfo.new(0.22, Enum.EasingStyle.Quint), { BackgroundTransparency = state and 0.14 or 0.86 })
            tween(trackStroke, TweenInfo.new(0.22, Enum.EasingStyle.Quint), { Transparency = state and 0.16 or 0.62 })
            if rowStroke then
                tween(rowStroke, TweenInfo.new(0.22, Enum.EasingStyle.Quint), { Transparency = state and 0.56 or 0.82 })
            end
            tween(row, TweenInfo.new(0.22, Enum.EasingStyle.Quint), { BackgroundTransparency = state and 0.87 or 0.92 })
            animateLiquidThumb(thumb, state)
            if onChange then onChange(state) end
        end
        addPressFeedback(hitBtn, rowStroke, state and 0.87 or 0.92, 0.84, 0.975, row)
        bind(hitBtn.MouseButton1Click, flip)
        return row
    end

    local function addSlider(page, title, minVal, maxVal, defaultVal, order, onChange)
        local cur = defaultVal
        local box = make("Frame", {
            Size = UDim2.new(1, 0, 0, 58),
            BackgroundColor3 = Color3.fromRGB(255, 255, 255),
            BackgroundTransparency = 0.92,
            BorderSizePixel = 0,
            LayoutOrder = order,
            ZIndex = 13,
        }, page)
        addCorner(box, 14)
        addStroke(box, Color3.fromRGB(255, 255, 255), 1, 0.82)
        make("TextLabel", {
            Position = UDim2.new(0, 14, 0, 9),
            Size = UDim2.new(0.7, 0, 0, 18),
            BackgroundTransparency = 1,
            Text = title,
            Font = Enum.Font.SourceSansSemibold,
            TextSize = 15,
            TextColor3 = COLORS.TextPrimary,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 14,
        }, box)
        local valLbl = make("TextLabel", {
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, -14, 0, 9),
            Size = UDim2.fromOffset(60, 18),
            BackgroundTransparency = 1,
            Text = tostring(cur),
            Font = Enum.Font.SourceSansBold,
            TextSize = 14,
            TextColor3 = COLORS.TextSecondary,
            TextXAlignment = Enum.TextXAlignment.Right,
            ZIndex = 14,
        }, box)
        local bar = make("TextButton", {
            AnchorPoint = Vector2.new(0.5, 0),
            Position = UDim2.new(0.5, 0, 0, 38),
            Size = UDim2.new(1, -28, 0, 6),
            BackgroundColor3 = Color3.fromRGB(255, 255, 255),
            BackgroundTransparency = 0.84,
            BorderSizePixel = 0,
            Text = "",
            AutoButtonColor = false,
            ZIndex = 14,
        }, box)
        addCorner(bar, 3)
        local ratio = math.clamp((cur - minVal) / (maxVal - minVal), 0, 1)
        local fill = make("Frame", {
            Size = UDim2.new(ratio, 0, 1, 0),
            BackgroundColor3 = Color3.fromRGB(255, 255, 255),
            BorderSizePixel = 0,
            ZIndex = 15,
        }, bar)
        addCorner(fill, 3)
        local sliding = false
        local function applyX(x)
            local rel = math.clamp((x - bar.AbsolutePosition.X) / math.max(1, bar.AbsoluteSize.X), 0, 1)
            local v = math.floor((minVal + (maxVal - minVal) * rel) * 100 + 0.5) / 100
            if maxVal - minVal >= 10 then
                v = math.floor(v + 0.5)
            end
            cur = v
            valLbl.Text = tostring(cur)
            fill.Size = UDim2.new(rel, 0, 1, 0)
            if onChange then onChange(cur) end
        end
        bind(bar.InputBegan, function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                sliding = true
                applyX(input.Position.X)
            end
        end)
        bind(UserInputService.InputChanged, function(input)
            if sliding and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
                applyX(input.Position.X)
            end
        end)
        bind(UserInputService.InputEnded, function(input)
            if sliding and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
                sliding = false
                setIsland(tostring(title) .. "：" .. tostring(cur), COLORS.Silver, 1.5)
            end
        end)
        return box
    end


    local adapterTabOrder = 0

    local function makeContainerApi(page)
        local itemOrder = 0
        local function nextOrder()
            itemOrder = itemOrder + 1
            return itemOrder
        end

        local api = {}

        function api:Section(opts)
            opts = opts or {}
            local secLbl = make("TextLabel", {
                Size = UDim2.new(1, 0, 0, 22),
                BackgroundTransparency = 1,
                Text = tostring(opts.Title or ""),
                Font = Enum.Font.SourceSansBold,
                TextSize = 13,
                TextColor3 = COLORS.Titanium,
                TextXAlignment = Enum.TextXAlignment.Left,
                LayoutOrder = nextOrder(),
                ZIndex = 13,
            }, page)
            make("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingTop = UDim.new(0, 4) }, secLbl)
            return api
        end

        function api:Paragraph(opts)
            opts = opts or {}
            local card = make("Frame", {
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundColor3 = Color3.fromRGB(255, 255, 255),
                BackgroundTransparency = 0.92,
                BorderSizePixel = 0,
                LayoutOrder = nextOrder(),
                ZIndex = 13,
            }, page)
            addCorner(card, 14)
            addStroke(card, Color3.fromRGB(255, 255, 255), 1, 0.82)
            make("UIListLayout", {
                Padding = UDim.new(0, 3),
                SortOrder = Enum.SortOrder.LayoutOrder,
            }, card)
            make("UIPadding", {
                PaddingTop = UDim.new(0, 10),
                PaddingBottom = UDim.new(0, 10),
                PaddingLeft = UDim.new(0, 14),
                PaddingRight = UDim.new(0, 14),
            }, card)
            local tLbl = make("TextLabel", {
                Size = UDim2.new(1, 0, 0, 18),
                BackgroundTransparency = 1,
                Text = tostring(opts.Title or ""),
                Font = Enum.Font.SourceSansSemibold,
                TextSize = 15,
                TextColor3 = COLORS.TextPrimary,
                TextXAlignment = Enum.TextXAlignment.Left,
                LayoutOrder = 1,
                ZIndex = 14,
            }, card)
            local dLbl = make("TextLabel", {
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundTransparency = 1,
                Text = tostring(opts.Desc or ""),
                Font = Enum.Font.SourceSans,
                TextSize = 13,
                TextColor3 = COLORS.TextSecondary,
                TextWrapped = true,
                TextXAlignment = Enum.TextXAlignment.Left,
                LayoutOrder = 2,
                ZIndex = 14,
            }, card)
            local paraObj = {}
            function paraObj:SetTitle(v)
                if tLbl and tLbl.Parent then tLbl.Text = tostring(v or "") end
            end
            function paraObj:SetDesc(v)
                if dLbl and dLbl.Parent then dLbl.Text = tostring(v or "") end
            end
            return paraObj
        end

        function api:Button(opts)
            opts = opts or {}
            local btn = addButton(page, tostring(opts.Title or "按钮"), opts.Desc, nextOrder(), function()
                if type(opts.Callback) == "function" then
                    pcall(opts.Callback)
                end
            end)
            return btn
        end

        function api:Toggle(opts)
            opts = opts or {}
            local state = (opts.Value == true) or (opts.Default == true)
            local desc = opts.Desc
            local row = make("Frame", {
                Size = UDim2.new(1, 0, 0, desc and 56 or 44),
                BackgroundColor3 = Color3.fromRGB(255, 255, 255),
                BackgroundTransparency = 0.92,
                BorderSizePixel = 0,
                LayoutOrder = nextOrder(),
                ZIndex = 13,
            }, page)
            addCorner(row, 14)
            addStroke(row, Color3.fromRGB(255, 255, 255), 1, 0.82)
            make("TextLabel", {
                Position = UDim2.new(0, 14, 0, desc and 9 or 0),
                Size = UDim2.new(1, -76, 0, desc and 20 or 44),
                BackgroundTransparency = 1,
                Text = tostring(opts.Title or ""),
                Font = Enum.Font.SourceSansSemibold,
                TextSize = 15,
                TextColor3 = COLORS.TextPrimary,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
                ZIndex = 14,
            }, row)
            if desc then
                make("TextLabel", {
                    Position = UDim2.new(0, 14, 0, 29),
                    Size = UDim2.new(1, -76, 0, 18),
                    BackgroundTransparency = 1,
                    Text = tostring(desc),
                    Font = Enum.Font.SourceSans,
                    TextSize = 13,
                    TextColor3 = COLORS.TextMuted,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    ZIndex = 14,
                }, row)
            end
            local track = make("TextButton", {
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -12, 0.5, 0),
                Size = UDim2.fromOffset(44, 24),
                BackgroundColor3 = Color3.fromRGB(255, 255, 255),
                BackgroundTransparency = state and 0.22 or 0.84,
                BorderSizePixel = 0,
                Text = "",
                AutoButtonColor = false,
                ZIndex = 14,
            }, row)
            addCorner(track, 12)
            addStroke(track, Color3.fromRGB(255, 255, 255), 1, 0.58)
            local thumb = make("Frame", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = state and UDim2.new(0, 22, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
                Size = UDim2.fromOffset(18, 18),
                BackgroundColor3 = Color3.fromRGB(255, 255, 255),
                BorderSizePixel = 0,
                ZIndex = 15,
            }, track)
            addCorner(thumb, 9)
            local function applyVisual(v)
                state = v == true
                tween(track, TweenInfo.new(0.22, Enum.EasingStyle.Quint), { BackgroundTransparency = state and 0.22 or 0.84 })
                tween(thumb, TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
                    Position = state and UDim2.new(0, 22, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
                })
            end
            bind(track.MouseButton1Click, function()
                applyVisual(not state)
                if type(opts.Callback) == "function" then
                    pcall(opts.Callback, state)
                end
            end)
            local tObj = {}
            function tObj:Set(v)
                applyVisual(v)
            end
            function tObj:SetValue(v)
                applyVisual(v)
            end
            return tObj
        end

        function api:Slider(opts)
            opts = opts or {}
            local valTbl = opts.Value or {}
            local minV = tonumber(valTbl.Min or opts.Min) or 0
            local maxV = tonumber(valTbl.Max or opts.Max) or 100
            local defV = tonumber(valTbl.Default or opts.Default) or minV
            addSlider(page, tostring(opts.Title or ""), minV, maxV, defV, nextOrder(), function(v)
                if type(opts.Callback) == "function" then
                    pcall(opts.Callback, v)
                end
            end)
            return {}
        end

        function api:Input(opts)
            opts = opts or {}
            local desc = opts.Desc
            local box = make("Frame", {
                Size = UDim2.new(1, 0, 0, desc and 78 or 66),
                BackgroundColor3 = Color3.fromRGB(255, 255, 255),
                BackgroundTransparency = 0.92,
                BorderSizePixel = 0,
                LayoutOrder = nextOrder(),
                ZIndex = 13,
            }, page)
            addCorner(box, 14)
            addStroke(box, Color3.fromRGB(255, 255, 255), 1, 0.82)
            make("TextLabel", {
                Position = UDim2.new(0, 14, 0, 8),
                Size = UDim2.new(1, -28, 0, 18),
                BackgroundTransparency = 1,
                Text = tostring(opts.Title or ""),
                Font = Enum.Font.SourceSansSemibold,
                TextSize = 15,
                TextColor3 = COLORS.TextPrimary,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 14,
            }, box)
            local inputY = 30
            if desc then
                make("TextLabel", {
                    Position = UDim2.new(0, 14, 0, 26),
                    Size = UDim2.new(1, -28, 0, 14),
                    BackgroundTransparency = 1,
                    Text = tostring(desc),
                    Font = Enum.Font.SourceSans,
                    TextSize = 12,
                    TextColor3 = COLORS.TextMuted,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    ZIndex = 14,
                }, box)
                inputY = 42
            end
            local tb = make("TextBox", {
                Position = UDim2.new(0, 12, 0, inputY),
                Size = UDim2.new(1, -24, 0, 28),
                BackgroundColor3 = COLORS.InputFill,
                BackgroundTransparency = 0.35,
                BorderSizePixel = 0,
                ClearTextOnFocus = false,
                Text = tostring(opts.Value or ""),
                PlaceholderText = tostring(opts.Placeholder or "输入内容…"),
                PlaceholderColor3 = COLORS.TextMuted,
                TextColor3 = COLORS.TextPrimary,
                Font = Enum.Font.SourceSans,
                TextSize = 14,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 14,
            }, box)
            addCorner(tb, 9)
            addStroke(tb, Color3.fromRGB(255, 255, 255), 1, 0.78)
            make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, tb)
            bind(tb.FocusLost, function()
                if type(opts.Callback) == "function" then
                    pcall(opts.Callback, tb.Text)
                end
            end)
            return tb
        end

        function api:Dropdown(opts)
            opts = opts or {}
            local titleTxt = tostring(opts.Title or "选择")
            local values = type(opts.Values) == "table" and opts.Values or {}
            local selected = opts.Value or values[1] or ""
            local expanded = false

            local wrap = make("Frame", {
                Size = UDim2.new(1, 0, 0, 44),
                BackgroundColor3 = Color3.fromRGB(255, 255, 255),
                BackgroundTransparency = 0.92,
                BorderSizePixel = 0,
                ClipsDescendants = true,
                LayoutOrder = nextOrder(),
                ZIndex = 13,
            }, page)
            addCorner(wrap, 14)
            addStroke(wrap, Color3.fromRGB(255, 255, 255), 1, 0.82)
            make("UIListLayout", {
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, 0),
            }, wrap)

            local header = make("TextButton", {
                Size = UDim2.new(1, 0, 0, 44),
                BackgroundTransparency = 1,
                Text = "",
                AutoButtonColor = false,
                LayoutOrder = 1,
                ZIndex = 14,
            }, wrap)
            make("TextLabel", {
                Position = UDim2.new(0, 14, 0, 0),
                Size = UDim2.new(0.45, -14, 1, 0),
                BackgroundTransparency = 1,
                Text = titleTxt,
                Font = Enum.Font.SourceSansSemibold,
                TextSize = 15,
                TextColor3 = COLORS.TextPrimary,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
                ZIndex = 15,
            }, header)
            local selLbl = make("TextLabel", {
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -28, 0.5, 0),
                Size = UDim2.new(0.55, -24, 1, 0),
                BackgroundTransparency = 1,
                Text = tostring(selected ~= "" and selected or "点击选择"),
                Font = Enum.Font.SourceSans,
                TextSize = 13,
                TextColor3 = COLORS.TextSecondary,
                TextXAlignment = Enum.TextXAlignment.Right,
                TextTruncate = Enum.TextTruncate.AtEnd,
                ZIndex = 15,
            }, header)
            local arrow = make("Frame", {
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -12, 0.5, 0),
                Size = UDim2.fromOffset(12, 12),
                BackgroundTransparency = 1,
                ZIndex = 15,
            }, header)
            local chevL = make("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.new(0.5, -2, 0.5, 0),
                Size = UDim2.fromOffset(6, 1.8),
                Rotation = 45,
                BackgroundColor3 = COLORS.TextSecondary,
                BorderSizePixel = 0,
                ZIndex = 15,
            }, arrow)
            addCorner(chevL, 1)
            local chevR = make("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.new(0.5, 2, 0.5, 0),
                Size = UDim2.fromOffset(6, 1.8),
                Rotation = -45,
                BackgroundColor3 = COLORS.TextSecondary,
                BorderSizePixel = 0,
                ZIndex = 15,
            }, arrow)
            addCorner(chevR, 1)

            local listFrame = make("Frame", {
                Size = UDim2.new(1, 0, 0, 0),
                BackgroundTransparency = 1,
                Visible = false,
                LayoutOrder = 2,
                ZIndex = 14,
            }, wrap)
            make("UIListLayout", {
                Padding = UDim.new(0, 5),
                SortOrder = Enum.SortOrder.LayoutOrder,
            }, listFrame)
            make("UIPadding", {
                PaddingTop = UDim.new(0, 2),
                PaddingBottom = UDim.new(0, 10),
                PaddingLeft = UDim.new(0, 10),
                PaddingRight = UDim.new(0, 10),
            }, listFrame)

            local function calcListHeight()
                local cnt = #values
                if cnt <= 0 then return 0 end
                return (cnt * 32) + ((cnt - 1) * 5) + 12
            end

            local function setExpanded(open)
                expanded = open
                local lh = calcListHeight()
                local targetH = open and (44 + lh) or 44
                if open then
                    listFrame.Size = UDim2.new(1, 0, 0, lh)
                    listFrame.Visible = true
                end
                tween(wrap, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
                    Size = UDim2.new(1, 0, 0, targetH),
                })
                tween(arrow, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
                    Rotation = open and 180 or 0,
                })
                if open then
                    task.delay(0.10, function()
                        if alive and expanded and page and page:IsA("ScrollingFrame") then
                            local itemBottom = (wrap.AbsolutePosition.Y - page.AbsolutePosition.Y) + page.CanvasPosition.Y + targetH + 14
                            local viewH = page.AbsoluteWindowSize.Y
                            if itemBottom > page.CanvasPosition.Y + viewH then
                                local maxScroll = math.max(0, page.AbsoluteCanvasSize.Y - viewH)
                                local destY = math.clamp(itemBottom - viewH, 0, maxScroll)
                                tween(page, TweenInfo.new(0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
                                    CanvasPosition = Vector2.new(0, destY),
                                })
                            end
                        end
                    end)
                else
                    task.delay(0.26, function()
                        if alive and not expanded then
                            listFrame.Visible = false
                        end
                    end)
                end
            end

            local function rebuildOptions(newVals)
                for _, ch in ipairs(listFrame:GetChildren()) do
                    if ch:IsA("TextButton") then ch:Destroy() end
                end
                values = type(newVals) == "table" and newVals or {}
                listFrame.Size = UDim2.new(1, 0, 0, calcListHeight())
                for idx, v in ipairs(values) do
                    local label = tostring(v)
                    local isSel = (label == tostring(selected))
                    local optBtn = make("TextButton", {
                        Size = UDim2.new(1, 0, 0, 32),
                        BackgroundColor3 = Color3.fromRGB(255, 255, 255),
                        BackgroundTransparency = isSel and 0.76 or 0.92,
                        BorderSizePixel = 0,
                        Text = label,
                        Font = isSel and Enum.Font.SourceSansSemibold or Enum.Font.SourceSans,
                        TextSize = 14,
                        TextColor3 = isSel and Color3.fromRGB(255, 255, 255) or COLORS.TextSecondary,
                        AutoButtonColor = false,
                        LayoutOrder = idx,
                        ZIndex = 15,
                    }, listFrame)
                    addCorner(optBtn, 9)
                    local optDot = make("Frame", {
                        AnchorPoint = Vector2.new(1, 0.5),
                        Position = UDim2.new(1, -12, 0.5, 0),
                        Size = UDim2.fromOffset(7, 7),
                        BackgroundColor3 = COLORS.Success,
                        BackgroundTransparency = isSel and 0 or 1,
                        BorderSizePixel = 0,
                        ZIndex = 16,
                    }, optBtn)
                    addCorner(optDot, 4)
                    addPressFeedback(optBtn, nil, isSel and 0.76 or 0.92, 0.70, 0.965)
                    bind(optBtn.MouseButton1Click, function()
                        selected = v
                        selLbl.Text = label
                        setExpanded(false)
                        rebuildOptions(values)
                        setIsland(titleTxt .. "：" .. label, COLORS.Success, 1.8)
                        if type(opts.Callback) == "function" then
                            pcall(opts.Callback, v)
                        end
                    end)
                end
                if expanded then
                    wrap.Size = UDim2.new(1, 0, 0, 44 + calcListHeight())
                end
            end

            rebuildOptions(values)
            addPressFeedback(header, wrap:FindFirstChildOfClass("UIStroke"), wrap.BackgroundTransparency, 0.86, 0.982, wrap)
            bind(header.MouseButton1Click, function()
                setExpanded(not expanded)
            end)

            local ctrl = {}
            function ctrl:Refresh(newVals)
                rebuildOptions(newVals)
            end
            function ctrl:Select(val)
                selected = val
                selLbl.Text = tostring(val or "")
                rebuildOptions(values)
            end
            function ctrl:Set(val)
                ctrl:Select(val)
            end
            return ctrl
        end

        return api
    end

    local AdapterWindow = {}
    local firstTabObj
    function AdapterWindow:Tab(opts)
        opts = opts or {}
        adapterTabOrder = adapterTabOrder + 1
        local page, tabObj = createTab(tostring(opts.Title or "分页"), adapterTabOrder)
        if not firstTabObj then firstTabObj = tabObj end
        return makeContainerApi(page)
    end

    local AdapterWindUI = {}
    function AdapterWindUI:Notify(opts)
        opts = opts or {}
        local t = tostring(opts.Title or "")
        local c = tostring(opts.Content or "")
        local msg = (t ~= "" and c ~= "") and (t .. " · " .. c) or (t .. c)
        local dur = tonumber(opts.Duration) or 2.2
        if msg ~= "" then
            setIsland(msg, COLORS.Silver, dur)
        end
    end

    local okRun, runErr = pcall(runMuscleLegends, AdapterWindow, AdapterWindUI)
    if not okRun then
        setIsland("部分模块加载提示：" .. tostring(runErr):sub(1, 30), COLORS.Warning, 3.0)
    end


    local HomeTab = firstTabObj
    adapterTabOrder = adapterTabOrder + 1
    local SetPage = createTab("设置", adapterTabOrder)
    addToggle(SetPage, "动态玻璃背景", "启用缓慢流动的液态柔光背景", dynamicBgEnabled, 1, function(v)
        dynamicBgEnabled = v
        MainOrbA.Visible = v
        MainOrbB.Visible = v
        setIsland(v and "已开启动态背景" or "已关闭动态背景", COLORS.Silver, 1.8)
    end)
    addSlider(SetPage, "毛玻璃模糊强度", 0, 36, blurTargetSize, 2, function(v)
        blurTargetSize = v
        if mainVisible and BlurObj then
            pcall(function() BlurObj.Size = v end)
        end
    end)
    addSlider(SetPage, "界面缩放倍率", 0.75, 1.2, userScaleMult, 3, function(v)
        userScaleMult = v
        local c = workspace.CurrentCamera
        local s = c and c.ViewportSize or Vector2.new(1280, 720)
        local ns = math.clamp(math.min((s.X - 36) / 560, (s.Y - 96) / 380, 1.06) * userScaleMult, 0.55, 1.18)
        MainScale:SetAttribute("TargetScale", ns)
        MainScale.Scale = ns
    end)
    addButton(SetPage, "卸载脚本界面", "移除所有界面并恢复清晰背景", 4, function()
        destroyAll()
    end)

    selectTab(HomeTab)
    setIslandProgressMode(false)
    setIsland(ISLAND_MAIN_TEXT, COLORS.Success, 2.0)
    local ox, oy = getIslandOriginOffset()
    MainWrap.Position = UDim2.new(0.5, ox, 0.5, oy)
    MainScale.Scale = targetS * 0.08
    tween(MainWrap, TweenInfo.new(0.54, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Position = UDim2.new(0.5, 0, 0.5, 16) })
    tween(Backdrop, TweenInfo.new(0.38, Enum.EasingStyle.Quint), { BackgroundTransparency = 0.52 })
    tween(MainScale, TweenInfo.new(0.56, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = targetS })
    task.delay(0.24, function()
        if alive and phase == "main" and mainVisible then
            setIslandVisible(false)
        end
    end)
end

local islandPressing = false
local islandDragging = false
local islandHoldToken = 0
local islandDragStart = nil
local islandStartPos = nil

local function getIslandBaseScale()
    return AdaptiveScale.Scale > 0 and math.clamp(AdaptiveScale.Scale, 0.84, 1.12) or 1
end

bind(IslandToggleBtn.InputBegan, function(inp)
    if phase == "main" and mainVisible then return end
    if inp.UserInputType ~= Enum.UserInputType.MouseButton1 and inp.UserInputType ~= Enum.UserInputType.Touch then return end
    islandPressing = true
    islandDragging = false
    islandDragStart = inp.Position
    islandStartPos = IslandWrap.Position
    islandHoldToken = islandHoldToken + 1
    local myHold = islandHoldToken
    local baseS = getIslandBaseScale()
    tween(IslandScale, TweenInfo.new(0.10, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = baseS * 0.94 })
    task.delay(0.24, function()
        if alive and islandPressing and myHold == islandHoldToken then
            islandDragging = true
            tween(IslandScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = baseS * 1.07 })
            tween(Island, TweenInfo.new(0.18, Enum.EasingStyle.Quint), { BackgroundTransparency = 0.04 })
            tween(IslandStroke, TweenInfo.new(0.18, Enum.EasingStyle.Quint), { Transparency = 0.04 })
        end
    end)
end)

bind(UserInputService.InputChanged, function(inp)
    if not islandPressing then return end
    if inp.UserInputType ~= Enum.UserInputType.MouseMovement and inp.UserInputType ~= Enum.UserInputType.Touch then return end
    if islandDragging and islandDragStart and islandStartPos then
        local delta = inp.Position - islandDragStart
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
        local targetX = islandStartPos.X.Scale * vp.X + islandStartPos.X.Offset + delta.X
        local targetY = islandStartPos.Y.Scale * vp.Y + islandStartPos.Y.Offset + delta.Y
        local halfW = (IslandWrap.AbsoluteSize.X * 0.5) + 8
        local maxH = math.max(40, vp.Y - IslandWrap.AbsoluteSize.Y - 8)
        targetX = math.clamp(targetX, halfW, math.max(halfW, vp.X - halfW))
        targetY = math.clamp(targetY, 6, maxH)
        IslandWrap.Position = UDim2.new(0, targetX, 0, targetY)
    end
end)

bind(UserInputService.InputEnded, function(inp)
    if not islandPressing then return end
    if inp.UserInputType ~= Enum.UserInputType.MouseButton1 and inp.UserInputType ~= Enum.UserInputType.Touch then return end
    local wasDragging = islandDragging
    islandPressing = false
    islandDragging = false
    islandHoldToken = islandHoldToken + 1
    local baseS = getIslandBaseScale()
    tween(IslandScale, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = baseS })
    tween(Island, TweenInfo.new(0.26, Enum.EasingStyle.Quint), { BackgroundTransparency = 0 })
    tween(IslandStroke, TweenInfo.new(0.24, Enum.EasingStyle.Quint), { Transparency = 0.24 })
    if not wasDragging then
        if verifying or bootActive or draggingMain then return end
        triggerFlash(Island)
        if phase == "key" then
            setKeyCardVisible(not keyCardVisible)
        elseif phase == "main" then
            setMainVisible(not mainVisible)
        end
    end
end)

bind(CloseBtn.MouseButton1Click, function()
    setKeyCardVisible(false)
end)

local function handleWrongAttempt(msgText)
    wrongAttempts = wrongAttempts + 1
    copyToClipboard(CONFIG.QQGroup)
    local remain = math.max(0, MAX_WRONG_ATTEMPTS - wrongAttempts)
    local subHint = remain > 0
        and ("已复制群号 " .. CONFIG.QQGroup .. " · 剩余 " .. tostring(remain) .. " 次")
        or ("请加入群聊" .. CONFIG.QQGroup)

    if wrongAttempts >= MAX_WRONG_ATTEMPTS then
        islandResetToken = islandResetToken + 1
        setIslandProgressMode(true)
        showLoadingOverlay(true)
        updateLoadingVisual(100, "错误已达 3 次，正在移出…", "请加入群聊" .. CONFIG.QQGroup, COLORS.Error)
        RingPctLabel.Text = "✕"
        RingPctLabel.TextColor3 = COLORS.Error
        tween(CardRim, TweenInfo.new(0.18), { Color = COLORS.Error, Transparency = 0.12 })
        tween(IslandStroke, TweenInfo.new(0.18), { Color = COLORS.Error, Transparency = 0.12 })
        shakeCard()
        task.spawn(function()
            task.wait(0.85)
            local kickMsg = "请加入群聊" .. CONFIG.QQGroup
            local kicked = pcall(function()
                Players.LocalPlayer:Kick(kickMsg)
            end)
            if not kicked then
                pcall(function()
                    LocalPlayer:Kick(kickMsg)
                end)
            end
        end)
        return true
    end
    return false, remain, subHint
end

local function verifyKey()
    if verifying or not alive or phase ~= "key" then return end
    local key = (KeyBox.Text or ""):match("^%s*(.-)%s*$") or ""
    if key == "" then
        local willKick, remain = handleWrongAttempt("请输入卡密")
        if willKick then return end
        setIsland("✕ 请输入卡密 · 已复制群号 " .. CONFIG.QQGroup .. " (剩" .. tostring(remain) .. "次)", COLORS.Error, 2.6)
        tween(InputStroke, TweenInfo.new(0.18), { Color = COLORS.Error, Transparency = 0.08 })
        shakeCard()
        task.delay(0.7, function()
            if alive and not verifying then
                tween(InputStroke, TweenInfo.new(0.3), { Color = Color3.fromRGB(255, 255, 255), Transparency = 0.72 })
            end
        end)
        return
    end

    verifying = true
    VerifyBtn.Text = "验证卡密"
    islandResetToken = islandResetToken + 1
    setIslandProgressMode(true)
    showLoadingOverlay(true)

    task.spawn(function()
        local function animateTo(fromP, toP, duration, titleText, subText, accentColor)
            local t0 = os.clock()
            while alive do
                local alpha = math.clamp((os.clock() - t0) / math.max(duration, 0.05), 0, 1)
                local eased = 1 - (1 - alpha) * (1 - alpha) * (1 - alpha)
                local cur = fromP + (toP - fromP) * eased
                updateLoadingVisual(cur, titleText, subText, accentColor)
                if alpha >= 1 then break end
                RunService.RenderStepped:Wait()
            end
            return alive
        end

        if not animateTo(0, 38, 0.38, "验证卡密", "", nil) then return end
        if not animateTo(38, 72, 0.42, "验证卡密", "", nil) then return end

        local ok = false
        local msg = "卡密无效或已过期"

        if type(CONFIG.CustomVerify) == "function" then
            local callOk, r1, r2 = pcall(CONFIG.CustomVerify, key)
            if callOk then
                ok = r1 == true
                if type(r2) == "string" and r2 ~= "" then
                    msg = r2
                end
            else
                ok = false
                msg = "验证卡密失败"
            end
        else
            if CONFIG.ValidKeys[key] then
                ok = true
                msg = "欢迎使用 · 验证成功"
            end
        end

        if not alive then return end

        if ok then
            wrongAttempts = 0
            if rememberEnabled then
                saveKey(key)
            end
            if not animateTo(72, 100, 0.34, "验证卡密", "", COLORS.Success) then return end
            RingPctLabel.Text = "✓"
            RingPctLabel.TextColor3 = COLORS.Success
            tween(CardRim, TweenInfo.new(0.32), { Color = COLORS.Success, Transparency = 0.08 })
            tween(IslandStroke, TweenInfo.new(0.32), { Color = COLORS.Success, Transparency = 0.14 })
            task.wait(0.6)
            if not alive then return end

            IslandProgFill.Size = UDim2.new(0, 0, 1, 0)
            tween(CardRim, TweenInfo.new(0.30), { Color = Color3.fromRGB(255, 255, 255), Transparency = 0.25 })
            tween(IslandStroke, TweenInfo.new(0.30), { Color = Color3.fromRGB(255, 255, 255), Transparency = 0.30 })
            showScriptBootScreen()

            local function animateBootTo(fromP, toP, duration, statusText, accentColor)
                local t0 = os.clock()
                while alive do
                    local alpha = math.clamp((os.clock() - t0) / math.max(duration, 0.05), 0, 1)
                    local eased = 1 - (1 - alpha) * (1 - alpha) * (1 - alpha)
                    local cur = fromP + (toP - fromP) * eased
                    updateBootVisual(cur, statusText, accentColor)
                    if alpha >= 1 then break end
                    RunService.RenderStepped:Wait()
                end
                return alive
            end

            if not animateBootTo(0, 35, 0.44, "加载脚本", nil) then return end
            if not animateBootTo(35, 72, 0.48, "加载脚本", nil) then return end
            if not animateBootTo(72, 100, 0.40, "加载脚本", COLORS.Success) then return end

            BootPillText.Text = "READY"
            BootPillText.TextColor3 = COLORS.Success
            BootPct.Text = "100%"
            BootPct.TextColor3 = COLORS.Success
            BootSub.Text = "加载脚本"
            tween(CardRim, TweenInfo.new(0.32), { Color = COLORS.Success, Transparency = 0.08 })
            tween(IslandStroke, TweenInfo.new(0.32), { Color = COLORS.Success, Transparency = 0.14 })
            tween(BootBadgeStroke, TweenInfo.new(0.32), { Color = COLORS.Success, Transparency = 0.10 })
            task.wait(0.75)
            if not alive then return end
            openMainUI()
            if type(CONFIG.OnSuccess) == "function" then
                task.spawn(function() pcall(CONFIG.OnSuccess, key) end)
            end
        else
            local willKick, remain, subHint = handleWrongAttempt(msg)
            if willKick then return end
            updateLoadingVisual(68, msg, subHint, COLORS.Error)
            RingPctLabel.Text = "✕"
            RingPctLabel.TextColor3 = COLORS.Error
            tween(CardRim, TweenInfo.new(0.18), { Color = COLORS.Error, Transparency = 0.12 })
            tween(IslandStroke, TweenInfo.new(0.18), { Color = COLORS.Error, Transparency = 0.12 })
            shakeCard()
            task.wait(1.0)
            if not alive then return end
            verifying = false
            VerifyBtn.Text = "验证卡密"
            showLoadingOverlay(false)
            setIslandProgressMode(false)
            setIsland("✕ 已复制群号 " .. CONFIG.QQGroup .. " (剩" .. tostring(remain) .. "次)", COLORS.Error, 2.8)
            tween(CardRim, TweenInfo.new(0.35), { Color = Color3.fromRGB(255, 255, 255), Transparency = 0.25 })
            tween(IslandStroke, TweenInfo.new(0.35), { Color = Color3.fromRGB(255, 255, 255), Transparency = 0.30 })
        end
    end)
end

bind(VerifyBtn.MouseButton1Click, verifyKey)
bind(VerifyBtn.MouseEnter, function()
    tween(VerifyScale, TweenInfo.new(0.18, Enum.EasingStyle.Quint), { Scale = 1.02 })
end)
bind(VerifyBtn.MouseLeave, function()
    tween(VerifyScale, TweenInfo.new(0.18, Enum.EasingStyle.Quint), { Scale = 1 })
end)
bind(VerifyBtn.MouseButton1Down, function()
    tween(VerifyScale, TweenInfo.new(0.1, Enum.EasingStyle.Quint), { Scale = 0.97 })
end)
bind(VerifyBtn.MouseButton1Up, function()
    tween(VerifyScale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.02 })
end)

bind(KeyBox.Focused, function()
    tween(InputStroke, TweenInfo.new(0.22), { Color = COLORS.Silver, Transparency = 0.12 })
    tween(InputBoxFrame, TweenInfo.new(0.22), { BackgroundTransparency = 0.24 })
end)
bind(KeyBox.FocusLost, function(enterPressed)
    tween(InputStroke, TweenInfo.new(0.25), { Color = Color3.fromRGB(255, 255, 255), Transparency = 0.72 })
    tween(InputBoxFrame, TweenInfo.new(0.25), { BackgroundTransparency = 0.34 })
    if enterPressed then
        verifyKey()
    end
end)

bind(GetKeyGroupBtn.MouseButton1Click, function()
    local ok = copyToClipboard(CONFIG.QQGroup)
    setIsland(ok and ("已复制群号：" .. CONFIG.QQGroup) or ("获得卡密群聊：" .. CONFIG.QQGroup), COLORS.Silver, 2.4)
end)
bind(GetKeyGroupBtn.MouseEnter, function()
    tween(GetKeyGroupBtn, TweenInfo.new(0.18), { BackgroundTransparency = 0.80, TextColor3 = COLORS.TextPrimary })
end)
bind(GetKeyGroupBtn.MouseLeave, function()
    tween(GetKeyGroupBtn, TweenInfo.new(0.18), { BackgroundTransparency = 0.89, TextColor3 = COLORS.TextSecondary })
end)
bind(GetKeyGroupBtn.MouseButton1Down, function()
    tween(GetKeyGroupScale, TweenInfo.new(0.1), { Scale = 0.97 })
end)
bind(GetKeyGroupBtn.MouseButton1Up, function()
    tween(GetKeyGroupScale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
end)

bind(CloseBtn.MouseEnter, function()
    tween(CloseBtn, TweenInfo.new(0.18), { BackgroundTransparency = 0.72, TextColor3 = COLORS.TextPrimary })
end)
bind(CloseBtn.MouseLeave, function()
    tween(CloseBtn, TweenInfo.new(0.18), { BackgroundTransparency = 0.88, TextColor3 = COLORS.TextSecondary })
end)

local elapsed = 0
bind(RunService.RenderStepped, function(dt)
    if not alive then return end
    elapsed = elapsed + dt

    RimGradient.Rotation = (elapsed * 14) % 360
    IslandRimGrad.Rotation = (elapsed * 68) % 360
    if IslandWrap.Visible and not islandDragging and not islandLoadingMode and not (phase == "main" and mainVisible) then
        local rimPulse = (math.sin(elapsed * 2.2) + 1) * 0.5
        IslandStroke.Transparency = 0.34 + rimPulse * 0.24
    end

    local pulse = (math.sin(elapsed * 2.6) + 1) * 0.5
    IslandLogo.Rotation = (elapsed * 32) % 360
    if not (phase == "main" and mainVisible) then
        IslandDotGlow.BackgroundTransparency = 0.72 + pulse * 0.20
    end
    local glowSz = 22 + pulse * 4
    IslandDotGlow.Size = UDim2.fromOffset(glowSz, glowSz)
    if not islandLoadingMode then
        for wb = 1, 4 do
            local bar = IslandWaveBars[wb]
            if bar then
                local speed = islandDragging and 8.2 or 3.4
                local phaseOff = wb * 1.25
                local amp = islandDragging and 10 or 6.5
                local h = 3.5 + ((math.sin(elapsed * speed + phaseOff) + 1) * 0.5) * amp
                bar.Size = UDim2.fromOffset(2.2, h)
                bar.BackgroundColor3 = IslandDot.BackgroundColor3:Lerp(Color3.fromRGB(235, 245, 255), 0.42)
            end
        end
    end

    if dynamicBgEnabled then
        OrbA.Position = UDim2.new(0.24 + math.sin(elapsed * 0.55) * 0.05, 0, 0.24 + math.cos(elapsed * 0.45) * 0.04, 0)
        OrbB.Position = UDim2.new(0.78 + math.cos(elapsed * 0.48) * 0.05, 0, 0.34 + math.sin(elapsed * 0.60) * 0.05, 0)
        OrbC.Position = UDim2.new(0.50 + math.sin(elapsed * 0.40) * 0.06, 0, 0.80 + math.cos(elapsed * 0.52) * 0.03, 0)
        if MainOrbA and MainOrbB then
            MainOrbA.Position = UDim2.new(0.18 + math.sin(elapsed * 0.45) * 0.08, 0, 0.22 + math.cos(elapsed * 0.38) * 0.07, 0)
            MainOrbB.Position = UDim2.new(0.84 + math.cos(elapsed * 0.42) * 0.08, 0, 0.78 + math.sin(elapsed * 0.50) * 0.06, 0)
        end
    end

    if MainRimGrad then
        MainRimGrad.Rotation = (elapsed * 10) % 360
    end

    if bootActive then
        BootBadgeGrad.Rotation = (elapsed * 42) % 360
        local bp = (math.sin(elapsed * 2.8) + 1) * 0.5
        BootGlow.BackgroundTransparency = 0.88 + bp * 0.07
        local gs = 84 + bp * 10
        BootGlow.Size = UDim2.fromOffset(gs, gs)
        BootFillShimmer.Position = UDim2.new(((elapsed * 0.85) % 1.65) - 0.35, 0, 0, 0)
    end

    if islandLoadingMode then
        IslandSpinnerGrad.Rotation = (elapsed * 320) % 360
        RingArcGrad.Rotation = (elapsed * 260) % 360
        local glowPulse = (math.sin(elapsed * 3.8) + 1) * 0.5
        RingGlow.BackgroundTransparency = 0.90 + glowPulse * 0.06
    end
end)

task.spawn(function()
    while alive do
        if phase == "key" and not verifying then
            BtnShimmer.Position = UDim2.new(-0.35, 0, 0, 0)
            tween(BtnShimmer, TweenInfo.new(1.15, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
                Position = UDim2.new(1.25, 0, 0, 0),
            })
        end
        task.wait(3.2)
    end
end)

tween(Backdrop, TweenInfo.new(0.38, Enum.EasingStyle.Quint), { BackgroundTransparency = 0.52 })
if BlurObj then
    pcall(function()
        tween(BlurObj, TweenInfo.new(0.45, Enum.EasingStyle.Quint), { Size = blurTargetSize })
    end)
end
tween(CardScale, TweenInfo.new(0.46, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
IslandWrap.Position = UDim2.new(0.5, 0, 0, -52)
tween(IslandWrap, TweenInfo.new(0.50, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.new(0.5, 0, 0, 8) })
