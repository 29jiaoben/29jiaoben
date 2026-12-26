local CONFIG = {
    Title = "29HUB",
    Subtitle = "力量传奇 · 请输入卡密使用脚本",
    BadgeText = "29HUB",
    VersionTag = "29HUB",
    QQGroup = "1126433096",
    AuthorQQ = "3648743257",
    GetKeyText = "1126433096",
    SaveFile = "29Hub_LiquidKey.txt",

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

local COLORS = {
    Backdrop = Color3.fromRGB(8, 8, 11),
    GlassDark = Color3.fromRGB(18, 18, 22),
    GlassPanel = Color3.fromRGB(12, 12, 16),
    GlassInner = Color3.fromRGB(255, 255, 255),
    InputFill = Color3.fromRGB(11, 11, 14),
    TextPrimary = Color3.fromRGB(245, 245, 247),
    TextSecondary = Color3.fromRGB(174, 174, 182),
    TextMuted = Color3.fromRGB(118, 118, 128),
    Silver = Color3.fromRGB(235, 238, 245),
    Titanium = Color3.fromRGB(188, 193, 204),
    Slate = Color3.fromRGB(140, 144, 156),
    Success = Color3.fromRGB(64, 214, 140),
    Error = Color3.fromRGB(245, 98, 108),
    Warning = Color3.fromRGB(238, 198, 108),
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
    return math.clamp(math.floor(w + 86), 214, 376)
end

local ISLAND_DEFAULT_TEXT = CONFIG.Title .. " · 卡密验证"
local ISLAND_MAIN_TEXT = CONFIG.Title .. " · 力量传奇"
local ISLAND_DEFAULT_W = calcIslandWidth(ISLAND_DEFAULT_TEXT)
local ISLAND_DEFAULT_H = 46
local ISLAND_LOADING_H = 56
local ISLAND_LOADING_W = 296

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
    Position = UDim2.new(0.5, 0, 0.5, 6),
    Size = UDim2.new(1, 16, 1, 12),
    BackgroundColor3 = Color3.fromRGB(0, 0, 0),
    BackgroundTransparency = 0.58,
    BorderSizePixel = 0,
    ZIndex = 29,
}, IslandWrap)
addCorner(IslandShadow, 29)

local Island = make("Frame", {
    Name = "DynamicIsland",
    Size = UDim2.fromScale(1, 1),
    BackgroundColor3 = Color3.fromRGB(10, 10, 14),
    BackgroundTransparency = 0.12,
    BorderSizePixel = 0,
    ClipsDescendants = true,
    ZIndex = 30,
}, IslandWrap)
local IslandCorner = addCorner(Island, 23)

addGradient(
    Island,
    ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(0.45, Color3.fromRGB(205, 208, 218)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 154, 164)),
    }),
    95,
    NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.86),
        NumberSequenceKeypoint.new(0.45, 0.94),
        NumberSequenceKeypoint.new(1, 0.97),
    })
)

local IslandStroke = addStroke(Island, Color3.fromRGB(255, 255, 255), 1.25, 0.30)
local IslandRimGrad = addGradient(
    IslandStroke,
    ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(0.32, Color3.fromRGB(168, 172, 184)),
        ColorSequenceKeypoint.new(0.65, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(145, 148, 160)),
    }),
    25,
    NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.14),
        NumberSequenceKeypoint.new(0.42, 0.68),
        NumberSequenceKeypoint.new(0.75, 0.22),
        NumberSequenceKeypoint.new(1, 0.52),
    })
)

local IslandTopGloss = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 1),
    Size = UDim2.new(0.72, 0, 0, 1),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BackgroundTransparency = 0.44,
    BorderSizePixel = 0,
    ZIndex = 31,
}, Island)
addGradient(
    IslandTopGloss,
    ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 255, 255)),
    0,
    NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.5, 0),
        NumberSequenceKeypoint.new(1, 1),
    })
)

local IslandDotGlow = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.new(0, 23, 0.5, 0),
    Size = UDim2.fromOffset(18, 18),
    BackgroundColor3 = COLORS.Silver,
    BackgroundTransparency = 0.70,
    BorderSizePixel = 0,
    ZIndex = 31,
}, Island)
addCorner(IslandDotGlow, 9)

local IslandDot = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.new(0, 23, 0.5, 0),
    Size = UDim2.fromOffset(9, 9),
    BackgroundColor3 = COLORS.Silver,
    BorderSizePixel = 0,
    ZIndex = 32,
}, Island)
addCorner(IslandDot, 5)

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

local IslandSensor = make("Frame", {
    AnchorPoint = Vector2.new(1, 0.5),
    Position = UDim2.new(1, -15, 0.5, 0),
    Size = UDim2.fromOffset(13, 13),
    BackgroundColor3 = Color3.fromRGB(24, 26, 34),
    BackgroundTransparency = 0.22,
    BorderSizePixel = 0,
    ZIndex = 31,
}, Island)
addCorner(IslandSensor, 7)
addStroke(IslandSensor, Color3.fromRGB(255, 255, 255), 1, 0.76)
local IslandSensorCore = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(5, 5),
    BackgroundColor3 = Color3.fromRGB(92, 110, 142),
    BackgroundTransparency = 0.30,
    BorderSizePixel = 0,
    ZIndex = 32,
}, IslandSensor)
addCorner(IslandSensorCore, 3)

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
    Position = UDim2.new(0, 40, 0.5, 0),
    Size = UDim2.new(1, -74, 1, 0),
    BackgroundTransparency = 1,
    Font = Enum.Font.GothamMedium,
    Text = ISLAND_DEFAULT_TEXT,
    TextColor3 = COLORS.TextPrimary,
    TextSize = 13,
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
    if active then
        IslandLabel.TextXAlignment = Enum.TextXAlignment.Left
        tween(IslandCorner, TweenInfo.new(0.32, Enum.EasingStyle.Quint), { CornerRadius = UDim.new(0, 26) })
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
        tween(IslandCorner, TweenInfo.new(0.32, Enum.EasingStyle.Quint), { CornerRadius = UDim.new(0, 23) })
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

