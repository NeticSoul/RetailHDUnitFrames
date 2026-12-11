--[[
    Retail HD UnitFrames - Preview
    Copyright (c) 2026 NeticSoul. Released under the MIT License (see LICENSE).

    The wizard's previews: the player, target and party frames as the addon draws them (the same art,
    bars, masks, fonts and places, ns.Layout), on frames of ours. The client's unit frames are never
    touched. A preview shows one part of its frame, in the saved settings with its own on top, and
    plays what moves: the resting glow and Zzz, the health loss and the mouse over a bar.
]]
local _, ns = ...
local L, media, BAR, LAYOUT, Readable = ns.L, ns.media, ns.BAR, ns.Layout, ns.Readable

local PREVIEW_HEALTH, PREVIEW_POWER = 0.75, 0.6 -- the bars' share of their maximum
local BLACK = { 0, 0, 0 } -- the dark mode presets' color
local MOB_ICON = "Interface\\Icons\\INV_Misc_Head_Dragon_01"
local CURSOR = "Interface\\CURSOR\\Point"
local MAX_SCALE = 2.5 -- a small part of a frame, shown close
-- A monster's attitude: the client's reaction (see ns.REACTION_FILLS) and its name background.
local ATTITUDES = { hostile = { 2, 1, 0, 0 }, neutral = { 4, 1, 1, 0 }, friendly = { 5, 0, 1, 0 } }

---------------------------------------------------------------------------------------------------
-- The player's own data. Plain values only: a secret one gives way to an example.
---------------------------------------------------------------------------------------------------
local function Plain(value, fallback)
    if Readable(value) and value then
        return value
    end
    return fallback
end

local function Maximum(value, fallback)
    if Readable(value) and type(value) == "number" and value > 0 then
        return value
    end
    return fallback
end

local function ClassName()
    local _, class = UnitClass("player")
    return Plain(class)
end

local function Faction()
    local faction = Plain(UnitFactionGroup("player"))
    return (faction == "Alliance" or faction == "Horde") and faction or "FFA"
end

local function PowerFill()
    local _, token = UnitPowerType("player")
    return ns.POWER_FILLS[Plain(token, "MANA")] or "mana-status"
end

---------------------------------------------------------------------------------------------------
-- Pieces
---------------------------------------------------------------------------------------------------
local function Layer(canvas, level)
    local frame = CreateFrame("Frame", nil, canvas)
    frame:SetAllPoints(canvas)
    frame:SetFrameLevel(canvas:GetFrameLevel() + level)
    return frame
end

local function Texture(parent, key, layer, sublevel)
    local texture = parent:CreateTexture(nil, layer or "ARTWORK", nil, sublevel)
    local data = media[key]
    if data then
        texture:SetTexture(data[1])
        texture:SetTexCoord(data[4], data[5], data[6], data[7])
        texture:SetSize(data[2], data[3])
    end
    ns.Exact(texture)
    return texture
end

local function Put(region, point, relativeTo, relativePoint, x, y)
    region:ClearAllPoints()
    region:SetPoint(point, relativeTo, relativePoint, x, y)
end

local function Atlas(texture, atlas)
    texture:SetAtlas(atlas, true)
end

