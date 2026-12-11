--[[
    Retail HD UnitFrames - Wizard
    Copyright (c) 2026 NeticSoul. Released under the MIT License (see LICENSE).

    The first-run wizard, shown once (and with /rhd wizard, the options' button or the minimap).
    Every setting is a section: its name, a line saying what it changes, and one card per choice
    (always one chosen), each with the part of the frame it changes drawn as the frame will look
    (Preview.lua). A click sets it through ns.Set, so the frames change at once. Built from plain
    frames and templates verified in Forever.
]]
local _, ns = ...
local L = ns.L

local WIDTH, HEIGHT = 640, 510
local MARGIN, HEAD, FOOT = 24, 46, 48 -- a page: between the title and the buttons
local INNER = WIDTH - 2 * MARGIN
local GAP, CARD_WIDTH = 8, 220 -- between cards, and the widest one
local FOOTER = 20 -- the band at a card's foot, with its caption
local HEADING, SPACING = 36, 10 -- a section's name and explanation; between sections
-- How much bigger than the client's fonts: the page's title, a section's name and explanation.
local TITLE_SIZE, NAME_SIZE, EXPLANATION_SIZE = 4, 2, 2
local CHECK = "Interface\\Buttons\\UI-CheckBox-Check"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local DISC = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local BACKDROP = {
    bgFile = WHITE,
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
}
local GOLD, LIGHT, GREY = { 1, 0.82, 0 }, { 0.8, 0.8, 0.8 }, { 0.35, 0.35, 0.35 }
local NO_YES, SHOW_HIDE = { false, true }, { true, false }
local EXAMPLE_COLOR = { 1, 0.15, 0.1 } -- the dark mode color shown before one is picked
-- The parts of the frames the cards show: x, y (from the frame's top left, y down), width, height.
local VIEW = {
    full = { 4, 12, 213, 76 }, -- the player frame, with the PvP icon beside it
    bars = { 84, 24, 134, 50 }, -- name and bars
    viewer = { 16, 13, 201, 74 }, -- the player frame, large
    target = { 18, 14, 198, 72 },
    ownBars = { 84, 39, 128, 34 },
    targetBars = { 21, 39, 125, 34 },
    targetHealth = { 21, 39, 125, 22 },
    partyBars = { 49, 18, 72, 22 },
    level = { RETAIL = { 84, 24, 134, 28 }, FOREVER = { 6, 16, 82, 80 }, HIDDEN = { 12, 12, 206, 76 } },
    pvp = { 0, 15, 86, 72 }, -- the portrait and the icon on its ring
    portrait = { 21, 17, 66, 66 },
    group = { 84, 6, 134, 48 }, -- the tab above the name
    threat = { 24, 4, 130, 42 }, -- the percentage over the target's name, close
    nameBackground = { 24, 22, 132, 28 },
    zzz = { 22, 0, 67, 80 }, -- the portrait, with the Zzz
    glow = { 18, 8, 112, 78 },
    ring = { 18, 12, 104, 76 }, -- the portrait's ring and the start of the bars
}

local wizard, header, step, backButton, nextButton, current
local pages, dots, refreshers = {}, {}, {}

local function Refresh()
    for _, refresh in ipairs(refreshers) do
        refresh()
    end
end

---------------------------------------------------------------------------------------------------
-- Pictures
---------------------------------------------------------------------------------------------------
-- A texture centered at x, y on parent: a file, or nil (the caller fills it).
local function Picture(parent, file, width, height, x, y, layer, sublevel)
    local texture = parent:CreateTexture(nil, layer or "ARTWORK", nil, sublevel)
    if file then
        texture:SetTexture(file)
    end
    texture:SetSize(width, height)
    texture:SetPoint("CENTER", x, y)
    return texture
end

local function Label(parent, template, text, x, y, point, relativePoint)
    local label = parent:CreateFontString(nil, "OVERLAY", template)
    label:SetPoint(point or "CENTER", parent, relativePoint or "CENTER", x or 0, y or 0)
    label:SetText(text)
    return label
end

-- The label's own font, larger (the client picks it by language).
local function Bigger(label, extra)
    local font, size, flags = label:GetFont()
    label:SetFont(font, size + extra, flags)
    return label
end

-- A preview of the frames (see ns.NewPreview), drawn again on every change.
local function Preview(parent, kind, view, width, height, set, state)
    local preview = ns.NewPreview(parent, kind, view, width, height, set, state)
    table.insert(refreshers, function()
        if preview:IsVisible() then -- the page shown: the color picker calls this as it is dragged
            preview:Update()
        end
    end)
    return preview
end

-- The preview of a card, filling the room above its caption.
local function Picturing(card, kind, view, set, state)
    local preview = Preview(card, kind, view, card.width - 8, card.height - FOOTER - 6, set, state)
    preview:SetPoint("CENTER", card, "CENTER", 0, FOOTER / 2)
    return preview
end

-- A light scene behind a card's preview, as over the game world: dark art on the black card could
-- not be seen.
local function Scene(card)
    Picture(card, nil, card.width - 10, card.height - FOOTER - 6, 0, FOOTER / 2, "BORDER", -8)
        :SetColorTexture(0.5, 0.52, 0.45)
end

---------------------------------------------------------------------------------------------------
-- Cards
---------------------------------------------------------------------------------------------------
-- A button with a backdrop that chooses something: gold edge and text while chosen (isSelected, and
-- its check mark, if any), a lighter edge under the mouse.
local function Selectable(button, label, check, onClick, isSelected)
    local over = false
    local function Paint()
        local selected = isSelected and isSelected()
        local edge, text = selected and GOLD or over and LIGHT or GREY, selected and GOLD or LIGHT
        button:SetBackdropBorderColor(edge[1], edge[2], edge[3])
        if selected then
            button:SetBackdropColor(0.22, 0.17, 0.02, 0.9)
        else
            button:SetBackdropColor(0.04, 0.04, 0.05, 0.9)
        end
        if label then
            label:SetTextColor(text[1], text[2], text[3])
        end
        if check then
            check:SetShown(selected and true or false)
        end
    end
    button:SetScript("OnEnter", function()
        over = true
        Paint()
    end)
    button:SetScript("OnLeave", function()
        over = false
        Paint()
    end)
    button:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        onClick()
        Refresh()
    end)
    table.insert(refreshers, Paint)
end

-- A selectable card: its picture on top, its caption in a band at its foot, a check mark when
-- chosen.
local function Card(parent, x, y, width, height, caption, onClick, isSelected)
    local card = CreateFrame("Button", nil, parent, "BackdropTemplate")
    card.width, card.height = width, height
    card:SetSize(width, height)
    card:SetPoint("TOPLEFT", x, y)
    card:SetBackdrop(BACKDROP)
    local above = CreateFrame("Frame", nil, card) -- over the preview
    above:SetAllPoints(card)
    above:SetFrameLevel(card:GetFrameLevel() + 20)
    local band = card:CreateTexture(nil, "BORDER", nil, 1)
    band:SetColorTexture(0, 0, 0, 0.4)
    band:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 3, 3)
    band:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -3, 3)
    band:SetHeight(FOOTER - 3)
    local seam = card:CreateTexture(nil, "BORDER", nil, 2)
    seam:SetColorTexture(1, 1, 1, 0.08)
    seam:SetPoint("BOTTOMLEFT", band, "TOPLEFT")
    seam:SetPoint("BOTTOMRIGHT", band, "TOPRIGHT")
    seam:SetHeight(1)
    local label = Label(above, "GameFontHighlightSmall", caption, 0, FOOTER / 2 - height / 2)
    local check = Picture(above, CHECK, 14, 14, width / 2 - 11, FOOTER / 2 - height / 2, "OVERLAY", 7) -- beside it
    Selectable(card, label, check, onClick, isSelected)
    return card