local function setIsland(text, dotColor, autoResetSeconds)
    islandResetToken = islandResetToken + 1
    local myToken = islandResetToken
    if islandLoadingMode then
        setIslandProgressMode(false)
    end
    local targetW = calcIslandWidth(text)
    local color = dotColor or COLORS.Silver
    IslandLabel.Text = text
    tween(IslandDot, TweenInfo.new(0.24, Enum.EasingStyle.Quint), { BackgroundColor3 = color })
    tween(IslandDotGlow, TweenInfo.new(0.24, Enum.EasingStyle.Quint), { BackgroundColor3 = color })
    tween(IslandWrap, TweenInfo.new(0.40, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
        Size = UDim2.fromOffset(targetW, ISLAND_DEFAULT_H + 2),
        Position = UDim2.new(0.5, 0, 0, 10),
    })
    task.delay(0.18, function()
        if alive and myToken == islandResetToken and not islandLoadingMode then
            tween(IslandWrap, TweenInfo.new(0.24, Enum.EasingStyle.Quint), {
                Size = UDim2.fromOffset(targetW, ISLAND_DEFAULT_H),
                Position = UDim2.new(0.5, 0, 0, 8),
            })
        end
    end)
    if autoResetSeconds then
        task.delay(autoResetSeconds, function()
            if alive and myToken == islandResetToken and not islandLoadingMode and not draggingMain then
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
        end)
    end
end

local CardWrap = make("Frame", {
    Name = "CardWrap",
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(372, 376),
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
    BackgroundTransparency = 0.24,
    BorderSizePixel = 0,
    ClipsDescendants = true,
    ZIndex = 4,
}, CardWrap)
addCorner(Card, 30)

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
addStroke(CloseBtn, Color3.fromRGB(255, 255, 255), 1, 0.72)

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

local EmblemOuter = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 44),
    Size = UDim2.fromOffset(64, 64),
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

make("TextLabel", {
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    Text = CONFIG.BadgeText,
    Font = Enum.Font.GothamBold,
    TextSize = #CONFIG.BadgeText > 3 and 16 or 24,
    TextColor3 = COLORS.TextPrimary,
    ZIndex = 9,
}, EmblemOuter)

local KeyTitleLbl = make("TextLabel", {
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 118),
    Size = UDim2.new(1, -48, 0, 30),
    BackgroundTransparency = 1,
    Text = CONFIG.Title .. " 卡密验证",
    Font = Enum.Font.GothamBold,
    TextSize = 21,
    TextColor3 = COLORS.TextPrimary,
    ZIndex = 8,
}, Content)

local KeySubLbl = make("TextLabel", {
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 148),
    Size = UDim2.new(1, -48, 0, 20),
    BackgroundTransparency = 1,
    Text = CONFIG.Subtitle,
    Font = Enum.Font.Gotham,
    TextSize = 12,
    TextColor3 = COLORS.TextSecondary,
    ZIndex = 8,
}, Content)

local InputBoxFrame = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 184),
    Size = UDim2.new(1, -44, 0, 48),
    BackgroundColor3 = COLORS.InputFill,
    BackgroundTransparency = 0.34,
    BorderSizePixel = 0,
    ZIndex = 8,
}, Content)
addCorner(InputBoxFrame, 16)
local InputStroke = addStroke(InputBoxFrame, Color3.fromRGB(255, 255, 255), 1.1, 0.72)

make("TextLabel", {
    AnchorPoint = Vector2.new(0, 0.5),
    Position = UDim2.new(0, 14, 0.5, 0),
    Size = UDim2.fromOffset(22, 22),
    BackgroundTransparency = 1,
    Text = "⌘",
    TextSize = 15,
    TextColor3 = COLORS.TextSecondary,
    ZIndex = 9,
}, InputBoxFrame)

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
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 240),
    Size = UDim2.new(1, -48, 0, 26),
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
        tween(SwitchThumb, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = thumbPos })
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
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 276),
    Size = UDim2.new(1, -44, 0, 44),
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
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 328),
    Size = UDim2.new(1, -44, 0, 34),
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
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 184),
    Size = UDim2.new(1, -44, 0, 174),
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
    Position = UDim2.new(0.5, 0, 0, 20),
    Size = UDim2.fromOffset(62, 62),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BackgroundTransparency = 0.94,
    BorderSizePixel = 0,
    ZIndex = 11,
}, LoadingOverlay)
addCorner(RingGlow, 31)

local RingTrack = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(52, 52),
    BackgroundTransparency = 1,
    ZIndex = 12,
}, RingGlow)
addCorner(RingTrack, 26)
addStroke(RingTrack, Color3.fromRGB(255, 255, 255), 2.5, 0.85)

local RingArc = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(52, 52),
    BackgroundTransparency = 1,
    ZIndex = 13,
}, RingGlow)
addCorner(RingArc, 26)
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
    Position = UDim2.new(0.5, 0, 0, 96),
    Size = UDim2.new(1, -28, 0, 22),
    BackgroundTransparency = 1,
    Font = Enum.Font.GothamMedium,
    Text = "正在验证卡密…",
    TextColor3 = COLORS.TextPrimary,
    TextSize = 14,
    ZIndex = 12,
}, LoadingOverlay)

local LoaderSub = make("TextLabel", {
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 118),
    Size = UDim2.new(1, -28, 0, 18),
    BackgroundTransparency = 1,
    Font = Enum.Font.Gotham,
    Text = "请稍候",
    TextColor3 = COLORS.TextMuted,
    TextSize = 11,
    ZIndex = 12,
}, LoadingOverlay)

local CardProgTrack = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 1),
    Position = UDim2.new(0.5, 0, 1, -18),
    Size = UDim2.new(1, -48, 0, 4),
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
    Position = UDim2.new(0.5, 0, 0, 56),
    Size = UDim2.fromOffset(108, 108),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BackgroundTransparency = 0.92,
    BorderSizePixel = 0,
    ZIndex = 16,
}, ScriptBootOverlay)
addCorner(BootGlow, 54)

local BootBadge = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(78, 78),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BackgroundTransparency = 0.84,
    BorderSizePixel = 0,
    ZIndex = 17,
}, BootGlow)
addCorner(BootBadge, 26)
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
make("TextLabel", {
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    Text = CONFIG.BadgeText,
    Font = Enum.Font.GothamBold,
    TextSize = 18,
    TextColor3 = COLORS.TextPrimary,
    ZIndex = 18,
}, BootBadge)

local BootPill = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 176),
    Size = UDim2.fromOffset(106, 24),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BackgroundTransparency = 0.88,
    BorderSizePixel = 0,
    ZIndex = 16,
}, ScriptBootOverlay)
addCorner(BootPill, 12)
addStroke(BootPill, Color3.fromRGB(255, 255, 255), 1, 0.72)

local BootPillText = make("TextLabel", {
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    Text = "LAUNCHING",
    Font = Enum.Font.GothamBold,
    TextSize = 10,
    TextColor3 = COLORS.TextSecondary,
    ZIndex = 17,
}, BootPill)