-- A status bar with its fill cut by a mask, as the frames' bars: its top left at x, y of the canvas.
local function Bar(canvas, level, x, y, width, height, maskKey, maskX, maskY, maskWidth, maskHeight)
    local bar = CreateFrame("StatusBar", nil, canvas)
    bar:SetFrameLevel(canvas:GetFrameLevel() + level)
    bar:SetSize(width, height)
    bar:SetPoint("TOPLEFT", canvas, "TOPLEFT", x, y)
    bar:SetStatusBarTexture(BAR .. "player-health")
    bar:SetMinMaxValues(0, 1)
    local mask = bar:CreateMaskTexture()
    mask:SetTexture(media[maskKey][1], "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetSize(maskWidth, maskHeight)
    mask:SetPoint("TOPLEFT", bar, "TOPLEFT", maskX, maskY)
    local fill = bar:GetStatusBarTexture()
    fill:AddMaskTexture(mask)
    ns.Exact(fill, mask)
    return bar
end

local function Fill(bar, file, color)
    bar:SetStatusBarTexture(file)
    if color then
        bar:SetStatusBarColor(color.r, color.g, color.b)
    else
        bar:SetStatusBarColor(1, 1, 1)
    end
end

-- Round portrait: the player's (or its class icon), or a monster's.
local function Portrait(parent, size, mask)
    local portrait = parent:CreateTexture(nil, "BACKGROUND", nil, 7)
    portrait:SetSize(size, size)
    local cut = parent:CreateMaskTexture()
    cut:SetSize(size, size)
    cut:SetPoint("CENTER", portrait, "CENTER")
    if media[mask] then
        cut:SetTexture(media[mask][1], "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    else
        cut:SetAtlas(mask)
    end
    portrait:AddMaskTexture(cut)
    return portrait
end

local function PlayerPortrait(portrait, classIcon)
    local class = classIcon and ClassName()
    local atlas = class and GetClassAtlas and GetClassAtlas(class)
    if atlas then
        portrait:SetAtlas(atlas)
    else
        portrait:SetTexCoord(0, 1, 0, 1)
        SetPortraitTexture(portrait, "player")
    end
end

local function Name(parent, width)
    local name = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    name:SetSize(width, 12)
    name:SetWordWrap(false)
    return name
end

-- A level as on the frames: the client's large number font, its small one's face in retail style.
local function LevelText(parent)
    local font = WhiteLargeNumberFont and "WhiteLargeNumberFont" or "GameFontNormal"
    return parent:CreateFontString(nil, "OVERLAY", font)
end

local function StyleLevel(text, style, font)
    if style == "RETAIL" then
        text:SetFont(GameFontNormalSmall:GetFont())
    else
        text:SetFont(unpack(font))
    end
end

-- A bar's status text, over the same span as on the frames (see ns.Text).
local function Text(canvas, bar, trim, lead, top)
    local holder = CreateFrame("Frame", nil, canvas)
    holder:SetFrameLevel(canvas:GetFrameLevel() + 7)
    holder:SetPoint("TOPLEFT", bar, "TOPLEFT", lead or 0, -(top or 0))
    holder:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -(trim or 0), 0)
    local function String(point, x)
        local text = holder:CreateFontString(nil, "OVERLAY", ns.FONT)
        text:SetPoint(point, holder, point, x, 0)
        return text
    end
    return { holder = holder, center = String("CENTER", 0), left = String("LEFT", 3), right = String("RIGHT", -3) }
end

local function Write(text, mode, style, current, maximum)
    text.center:SetText("")
    text.left:SetText("")
    text.right:SetText("")
    if mode ~= "NONE" then
        ns.FormatText(text.center, text.left, text.right, mode, style, current, maximum, true,
            current / maximum * 100)
    end
end

---------------------------------------------------------------------------------------------------
-- The player frame (232x100)
---------------------------------------------------------------------------------------------------
local function BuildPlayer(self, canvas)
    local P = LAYOUT.player
    local back = Layer(canvas, 1)
    local art = Texture(back, "player", "BORDER", 7)
    art:SetPoint("CENTER", canvas, "CENTER")
    local portrait = Portrait(back, P.portraitSize, "playerPortraitMask")
    portrait:SetPoint("CENTER", art, "CENTER", P.portraitX, P.portraitY)

    local width = P.width + P.healthReach
    local loss = Bar(canvas, 2, P.left, P.top, width, P.healthHeight, "playerHealthMask", P.maskX, P.healthMaskY,
        128, 32)
    local health = Bar(canvas, 3, P.left, P.top, width, P.healthHeight, "playerHealthMask", P.maskX, P.healthMaskY,
        128, 32)
    local mana = Bar(canvas, 3, P.left, P.manaTop, P.width + P.manaReach, P.manaHeight, "playerManaMask", P.maskX,
        P.manaMaskY, 128, 16)

    local glows = Layer(canvas, 4)
    local rest = Texture(glows, "playerStatus", "OVERLAY")
    rest:SetPoint("CENTER", art, "CENTER", P.statusX, P.statusY)
    rest:SetVertexColor(1, 0.88, 0.25) -- the client's resting color

    local top = Layer(canvas, 5)
    local name = Name(top, LAYOUT.nameWidth)
    local level = LevelText(top)
    local levelFont = { level:GetFont() }
    local circle = top:CreateTexture(nil, "ARTWORK")
    Atlas(circle, "UI-HUD-UnitFrame-SmallCircle")
    circle:SetPoint("BOTTOMLEFT", canvas, "BOTTOMLEFT", 13, 7)

    local icons = Layer(canvas, 6)
    local corner = Texture(icons, "playerCorner", "BACKGROUND")
    corner:SetPoint("CENTER", art, "CENTER", P.cornerX, P.cornerY)
    local pvp = icons:CreateTexture(nil, "OVERLAY")

    -- The raid group tab, as the client builds it.
    local tab = Layer(canvas, 6)
    tab:ClearAllPoints()
    local tabText = tab:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    tabText:SetText((GROUP or "Group") .. " 1")
    tabText:SetAlpha(0.7)
    tabText:SetPoint("LEFT", tab, "LEFT", 20, 2)
    local textWidth = tabText:GetStringWidth()
    tab:SetSize((Readable(textWidth) and textWidth > 0 and textWidth or 40) + 40, 16)
    tab:SetPoint("BOTTOMRIGHT", canvas, "TOPLEFT", 210, -29)
    local tabLeft = tab:CreateTexture(nil, "BACKGROUND")
    Atlas(tabLeft, "UI-HUD-UnitFrame-Player-GroupIndicatorLeft")
    tabLeft:SetPoint("TOPLEFT")
    local tabRight = tab:CreateTexture(nil, "BACKGROUND")
    Atlas(tabRight, "UI-HUD-UnitFrame-Player-GroupIndicatorRight")
    tabRight:SetPoint("TOPRIGHT")
    local tabMiddle = tab:CreateTexture(nil, "BACKGROUND")
    Atlas(tabMiddle, "_UI-HUD-UnitFrame-Player-GroupIndicatorMid")
    tabMiddle:SetPoint("LEFT", tabLeft, "RIGHT")
    tabMiddle:SetPoint("RIGHT", tabRight, "LEFT")

    -- The Zzz, the client's own flipbook, where it sits on the player's frame.
    local zzz = icons:CreateTexture(nil, "ARTWORK")
    zzz:SetSize(30, 30)
    zzz:SetAtlas("UI-HUD-UnitFrame-Player-Rest-Flipbook")
    local zx, zy = 74, -16 -- its place in the client's PlayerFrame.xml
    local loop = PlayerFrame and PlayerFrame.PlayerFrameContent
        and PlayerFrame.PlayerFrameContent.PlayerFrameContentContextual
    local live = loop and loop.PlayerRestLoop and loop.PlayerRestLoop.RestTexture
    if live then
        local left, bottom, w, h = live:GetRect()
        local frameLeft, frameTop = PlayerFrame:GetLeft(), PlayerFrame:GetTop()
        if Readable(left) and Readable(bottom) and Readable(w) and Readable(h) and Readable(frameLeft)
            and Readable(frameTop) and left and frameLeft and frameTop then
            zx, zy = left + w / 2 - frameLeft, bottom + h / 2 - frameTop
        end
    end
    zzz:SetPoint("CENTER", canvas, "TOPLEFT", zx, zy)
    local flip = zzz:CreateAnimationGroup()
    local frames = flip:CreateAnimation("FlipBook")
    frames:SetDuration(1.5)
    frames:SetOrder(1)
    frames:SetSmoothing("NONE")
    frames:SetFlipBookRows(7)
    frames:SetFlipBookColumns(6)
    frames:SetFlipBookFrames(42)
    frames:SetFlipBookFrameWidth(0)
    frames:SetFlipBookFrameHeight(0)
    flip:SetLooping("REPEAT")

    -- Not lowered by half a unit as on the frames: the player's bars sit half a unit under the
    -- target's, and drawn larger here that rounded to a pixel, the numbers touching the line.
    local healthText = Text(canvas, health, P.healthReach)
    local manaText = Text(canvas, mana, P.manaReach)

    self.health, self.loss, self.healthText = health, loss, healthText
    self.rest, self.zzz, self.flip = rest, zzz, flip

    function self:Paint(setting, tint)
        local state = self.state
        art:SetVertexColor(unpack(tint))
        corner:SetVertexColor(unpack(tint))
        circle:SetVertexColor(unpack(tint))
        PlayerPortrait(portrait, setting("classIcons"))

        local class = setting("classColor") and ClassName()
        local color = class and RAID_CLASS_COLORS[class]
        local fill = BAR .. "player-health" .. (color and "-status" or "")
        Fill(health, fill, color)
        Fill(loss, fill, { r = 1, g = 0, b = 0 })
        Fill(mana, BAR .. "player-" .. PowerFill())

        local style = setting("level")
        local textY = P.top + LAYOUT.textAbove
        name:SetText(Plain(UnitName("player"), ""))
        if style == "RETAIL" then
            name:SetWidth(LAYOUT.nameWidth)
            name:SetJustifyH("LEFT")
            Put(name, "LEFT", canvas, "TOPLEFT", P.left + LAYOUT.nameInset, textY)
        else
            name:SetWidth(LAYOUT.centeredNameWidth)
            name:SetJustifyH("CENTER")
            Put(name, "BOTTOM", health, "TOP", -P.healthReach / 2, LAYOUT.textAbove - 6)
        end
        StyleLevel(level, style, levelFont)
        level:SetText(Plain(UnitLevel("player"), ""))
        if PlayerLevelText then
            local r, g, b = PlayerLevelText:GetVertexColor()
            if Readable(r) and r then
                level:SetVertexColor(r, g, b)
            end
        end
        if style == "RETAIL" then
            Put(level, "RIGHT", canvas, "TOPLEFT", P.left + P.width - LAYOUT.levelInset, textY)
        else
            Put(level, "CENTER", circle, "CENTER", 0, -0.5)
        end
        level:SetShown(style ~= "HIDDEN")
        circle:SetShown(style == "FOREVER")

        local badge = state.pvp and setting("pvp")
        local atlas
        if badge == "RETAIL" then
            atlas = ns.PVP_ATLAS:format(Faction())
        elseif badge == "FOREVER" then
            atlas = Faction() == "FFA" and "UI-HUD-UnitFrame-Player-PVP-FFAIcon"
                or "UI-HUD-UnitFrame-SmallCircle-" .. Faction()
        end
        local info = atlas and C_Texture.GetAtlasInfo(atlas)
        if info then
            pvp:SetAtlas(atlas)
            if badge == "RETAIL" then
                pvp:SetSize(info.width, info.height)
                Put(pvp, "CENTER", portrait, "CENTER", P.pvpX, P.pvpY)
            else -- Forever's badge, at 0.8 as its template: its place scales with it
                pvp:SetSize(info.width * 0.8, info.height * 0.8)
                Put(pvp, "TOP", canvas, "TOPLEFT", 22 * 0.8, -65 * 0.8)
            end
        end
        pvp:SetShown(info and true or false)

        tab:SetShown(state.group and setting("groupTab") or false)
        self.restGlow = state.resting and setting("restGlow")
        rest:SetShown(self.restGlow and true or false)
        local sleeping = state.resting and setting("restAnimation")
        zzz:SetShown(sleeping and true or false)
        if sleeping then
            flip:Play()
        else
            flip:Stop()
        end

        local values = state.values
        local healthMax = values and values[2] or Maximum(UnitHealthMax("player"), 2000)
        local healthNow = values and values[1] or math.floor(healthMax * PREVIEW_HEALTH)
        local powerMax = Maximum(UnitPowerMax("player"), 1000)
        health:SetValue(healthNow / healthMax)
        mana:SetValue(PREVIEW_POWER)
        loss:SetValue(healthNow / healthMax)
        loss:SetShown(state.loss and setting("lossAnimation") or false)
        self.healthValues = { setting("health"), setting("abbreviate"), healthNow, healthMax }
        Write(healthText, unpack(self.healthValues))
        Write(manaText, setting("power"), setting("abbreviate"), math.floor(powerMax * PREVIEW_POWER), powerMax)
        local hidden = setting("hover") -- as on the frames: texts only under the mouse
        healthText.holder:SetShown(not hidden)
        manaText.holder:SetShown(not hidden)
    end

    -- Where the mouse demo goes on each bar, clear of a centered number, and the text it shows.
    self.spot = "health"
    self.spots = {
        health = { P.left + P.width * 0.7, P.top - P.healthHeight / 2, healthText },
        mana = { P.left + P.width * 0.7, P.manaTop - P.manaHeight / 2, manaText },
    }
end

---------------------------------------------------------------------------------------------------
-- The target frame (232x100): a monster (state.attitude, hostile by default) or a player
-- (state.friend, of state.class or the player's own), named state.name.
---------------------------------------------------------------------------------------------------
local function BuildTarget(self, canvas)
    local T = LAYOUT.target
    local back = Layer(canvas, 1)
    local art = Texture(back, "target", "BORDER", 7)
    art:SetPoint("CENTER", canvas, "CENTER")
    local portrait = Portrait(back, T.portraitSize, "CircleMask")
    portrait:SetPoint("CENTER", art, "CENTER", T.portraitX, T.portraitY)

    local strip = Texture(Layer(canvas, 2), "targetType", "BACKGROUND")
    strip:SetPoint("TOPRIGHT", canvas, "TOPRIGHT", T.stripX, T.stripY)

    -- BOTTOMRIGHT of the bars at right, -10 from the art's left middle (y -50), width x 20
    local left = T.right - T.width
    local health = Bar(canvas, 3, left, T.top, T.width, 20, "targetHealthMask", -1, 6, 129, 32)
    local mana = Bar(canvas, 3, T.manaRight - T.manaWidth, -50 + T.manaTop, T.manaWidth, 10, "targetManaMask", -62.5,
        3, 260, 16)

    local top = Layer(canvas, 5)
    local name = Name(top, T.nameWidth)
    local level = LevelText(top)
    local levelFont = { level:GetFont() }
    local circle = top:CreateTexture(nil, "ARTWORK")
    Atlas(circle, "UI-HUD-UnitFrame-SmallCircle")
    circle:SetPoint("BOTTOMRIGHT", canvas, "BOTTOMRIGHT", -13, 7)

    -- The client's threat percentage, above the name.
    local threat = Layer(canvas, 6)
    threat:ClearAllPoints()
    threat:SetSize(49, 18)
    threat:SetPoint("BOTTOM", strip, "TOP")
    local threatBack = threat:CreateTexture(nil, "BACKGROUND")
    threatBack:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
    threatBack:SetSize(37, 14)
    threatBack:SetPoint("TOP", 0, -3)
    threatBack:SetVertexColor(GetThreatStatusColor(3))
    local border = threat:CreateTexture(nil, "ARTWORK")
    border:SetTexture("Interface\\TargetingFrame\\NumericThreatBorder")
    border:SetTexCoord(0, 0.765625, 0, 0.5625)
    border:SetAllPoints(threat)
    local percent = threat:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    percent:SetPoint("TOP", 0, -4)
    percent:SetText("100%")

    local healthText = Text(canvas, health, nil, T.reach, 1)
    local manaText = Text(canvas, mana, 8, T.reach, 1)

    function self:Paint(setting, tint)
        local state = self.state
        art:SetVertexColor(unpack(tint))
        circle:SetVertexColor(unpack(tint))
        local attitude = ATTITUDES[state.attitude or "hostile"]
        if state.friend then
            PlayerPortrait(portrait, setting("classIcons"))
        else
            portrait:SetTexture(MOB_ICON)
            portrait:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        end

        local class = state.friend and setting("classColor") and (state.class or ClassName())
        local color = class and RAID_CLASS_COLORS[class]
        local suffix = color and "-health-status"
            or not state.friend and setting("reactionColor") and ns.REACTION_FILLS[attitude[1]] or "-health"
        Fill(health, BAR .. "target" .. suffix, color)
        Fill(mana, BAR .. "target-" .. PowerFill())
        if state.friend then -- as the client colors the name's background: a friendly player blue
            strip:SetVertexColor(0, 0, 1)
        else
            strip:SetVertexColor(attitude[2], attitude[3], attitude[4])
        end
        strip:SetShown(setting("nameBackground") and true or false)
        threat:SetShown(state.threat and setting("threat") or false)

        local style = setting("level")
        local textY = T.top + LAYOUT.textAbove
        local windowLeft = left + T.reach
        name:SetText(state.name or state.friend and Plain(UnitName("player"), "") or L.exampleTarget)
        if style == "RETAIL" then
            name:SetWidth(T.nameWidth)
            name:SetJustifyH("LEFT")
            Put(name, "LEFT", canvas, "TOPLEFT", T.nameX, textY)
        else
            name:SetWidth(LAYOUT.centeredNameWidth)
            name:SetJustifyH("CENTER")
            Put(name, "CENTER", canvas, "TOPLEFT", (T.right + windowLeft) / 2, textY)
        end
        StyleLevel(level, style, levelFont)
        level:SetText(Plain(UnitLevel("player"), ""))
        level:SetVertexColor(1, 0.82, 0) -- a target of your level
        if style == "RETAIL" then
            Put(level, "LEFT", canvas, "TOPLEFT", windowLeft + T.levelInset, textY)
        else
            Put(level, "CENTER", circle, "CENTER", 0, -0.5)
        end
        level:SetShown(style ~= "HIDDEN")
        circle:SetShown(style == "FOREVER")

        local healthMax = Maximum(UnitHealthMax("player"), 2000)
        local powerMax = Maximum(UnitPowerMax("player"), 1000)
        health:SetValue(PREVIEW_HEALTH)
        mana:SetValue(PREVIEW_POWER)
        Write(healthText, setting("health"), setting("abbreviate"), math.floor(healthMax * PREVIEW_HEALTH), healthMax)
        Write(manaText, setting("power"), setting("abbreviate"), math.floor(powerMax * PREVIEW_POWER), powerMax)
        local hidden = setting("hover")
        healthText.holder:SetShown(not hidden)
        manaText.holder:SetShown(not hidden)
    end
end

---------------------------------------------------------------------------------------------------
-- A party member (120x53), as HDParty draws it
---------------------------------------------------------------------------------------------------
local function BuildParty(self, canvas)
    local P = LAYOUT.party
    local back = Layer(canvas, 1)
    local art = Texture(back, "small", "ARTWORK")
    art:SetPoint("TOPLEFT", canvas, "TOPLEFT", P.artX, P.artY)
    local portrait = Portrait(back, P.portraitSize, "CircleMask")
    portrait:SetPoint("CENTER", art, "CENTER", P.portraitX, P.portraitY)

    -- the health bar runs from its container's left to `extend` past its right
    local health = Bar(canvas, 2, P.barsX, P.barsY, 70 + P.extend, 10, "smallHealthMask", P.extend - 29, 3, 128, 16)
    local mana = Bar(canvas, 2, P.barsX + P.extend - 4, P.barsY - 10 - 1, 74, 7, "smallManaMask", P.manaMaskX,
        P.manaMaskY, 128, 16)

    local top = Layer(canvas, 5)
    local name = Name(top, P.nameWidth)
    name:SetJustifyH("LEFT")
    name:SetPoint("TOPLEFT", canvas, "TOPLEFT", P.nameX, P.nameY)

    function self:Paint(setting, tint)
        art:SetVertexColor(unpack(tint))
        PlayerPortrait(portrait, setting("classIcons"))
        local class = setting("partyClassColor") and (self.state.class or ClassName())
        local color = class and RAID_CLASS_COLORS[class]
        Fill(health, BAR .. "small-health" .. (color and "-status" or ""), color)
        Fill(mana, BAR .. "small-" .. PowerFill())
        health:SetValue(PREVIEW_HEALTH)
        mana:SetValue(PREVIEW_POWER)
        name:SetText(Plain(UnitName("player"), ""))
    end
end

local BUILD = {
    player = { 232, 100, BuildPlayer },
    target = { 232, 100, BuildTarget },
    party = { 120, 53, BuildParty },
}

---------------------------------------------------------------------------------------------------
-- What moves
---------------------------------------------------------------------------------------------------
-- The client's pulse of the resting glow (PlayerFrame_OnUpdate): 55 to 255 and back, each half a
-- second.
local function Pulse(self, elapsed)
    self.pulse = ((self.pulse or 0) + elapsed) % 1
    local half = self.pulse % 0.5
    local alpha = self.pulse < 0.5 and 255 - half * 400 or 55 + half * 400
    self.rest:SetAlpha(alpha / 255)
end

-- A hit every few seconds: the health drops, the lost part stays red and then slides to it.
local function LoseHealth(self, elapsed)
    self.clock = ((self.clock or 0) + elapsed) % 2.8
    local t, high, low = self.clock, 0.85, 0.5
    local health = t < 0.8 and high or low
    local lost = t < 1.3 and high or t < 1.8 and high - (high - low) * (t - 1.3) / 0.5 or low
    self.health:SetValue(health)
    self.loss:SetValue(lost)
    if self.shownHealth ~= health and self.healthValues then
        self.shownHealth = health
        local maximum = self.healthValues[4]
        Write(self.healthText, self.healthValues[1], self.healthValues[2], math.floor(maximum * health), maximum)
    end
end

-- The mouse goes over a bar and away, then over the other: each text shows only under the cursor.
local function MoveCursor(self, elapsed)
    local t = (self.cursorClock or 0) + elapsed
    if t >= 3.2 then
        t = t % 3.2
        self.spot = self.spot == "health" and "mana" or "health"
    end
    self.cursorClock = t
    local near = t < 0.9 and t / 0.9 or t < 2.4 and 1 or math.max(0, 1 - (t - 2.4) / 0.6)
    local spot = self.spots[self.spot]
    local x = (spot[1] - self.view[1]) * self.scale
    local y = (spot[2] + self.view[2]) * self.scale -- from the viewport's top
    self.cursor:SetPoint("TOPLEFT", self, "TOPLEFT", x + (1 - near) * 34, y - (1 - near) * 16)
    for name, other in pairs(self.spots) do
        other[3].holder:SetShown(name == self.spot and near >= 1)
    end
end

local function OnUpdate(self, elapsed)
    local state = self.state
    if self.restGlow and self.rest then
        Pulse(self, elapsed)
    end
    if state.loss and self.loss then -- the health drops either way; the red trail is the option
        LoseHealth(self, elapsed)
    end
    if self.hovering then
        MoveCursor(self, elapsed)
    end
end

---------------------------------------------------------------------------------------------------
-- A preview: the part view = { x, y, width, height } (from its frame's top left, y down) of a
-- frame, as large as it fits in width x height. set: settings shown over the saved ones, a table or
-- a function giving one. state: what to show that is not a setting (resting, pvp, group, threat,
-- loss, hover (the mouse demo), friend, class, name, attitude, values). Update() draws it again
-- after a change.
---------------------------------------------------------------------------------------------------
function ns.NewPreview(parent, kind, view, width, height, set, state)
    local frameWidth, frameHeight, build = unpack(BUILD[kind])
    local scale = math.min(width / view[3], height / view[4], MAX_SCALE)
    local preview = CreateFrame("Frame", nil, parent)
    preview:SetSize(view[3] * scale, view[4] * scale)
    preview:SetClipsChildren(true)
    preview.view, preview.scale, preview.state = view, scale, state or {}

    local canvas = CreateFrame("Frame", nil, preview)
    canvas:SetSize(frameWidth, frameHeight)
    canvas:SetScale(scale)
    canvas:SetPoint("TOPLEFT", preview, "TOPLEFT", -view[1], view[2])
    build(preview, canvas)

    local cursorLayer = CreateFrame("Frame", nil, preview)
    cursorLayer:SetAllPoints(preview)
    cursorLayer:SetFrameLevel(canvas:GetFrameLevel() + 10)
    preview.cursor = cursorLayer:CreateTexture(nil, "OVERLAY")
    preview.cursor:SetTexture(CURSOR)
    preview.cursor:SetSize(20, 20)

    function preview:Update()
        local own = type(set) == "function" and set() or set or {}
        local function setting(key)
            local value = own[key]
            if value == nil then
                return ns.Get(key)
            end
            return value
        end
        local r, g, b
        if own.darkMode then
            r, g, b = ns.Tint(own.darkMode, own.darkColor or BLACK)
        else
            r, g, b = ns.Tint(ns.db.darkMode)
        end
        self.shownHealth = nil
        self:Paint(setting, { r or 1, g or 1, b or 1 })
        self.hovering = self.state.hover and self.spots and setting("hover") and true or false
        self.cursor:SetShown(self.hovering)
    end

    -- The mouse demo over a bar ("health" or "mana"), already there or coming from outside.
    function preview:PointAt(spot, coming)
        self.spot, self.cursorClock = spot, coming and 0 or 0.9
    end

    preview:SetScript("OnUpdate", OnUpdate)
    preview:SetScript("OnShow", function(self)
        if self.flip and self.zzz:IsShown() then
            self.flip:Play()
        end
    end)
    preview:Update()
    return preview
end
