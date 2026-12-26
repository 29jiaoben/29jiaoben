local CONFIG = {
    Title = "29HUB",
    Subtitle = "偷取动漫卡包 · 请输入卡密使用脚本",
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
local ISLAND_MAIN_TEXT = CONFIG.Title .. " · 偷取动漫卡包"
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
    if activeStealController and type(activeStealController.Stop) == "function" then
        pcall(activeStealController.Stop)
    end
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

local activeStealController

local function runStealCards(Window, WindUI)
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local HttpService = game:GetService("HttpService")
    local Stats = game:GetService("Stats")
    local player = LocalPlayer
    local LP = LocalPlayer
    local RS = ReplicatedStorage
    local UIS = UserInputService
    local run = RunService
    local MovementRunService = RunService
    local env = type(getgenv) == "function" and getgenv() or _G
    local previous = env.Hub29StealCard
    if previous and type(previous.Stop) == "function" then
        pcall(previous.Stop)
    end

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

local CONFIG = {
	Stage = 1,
	TweenSpeed = 100,
	MinTweenSpeed = 20,
	MaxTweenSpeed = 150,
	PickupAckTimeout = 2.5,
	MinTweenDuration = 0.60,
	PickupDistance = 4,
	PickupTimeout = 8,
	PromptRefreshTimeout = 2,
	CarryConfirmTime = 0.35,
	EmptyConfirmTime = 0.65,
	MovementCorrectionTolerance = 8,
	RecoveryDelay = 2,
	MoveTolerance = 3,
	ReturnTimeout = 5,
	ArrivalTolerance = 10,
	DeliverySettleTime = 1.0,
	DeliveryStableTime = 0.35,
	DeliverySettleTimeout = 4,
	RetryDelay = 0.25,
	SafeZone = CFrame.new(1196.72034, 67.0762939, -372.415588, -1, 0, 0, 0, 1, 0, 0, 0, -1),
	SafeZoneHeightOffset = 0,
	TreadmillSearchInterval = 1,
	TreadmillSeatOffset = 2.5,
	TreadmillArrivalRadius = 1.5,
	TreadmillExitRadius = 8,
	TreadmillSettleTime = 0.5,
	BoostScanInterval = 0.08,
}

local running = false
local requested = false
local treadmillRequested = false
local boostEnabled = false
local placeRequested = false
local equipRequested = false
local upgradeRequested = false
local adaptiveSpeed = false
local disposed = false

local boostSeen = setmetatable({}, { __mode = "k" })
local pendingBoost
local boostDiagnosticKey = ""
local lastBoostScan = 0
local lastBoostStatus = "等待TAP"
local treadmillArrived = false
local treadmillRoot
local treadmillArrivedAt = 0

local statusObj, treadmillStatusObj, placeStatusObj, equipStatusObj, upgradeStatusObj
local lastText = setmetatable({}, { __mode = "k" })
local function setStatus(obj, text)
	if not obj or lastText[obj] == text then return end
	lastText[obj] = text
	pcall(function() obj:SetDesc(text) end)
end
local function publish(message) setStatus(statusObj, message) end
local function publishTreadmill(message) setStatus(treadmillStatusObj, message) end

local activeTween, activePrompt
local recoveryUntil = 0
local controller = {}
local disconnectPackWatch = function() end
env.Hub29StealCard = controller

local lastLog = {}
local function log(message)
	print("[29HUB偷取卡包] " .. tostring(message))
end
local function report(key, message)
	local now = os.clock()
	if not lastLog[key] or now - lastLog[key] >= 8 then
		lastLog[key] = now
		warn("[29HUB偷取卡包] " .. tostring(message))
	end
end

local function releasePrompt()
	local prompt = activePrompt
	activePrompt = nil
	if prompt then pcall(function() prompt:InputHoldEnd() end) end
end

local function pauseWorker()
	requested = false
	running = false
	if activeTween then pcall(function() activeTween:Cancel() end) end
	releasePrompt()
	publish("空闲")
end

function controller.Stop()
	if disposed then return end
	disposed = true
	placeRequested = false
	equipRequested = false
	upgradeRequested = false
	treadmillRequested = false
	boostEnabled = false
	disconnectPackWatch()
	pauseWorker()
	pcall(function() Window:Destroy() end)
end

function controller.SetStage(stage)
	assert(type(stage) == "number" and stage >= 1 and stage % 1 == 0, "关卡必须是正整数")
	CONFIG.Stage = stage
	log("已选择第" .. stage .. "关")
end

function controller.SetTweenSpeed(value)
	local number = tonumber(value)
	if not number or number ~= number or number == math.huge or number == -math.huge then
		return CONFIG.TweenSpeed, false
	end
	CONFIG.TweenSpeed = math.clamp(math.floor(number + 0.5), CONFIG.MinTweenSpeed, CONFIG.MaxTweenSpeed)
	return CONFIG.TweenSpeed, true
end

local function root()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then return nil end
	return character:FindFirstChild("HumanoidRootPart")
end

local function stageFolder()
	local gameFolder = workspace:FindFirstChild("Game")
	local packs = gameFolder and gameFolder:FindFirstChild("Packs")
	local stage = packs and packs:FindFirstChild("Stage" .. CONFIG.Stage)
	return stage and stage:FindFirstChild("SpawnedPacks")
end

local function promptPosition(prompt)
	if not prompt or not prompt.Parent then return nil end
	local parent = prompt.Parent
	if parent:IsA("Attachment") then return parent.WorldPosition end
	if parent:IsA("BasePart") then return parent.Position end
	if parent:IsA("Model") then return parent:GetPivot().Position end
	return nil
end

local function getPrompt(model)
	for _, item in ipairs(model:GetDescendants()) do
		if item:IsA("ProximityPrompt") and item.Enabled and item.Name == "StealPrompt" then
			return item
		end
	end
end

local watchedFolder, packConnections = nil, {}
local spawnRevision = 0
local freshPacks = setmetatable({}, { __mode = "k" })

local function directPack(instance, folder)
	while instance and instance.Parent ~= folder do instance = instance.Parent end
	if instance and instance:IsA("Model") and instance.Name ~= "PackAreaRock" then return instance end
end

local function markPack(model)
	if not model then return end
	freshPacks[model] = true
	spawnRevision = spawnRevision + 1
end

disconnectPackWatch = function()
	for _, connection in ipairs(packConnections) do connection:Disconnect() end
	table.clear(packConnections)
	table.clear(freshPacks)
	watchedFolder = nil
end

local function watchPacks(folder)
	if watchedFolder == folder then return end
	disconnectPackWatch()
	watchedFolder = folder
	if not folder then return end
	table.insert(packConnections, folder.ChildAdded:Connect(function(child)
		if not disposed and watchedFolder == folder then markPack(directPack(child, folder)) end
	end))
	table.insert(packConnections, folder.DescendantAdded:Connect(function(item)
		if not disposed and watchedFolder == folder and item:IsA("ProximityPrompt") and item.Name == "StealPrompt" then
			markPack(directPack(item, folder))
		end
	end))
	table.insert(packConnections, folder.ChildRemoved:Connect(function(child)
		freshPacks[child] = nil
	end))
end

local function choosePack(folder, hrp)
	local bestModel, bestPrompt, bestDistance = nil, nil, math.huge
	local bestFresh = false
	local bestHeight = -math.huge
	for _, model in ipairs(folder:GetChildren()) do
		if model:IsA("Model") and model.Name ~= "PackAreaRock" then
			local prompt = getPrompt(model)
			local pos = promptPosition(prompt)
			if pos then
				local distance = (hrp.Position - pos).Magnitude
				local fresh = freshPacks[model] == true
				local proxy = model:FindFirstChild("ProxyPart")
				local height = proxy and proxy:IsA("BasePart") and proxy.Position.Y or pos.Y
				if not bestModel or (fresh and not bestFresh) or (fresh == bestFresh and (height > bestHeight + 0.1 or (math.abs(height - bestHeight) <= 0.1 and distance < bestDistance))) then
					bestModel, bestPrompt, bestDistance = model, prompt, distance
					bestFresh, bestHeight = fresh, height
				end
			end
		end
	end
	return bestModel, bestPrompt
end

local speedCurve = {{0,16},{10,18.8},{10000,36.27},{40000,64.25},{170000,84.97},{700000,101.55},{2500000,117.1},{18000000,134.72},{700000000,157.51},{2500000000,207.25},{10000000000,214},{100000000000,228},{1000000000000,250},{10000000000000,265},{100000000000000,280},{1000000000000000,295},{10000000000000000,310},{100000000000000000,325},{1000000000000000000,340}}
local speedUnits = { K = 1e3, M = 1e6, B = 1e9, T = 1e12, QA = 1e15, QI = 1e18 }

local function earnedSpeed()
	local stats = player:FindFirstChild("leaderstats")
	local stat = stats and stats:FindFirstChild("Speed")
	if not stat then return nil end
	local value = stat.Value
	local number = tonumber(value)
	if not number and type(value) == "string" then
		local cleaned = value:gsub("[,%s]", ""):upper()
		local amount, unit = cleaned:match("^([%d%.]+)(%a+)$")
		number = tonumber(cleaned) or (tonumber(amount) and speedUnits[unit] and tonumber(amount) * speedUnits[unit])
	end
	if not number or number ~= number or number < 0 then return nil end
	for i = 1, #speedCurve - 1 do
		local a, b = speedCurve[i], speedCurve[i + 1]
		if number <= b[1] then return a[2] + (b[2] - a[2]) * math.clamp((number - a[1]) / (b[1] - a[1]), 0, 1) end
	end
	return 340
end

local function tweenTo(destination, speed, onStep)
	local hrp = root()
	if not running or not hrp then return false, "interrupted" end
	local origin = hrp.CFrame
	local distance = (origin.Position - destination.Position).Magnitude
	if distance <= 0.25 then return true end
	local goal = CFrame.new(destination.Position) * origin.Rotation
	local rate = math.clamp(speed or CONFIG.TweenSpeed, CONFIG.MinTweenSpeed, CONFIG.MaxTweenSpeed)
	if adaptiveSpeed then
		local earned = earnedSpeed()
		if earned then rate = math.min(rate, math.max(16, earned)) end
	end
	local duration = math.max(CONFIG.MinTweenDuration, distance / rate)
	local proxy = Instance.new("CFrameValue")
	proxy.Value = origin
	local tween = TweenService:Create(proxy, TweenInfo.new(duration, Enum.EasingStyle.Linear), { Value = goal })
	activeTween = tween
	local lastWritten = origin.Position
	local deadline = os.clock() + duration + 5
	local function finish(ok2, reason)
		if tween.PlaybackState ~= Enum.PlaybackState.Completed then tween:Cancel() end
		if activeTween == tween then activeTween = nil end
		proxy:Destroy()
		return ok2, reason
	end
	tween:Play()
	while running and root() == hrp and os.clock() < deadline do
		local dt = MovementRunService.Heartbeat:Wait()
		if not running or root() ~= hrp or tween.PlaybackState == Enum.PlaybackState.Cancelled then
			return finish(false, "interrupted")
		end
		if onStep then
			local proceed, reason = onStep()
			if not proceed then return finish(reason == "in_range", reason or "state_changed") end
		end
		local actual = hrp.Position
		if (actual - lastWritten).Magnitude > CONFIG.MovementCorrectionTolerance then
			recoveryUntil = os.clock() + CONFIG.RecoveryDelay
			report("position_jump", "检测到外部位置变动，已取消移动。")
			return finish(false, "position_changed")
		end
		local delta = proxy.Value.Position - actual
		local maxStep = rate * math.clamp(dt or 0, 0, 0.10)
		if delta.Magnitude > maxStep and delta.Magnitude > 0 then
			delta = delta.Unit * maxStep
		end
		if delta.Magnitude > 0 then
			local nextPosition = actual + delta
			hrp.CFrame = CFrame.new(nextPosition) * origin.Rotation
			lastWritten = nextPosition
		else
			lastWritten = actual
		end
		if tween.PlaybackState == Enum.PlaybackState.Completed and (hrp.Position - goal.Position).Magnitude <= 0.25 then
			return finish(true)
		end
	end
	return finish(false, "interrupted")
end

local serverData
local function loadState()
	if serverData then return true end
	local sharedF = RS:FindFirstChild("Shared")
	local modules = sharedF and sharedF:FindFirstChild("Modules")
	local receiver = modules and modules:FindFirstChild("DataReceiver")
	local module = receiver and receiver:FindFirstChild("ServerData")
	if not module then return false end
	local ok2, result = pcall(require, module)
	if ok2 and type(result) == "table" and type(result.Get) == "function" then serverData = result end
	return serverData ~= nil
end

local function carrying()
	if not loadState() then return nil end
	local ok2, state = pcall(serverData.Get, "Stealing")
	if not ok2 then return nil end
	if state == nil then return false end
	if type(state) ~= "table" then return nil end
	local entry = state[tostring(player.UserId)]
	if entry == nil or entry == false then return false end
	if type(entry) ~= "table" or entry.Id == nil then return nil end
	return true, tostring(entry.Id)
end

local function waitForState(expected, timeout, stableTime)
	local deadline = os.clock() + timeout
	local confirmedSince, confirmedId
	local hrp = root()
	repeat
		if not running or not hrp or root() ~= hrp then return false end
		local state, id = carrying()
		if state == expected then
			if not confirmedSince or confirmedId ~= id then
				confirmedSince, confirmedId = os.clock(), id
			end
			if os.clock() - confirmedSince >= (stableTime or 0) then return true, id end
		else
			confirmedSince, confirmedId = nil, nil
		end
		MovementRunService.Heartbeat:Wait()
	until os.clock() >= deadline
	return false
end

local function approach(prompt)
	local hrp, pos = root(), promptPosition(prompt)
	if not hrp or not pos then return false end
	local offset = hrp.Position - pos
	local horizontal = Vector3.new(offset.X, 0, offset.Z)
	if horizontal.Magnitude < 0.01 then horizontal = Vector3.new(0, 0, 1) end
	local distance = math.min(CONFIG.PickupDistance, math.max(0.5, prompt.MaxActivationDistance * 0.5))
	local target = pos + horizontal.Unit * distance
	if offset.Magnitude <= math.min(prompt.MaxActivationDistance * 0.8, distance + 2) then return true end
	return tweenTo(CFrame.new(target), CONFIG.TweenSpeed, function()
		if carrying() ~= false then return false, "state_changed" end
		local currentPos = promptPosition(prompt)
		if not currentPos or not prompt.Enabled then return false, "target_changed" end
		if (hrp.Position - currentPos).Magnitude <= math.min(prompt.MaxActivationDistance * 0.8, distance + 2) then
			return false, "in_range"
		end
		return true
	end)
end

local function holdPrompt(prompt)
	local hrp, pos = root(), promptPosition(prompt)
	if not running or not hrp or not pos or not prompt.Enabled then return false end
	if (hrp.Position - pos).Magnitude > prompt.MaxActivationDistance then
		report("distance", "移动后仍在交互范围之外。")
		return false
	end
	local state = carrying()
	if state == true then return waitForState(true, CONFIG.PickupTimeout, CONFIG.CarryConfirmTime) end
	if state ~= false then return false end
	activePrompt = prompt
	local holdDuration = math.max(0, prompt.HoldDuration)
	local ok2, err = pcall(function() prompt:InputHoldBegin() end)
	if not ok2 then
		releasePrompt()
		report("prompt", "执行器不支持长按交互：" .. tostring(err))
		return false
	end
	local deadline = os.clock() + holdDuration + 0.25
	while running and root() == hrp and os.clock() < deadline do
		if carrying() == true then break end
		local currentPos = promptPosition(prompt)
		if not currentPos or not prompt.Enabled or (hrp.Position - currentPos).Magnitude > prompt.MaxActivationDistance then break end
		MovementRunService.Heartbeat:Wait()
	end
	releasePrompt()
	if not running or root() ~= hrp then return false end
	publish("确认拾取中")
	return waitForState(true, CONFIG.PickupAckTimeout, CONFIG.CarryConfirmTime)
end

local function settleAfterDelivery(hrp)
	local start = os.clock()
	local last = hrp.Position
	local stableSince = start
	while running and root() == hrp do
		local now = os.clock()
		local current = hrp.Position
		if (current - last).Magnitude > 0.75 then
			stableSince = now
		end
		last = current
		if now - start >= CONFIG.DeliverySettleTime and now - stableSince >= CONFIG.DeliveryStableTime then
			return true
		end
		if now - start >= CONFIG.DeliverySettleTimeout then return false end
		MovementRunService.Heartbeat:Wait()
	end
	return false
end

local function returnToSafeZone()
	if not running then return end
	local confirmed, carryId = waitForState(true, CONFIG.PickupTimeout, CONFIG.CarryConfirmTime)
	if not confirmed then
		publish("拾取未确认")
		return
	end
	local hrp = root()
	if not hrp then return end
	local decorations = workspace:FindFirstChild("Decorations")
	local folder = decorations and decorations:FindFirstChild("Idk")
	local safe = folder and folder:FindFirstChild("SafeZone")
	local target = (safe and safe:IsA("BasePart") and safe.CFrame * CFrame.new(0, 0, 5) or CONFIG.SafeZone) + Vector3.new(0, CONFIG.SafeZoneHeightOffset, 0)
	publish("返回安全区")
	log("已确认携带卡包，正在返回安全区")
	local clearedDistance
	local function observeCarry()
		if root() ~= hrp then return false, "interrupted" end
		local state, id = carrying()
		if state == false then
			clearedDistance = (hrp.Position - target.Position).Magnitude
			return false, "carry_cleared"
		end
		if state ~= true or id ~= carryId then return false, "state_changed" end
		return true
	end
	if (hrp.Position - target.Position).Magnitude > CONFIG.MoveTolerance then
		local reached, reason = tweenTo(target, CONFIG.TweenSpeed, observeCarry)
		if not running or root() ~= hrp then return end
		if not reached and reason ~= "carry_cleared" then
			publish("返回未完成")
			report("position", "返回途中被打断。")
			return
		end
	end
	if clearedDistance == nil then
		publish("在安全区等待")
		if not waitForState(false, CONFIG.ReturnTimeout) then
			report("return", "携带状态没有清除。")
			return
		end
		if not running or root() ~= hrp then return end
		clearedDistance = (hrp.Position - target.Position).Magnitude
	end
	if clearedDistance <= CONFIG.ArrivalTolerance then
		publish("交付稳定中")
		log("已在安全区附近交付")
	else
		publish("携带结束 - 稳定中")
		report("carry_ended", "携带状态在距离目标 " .. string.format("%.1f", clearedDistance) .. " 处结束，未确认交付。")
	end
	if not settleAfterDelivery(hrp) then
		if running then publish("位置稳定中 - 稍后重试") end
		return
	end
	if not running then return end
	publish(clearedDistance <= CONFIG.ArrivalTolerance and "已到达安全区" or "携带结束")
end

local lastFolder
local function refreshPrompt(model, folder)
	local deadline = os.clock() + CONFIG.PromptRefreshTimeout
	repeat
		if not running or not model:IsDescendantOf(folder) or stageFolder() ~= folder then return nil end
		if carrying() ~= false then return nil end
		local prompt = getPrompt(model)
		if prompt and promptPosition(prompt) then return prompt end
		MovementRunService.Heartbeat:Wait()
	until os.clock() >= deadline
	return nil
end

local function cycle()
	local hrp = root()
	if not hrp then publish("等待角色加载"); report("character", "等待角色加载。"); return false end
	if os.clock() < recoveryUntil then publish("移动暂停 - 稳定中"); return false end
	if recoveryUntil > 0 then
		if not settleAfterDelivery(hrp) then return false end
		recoveryUntil = 0
	end
	local state = carrying()
	if state == nil then publish("等待数据"); report("state", "携带状态数据不可用，不会尝试拾取。"); return false end
	if state then returnToSafeZone(); return false end
	if not waitForState(false, CONFIG.PickupTimeout, CONFIG.EmptyConfirmTime) then return false end
	local folder = stageFolder()
	watchPacks(folder)
	if not folder then
		publish("等待关卡加载")
		report("stage", "未加载: Workspace.Game.Packs.Stage" .. CONFIG.Stage .. ".SpawnedPacks")
		return false
	end
	if folder ~= lastFolder then lastFolder = folder; log("关卡已定位: " .. folder:GetFullName()) end
	local model, prompt = choosePack(folder, hrp)
	if not model then publish("等待卡包刷新"); report("pack", "所选关卡没有可偷取的卡包。"); return false end
	freshPacks[model] = nil
	local attempt = 0
	while running do
		attempt = attempt + 1
		if not running or root() ~= hrp or stageFolder() ~= folder then return false end
		state = carrying()
		if state == true then returnToSafeZone(); return true end
		if state ~= false then return false end
		if not model:IsDescendantOf(folder) then break end
		prompt = refreshPrompt(model, folder)
		if not prompt then
			if carrying() == true then returnToSafeZone(); return true end
			break
		end
		publish("前往卡包")
		log("前往 " .. model.Name .. " (第" .. attempt .. "次)")
		local approached, reason = approach(prompt)
		if reason == "position_changed" then
			publish("移动暂停 - 位置被改变")
			return false
		end
		if not running or root() ~= hrp or stageFolder() ~= folder then return false end
		state = carrying()
		if state == true then returnToSafeZone(); return true end
		if state ~= false then return false end
		if approached and model:IsDescendantOf(folder) then
			local currentPrompt = getPrompt(model)
			if currentPrompt then
				publish("拾取中 (第" .. attempt .. "次)")
				log("长按偷取 " .. tostring(currentPrompt.HoldDuration) .. " 秒")
				if holdPrompt(currentPrompt) then returnToSafeZone(); return true end
			end
		end
		if not running or root() ~= hrp then return false end
		state = carrying()
		if state == true then returnToSafeZone(); return true end
		if state ~= false then return false end
		publish("拾取重试 " .. attempt)
		MovementRunService.Heartbeat:Wait()
	end
	if not running then return false end
	if carrying() == true then returnToSafeZone(); return true end
	if carrying() ~= false then return false end
	freshPacks[model] = nil
	publish("检查下一个卡包")
	report("pickup", "目标已不可用，检查其他卡包。")
	return true
end

local function isTraining()
	local value = player:GetAttribute("TrainingOnTreadmill")
	return value == true or (type(value) == "string" and value:match("^Level[1-9]%d*$") ~= nil)
end

local function resetBoost()
	table.clear(boostSeen)
	pendingBoost = nil
	boostDiagnosticKey = ""
	lastBoostScan = 0
	lastBoostStatus = "等待TAP"
end

local function visibleBoostObject(object, gui)
	local current = object
	while current and current ~= gui do
		if current:IsA("GuiObject") and not current.Visible then return false end
		if current:IsA("LayerCollector") and not current.Enabled then return false end
		current = current.Parent
	end
	return current == gui and object.AbsoluteSize.X > 1 and object.AbsoluteSize.Y > 1
end

local function clickBoost(button, gui)
	if not visibleBoostObject(button, gui) or not isTraining() then return false, "TAP不可用" end
	if type(getconnections) ~= "function" then return false, "执行器不支持getconnections" end
	local ok2, connections = pcall(getconnections, button.Activated)
	if not ok2 or type(connections) ~= "table" then return false, "无法读取TAP事件" end
	local count = 0
	for _, connection in ipairs(connections) do
		if not boostEnabled or disposed or not isTraining() then break end
		local fired = false
		local success = pcall(function()
			if connection.Enabled ~= false and type(connection.Fire) == "function" then
				connection:Fire()
				fired = true
			end
		end)
		if success and fired then count += 1 end
	end
	if count == 0 then return false, "没有可调用的TAP事件" end
	return true, count
end

local function checkBoostConfirmation()
	if not pendingBoost then return end
	local combo = tonumber(player:GetAttribute("TreadmillCombo")) or 0
	local multiplier = tonumber(player:GetAttribute("TreadmillBoostMultiplier")) or 0
	local boosted = player:GetAttribute("TreadmillBoosted")
	if combo > pendingBoost.combo or multiplier > pendingBoost.multiplier or (boosted == true and pendingBoost.boosted ~= true) then
		lastBoostStatus = "加速状态已提升"
		log(lastBoostStatus .. " | 连击: " .. combo .. " | 倍率: " .. multiplier)
		pendingBoost = nil
	elseif os.clock() >= pendingBoost.deadline then
		lastBoostStatus = "未确认加速"
		log(lastBoostStatus)
		pendingBoost = nil
	end
end

local function scanBoost()
	if not boostEnabled or disposed then return end
	local now = os.clock()
	if now - lastBoostScan < CONFIG.BoostScanInterval then return end
	lastBoostScan = now
	if not isTraining() then
		resetBoost()
		publishTreadmill("等待开始训练")
		return
	end
	checkBoostConfirmation()
	local gui = player:FindFirstChildOfClass("PlayerGui")
	if not gui then return end
	local chosen
	for _, layer in ipairs(gui:GetChildren()) do
		if layer.Name == "UI" then
			local prompt = layer:FindFirstChild("TAPTreadmillBoost")
			local detector = prompt and prompt:FindFirstChild("Detector")
			if detector and detector:IsA("GuiButton") and visibleBoostObject(detector, gui) then
				if chosen then
					publishTreadmill("检测到多个TAP按钮")
					return
				end
				chosen = detector
			end
		end
	end
	for button in pairs(boostSeen) do
		if button ~= chosen then boostSeen[button] = nil end
	end
	if not chosen then
		if not pendingBoost then lastBoostStatus = "等待TAP" end
		boostDiagnosticKey = ""
	elseif not boostSeen[chosen] and not pendingBoost then
		if boostDiagnosticKey ~= "visible" then
			boostDiagnosticKey = "visible"
			log("发现TAP按钮: " .. chosen:GetFullName())
		end
		local before = {
			combo = tonumber(player:GetAttribute("TreadmillCombo")) or 0,
			multiplier = tonumber(player:GetAttribute("TreadmillBoostMultiplier")) or 0,
			boosted = player:GetAttribute("TreadmillBoosted"),
		}
		local success, result = clickBoost(chosen, gui)
		if success then
			boostSeen[chosen] = true
			before.deadline = os.clock() + 1.4
			pendingBoost = before
			lastBoostStatus = "已点击TAP (等待确认)"
			log(lastBoostStatus .. " | 事件数: " .. tostring(result))
			checkBoostConfirmation()
		else
			lastBoostStatus = tostring(result)
			report("boost_input", result)
		end
	end
	publishTreadmill(lastBoostStatus)
end

local treadmillPart
local treadmillTargetPart
local nextTreadmillSearch = 0

local function ownedTreadmillPart(part)
	if not part or not part:IsA("BasePart") or not part:IsDescendantOf(workspace) then return false end
	if part.Name ~= "Seat" and part.Name ~= "TreadmilBox" then return false end
	local node = part
	local inTreadmill = part.Name == "TreadmilBox"
	local owner
	while node and node ~= workspace do
		if node.Name == "PlayerTreadmill" or node.Name == "Treadmil" then inTreadmill = true end
		local value = node:GetAttribute("TreadmillOwnerUserId")
		if value ~= nil and owner == nil then owner = tonumber(value) end
		node = node.Parent
	end
	return inTreadmill and owner == player.UserId
end

local function resolveTreadmill()
	if ownedTreadmillPart(treadmillPart) then return treadmillPart end
	treadmillPart = nil
	local now = os.clock()
	if now < nextTreadmillSearch then return nil end
	nextTreadmillSearch = now + CONFIG.TreadmillSearchInterval
	local seats, boxes = {}, {}
	for _, object in ipairs(workspace:GetDescendants()) do
		if (object.Name == "Seat" or object.Name == "TreadmilBox") and ownedTreadmillPart(object) then
			local list = object.Name == "Seat" and seats or boxes
			table.insert(list, object)
		end
	end
	local candidates = #seats > 0 and seats or boxes
	if #candidates ~= 1 then
		if #candidates > 1 then report("treadmill_ambiguous", "找到多个属于你的跑步机目标，等待唯一目标。") end
		return nil
	end
	treadmillPart = candidates[1]
	log("已找到你的跑步机: " .. treadmillPart:GetFullName())
	return treadmillPart
end

local function treadmillDestination(part)
	local offset = part.Name == "Seat" and CONFIG.TreadmillSeatOffset or 0
	return CFrame.new(part.Position + Vector3.new(0, offset, 0))
end

local function treadmillCycle()
	local hrp = root()
	if not hrp then publishTreadmill("等待角色加载"); return end
	if hrp ~= treadmillRoot then
		treadmillRoot = hrp
		treadmillArrived = false
		treadmillArrivedAt = 0
		treadmillPart = nil
		treadmillTargetPart = nil
		nextTreadmillSearch = 0
	end
	if os.clock() < recoveryUntil then publishTreadmill("移动暂停"); return end
	if recoveryUntil > 0 then
		if not settleAfterDelivery(hrp) then return end
		recoveryUntil = 0
	end
	if isTraining() then
		if not treadmillArrived then treadmillArrivedAt = os.clock() end
		treadmillArrived = true
		if not boostEnabled then publishTreadmill("训练中") end
		return
	end
	local state = carrying()
	if state == nil then publishTreadmill("等待数据"); return end
	if state == true then publishTreadmill("请先送完手上的卡包"); return end
	local part = resolveTreadmill()
	if not part then
		treadmillArrived = false
		treadmillTargetPart = nil
		publishTreadmill("寻找你的跑步机")
		return
	end
	if part ~= treadmillTargetPart then
		treadmillTargetPart = part
		treadmillArrived = false
		treadmillArrivedAt = 0
	end
	local target = treadmillDestination(part)
	local distance = (hrp.Position - target.Position).Magnitude
	if treadmillArrived and distance > CONFIG.TreadmillExitRadius then
		treadmillArrived = false
		treadmillArrivedAt = 0
	end
	if not treadmillArrived then
		if distance > CONFIG.TreadmillArrivalRadius then
			publishTreadmill("前往你的跑步机")
			local reached = tweenTo(target, CONFIG.TweenSpeed, function()
				if not treadmillRequested or carrying() ~= false then return false, "state_changed" end
				if isTraining() then return false, "training_started" end
				if not ownedTreadmillPart(part) or (treadmillDestination(part).Position - target.Position).Magnitude > 2 then
					return false, "target_changed"
				end
				if (hrp.Position - target.Position).Magnitude <= CONFIG.TreadmillArrivalRadius then return false, "in_range" end
				return true
			end)
			if not reached or not running or not treadmillRequested or root() ~= hrp then return end
		end
		if (hrp.Position - target.Position).Magnitude > CONFIG.TreadmillArrivalRadius then return end
		treadmillArrived = true
		treadmillArrivedAt = os.clock()
		log("已到达跑步机，等待开始训练。")
	end
	publishTreadmill("等待开始训练")
	if os.clock() - treadmillArrivedAt >= CONFIG.TreadmillSettleTime and distance > CONFIG.TreadmillArrivalRadius then
		treadmillArrived = false
	end
end

local function remote(group, name)
	local remotes = RS:FindFirstChild("Remotes")
	local folder = remotes and remotes:FindFirstChild(group)
	return folder and folder:FindFirstChild(name)
end

local function invoke(group, name, ...)
	local item = remote(group, name)
	if not item or not item:IsA("RemoteFunction") then return false, "远程不可用: " .. group .. "." .. name end
	return pcall(item.InvokeServer, item, ...)
end

local lastExit = 0
local function leaveTraining()
	if not isTraining() then return true end
	if os.clock() - lastExit >= 1.5 then
		lastExit = os.clock()
		local item = remote("Treadmill", "ExitRequest")
		if item and item:IsA("RemoteEvent") then pcall(item.FireServer, item) end
	end
	return false
end

local function ownedPlot()
	local plots = workspace:FindFirstChild("Plots")
	if not plots then return nil end
	for _, model in ipairs(plots:GetDescendants()) do
		if model.Name == "PlotModel" and tonumber(model:GetAttribute("PlotOwnerUserId")) == player.UserId then return model end
	end
end

local function ownedPack()
	local function find(container)
		if not container then return nil end
		for _, item in ipairs(container:GetChildren()) do
			if item:IsA("Tool") and item:GetAttribute("CardIsPack") == true and item:GetAttribute("PackId") ~= nil then return item end
		end
	end
	return find(player.Character) or find(player:FindFirstChild("Backpack"))
end

local nextPlace = 0
local function placeCycle()
	if not placeRequested or disposed then return false end
	if carrying() ~= false then setStatus(placeStatusObj, "等待送达"); return false end
	local pack = ownedPack()
	if not pack then setStatus(placeStatusObj, "没有可放置的卡包"); return false end
	if os.clock() < nextPlace then return true end
	local plot = ownedPlot()
	local ground = plot and plot:FindFirstChild("Ground1")
	if not ground or not ground:IsA("BasePart") then setStatus(placeStatusObj, "自己的地块未加载"); nextPlace = os.clock() + 2; return true end
	local hrp = root()
	if not hrp then return true end
	local size = ground.Size
	local position = ground.CFrame:PointToWorldSpace(Vector3.new((math.random() - .5) * size.X, size.Y / 2, (math.random() - .5) * size.Z))
	setStatus(placeStatusObj, "前往地块")
	local reached = tweenTo(CFrame.new(position + Vector3.new(0, 3, 0)), CONFIG.TweenSpeed, function()
		return placeRequested and not disposed and root() == hrp and ownedPlot() == plot and ground.Parent ~= nil and pack.Parent ~= nil and carrying() == false
	end)
	nextPlace = os.clock() + 1
	if not reached or not running or not placeRequested or disposed or root() ~= hrp or ownedPlot() ~= plot then return true end
	local character = player.Character
	local backpack = player:FindFirstChild("Backpack")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if pack.Parent == backpack and humanoid then humanoid:EquipTool(pack); task.wait(.2) end
	if not placeRequested or disposed or root() ~= hrp or ownedPlot() ~= plot or pack.Parent ~= character then return true end
	local id = pack:GetAttribute("PackId")
	if id == nil then return true end
	setStatus(placeStatusObj, "放置卡包中")
	local ok2, result = invoke("Packs", "PlaceOwned", { Position = position, PackId = id })
	if not ok2 or result == false then
		setStatus(placeStatusObj, "放置被拒绝")
		report("place", result)
		nextPlace = os.clock() + 3
	else
		setStatus(placeStatusObj, "已请求放置")
		nextPlace = os.clock() + 2
	end
	return true
end

local function upgradeAura()
	local sharedF = RS:FindFirstChild("Shared")
	local configs = sharedF and sharedF:FindFirstChild("Configs")
	local module = configs and configs:FindFirstChild("AurasConfig")
	if not module then return false end
	local ok2, config = pcall(require, module)
	if not ok2 or type(config) ~= "table" or type(config.Ordered) ~= "table" then return false end
	for i, item in ipairs(config.Ordered) do
		if item.Id == "ElectricityAura" then
			local nextAura = config.Ordered[i + 1]
			if nextAura and nextAura.Id and not nextAura.DungeonOnly then return invoke("Auras", "Purchase", nextAura.Id) end
			break
		end
	end
	return false
end

local HomeTab = Window:Tab({ Title = "首页", Icon = "house", Locked = false })

HomeTab:Section({ Title = "简介", Icon = "info", Opened = true })
HomeTab:Paragraph({
	Title = "29HUB 偷取动漫卡包",
	Desc = "29Hub 偷取动漫卡包脚本\n需要更新内容请投稿\n作者 29 · 更新公告在群聊发布",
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

local StealTab = Window:Tab({ Title = "偷取", Icon = "package" })

local stealOn, placeOn, treadmillOn = false, false, false
local stealToggle, placeToggle, treadmillToggle

local function turnOff(tog)
	if tog then pcall(function() tog:Set(false) end) end
end

local StealSection = StealTab:Section({ Title = "自动偷取", Icon = "hand-grab", Box = true, BoxBorder = true, Opened = true })

stealToggle = StealSection:Toggle({
	Title = "自动偷取卡包", Desc = "偷取后自动送回安全区", Type = "Toggle", Value = false,
	Callback = function(enabled)
		if disposed then return end
		stealOn = enabled
		if enabled then
			if treadmillOn then turnOff(treadmillToggle) end
			requested = true
			publish("启动中")
		else
			pauseWorker()
		end
	end,
})

local stages, stageNumbers = {}, {}
local gameFolder = workspace:FindFirstChild("Game")
local packFolder = gameFolder and gameFolder:FindFirstChild("Packs")
if packFolder then
	for _, folder in ipairs(packFolder:GetChildren()) do
		local n = tonumber(folder.Name:match("^Stage(%d+)$"))
		if n then table.insert(stageNumbers, n) end
	end
end
if #stageNumbers == 0 then for n = 1, 10 do table.insert(stageNumbers, n) end end
table.sort(stageNumbers)
for _, n in ipairs(stageNumbers) do table.insert(stages, "第" .. n .. "关") end
CONFIG.Stage = stageNumbers[1]

StealSection:Dropdown({
	Title = "选择关卡",
	Values = stages,
	Value = stages[1],
	Callback = function(opt)
		if type(opt) == "table" then opt = opt.Title or opt[1] end
		controller.SetStage(tonumber(tostring(opt):match("%d+")) or 1)
	end,
})

StealSection:Slider({
	Title = "移动速度", Desc = "20~150，默认100",
	Value = { Min = CONFIG.MinTweenSpeed, Max = CONFIG.MaxTweenSpeed, Default = CONFIG.TweenSpeed }, Step = 1,
	Callback = function(v) controller.SetTweenSpeed(v) end,
})

StealSection:Toggle({
	Title = "自适应移动速度", Desc = "", Type = "Toggle", Value = false,
	Callback = function(enabled) adaptiveSpeed = enabled end,
})

statusObj = StealSection:Paragraph({ Title = "偷取状态", Desc = "空闲" })

local PackSection = StealTab:Section({ Title = "卡包", Icon = "layers", Box = true, BoxBorder = true, Opened = true })

placeToggle = PackSection:Toggle({
	Title = "自动放置卡包", Desc = "自动把卡包放到自己的地块", Type = "Toggle", Value = false,
	Callback = function(enabled)
		if disposed then return end
		placeOn = enabled
		if enabled and treadmillOn then turnOff(treadmillToggle) end
		placeRequested = enabled
		nextPlace = 0
		if not enabled and not requested then
			running = false
			if activeTween then pcall(function() activeTween:Cancel() end) end
		end
		setStatus(placeStatusObj, enabled and "启动中" or "空闲")
	end,
})
placeStatusObj = PackSection:Paragraph({ Title = "放置状态", Desc = "空闲" })

PackSection:Toggle({
	Title = "自动装备最强", Type = "Toggle", Value = false,
	Callback = function(enabled)
		equipRequested = enabled
		setStatus(equipStatusObj, enabled and "启动中" or "空闲")
	end,
})
equipStatusObj = PackSection:Paragraph({ Title = "装备状态", Desc = "空闲" })

local UpgradeSection = StealTab:Section({ Title = "升级", Icon = "arrow-up-circle", Box = true, BoxBorder = true, Opened = true })

UpgradeSection:Toggle({
	Title = "一键升级全部", Desc = "", Type = "Toggle", Value = false,
	Callback = function(enabled)
		upgradeRequested = enabled
		setStatus(upgradeStatusObj, enabled and "启动中" or "空闲")
	end,
})
upgradeStatusObj = UpgradeSection:Paragraph({ Title = "升级状态", Desc = "空闲" })

local TreadmillTab = Window:Tab({ Title = "跑步机", Icon = "footprints" })
local TreadmillSection = TreadmillTab:Section({ Title = "自动跑步机", Icon = "activity", Box = true, BoxBorder = true, Opened = true })

treadmillToggle = TreadmillSection:Toggle({
	Title = "自动跑步机", Desc = "自动前往自己的跑步机并开始训练", Type = "Toggle", Value = false,
	Callback = function(enabled)
		if disposed then return end
		treadmillOn = enabled
		if enabled then
			if stealOn then turnOff(stealToggle) end
			if placeOn then turnOff(placeToggle) end
			treadmillRequested = true
			treadmillPart = nil
			treadmillTargetPart = nil
			nextTreadmillSearch = 0
			treadmillArrived = false
			treadmillArrivedAt = 0
			resetBoost()
			publishTreadmill("启动中")
		else
			treadmillRequested = false
			running = false
			if activeTween then pcall(function() activeTween:Cancel() end) end
			publishTreadmill("空闲")
		end
	end,
})

TreadmillSection:Toggle({
	Title = "自动加速", Desc = "自动点击训练时出现的按钮", Type = "Toggle", Value = false,
	Callback = function(enabled)
		boostEnabled = enabled
		resetBoost()
	end,
})

treadmillStatusObj = TreadmillSection:Paragraph({ Title = "跑步机状态", Desc = "空闲" })

pcall(function() Window:OnDestroy(function() controller.Stop() end) end)

task.spawn(function()
	while not disposed do
		if requested or placeRequested then
			running = true
			local revisionBeforeCycle = spawnRevision
			local ok2, nextImmediately = pcall(function()
				if not leaveTraining() then publish("离开跑步机中"); return false end
				if placeRequested and carrying() == false and placeCycle() then return false end
				if requested then return cycle() end
				return false
			end)
			if not ok2 then
				releasePrompt()
				if activeTween then pcall(function() activeTween:Cancel() end); activeTween = nil end
				if requested then publish("出错 - 请看控制台") end
				report("error", nextImmediately)
			end
			running = false
			if ok2 and nextImmediately then
				MovementRunService.Heartbeat:Wait()
			else
				local deadline = os.clock() + CONFIG.RetryDelay
				while (requested or placeRequested) and not disposed and os.clock() < deadline do
					if spawnRevision ~= revisionBeforeCycle then break end
					MovementRunService.Heartbeat:Wait()
				end
			end
		elseif treadmillRequested then
			running = true
			local ok2, err = pcall(treadmillCycle)
			if not ok2 then
				if activeTween then pcall(function() activeTween:Cancel() end); activeTween = nil end
				if treadmillRequested then publishTreadmill("出错 - 请看控制台") end
				report("treadmill_error", err)
			end
			running = false
			task.wait(CONFIG.BoostScanInterval)
		else
			task.wait(0.1)
		end
	end
end)

task.spawn(function()
	while not disposed do
		if boostEnabled and (isTraining() or treadmillRequested) then
			local ok2, err = pcall(scanBoost)
			if not ok2 then report("boost_error", err) end
		elseif pendingBoost or boostDiagnosticKey ~= "" then resetBoost() end
		task.wait(CONFIG.BoostScanInterval)
	end
end)

task.spawn(function()
	while not disposed do
		if equipRequested then
			local ok2, result = invoke("Packs", "EquipBest", {})
			if equipRequested and not disposed then setStatus(equipStatusObj, ok2 and result ~= false and "已请求" or "请求失败") end
			task.wait(4)
		else task.wait(.2) end
	end
end)

task.spawn(function()
	local auraRequested = false
	while not disposed do
		if upgradeRequested then
			local requests = { { "Treadmill", "Upgrade", {} }, { "BaseUpgrade", "Purchase", {} }, { "LuckMachine", "Upgrade", "One" } }
			local sent = 0
			for _, entry in ipairs(requests) do
				if disposed or not upgradeRequested then break end
				local ok2, result = invoke(entry[1], entry[2], entry[3])
				if ok2 and result ~= false then sent += 1 end
				task.wait(.2)
			end
			if upgradeRequested and not disposed and not auraRequested then
				auraRequested = true
				upgradeAura()
			end
			if upgradeRequested and not disposed then setStatus(upgradeStatusObj, "已发送 " .. tostring(sent) .. "/3 个请求") end
			task.wait(2)
		else auraRequested = false; task.wait(.2) end
	end
end)

    return controller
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
            make("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }, card)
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
            return {
                SetTitle = function(_, v) if tLbl and tLbl.Parent then tLbl.Text = tostring(v or "") end end,
                SetDesc = function(_, v) if dLbl and dLbl.Parent then dLbl.Text = tostring(v or "") end end,
            }
        end

        function api:Button(opts)
            opts = opts or {}
            return addButton(page, tostring(opts.Title or "按钮"), opts.Desc, nextOrder(), function()
                if type(opts.Callback) == "function" then pcall(opts.Callback) end
            end)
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
                if type(opts.Callback) == "function" then pcall(opts.Callback, state) end
            end)
            return {
                Set = function(_, v) applyVisual(v) end,
                SetValue = function(_, v) applyVisual(v) end,
            }
        end

        function api:Slider(opts)
            opts = opts or {}
            local valTbl = opts.Value or {}
            local minV = tonumber(valTbl.Min or opts.Min) or 0
            local maxV = tonumber(valTbl.Max or opts.Max) or 100
            local defV = tonumber(valTbl.Default or opts.Default) or minV
            addSlider(page, tostring(opts.Title or ""), minV, maxV, defV, nextOrder(), function(v)
                if type(opts.Callback) == "function" then pcall(opts.Callback, v) end
            end)
            return {}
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
            make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, wrap)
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
            make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, listFrame)
            make("UIPadding", { PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, listFrame)
            local function rebuild(list)
                for _, ch in ipairs(listFrame:GetChildren()) do
                    if ch:IsA("TextButton") then ch:Destroy() end
                end
                values = type(list) == "table" and list or {}
                for idx, v in ipairs(values) do
                    local lbl = tostring(v)
                    local optBtn = make("TextButton", {
                        Size = UDim2.new(1, 0, 0, 28),
                        BackgroundColor3 = Color3.fromRGB(255, 255, 255),
                        BackgroundTransparency = (lbl == tostring(selected)) and 0.80 or 0.94,
                        BorderSizePixel = 0,
                        Text = lbl,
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
                        selLbl.Text = lbl
                        expanded = false
                        listFrame.Visible = false
                        arrow.Text = "▾"
                        rebuild(values)
                        if type(opts.Callback) == "function" then pcall(opts.Callback, v) end
                    end)
                end
            end
            rebuild(values)
            bind(header.MouseButton1Click, function()
                expanded = not expanded
                listFrame.Visible = expanded
                arrow.Text = expanded and "▴" or "▾"
            end)
            return {
                Refresh = function(_, list) rebuild(list) end,
                Set = function(_, v) selected = v; selLbl.Text = tostring(v or ""); rebuild(values) end,
                Select = function(_, v) selected = v; selLbl.Text = tostring(v or ""); rebuild(values) end,
            }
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
    function AdapterWindow:OnDestroy(_) end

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

    local okRun, resCtrl = pcall(runStealCards, AdapterWindow, AdapterWindUI)
    if okRun then
        activeStealController = resCtrl
    else
        setIsland("部分模块加载提示：" .. tostring(resCtrl):sub(1, 30), COLORS.Warning, 3.0)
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