end

---------------------------------------------------------------------------------------------------
-- Sections
---------------------------------------------------------------------------------------------------
-- The name of the next section of a page and what it changes, under it, with a discreet line
-- between sections. Returns where its content starts, down from the page's top.
local function Heading(page, title, explanation)
    local body, y = page.body, page.used
    if y > 0 then
        local line = body:CreateTexture(nil, "BACKGROUND")
        line:SetColorTexture(1, 1, 1, 0.08)
        line:SetSize(INNER, 1)
        line:SetPoint("TOPLEFT", 0, -(y + SPACING / 2))
        y = y + SPACING
    end
    Bigger(Label(body, "GameFontNormal", title, 2, -y, "TOPLEFT", "TOPLEFT"), NAME_SIZE)
    local line = Bigger(Label(body, "GameFontHighlightSmall", explanation, 2, -(y + 18), "TOPLEFT", "TOPLEFT"),
        EXPLANATION_SIZE)
    line:SetTextColor(0.65, 0.65, 0.65)
    return y + HEADING
end

local function Fill(page, used)
    page.used = used
    page.body:SetHeight(used)
end

-- The next section of a page: its heading and count cards of that height centered below. Returns
-- the card maker: Make(i, caption, onClick, isSelected).
local function Section(page, title, explanation, count, height)
    local y = Heading(page, title, explanation)
    Fill(page, y + height)
    local width = math.min(CARD_WIDTH, (INNER - (count - 1) * GAP) / count)
    local left = (INNER - count * width - (count - 1) * GAP) / 2
    return function(i, caption, onClick, isSelected)
        return Card(page.body, left + (i - 1) * (width + GAP), -y, width, height, caption, onClick, isSelected)
    end