make("TextLabel", {
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 212),
    Size = UDim2.new(1, -44, 0, 28),
    BackgroundTransparency = 1,
    Font = Enum.Font.GothamBold,
    Text = CONFIG.Title .. " · 即将进入主脚本",
    TextColor3 = COLORS.TextPrimary,
    TextSize = 18,
    ZIndex = 16,
}, ScriptBootOverlay)

local BootSub = make("TextLabel", {
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 244),
    Size = UDim2.new(1, -48, 0, 20),
    BackgroundTransparency = 1,
    Font = Enum.Font.Gotham,
    Text = "正在拉取核心组件…",
    TextColor3 = COLORS.TextSecondary,
    TextSize = 12,
    ZIndex = 16,
}, ScriptBootOverlay)

local BootPct = make("TextLabel", {
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 278),
    Size = UDim2.fromOffset(80, 20),
    BackgroundTransparency = 1,
    Font = Enum.Font.GothamBold,
    Text = "0%",
    TextColor3 = COLORS.TextPrimary,
    TextSize = 13,
    ZIndex = 16,
}, ScriptBootOverlay)

local BootTrack = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 308),
    Size = UDim2.new(1, -64, 0, 6),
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

make("TextLabel", {
    AnchorPoint = Vector2.new(0.5, 1),
    Position = UDim2.new(0.5, 0, 1, -24),
    Size = UDim2.new(1, -48, 0, 18),
    BackgroundTransparency = 1,
    Font = Enum.Font.Gotham,
    Text = "请勿关闭界面，完成后将自动跳转",
    TextColor3 = COLORS.TextMuted,
    TextSize = 11,
    ZIndex = 16,
}, ScriptBootOverlay)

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
    if subText then LoaderSub.Text = subText end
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
	local FlySection = MainTab:Section({ Title = "飞行", Icon = "plane", Box = true, BoxBorder = true, Opened = true })
	local flyState = { on = false, speed = 60, up = false, down = false }
	local flyGui, flyToggleBtn, flyToggleStroke, flyBV, flyBG, flyConn
	local flyUiConns = {}
	local flyControls = nil
	local FLY_MIN, FLY_MAX = 1, 9999

	local function refreshFlyButton()
		if flyToggleBtn and flyToggleBtn.Parent then
			flyToggleBtn.Text = flyState.on and "关闭飞行" or "开启飞行"
			flyToggleBtn.BackgroundColor3 = flyState.on and COLORS.Error or Color3.fromRGB(255, 255, 255)
			flyToggleBtn.BackgroundTransparency = flyState.on and 0.20 or 0.10
			flyToggleBtn.TextColor3 = flyState.on and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(12, 16, 26)
			if flyToggleStroke then
				flyToggleStroke.Color = flyState.on and COLORS.Error or Color3.fromRGB(255, 255, 255)
				flyToggleStroke.Transparency = flyState.on and 0.25 or 0.35
			end
		end
	end

	local function stopFly()
		flyState.on = false
		if flyConn then flyConn:Disconnect(); flyConn = nil end
		if flyBV then flyBV:Destroy(); flyBV = nil end
		if flyBG then flyBG:Destroy(); flyBG = nil end
		pcall(function()
			local hum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
			if hum then hum.PlatformStand = false end
			local hrp = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
			if hrp then
				hrp.AssemblyLinearVelocity = Vector3.zero
				hrp.AssemblyAngularVelocity = Vector3.zero
			end
		end)
		refreshFlyButton()
	end

	local function getFlyMove()
		if flyControls == nil then
			flyControls = false
			pcall(function()
				local pm = require(LP:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 2))
				flyControls = pm:GetControls()
			end)
		end
		if flyControls then
			local ok2, mv = pcall(function() return flyControls:GetMoveVector() end)
			if ok2 and mv then return mv end
		end
		local x = (UIS:IsKeyDown(Enum.KeyCode.D) and 1 or 0) - (UIS:IsKeyDown(Enum.KeyCode.A) and 1 or 0)
		local z = (UIS:IsKeyDown(Enum.KeyCode.S) and 1 or 0) - (UIS:IsKeyDown(Enum.KeyCode.W) and 1 or 0)
		return Vector3.new(x, 0, z)
	end

	local function startFly()
		local char = LP.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hrp or not hum then
			WindUI:Notify({ Title = "29飞行", Content = "角色未加载" })
			return
		end
		stopFly()
		flyState.on = true
		flyBV = Instance.new("BodyVelocity")
		flyBV.MaxForce = Vector3.new(9e9, 9e9, 9e9)
		flyBV.Velocity = Vector3.zero
		flyBV.Parent = hrp
		flyBG = Instance.new("BodyGyro")
		flyBG.MaxTorque = Vector3.new(9e9, 9e9, 9e9)
		flyBG.P = 9e4
		flyBG.CFrame = hrp.CFrame
		flyBG.Parent = hrp
		hum.PlatformStand = true
		flyConn = run.Heartbeat:Connect(function()
			if not hrp.Parent or not hum.Parent then stopFly() return end
			local cam = workspace.CurrentCamera
			if not cam then return end
			local mv = getFlyMove()
			local vert = 0
			if flyState.up or UIS:IsKeyDown(Enum.KeyCode.E) then vert = vert + 1 end
			if flyState.down or UIS:IsKeyDown(Enum.KeyCode.Q) then vert = vert - 1 end
			local dir = cam.CFrame.LookVector * (-mv.Z) + cam.CFrame.RightVector * mv.X + Vector3.new(0, vert, 0)
			flyBV.Velocity = dir * flyState.speed
			flyBG.CFrame = cam.CFrame
			hum.PlatformStand = true
		end)
		refreshFlyButton()
	end

	local function closeFlyGui()
		stopFly()
		for _, c in ipairs(flyUiConns) do pcall(function() c:Disconnect() end) end
		flyUiConns = {}
		if flyGui then flyGui:Destroy(); flyGui = nil end
		flyToggleBtn = nil
		flyToggleStroke = nil
	end

	local function openFlyGui()
		if flyGui and flyGui.Parent then return end
		local sg = Instance.new("ScreenGui")
		sg.Name = "29HUB_FlyGui"
		sg.ResetOnSpawn = false
		sg.DisplayOrder = 10000
		sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		local okParent = pcall(function() sg.Parent = (gethui and gethui()) or game:GetService("CoreGui") end)
		if not okParent or not sg.Parent then sg.Parent = LP:WaitForChild("PlayerGui") end
		flyGui = sg

		local wrap = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.28, 0),
			Size = UDim2.fromOffset(238, 192),
			BackgroundTransparency = 1,
		}, sg)

		local sh = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 6),
			Size = UDim2.new(1, 16, 1, 14),
			BackgroundColor3 = Color3.fromRGB(0, 0, 0),
			BackgroundTransparency = 0.58,
			BorderSizePixel = 0,
		}, wrap)
		addCorner(sh, 26)

		local frame = make("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromRGB(10, 10, 14),
			BackgroundTransparency = 0.14,
			BorderSizePixel = 0,
			Active = true,
			ClipsDescendants = true,
		}, wrap)
		addCorner(frame, 22)
		addGradient(
			frame,
			ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
				ColorSequenceKeypoint.new(0.45, Color3.fromRGB(205, 208, 218)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 154, 164)),
			}),
			120,
			NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.88),
				NumberSequenceKeypoint.new(0.45, 0.94),
				NumberSequenceKeypoint.new(1, 0.97),
			})
		)
		local rim = addStroke(frame, Color3.fromRGB(255, 255, 255), 1.25, 0.30)
		addGradient(
			rim,
			ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
				ColorSequenceKeypoint.new(0.35, Color3.fromRGB(168, 172, 184)),
				ColorSequenceKeypoint.new(0.7, Color3.fromRGB(255, 255, 255)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(145, 148, 160)),
			}),
			28,
			NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.14),
				NumberSequenceKeypoint.new(0.45, 0.68),
				NumberSequenceKeypoint.new(0.75, 0.24),
				NumberSequenceKeypoint.new(1, 0.52),
			})
		)

		local topGloss = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 1),
			Size = UDim2.new(0.72, 0, 0, 1),
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			BackgroundTransparency = 0.44,
			BorderSizePixel = 0,
			ZIndex = 4,
		}, frame)
		addGradient(
			topGloss,
			ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 255, 255)),
			0,
			NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(1, 1),
			})
		)

		local header = make("Frame", {
			Size = UDim2.new(1, 0, 0, 38),
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			BackgroundTransparency = 0.94,
			BorderSizePixel = 0,
			Active = true,
			ZIndex = 3,
		}, frame)

		local dot = make("Frame", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 14, 0.5, 0),
			Size = UDim2.fromOffset(7, 7),
			BackgroundColor3 = COLORS.Silver,
			BorderSizePixel = 0,
			ZIndex = 4,
		}, header)
		addCorner(dot, 4)

		make("TextLabel", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 27, 0.5, 0),
			Size = UDim2.new(1, -92, 1, 0),
			BackgroundTransparency = 1,
			Text = "29HUB 飞行",
			Font = Enum.Font.GothamBold,
			TextSize = 13,
			TextColor3 = COLORS.TextPrimary,
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 4,
		}, header)

		local minBtn = make("TextButton", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -38, 0.5, 0),
			Size = UDim2.fromOffset(22, 22),
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			BackgroundTransparency = 0.88,
			BorderSizePixel = 0,
			Text = "−",
			Font = Enum.Font.GothamMedium,
			TextSize = 15,
			TextColor3 = COLORS.TextSecondary,
			AutoButtonColor = false,
			ZIndex = 5,
		}, header)
		addCorner(minBtn, 11)
		addStroke(minBtn, Color3.fromRGB(255, 255, 255), 1, 0.74)

		local closeBtn = make("TextButton", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -12, 0.5, 0),
			Size = UDim2.fromOffset(22, 22),
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			BackgroundTransparency = 0.88,
			BorderSizePixel = 0,
			Text = "×",
			Font = Enum.Font.GothamMedium,
			TextSize = 16,
			TextColor3 = COLORS.TextSecondary,
			AutoButtonColor = false,
			ZIndex = 5,
		}, header)
		addCorner(closeBtn, 11)
		addStroke(closeBtn, Color3.fromRGB(255, 255, 255), 1, 0.74)

		local draggingFly = false
		local flyDragStart, flyStartPos
		table.insert(flyUiConns, header.InputBegan:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
				draggingFly = true
				flyDragStart = inp.Position
				flyStartPos = wrap.Position
				setIsland("正在拖动飞行面板…", COLORS.Silver, nil)
			end
		end))
		table.insert(flyUiConns, UIS.InputChanged:Connect(function(inp)
			if draggingFly and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
				local delta = inp.Position - flyDragStart
				wrap.Position = UDim2.new(flyStartPos.X.Scale, flyStartPos.X.Offset + delta.X, flyStartPos.Y.Scale, flyStartPos.Y.Offset + delta.Y)
			end
		end))
		table.insert(flyUiConns, UIS.InputEnded:Connect(function(inp)
			if draggingFly and (inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch) then
				draggingFly = false
				setIsland(ISLAND_MAIN_TEXT, COLORS.Success, 0.8)
			end
		end))

		local body = make("Frame", {
			Position = UDim2.new(0, 12, 0, 44),
			Size = UDim2.new(1, -24, 1, -54),
			BackgroundTransparency = 1,
			ZIndex = 3,
		}, frame)

		local speedRow = make("Frame", {
			Size = UDim2.new(1, 0, 0, 38),
			BackgroundColor3 = COLORS.InputFill,
			BackgroundTransparency = 0.34,
			BorderSizePixel = 0,
			ZIndex = 3,
		}, body)
		addCorner(speedRow, 12)
		local speedStroke = addStroke(speedRow, Color3.fromRGB(255, 255, 255), 1, 0.72)

		make("TextLabel", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 12, 0.5, 0),
			Size = UDim2.fromOffset(64, 20),
			BackgroundTransparency = 1,
			Text = "飞行速度",
			Font = Enum.Font.GothamMedium,
			TextSize = 12,
			TextColor3 = COLORS.TextSecondary,
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 4,
		}, speedRow)

		local speedInput = make("TextBox", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.fromOffset(110, 26),
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			BackgroundTransparency = 0.90,
			BorderSizePixel = 0,
			ClearTextOnFocus = false,
			Text = tostring(flyState.speed),
			PlaceholderText = "输入速度",
			PlaceholderColor3 = COLORS.TextMuted,
			Font = Enum.Font.GothamBold,
			TextSize = 13,
			TextColor3 = COLORS.TextPrimary,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 5,
		}, speedRow)
		addCorner(speedInput, 9)
		addStroke(speedInput, Color3.fromRGB(255, 255, 255), 1, 0.78)

		table.insert(flyUiConns, speedInput.Focused:Connect(function()
			tween(speedStroke, TweenInfo.new(0.18), { Color = COLORS.Silver, Transparency = 0.22 })
		end))
		table.insert(flyUiConns, speedInput.FocusLost:Connect(function()
			tween(speedStroke, TweenInfo.new(0.22), { Color = Color3.fromRGB(255, 255, 255), Transparency = 0.72 })
			local v = tonumber(speedInput.Text)
			if v then
				flyState.speed = math.clamp(math.floor(v + 0.5), FLY_MIN, FLY_MAX)
				speedInput.Text = tostring(flyState.speed)
				setIsland("飞行速度已设为 " .. tostring(flyState.speed), COLORS.Silver, 1.6)
			else
				speedInput.Text = tostring(flyState.speed)
			end
		end))

		local udRow = make("Frame", {
			Position = UDim2.new(0, 0, 0, 48),
			Size = UDim2.new(1, 0, 0, 36),
			BackgroundTransparency = 1,
			ZIndex = 3,
		}, body)

		local function makeHoldBtn(label, xScale, xOffset, stateKey)
			local b = make("TextButton", {
				Position = UDim2.new(xScale, xOffset, 0, 0),
				Size = UDim2.new(0.5, -5, 1, 0),
				BackgroundColor3 = Color3.fromRGB(255, 255, 255),
				BackgroundTransparency = 0.89,
				BorderSizePixel = 0,
				Text = label,
				Font = Enum.Font.GothamMedium,
				TextSize = 12,
				TextColor3 = COLORS.TextPrimary,
				AutoButtonColor = false,
				ZIndex = 4,
			}, udRow)
			addCorner(b, 12)
			addStroke(b, Color3.fromRGB(255, 255, 255), 1, 0.78)
			table.insert(flyUiConns, b.InputBegan:Connect(function(inp)
				if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
					flyState[stateKey] = true
					tween(b, TweenInfo.new(0.12), { BackgroundTransparency = 0.72 })
				end
			end))
			table.insert(flyUiConns, b.InputEnded:Connect(function(inp)
				if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
					flyState[stateKey] = false
					tween(b, TweenInfo.new(0.12), { BackgroundTransparency = 0.89 })
				end
			end))
			return b
		end

		makeHoldBtn("▲ 上升 (E)", 0, 0, "up")
		makeHoldBtn("▼ 下降 (Q)", 0.5, 5, "down")

		flyToggleBtn = make("TextButton", {
			Position = UDim2.new(0, 0, 0, 94),
			Size = UDim2.new(1, 0, 0, 40),
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			BackgroundTransparency = 0.10,
			BorderSizePixel = 0,
			Text = "开启飞行",
			Font = Enum.Font.GothamBold,
			TextSize = 13,
			TextColor3 = Color3.fromRGB(12, 16, 26),
			AutoButtonColor = false,
			ZIndex = 4,
		}, body)
		addCorner(flyToggleBtn, 14)
		flyToggleStroke = addStroke(flyToggleBtn, Color3.fromRGB(255, 255, 255), 1, 0.35)

		table.insert(flyUiConns, flyToggleBtn.MouseButton1Click:Connect(function()
			if flyState.on then stopFly() else startFly() end
		end))

		local minimized = false
		table.insert(flyUiConns, minBtn.MouseButton1Click:Connect(function()
			minimized = not minimized
			body.Visible = not minimized
			local targetSize = minimized and UDim2.fromOffset(238, 38) or UDim2.fromOffset(238, 192)
			tween(wrap, TweenInfo.new(0.24, Enum.EasingStyle.Quint), { Size = targetSize })
			minBtn.Text = minimized and "+" or "−"
		end))
		table.insert(flyUiConns, closeBtn.MouseButton1Click:Connect(closeFlyGui))
		refreshFlyButton()
	end

	FlySection:Button({
		Title = "29HUB 飞行",
		Desc = "打开灵动岛风格独立飞行面板",
		Callback = function() openFlyGui() end,
	})

	LP.CharacterAdded:Connect(function()
		if flyState.on then stopFly() end
	end)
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