end

-- A setting as a section, one card per value. draw(card, value) draws each picture.
local function Choice(page, key, title, explanation, height, values, captions, draw)
    local Make = Section(page, title, explanation, #values, height)
    for i, value in ipairs(values) do
        draw(Make(i, captions and captions[i] or L[key .. value] or L[value], function()
            ns.Set(key, value)
        end, function()
            return ns.Get(key) == value
        end), value)
    end
end

---------------------------------------------------------------------------------------------------
-- A viewer of your frame on top of a page, as it will look, and choices under it as plain buttons.
---------------------------------------------------------------------------------------------------
local OPTIONS, OPTION_HEIGHT = 5, 30 -- buttons across a row

-- The viewer at the top of a page: your frame in the saved settings, with set and state as in
-- ns.NewPreview.
local function Viewer(page, height, set, state)
    local box = CreateFrame("Frame", nil, page.body, "BackdropTemplate")
    box:SetSize(INNER, height)
    box:SetPoint("TOPLEFT", 0, -page.used)
    box:SetBackdrop(BACKDROP)
    box:SetBackdropColor(0, 0, 0, 0.6)
    box:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 0.5)
    local preview = Preview(box, "player", VIEW.viewer, INNER - 12, height - 12, set, state)
    preview:SetPoint("CENTER")
    Fill(page, page.used + height)
    return preview
end

-- A setting as a heading and a row of text buttons, one per value. onPick(value) after a click.
local function Options(page, key, title, explanation, values, captions, onPick)
    local y = Heading(page, title, explanation)
    Fill(page, y + OPTION_HEIGHT)
    local width = (INNER - (OPTIONS - 1) * GAP) / OPTIONS
    for i, value in ipairs(values) do
        local button = CreateFrame("Button", nil, page.body, "BackdropTemplate")
        button:SetSize(width, OPTION_HEIGHT)
        button:SetPoint("TOPLEFT", (i - 1) * (width + GAP), -y)
        button:SetBackdrop(BACKDROP)
        local label = Label(button, "GameFontHighlightSmall", captions and captions[i] or L[key .. value] or L[value])
        label:SetWidth(width - 8)
        Selectable(button, label, nil, function()
            ns.Set(key, value)
            if onPick then
                onPick(value)
            end
        end, function()
            return ns.Get(key) == value
        end)
    end
end

---------------------------------------------------------------------------------------------------
-- Health color: three questions of their own, each answered with the normal green or the other
-- color, over the frames it is about.
---------------------------------------------------------------------------------------------------
-- A class other than the player's, from these.
local function OtherClass(...)
    local _, own = UnitClass("player")
    for i = 1, select("#", ...) do
        local class = select(i, ...)
        if not ns.Readable(own) or class ~= own then
            return class
        end
    end
end

local function ClassName(class)
    return LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class] or class
end

-- Your frame beside a player you target.
local function YouAndTarget(card, on)
    local half, side = (card.width - 20) / 2, card.width / 4
    local set = { classColor = on, hover = true } -- bars alone: no numbers over the color
    local class = OtherClass("WARLOCK", "DRUID")
    Label(card, "GameFontHighlightSmall", L.yourFrame, -side, card.height / 2 - 12)
    Label(card, "GameFontHighlightSmall", L.otherTarget, side, card.height / 2 - 12)
    Preview(card, "player", VIEW.ownBars, half, 36, set):SetPoint("CENTER", -side, 1)
    Preview(card, "target", VIEW.targetBars, half, 36, set, { friend = true, class = class })
        :SetPoint("CENTER", side, 1)
end

-- Three members of a group.
local function Members(card, on)
    local third = (card.width - 16) / 3
    for i, class in ipairs({ "MAGE", "WARLOCK", "DRUID" }) do
        local x = (i - 2) * third
        Label(card, "GameFontHighlightSmall", ClassName(class), x, card.height / 2 - 12)
        Preview(card, "party", VIEW.partyBars, third - 6, 26, { partyClassColor = on, hover = true },
            { class = class }):SetPoint("CENTER", x, 1)
    end
end

-- A hostile, a neutral and a friendly target.
local function Attitudes(card, on)
    for i, attitude in ipairs({ "hostile", "neutral", "friendly" }) do
        local y = card.height / 2 - 17 - (i - 1) * 24
        local name = L["example" .. attitude:sub(1, 1):upper() .. attitude:sub(2)]
        Label(card, "GameFontHighlightSmall", name, 8, y, "LEFT", "LEFT")
        Preview(card, "target", VIEW.targetHealth, card.width - 100, 22, { reactionColor = on, hover = true },
            { attitude = attitude }):SetPoint("RIGHT", card, "RIGHT", -8, y)
    end
end

---------------------------------------------------------------------------------------------------
-- Pages
---------------------------------------------------------------------------------------------------
-- body: the sections, centered on the page whatever their number and height.
local function Page(title)
    local page = CreateFrame("Frame", nil, wizard)
    page:SetPoint("TOPLEFT", MARGIN, -HEAD)
    page:SetPoint("BOTTOMRIGHT", -MARGIN, FOOT)
    page.title, page.used = title, 0
    page.body = CreateFrame("Frame", nil, page)
    page.body:SetSize(INNER, 1)
    page.body:SetPoint("CENTER")
    table.insert(pages, page)
    return page
end