local crystalMap = {
	["外星人水晶"] = "Alien Crystal",
	["零度水晶"] = "Zero Degrees Crystal",
	["工业水晶"] = "Industrial Crystal",
	["丛林水晶"] = "Jungle Crystal",
	["银河甲骨文水晶"] = "Galaxy Oracle Crystal",
	["力量精英水晶"] = "Muscle Elite Crystal",
	["传奇水晶"] = "Legends Crystal",
	["狱火水晶"] = "Inferno Crystal",
	["神话水晶"] = "Mythical Crystal",
	["冰霜水晶"] = "Frost Crystal",
	["绿色水晶"] = "Green Crystal",
	["蓝色水晶"] = "Blue Crystal",
}
local selectedCrystal = "Blue Crystal"
local autoOpen = false

local CrystalSection = PetTab:Section({ Title = "水晶", Icon = "gem", Box = true, BoxBorder = true, Opened = true })
CrystalSection:Dropdown({
	Title = "选择水晶",
	Values = { "外星人水晶", "零度水晶", "工业水晶", "丛林水晶", "银河甲骨文水晶", "力量精英水晶", "传奇水晶", "狱火水晶", "神话水晶", "冰霜水晶", "绿色水晶", "蓝色水晶" },
	Value = "蓝色水晶",
	Callback = function(val) selectedCrystal = crystalMap[val] end,
})
CrystalSection:Toggle({
	Title = "自动抽水晶", Type = "Toggle", Value = false,
	Callback = function(state)
		autoOpen = state
		if state then
			task.spawn(function()
				local Event = RS.rEvents.openCrystalRemote
				while autoOpen do
					pcall(function() Event:InvokeServer("openCrystal", selectedCrystal) end)
					task.wait(0.3)
				end
			end)
		end
	end,
})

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

	local petShopMap = {
		["橙色刺猬"] = "Orange Hedgehog", ["红色小猫"] = "Red Kitty", ["蓝色小鸟"] = "Blue Birdie",
		["蓝色小兔"] = "Blue Bunny", ["黑暗德古拉"] = "Dark Vampy", ["蓝色光环"] = "Blue Aura",
		["紫色光环"] = "Purple Aura", ["绿色光环"] = "Green Aura", ["红色光环"] = "Red Aura",
		["黄色光环"] = "Yellow Aura", ["银色小狗"] = "Silver Dog", ["黑暗魔像"] = "Dark Golem",
		["绿色蝴蝶"] = "Green Butterfly", ["赤红猎鹰"] = "Crimson Falcon", ["电光"] = "Electro",
		["紫色新环"] = "Purple Nova", ["黄色蝴蝶"] = "Yellow Butterfly", ["紫色龙"] = "Purple Dragon",
		["橙色飞马"] = "Orange Pegasus", ["蓝色凤凰"] = "Blue Pheonix", ["超新星"] = "Supernova",
		["超能地狱火"] = "Ultra Inferno", ["星界电光"] = "Astral Electro", ["黑暗电光"] = "Dark Electro",
		["超级幻影"] = "Ultra Mirage", ["能量闪电"] = "Power Lightning", ["红色火龙"] = "Red Dragon",
		["紫色猎鹰"] = "Purple Falcon", ["蓝色释火者"] = "Blue Firecaster", ["金色凤凰"] = "Golden Pheonix",
		["大超新星"] = "Grand Supernova", ["附魔幻影"] = "Enchanted Mirage", ["闪电"] = "Lightning",
		["不稳定幻影"] = "Unstable Mirage", ["蔚蓝苔原"] = "Azure Tundra", ["白色飞马"] = "White Pegasus",
		["红色释火者"] = "Red Firecaster", ["地狱火龙"] = "Infernal Dragon", ["地狱火"] = "Inferno",
		["肌肉之王"] = "Muscle King", ["黑暗闪电"] = "Dark Lightning", ["永恒巨型攻击"] = "Eternal Megastrike",
		["熵爆炸"] = "Entropic Blast", ["白色凤凰"] = "White Pheonix", ["绿色释火者"] = "Green Firecaster",
		["魔法蝴蝶"] = "Magic Butterfly", ["超级小鸟"] = "Ultra Birdie", ["黑暗风暴"] = "Dark Storm",
		["永恒打击利维坦"] = "Eternal Strike Leviathan", ["雷击幻影"] = "Lightning Strike Phantom",
		["暗星猎人"] = "Darkstar Hunter", ["黄金维金人"] = "Golden Viking", ["肌肉老师"] = "Muscle Sensei",
		["霓虹守护者"] = "Neon Guardian", ["终极超新星飞马"] = "Ultimate Supernova Pegasus",
		["黑暗蝎尾怪传奇"] = "Dark Legends Manticore", ["幻影创世龙"] = "Phantom Genesis Dragon",
		["冰波传奇企鹅"] = "Frostwave Legends Penguin", ["以太仙灵小兔"] = "Aether Spirit Bunny",
		["赛博对决龙"] = "Cybernetic Showdown Dragon", ["核心小狗"] = "Core Pup",
		["伏特爪"] = "Volt Talon", ["等离子掠夺者"] = "Plasma Ravager", ["反应堆兽"] = "Reactor Beast",
		["顶峰霸主"] = "Apex Overlord",
	}
	local petEnToCn = {}
	for cn, en in pairs(petShopMap) do petEnToCn[en:lower()] = cn end

	local petWordCn = {
		dark="黑暗", red="红色", blue="蓝色", green="绿色", yellow="黄色", purple="紫色", orange="橙色",
		white="白色", black="黑色", pink="粉色", golden="黄金", gold="黄金", silver="银色", crimson="赤红",
		azure="蔚蓝", neon="霓虹", ultra="超级", ultimate="终极", grand="大", magic="魔法", enchanted="附魔",
		unstable="不稳定", eternal="永恒", astral="星界", power="能量", electro="电光", lightning="闪电",
		storm="风暴", inferno="地狱火", infernal="地狱火", fire="火焰", dragon="龙", phoenix="凤凰", pheonix="凤凰",
		pegasus="飞马", falcon="猎鹰", bunny="小兔", kitty="小猫", cat="猫", dog="狗", pup="小狗",
		birdie="小鸟", bird="鸟", hedgehog="刺猬", butterfly="蝴蝶", golem="魔像", viking="维京人",
		guardian="守护者", hunter="猎人", king="王", overlord="霸主", lord="领主", beast="兽", penguin="企鹅",
		spirit="灵", wizard="巫师", monster="怪物", samurai="武士", tiger="老虎", wolf="狼", bear="熊",
		phantom="幻影", mirage="幻影", legends="传奇", legend="传奇", mythical="神话", frost="冰霜",
		frostwave="冰波", ice="冰", aura="光环", nova="新星", supernova="超新星", titan="泰坦", demon="恶魔",
		angel="天使", shadow="暗影", cyber="赛博", cybernetic="赛博", robot="机器人", alien="外星人", zero="零度",
		strike="打击", blast="爆炸", core="核心", plasma="等离子", reactor="反应堆", volt="伏特", talon="爪",
		apex="顶峰", rainbow="彩虹", giant="巨型", mega="巨型", megastrike="巨型攻击", baby="幼年", little="小",
		mighty="强大", swift="迅捷", wild="野性", tribal="部落", soul="灵魂", fusion="融合", hell="地狱",
		lava="熔岩", sand="沙", desert="沙漠", jungle="丛林", sensei="老师", leviathan="利维坦",
		entropic="熵", genesis="创世", showdown="对决", aether="以太", tundra="苔原", firecaster="释火者",
		ravager="掠夺者", darkstar="暗星", of="", the="",
	}

	local function petCnName(en)
		local key = en:lower()
		local hit = petEnToCn[key]
		if hit then return hit end
		local out = {}
		for w in en:gmatch("%S+") do
			local cn = petWordCn[w:lower()]
			if cn == nil then table.insert(out, " " .. w .. " ") else table.insert(out, cn) end
		end
		local s = table.concat(out):gsub("%s+", " ")
		s = s:gsub("^%s+", ""):gsub("%s+$", "")
		return s ~= "" and s or en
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
					for _, pet in ipairs(folder:GetChildren()) do table.insert(lines, "[宠]" .. pet.Name) end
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
					for _, aura in ipairs(folder:GetChildren()) do table.insert(lines, "[环]" .. aura.Name) end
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
local autoSell = false