local function ShowPage(index)
    current = index
    for i, page in ipairs(pages) do
        page:SetShown(i == index)
        local color = i == index and GOLD or i < index and LIGHT or GREY
        dots[i]:SetVertexColor(color[1], color[2], color[3])
    end
    header:SetText(pages[index].title)
    step:SetText(L.wizardStep:format(index, #pages))
    backButton:SetShown(index > 1)
    nextButton:SetShown(index > 1) -- the first page has its own button, in the middle
    nextButton:SetText(index == #pages and L.wizardFinish or L.wizardNext)
    Refresh()
end

local function Finish()
    ns.db.wizardDone = true
    wizard:Hide()
end

local function Button(parent, text, width, height, onClick)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width, height)
    button:SetText(text)
    button:SetScript("OnClick", onClick)
    return button
end

-- A tile of the last page, the i-th of three: its picture on top (drawn by the caller), its name
-- and how to use it.
local function Tile(page, i, name, how)
    local tile = CreateFrame("Frame", nil, page, "BackdropTemplate")
    tile:SetSize(184, 164)
    tile:SetPoint("CENTER", (i - 2) * 196, 8)
    tile:SetBackdrop(BACKDROP)
    tile:SetBackdropColor(0.04, 0.04, 0.05, 0.9)
    tile:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 0.5)
    Bigger(Label(tile, "GameFontNormal", name, 0, -14), NAME_SIZE)
    local hint = Bigger(Label(tile, "GameFontHighlightSmall", how, 0, -48), EXPLANATION_SIZE)
    hint:SetWidth(170)
    hint:SetSpacing(4)
    return tile
end

local function Build()
    wizard = CreateFrame("Frame", "RetailHDUnitFramesWizard", UIParent)
    wizard:SetSize(WIDTH, HEIGHT)
    wizard:SetPoint("CENTER", 0, 60)
    wizard:SetFrameStrata("DIALOG")
    wizard:SetToplevel(true)
    wizard:EnableMouse(true)
    wizard:SetMovable(true)
    wizard:SetClampedToScreen(true)
    wizard:RegisterForDrag("LeftButton")
    wizard:SetScript("OnDragStart", wizard.StartMoving)
    wizard:SetScript("OnDragStop", wizard.StopMovingOrSizing)
    CreateFrame("Frame", nil, wizard, "DialogBorderOpaqueTemplate"):SetAllPoints(wizard)
    header = Bigger(Label(wizard, "GameFontNormalLarge", "", 0, -15, "TOP", "TOP"), TITLE_SIZE)
    for _, side in ipairs({ "LEFT", "RIGHT" }) do -- thin gold rules on both sides of the title
        local rule = wizard:CreateTexture(nil, "ARTWORK")
        rule:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.45)
        rule:SetSize(80, 1)
        if side == "LEFT" then
            rule:SetPoint("RIGHT", header, "LEFT", -12, 0)
        else
            rule:SetPoint("LEFT", header, "RIGHT", 12, 0)
        end
    end
    local close = CreateFrame("Button", nil, wizard, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -6, -6)
    close:SetScript("OnClick", Finish)
    backButton = Button(wizard, L.wizardBack, 110, 24, function()
        ShowPage(current - 1)
    end)
    backButton:SetPoint("BOTTOMLEFT", MARGIN, 14)
    nextButton = Button(wizard, "", 110, 24, function()
        if current == #pages then
            Finish()
        else
            ShowPage(current + 1)
        end
    end)
    nextButton:SetPoint("BOTTOMRIGHT", -MARGIN, 14)

    -- 1. Welcome: your frame and a target's, as they are set now (their texts shown).
    local welcome = Page("Retail HD UnitFrames")
    local shown = { hover = false }
    Preview(welcome, "player", VIEW.full, 280, 120, shown, { pvp = true }):SetPoint("CENTER", -148, 75)
    Preview(welcome, "target", VIEW.target, 270, 120, shown):SetPoint("CENTER", 148, 75)
    Label(welcome, "GameFontHighlight", L.wizardWelcome, 0, -2)
    Label(welcome, "GameFontDisableSmall", L.wizardBy, 0, -22)
    local start = Button(welcome, L.wizardStart, 220, 36, function()
        ShowPage(2)
    end)
    start:SetPoint("CENTER", 0, -116) -- in the middle of the room under the texts
    start:SetNormalFontObject("GameFontNormalLarge")
    start:SetHighlightFontObject("GameFontHighlightLarge")

    -- 2. Texts: what each bar says, and when both show.
    local texts = Page(L.wizardTexts)
    local viewer = Viewer(texts, 140, nil, { hover = true }) -- the mouse demo, on mouseover
    Options(texts, "health", L.rowHealth, L.descHealth, ns.CHOICES.health, nil, function()
        viewer:PointAt("health")
    end)
    Options(texts, "power", L.rowPower, L.descPower, ns.CHOICES.power, nil, function()
        viewer:PointAt("mana")
    end)
    Options(texts, "hover", L.rowShow, L.descHover, NO_YES, { L.always, L.mouseover }, function()
        viewer:PointAt("health", true)
    end)

    -- 3. Health bar: how its numbers are written and the health loss.
    local bars = Page(L.wizardBars)
    Viewer(bars, 140, function()
        local mode = ns.db.health
        return {
            hover = false,
            health = mode ~= "NONE" and mode ~= "PERCENT" and mode or "CURRENT", -- a number to show
        }
    end, { values = { ns.EXAMPLE, 1905600 } }) -- large enough to abbreviate
    Options(bars, "abbreviate", L.rowNumbers, L.descNumbers, ns.CHOICES.abbreviate)
    Choice(bars, "lossAnimation", L.rowLoss, L.descLoss, 86, NO_YES, { L.noAnimation, L.withAnimation },
        function(card, on)
            Picturing(card, "player", VIEW.bars, { lossAnimation = on }, { loss = true })
        end)

    -- 4. Health color.
    local colors = Page(L.wizardColor)
    Choice(colors, "classColor", L.rowColorYou, L.descColorYou, 80, NO_YES, { L.colorGreen, L.colorClass },
        YouAndTarget)
    Choice(colors, "partyClassColor", L.rowColorParty, L.descColorParty, 74, NO_YES, { L.colorGreen, L.colorClass },
        Members)
    Choice(colors, "reactionColor", L.rowColorReaction, L.descColorReaction, 104, NO_YES,
        { L.colorGreen, L.colorAttitude }, Attitudes)

    -- 5. Level, PvP and portraits: each card the part of the frame its choice changes.
    local look = Page(L.wizardLook)
    Choice(look, "level", L.rowLevel, L.descLevel, 102, ns.CHOICES.level, nil, function(card, style)
        Picturing(card, "player", VIEW.level[style], { level = style, hover = true })
    end)
    Choice(look, "pvp", L.rowPvP, L.descPvP, 96, ns.CHOICES.pvp, nil, function(card, style)
        Picturing(card, "player", VIEW.pvp, { pvp = style }, { pvp = true })
    end)
    Choice(look, "classIcons", L.rowPortrait, L.descPortrait, 90, NO_YES, { L.portrait, L.classIcon },
        function(card, icon)
            Picturing(card, "player", VIEW.portrait, { classIcons = icon })
        end)

    -- 6. Extras: pieces of the frames that can be hidden, shown close.
    local extras = Page(L.wizardExtras)
    Choice(extras, "groupTab", L.rowGroupTab, L.descGroupTab, 80, SHOW_HIDE, { L.show, L.hide },
        function(card, on)
            Picturing(card, "player", VIEW.group, { groupTab = on, hover = true }, { group = true })
        end)
    Choice(extras, "threat", L.rowThreat, L.descThreat, 100, SHOW_HIDE, { L.withThreat, L.noThreat },
        function(card, on)
            Picturing(card, "target", VIEW.threat, { threat = on, hover = true }, { threat = true })
        end)
    Choice(extras, "nameBackground", L.rowNameBackground, L.descNameBackground, 86, SHOW_HIDE,
        { L.withBackground, L.noBackground }, function(card, on)
            Picturing(card, "target", VIEW.nameBackground, { nameBackground = on, hover = true })
        end)

    -- 7. Resting: each card moves only what it is about.
    local rest = Page(L.wizardRest)
    Choice(rest, "restAnimation", L.rowRestAnimation, L.descRestAnimation, 140, SHOW_HIDE, { L.withZzz, L.noZzz },
        function(card, on)
            Picturing(card, "player", VIEW.zzz, { restAnimation = on, restGlow = false, hover = true },
                { resting = true })
        end)
    Choice(rest, "restGlow", L.rowRestGlow, L.descRestGlow, 140, SHOW_HIDE, { L.withGlow, L.noGlow },
        function(card, on)
            Picturing(card, "player", VIEW.glow, { restGlow = on, restAnimation = false, hover = true },
                { resting = true })
        end)

    -- 8. Dark mode: how dark (in the chosen color), and the color.
    local dark = Page(L.wizardDark)
    local Make = Section(dark, L.rowIntensity, L.descDarkMode, #ns.CHOICES.darkMode, 108)
    for i, mode in ipairs(ns.CHOICES.darkMode) do
        local card = Make(i, mode == "OFF" and L.darkOriginal or L["darkMode" .. mode], function()
            ns.SetDarkness(mode)
        end, function()
            return ns.db.darkMode == mode
        end)
        Scene(card)
        Picturing(card, "player", VIEW.ring, function()
            return { darkMode = mode, darkColor = ns.db.darkColor, hover = true }
        end)
    end
    local function Darkness()
        return ns.db.darkMode ~= "OFF" and ns.db.darkMode or "MEDIUM"
    end
    Make = Section(dark, L.rowColor, L.descDarkColor, 2, 108)
    local black = Make(1, L.darkBlack, function()
        ns.Set("darkMode", Darkness()) -- a preset: plain black
    end, function()
        return ns.db.darkMode ~= "OFF" and not ns.CustomColor()
    end)
    Scene(black)
    Picturing(black, "player", VIEW.ring, function()
        return { darkMode = Darkness(), darkColor = { 0, 0, 0 }, hover = true }
    end)
    local other = Make(2, L.darkOther, function()
        ns.PickColor(Refresh)
    end, ns.CustomColor)
    Scene(other)
    Picturing(other, "player", VIEW.ring, function()
        return { darkMode = Darkness(), darkColor = ns.CustomColor() and ns.db.darkColor or EXAMPLE_COLOR,
            hover = true }
    end)

    -- 9. Done: the three ways back to the settings, each a tile with its picture, and a button into
    -- them now.
    local done = Page(L.wizardDone)
    Picture(done, "Interface\\RaidFrame\\ReadyCheck-Ready", 52, 52, 0, 164)
    Bigger(Label(done, "GameFontHighlight", L.wizardDoneHint, 0, 120), NAME_SIZE)

    local typed = CreateFrame("Frame", nil, Tile(done, 1, L.doneChat, L.doneChatHint), "BackdropTemplate")
    typed:SetSize(140, 34) -- the chat's input line
    typed:SetPoint("CENTER", typed:GetParent(), "TOP", 0, -42)
    typed:SetBackdrop(BACKDROP)
    typed:SetBackdropColor(0, 0, 0, 1)
    typed:SetBackdropBorderColor(LIGHT[1], LIGHT[2], LIGHT[3])
    Bigger(Label(typed, "GameFontNormalLarge", "/rhd|cffffffff_|r", 10, 0, "LEFT", "LEFT"), NAME_SIZE)

    local menu = Tile(done, 2, L.doneMenu, L.doneMenuPath)
    Picture(menu, "Interface\\Icons\\INV_Misc_Wrench_01", 52, 52, 0, 34)

    local minimap = Tile(done, 3, L.doneMinimap, L.minimapLeft .. "\n" .. L.minimapRight)
    Picture(minimap, "Interface\\AddOns\\RetailHDUnitFrames\\media\\icon", 56, 56, 0, 34)
    table.insert(refreshers, function()
        minimap:SetAlpha(ns.db.minimapButton and 1 or 0.4) -- its entry turned off in the options
    end)

    local config = Button(done, L.openConfig, 220, 36, function()
        if InCombatLockdown() then -- the client restricts opening its options in combat
            UIErrorsFrame:AddMessage(ERR_NOT_IN_COMBAT, 1, 0.1, 0.1)
            return
        end
        Finish()
        ns.OpenOptions()
    end)
    config:SetPoint("CENTER", 0, -138)
    config:SetNormalFontObject("GameFontNormalLarge")
    config:SetHighlightFontObject("GameFontHighlightLarge")

    -- Progress, between the buttons: which step this is, over one dot per page (a click on a dot
    -- goes straight to its page).
    for i = 1, #pages do
        local dot = CreateFrame("Button", nil, wizard)
        dot:SetSize(14, 14)
        dot:SetPoint("BOTTOM", (i - (#pages + 1) / 2) * 16, 15)
        dot:SetScript("OnClick", function()
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
            ShowPage(i)
        end)
        dots[i] = Picture(dot, DISC, 8, 8, 0, 0, "OVERLAY")
    end
    step = Label(wizard, "GameFontDisableSmall", "", 0, 30, "BOTTOM", "BOTTOM")
end

function ns.ShowWizard()
    if not wizard then
        Build()
    end
    wizard:Show() -- first: only what is visible is drawn again
    ShowPage(1)
end