local function getSellList()
	local list = {}
	pcall(function()
		local pf = LP:FindFirstChild("petsFolder")
		if pf then
			for _, folderName in ipairs(petFolders) do
				local folder = pf:FindFirstChild(folderName)
				if folder then
					for _, pet in ipairs(folder:GetChildren()) do table.insert(list, pet.Name) end
				end
			end
		end
	end)
	if #list == 0 then table.insert(list, "无项目") end
	return list
end

local sellDropdown = SellSection:Dropdown({
	Title = "选择售卖", Values = getSellList(), Value = "",
	Callback = function(val) selectedSellItem = val end,
})

SellSection:Button({
	Title = "刷新售卖列表", Color = Color3.fromHex("#C5A15A"),
	Callback = function()
		local list = getSellList()
		local ok2 = pcall(function() sellDropdown:Refresh(list, true) end)
		if not ok2 then WindUI:Notify({ Title = "售卖列表", Content = table.concat(list, "\n") }) end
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

local function setKeyCardVisible(visible)
    if not alive or verifying or bootActive or phase ~= "key" then return end
    keyCardVisible = visible
    if visible then
        Stage.Visible = true
        Backdrop.Visible = true
        tween(Backdrop, TweenInfo.new(0.28, Enum.EasingStyle.Quint), { BackgroundTransparency = 0.52 })
        tween(CardScale, TweenInfo.new(0.38, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
        setBlurVisible(true)
    else
        tween(Backdrop, TweenInfo.new(0.24, Enum.EasingStyle.Quint), { BackgroundTransparency = 1 })
        tween(CardScale, TweenInfo.new(0.22, Enum.EasingStyle.Quint), { Scale = 0.88 })
        setBlurVisible(false)
        task.delay(0.24, function()
            if alive and phase == "key" and not keyCardVisible then
                Stage.Visible = false
                Backdrop.Visible = false
            end
        end)
    end
end

local function setMainVisible(visible)
    if not alive or phase ~= "main" or not MainWrap then return end
    mainVisible = visible
    if visible then
        MainWrap.Visible = true
        Backdrop.Visible = true
        tween(Backdrop, TweenInfo.new(0.28, Enum.EasingStyle.Quint), { BackgroundTransparency = 0.62 })
        tween(MainScale, TweenInfo.new(0.36, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
            Scale = MainScale:GetAttribute("TargetScale") or 1,
        })
        setBlurVisible(true)
    else
        tween(Backdrop, TweenInfo.new(0.22, Enum.EasingStyle.Quint), { BackgroundTransparency = 1 })
        tween(MainScale, TweenInfo.new(0.20, Enum.EasingStyle.Quint), {
            Scale = (MainScale:GetAttribute("TargetScale") or 1) * 0.88,
        })
        setBlurVisible(false)
        task.delay(0.22, function()
            if alive and phase == "main" and not mainVisible and MainWrap then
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
        BackgroundTransparency = 0.22,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        ZIndex = 7,
    }, MainWrap)
    addCorner(MainCard, 26)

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
    make("TextLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Text = "29",
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextColor3 = COLORS.TextPrimary,
        ZIndex = 14,
    }, BrandIcon)

    make("TextLabel", {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 54, 0.5, 0),
        Size = UDim2.fromOffset(180, 20),
        BackgroundTransparency = 1,
        Text = CONFIG.Title,
        Font = Enum.Font.GothamBold,
        TextSize = 15,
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
        Font = Enum.Font.GothamMedium,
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
        Font = Enum.Font.GothamMedium,
        TextSize = 18,
        TextColor3 = COLORS.TextSecondary,
        AutoButtonColor = false,
        ZIndex = 15,
    }, TopBar)
    addCorner(ExitBtn, 14)
    addStroke(ExitBtn, Color3.fromRGB(255, 255, 255), 1, 0.74)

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
            t.Page.Visible = isSel
            tween(t.Btn, TweenInfo.new(0.22, Enum.EasingStyle.Quint), {
                BackgroundTransparency = isSel and 0.82 or 1,
                TextColor3 = isSel and COLORS.TextPrimary or COLORS.TextSecondary,
            })
            tween(t.Stroke, TweenInfo.new(0.22), {
                Transparency = isSel and 0.58 or 1,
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
            Font = Enum.Font.GothamMedium,
            TextSize = 13,
            TextColor3 = COLORS.TextSecondary,
            AutoButtonColor = false,
            LayoutOrder = order,
            ZIndex = 12,
        }, Sidebar)
        addCorner(btn, 12)
        local st = addStroke(btn, Color3.fromRGB(255, 255, 255), 1, 1)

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
        bind(btn.MouseButton1Click, function()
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
            Font = Enum.Font.GothamMedium,
            TextSize = 13,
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
                Font = Enum.Font.Gotham,
                TextSize = 11,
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
        addStroke(btn, Color3.fromRGB(255, 255, 255), 1, 0.78)
        make("TextLabel", {
            Position = UDim2.new(0, 14, 0, desc and 9 or 0),
            Size = UDim2.new(1, -28, 0, desc and 20 or 40),
            BackgroundTransparency = 1,
            Text = title,
            Font = Enum.Font.GothamMedium,
            TextSize = 13,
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
                Font = Enum.Font.Gotham,
                TextSize = 11,
                TextColor3 = COLORS.TextMuted,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 14,
            }, btn)
        end
        bind(btn.MouseEnter, function()
            tween(btn, TweenInfo.new(0.15), { BackgroundTransparency = 0.82 })
        end)
        bind(btn.MouseLeave, function()
            tween(btn, TweenInfo.new(0.15), { BackgroundTransparency = 0.89 })
        end)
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
            Font = Enum.Font.GothamMedium,
            TextSize = 13,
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
                Font = Enum.Font.Gotham,
                TextSize = 11,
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
        bind(track.MouseButton1Click, function()
            state = not state
            tween(track, TweenInfo.new(0.22, Enum.EasingStyle.Quint), { BackgroundTransparency = state and 0.22 or 0.84 })
            tween(thumb, TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
                Position = state and UDim2.new(0, 22, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
            })
            if onChange then onChange(state) end
        end)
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
            Font = Enum.Font.GothamMedium,
            TextSize = 13,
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
            Font = Enum.Font.GothamBold,
            TextSize = 12,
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
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                sliding = false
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
                Font = Enum.Font.GothamBold,
                TextSize = 11,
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
                Font = Enum.Font.GothamMedium,
                TextSize = 13,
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
                Font = Enum.Font.Gotham,
                TextSize = 11,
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
                Font = Enum.Font.GothamMedium,
                TextSize = 13,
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
                    Font = Enum.Font.Gotham,
                    TextSize = 11,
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
                Font = Enum.Font.GothamMedium,
                TextSize = 13,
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
                    Font = Enum.Font.Gotham,
                    TextSize = 10,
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
                Font = Enum.Font.Gotham,
                TextSize = 12,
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
            local values = type(opts.Values) == "table" and opts.Values or {}
            local selected = opts.Value or values[1] or ""
            local expanded = false

            local wrap = make("Frame", {
                Size = UDim2.new(1, 0, 0, 44),
                AutomaticSize = Enum.AutomaticSize.Y,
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
                Text = tostring(opts.Title or "选择"),
                Font = Enum.Font.GothamMedium,
                TextSize = 13,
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
                Font = Enum.Font.Gotham,
                TextSize = 11,
                TextColor3 = COLORS.TextSecondary,
                TextXAlignment = Enum.TextXAlignment.Right,
                TextTruncate = Enum.TextTruncate.AtEnd,
                ZIndex = 15,
            }, header)
            local arrow = make("TextLabel", {
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -12, 0.5, 0),
                Size = UDim2.fromOffset(14, 14),
                BackgroundTransparency = 1,
                Text = "▾",
                Font = Enum.Font.GothamBold,
                TextSize = 12,
                TextColor3 = COLORS.TextMuted,
                ZIndex = 15,
            }, header)

            local listFrame = make("Frame", {
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundTransparency = 1,
                Visible = false,
                LayoutOrder = 2,
                ZIndex = 14,
            }, wrap)
            make("UIListLayout", {
                Padding = UDim.new(0, 4),
                SortOrder = Enum.SortOrder.LayoutOrder,
            }, listFrame)
            make("UIPadding", {
                PaddingTop = UDim.new(0, 2),
                PaddingBottom = UDim.new(0, 8),
                PaddingLeft = UDim.new(0, 10),
                PaddingRight = UDim.new(0, 10),
            }, listFrame)

            local function rebuildOptions(newVals)
                for _, ch in ipairs(listFrame:GetChildren()) do
                    if ch:IsA("TextButton") then
                        ch:Destroy()
                    end
                end
                values = type(newVals) == "table" and newVals or {}
                for idx, v in ipairs(values) do
                    local label = tostring(v)
                    local optBtn = make("TextButton", {
                        Size = UDim2.new(1, 0, 0, 28),
                        BackgroundColor3 = Color3.fromRGB(255, 255, 255),
                        BackgroundTransparency = (label == tostring(selected)) and 0.80 or 0.94,
                        BorderSizePixel = 0,
                        Text = label,
                        Font = Enum.Font.Gotham,
                        TextSize = 11,
                        TextColor3 = COLORS.TextPrimary,
                        AutoButtonColor = false,
                        LayoutOrder = idx,
                        ZIndex = 15,
                    }, listFrame)
                    addCorner(optBtn, 8)
                    bind(optBtn.MouseButton1Click, function()
                        selected = v
                        selLbl.Text = label
                        expanded = false
                        listFrame.Visible = false
                        arrow.Text = "▾"
                        rebuildOptions(values)
                        if type(opts.Callback) == "function" then
                            pcall(opts.Callback, v)
                        end
                    end)
                end
            end

            rebuildOptions(values)

            bind(header.MouseButton1Click, function()
                expanded = not expanded
                listFrame.Visible = expanded
                arrow.Text = expanded and "▴" or "▾"
            end)

            local ddObj = {}
            function ddObj:Refresh(newList)
                rebuildOptions(newList)
            end
            function ddObj:Set(v)
                selected = v
                selLbl.Text = tostring(v or "")
                rebuildOptions(values)
            end
            function ddObj:Select(v)
                selected = v
                selLbl.Text = tostring(v or "")
                rebuildOptions(values)
            end
            return ddObj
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
    tween(Backdrop, TweenInfo.new(0.32, Enum.EasingStyle.Quint), { BackgroundTransparency = 0.62 })
    tween(MainScale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = targetS })
end

bind(IslandToggleBtn.MouseButton1Click, function()
    if verifying or bootActive or draggingMain then return end
    if phase == "key" then
        setKeyCardVisible(not keyCardVisible)
    elseif phase == "main" then
        setMainVisible(not mainVisible)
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
    VerifyBtn.Text = "正在验证…"
    islandResetToken = islandResetToken + 1
    setIslandProgressMode(true)
    showLoadingOverlay(true)

    task.spawn(function()
        local function animateTo(fromP, toP, duration, titleText, subText, accentColor)
            local steps = math.max(1, math.floor(duration / 0.04))
            for s = 1, steps do
                if not alive then return false end
                local alpha = s / steps
                local eased = 1 - (1 - alpha) * (1 - alpha)
                local cur = fromP + (toP - fromP) * eased
                updateLoadingVisual(cur, titleText, subText, accentColor)
                task.wait(duration / steps)
            end
            return alive
        end

        if not animateTo(0, 32, 0.42, "正在连接验证服务…", "建立安全会话", nil) then return end
        if not animateTo(32, 68, 0.48, "正在校验卡密凭证…", "检查权限与有效性", nil) then return end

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
            if not animateTo(68, 100, 0.36, msg, "验证通过", COLORS.Success) then return end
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
                local steps = math.max(1, math.floor(duration / 0.05))
                for s = 1, steps do
                    if not alive then return false end
                    local alpha = s / steps
                    local eased = 1 - (1 - alpha) * (1 - alpha)
                    local cur = fromP + (toP - fromP) * eased
                    updateBootVisual(cur, statusText, accentColor)
                    task.wait(duration / steps)
                end
                return alive
            end

            if not animateBootTo(0, 22, 0.85, "正在拉取核心组件…", nil) then return end
            if not animateBootTo(22, 46, 0.95, "正在解密运行环境…", nil) then return end
            if not animateBootTo(46, 70, 0.95, "正在初始化界面与主题…", nil) then return end
            if not animateBootTo(70, 90, 0.95, "正在同步配置与模块…", nil) then return end
            if not animateBootTo(90, 100, 0.70, "完成最后准备，即将进入主脚本…", COLORS.Success) then return end

            BootPillText.Text = "READY"
            BootPillText.TextColor3 = COLORS.Success
            BootPct.Text = "100%"
            BootPct.TextColor3 = COLORS.Success
            BootSub.Text = "脚本加载完成，正在进入主界面"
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

    RimGradient.Rotation = (elapsed * 11) % 360
    IslandRimGrad.Rotation = (elapsed * -14) % 360

    local pulse = (math.sin(elapsed * 2.6) + 1) * 0.5
    IslandDotGlow.BackgroundTransparency = 0.60 + pulse * 0.28
    local glowSz = 13 + pulse * 5
    IslandDotGlow.Size = UDim2.fromOffset(glowSz, glowSz)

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
        local gs = 104 + bp * 12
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
