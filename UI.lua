-- PactDKP UI. Frames built in Lua for WoW 1.12.1.

PactDKP = PactDKP or {}
PactDKP.ui = PactDKP.ui or {}

local UI = PactDKP.ui
UI.tab = "raid"
UI.raidOff = 0
UI.raidRows = 13
UI.selected = nil
UI.built = nil

local function FS(parent, template, size)
  local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontNormal")
  if size then fs:SetTextHeight(size) end
  return fs
end

local function Tip(frame, text)
  frame:SetScript("OnEnter", function()
    GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
    GameTooltip:SetText(text)
    GameTooltip:Show()
  end)
  frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local uid = 0
local function Btn(parent, name, text, w, h, fn)
  uid = uid + 1
  local b = CreateFrame("Button", name or ("PactDKPBtn" .. uid), parent, "UIPanelButtonTemplate")
  b:SetWidth(w)
  b:SetHeight(h)
  b:SetText(text)
  b:SetScript("OnClick", fn)
  return b
end

local function Edit(parent, name, w, h)
  local e = CreateFrame("EditBox", name, parent)
  e:SetWidth(w)
  e:SetHeight(h)
  e:SetAutoFocus(nil)
  e:SetFontObject(ChatFontNormal)
  e:SetTextInsets(5, 5, 0, 0)
  e:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = 1, tileSize = 16, edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 }
  })
  e:SetBackdropColor(0, 0, 0, 0.85)
  e:SetScript("OnEscapePressed", function() this:ClearFocus() end)
  return e
end

local function Backdrop(f, dialog)
  if dialog then
    f:SetBackdrop({
      bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
      edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
      tile = 1, tileSize = 32, edgeSize = 32,
      insets = { left = 11, right = 12, top = 12, bottom = 11 }
    })
  else
    f:SetBackdrop({
      bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = 1, tileSize = 16, edgeSize = 16,
      insets = { left = 4, right = 4, top = 4, bottom = 4 }
    })
    f:SetBackdropColor(0.08, 0.08, 0.1, 0.95)
  end
end

local function ClassColor(class)
  local c = PactDKP_ClassColors[class or ""]
  if not c then return 0.8, 0.8, 0.8 end
  return c.r, c.g, c.b
end

function PactDKP.ToggleUI()
  if not UI.built then PactDKP.CreateUI() end
  if PactDKPFrame:IsShown() then PactDKPFrame:Hide() else PactDKPFrame:Show() PactDKP.RefreshUI() end
end

function PactDKP.ShowUI()
  if not UI.built then PactDKP.CreateUI() end
  PactDKPFrame:Show()
  PactDKP.RefreshUI()
end

function PactDKP.CreateUI()
  if UI.built then return end
  UI.built = 1
  PactDKP.CreateMain()
  PactDKP.CreateMinimap()
  PactDKP.CreateHud()
  PactDKP.CreateDialogs()
end

function PactDKP.CreateMain()
  local f = CreateFrame("Frame", "PactDKPFrame", UIParent)
  f:SetWidth(780)
  f:SetHeight(560)
  f:SetPoint("CENTER", 0, 0)
  f:SetFrameStrata("DIALOG")
  f:SetMovable(1)
  f:EnableMouse(1)
  if f.SetClampedToScreen then f:SetClampedToScreen(1) end
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function() this:StartMoving() end)
  f:SetScript("OnDragStop", function() this:StopMovingOrSizing() end)
  f:SetScript("OnShow", function() PactDKP.RefreshUI() end)
  Backdrop(f, 1)
  table.insert(UISpecialFrames, "PactDKPFrame")
  f:Hide()

  local title = FS(f, "GameFontNormalLarge")
  title:SetPoint("TOP", 0, -16)
  title:SetText("PactDKP")
  title:SetTextColor(1, 0.82, 0)
  UI.title = title

  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -4, -4)

  UI.status = FS(f, "GameFontHighlightSmall")
  UI.status:SetPoint("TOPLEFT", 22, -40)
  UI.status:SetPoint("TOPRIGHT", -22, -40)
  UI.status:SetJustifyH("LEFT")

  UI.mydkp = FS(f, "GameFontNormalLarge")
  UI.mydkp:SetPoint("TOPRIGHT", -48, -16)
  UI.mydkp:SetTextColor(0.4, 1, 0.5)

  local tabs = { "raid", "officers", "settings" }
  local keys = { "TAB_RAID", "TAB_OFFICERS", "TAB_SETTINGS" }
  UI.tabs = {}
  local i
  for i = 1, 3 do
    local id = tabs[i]
    local b = Btn(f, "PactDKPTab"..i, PactDKP.L(keys[i]), 230, 22, function()
      PactDKP.SetTab(id)
    end)
    b:SetPoint("TOPLEFT", 18 + (i - 1) * 246, -60)
    UI.tabs[id] = b
  end

  UI.pages = {}
  local pnames = tabs
  for i = 1, 3 do
    local page = CreateFrame("Frame", nil, f)
    page:SetPoint("TOPLEFT", 16, -88)
    page:SetPoint("BOTTOMRIGHT", -16, 16)
    page:Hide()
    UI.pages[pnames[i]] = page
  end

  PactDKP.BuildRaidPage(UI.pages.raid)
  PactDKP.BuildOfficersPage(UI.pages.officers)
  PactDKP.BuildSettingsPage(UI.pages.settings)
  PactDKP.BuildFirstRun(f)
  PactDKP.SetTab("raid")
end

function PactDKP.BuildFirstRun(parent)
  local p = CreateFrame("Frame", "PactDKPFirstRun", parent)
  p:SetPoint("TOPLEFT", 10, -38)
  p:SetPoint("BOTTOMRIGHT", -10, 10)
  p:EnableMouse(1)
  p:SetBackdrop({
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = 1, tileSize = 32, edgeSize = 32,
    insets = { left = 11, right = 12, top = 12, bottom = 11 }
  })
  p:SetBackdropColor(0, 0, 0, 1)
  p:SetFrameLevel((parent.GetFrameLevel and parent:GetFrameLevel() or 10) + 30)
  UI.firstRun = p
  local hint = FS(p, "GameFontHighlight")
  hint:SetPoint("TOP", 0, -48)
  hint:SetWidth(520)
  hint:SetText(PactDKP.L("FIRST_RUN"))
  UI.firstHint = hint
  local lab = FS(p, "GameFontNormal")
  lab:SetPoint("TOP", 0, -120)
  lab:SetText(PactDKP.L("PACT_NAME"))
  local e = Edit(p, "PactDKPCreateName", 280, 24)
  e:SetPoint("TOP", 0, -142)
  UI.createName = e
  local b = Btn(p, nil, PactDKP.L("CREATE_PACT"), 200, 28, function()
    local name = UI.createName:GetText()
    local pact, err = PactDKP.CreatePact(name)
    if not pact then
      PactDKP.Print(PactDKP.L(err or "NEED_PACT"))
      return
    end
    PactDKP.Print(string.format(PactDKP.L("PACT_CREATED"), pact.name))
    PactDKP.OfferJoin()
    PactDKP.RefreshUI()
  end)
  b:SetPoint("TOP", 0, -182)
  local j = Btn(p, nil, PactDKP.L("JOIN_PACT"), 200, 28, function()
    PactDKP.RequestJoinFromGroup(1)
  end)
  j:SetPoint("TOP", 0, -218)
  UI.joinBtn = j
end

function PactDKP.BuildRaidPage(p)
  local list = CreateFrame("Frame", nil, p)
  list:SetPoint("TOPLEFT", 4, -28)
  list:SetPoint("BOTTOMLEFT", 4, 28)
  list:SetWidth(430)
  Backdrop(list, nil)
  UI.raidList = list

  local search = Edit(p, "PactDKPRaidSearch", 160, 20)
  search:SetPoint("TOPLEFT", 6, -4)
  search:SetText("")
  UI.raidSearch = search
  search:SetScript("OnTextChanged", function() PactDKP.RefreshRaidList() end)

  UI.raidMeta = FS(p, "GameFontDisableSmall")
  UI.raidMeta:SetPoint("TOPLEFT", 176, -8)

  UI.raidLine = {}
  local i
  for i = 1, UI.raidRows do
    local row = CreateFrame("Button", nil, list)
    row:SetHeight(26)
    row:SetPoint("TOPLEFT", 6, -6 - (i - 1) * 27)
    row:SetPoint("TOPRIGHT", -6, -6 - (i - 1) * 27)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local bg = row:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetTexture(1, 1, 1, 0.04)
    row.bg = bg
    row.name = FS(row, "GameFontHighlightSmall")
    row.name:SetPoint("LEFT", 6, 0)
    row.name:SetWidth(140)
    row.name:SetJustifyH("LEFT")
    row.guild = FS(row, "GameFontDisableSmall")
    row.guild:SetPoint("LEFT", 148, 0)
    row.guild:SetWidth(140)
    row.guild:SetJustifyH("LEFT")
    row.dkp = FS(row, "GameFontNormalSmall")
    row.dkp:SetPoint("RIGHT", -8, 0)
    row.dkp:SetJustifyH("RIGHT")
    row:SetScript("OnClick", function()
      UI.selected = this.player
      if arg1 == "RightButton" then PactDKP.ShowPlayerPopup(this.player) end
      PactDKP.RefreshRaidList()
      PactDKP.RefreshSelected()
    end)
    row:SetScript("OnEnter", function()
      this.bg:SetTexture(1, 0.82, 0, 0.15)
    end)
    row:SetScript("OnLeave", function()
      PactDKP.PaintRaidRow(this)
    end)
    UI.raidLine[i] = row
  end
  list:EnableMouseWheel(1)
  list:SetScript("OnMouseWheel", function()
    UI.raidOff = UI.raidOff - arg1
    PactDKP.RefreshRaidList()
  end)

  UI.footer = FS(p, "GameFontDisableSmall")
  UI.footer:SetPoint("BOTTOMLEFT", 8, 8)
  UI.footer:SetWidth(420)
  UI.footer:SetJustifyH("LEFT")

  local side = CreateFrame("Frame", nil, p)
  side:SetPoint("TOPRIGHT", -4, -4)
  side:SetPoint("BOTTOMRIGHT", -4, 4)
  side:SetWidth(300)
  Backdrop(side, nil)
  UI.side = side

  local h = FS(side, "GameFontNormal")
  h:SetPoint("TOPLEFT", 12, -12)
  h:SetText(PactDKP.L("AWARD_RAID"))

  local hint = FS(side, "GameFontDisableSmall")
  hint:SetPoint("TOPLEFT", 12, -30)
  hint:SetWidth(276)
  hint:SetJustifyH("LEFT")
  hint:SetText(PactDKP.L("AWARD_RAID_HINT"))

  local al = FS(side, "GameFontHighlightSmall")
  al:SetPoint("TOPLEFT", 12, -58)
  al:SetText(PactDKP.L("AMOUNT"))
  local amt = Edit(side, "PactDKPRaidAmt", 80, 22)
  amt:SetPoint("TOPLEFT", 80, -54)
  amt:SetNumeric(1)
  amt:SetMaxLetters(6)
  amt:SetText("1")
  UI.raidAmt = amt
  amt:SetScript("OnEnterPressed", function()
    this:ClearFocus()
    PactDKP.ClickAwardRaid()
  end)

  local award = Btn(side, nil, PactDKP.L("AWARD_RAID"), 276, 26, function()
    PactDKP.ClickAwardRaid()
  end)
  award:SetPoint("TOPLEFT", 12, -86)
  UI.awardRaidBtn = award

  local div = side:CreateTexture(nil, "ARTWORK")
  div:SetHeight(2)
  div:SetPoint("TOPLEFT", 12, -126)
  div:SetPoint("TOPRIGHT", -12, -126)
  div:SetTexture(0.4, 0.35, 0.2, 0.9)

  UI.selTitle = FS(side, "GameFontNormal")
  UI.selTitle:SetPoint("TOPLEFT", 12, -142)

  UI.selDkp = FS(side, "GameFontHighlight")
  UI.selDkp:SetPoint("TOPLEFT", 12, -162)

  local playerHint = FS(side, "GameFontDisableSmall")
  playerHint:SetPoint("TOPLEFT", 12, -184)
  playerHint:SetWidth(276)
  playerHint:SetJustifyH("LEFT")
  playerHint:SetText(PactDKP.L("PLAYER_DKP_HINT"))

  local pal = FS(side, "GameFontHighlightSmall")
  pal:SetPoint("TOPLEFT", 12, -212)
  pal:SetText(PactDKP.L("AMOUNT"))
  local pamt = Edit(side, "PactDKPPlayerAmt", 80, 22)
  pamt:SetPoint("TOPLEFT", 80, -208)
  pamt:SetNumeric(1)
  pamt:SetMaxLetters(6)
  pamt:SetText("1")
  UI.playerAmt = pamt

  UI.awardBtn = Btn(side, nil, PactDKP.L("AWARD"), 132, 26, function()
    if not UI.selected then PactDKP.Print(PactDKP.L("NEED_PLAYER")) return end
    local ev, err = PactDKP.AwardPlayer(UI.selected, UI.playerAmt:GetText())
    if not ev then PactDKP.Print(PactDKP.L(err or "NEED_AMOUNT")) end
    PactDKP.RefreshUI()
  end)
  UI.awardBtn:SetPoint("TOPLEFT", 12, -242)

  UI.deductBtn = Btn(side, nil, PactDKP.L("DEDUCT"), 132, 26, function()
    if not UI.selected then PactDKP.Print(PactDKP.L("NEED_PLAYER")) return end
    local ev, err = PactDKP.DeductPlayer(UI.selected, UI.playerAmt:GetText())
    if not ev then PactDKP.Print(PactDKP.L(err or "NEED_AMOUNT")) end
    PactDKP.RefreshUI()
  end)
  UI.deductBtn:SetPoint("TOPLEFT", 156, -242)

  UI.offOnly = {}
  UI.offOnly[1] = UI.awardRaidBtn
  UI.offOnly[2] = UI.awardBtn
  UI.offOnly[3] = UI.deductBtn
end

function PactDKP.ClickAwardRaid()
  local ev, err = PactDKP.AwardRaid(UI.raidAmt:GetText())
  if not ev then PactDKP.Print(PactDKP.L(err or "NEED_AMOUNT")) end
  PactDKP.RefreshUI()
end

function PactDKP.PaintRaidRow(row)
  if not row.player then
    row.bg:SetTexture(1, 1, 1, 0.03)
    return
  end
  if UI.selected == row.player then
    row.bg:SetTexture(0.2, 0.45, 0.15, 0.45)
  else
    row.bg:SetTexture(1, 1, 1, 0.04)
  end
end

function PactDKP.BuildOfficersPage(p)
  UI.offList = FS(p, "GameFontHighlight")
  UI.offList:SetPoint("TOPLEFT", 12, -12)
  UI.offList:SetJustifyH("LEFT")
  UI.offList:SetWidth(360)

  local lab = FS(p, "GameFontNormal")
  lab:SetPoint("TOPLEFT", 400, -16)
  lab:SetText(PactDKP.L("NAME"))
  local e = Edit(p, "PactDKPOffName", 200, 22)
  e:SetPoint("TOPLEFT", 400, -36)
  UI.offName = e

  UI.promoteBtn = Btn(p, nil, PactDKP.L("PROMOTE"), 200, 24, function()
    local name = UI.offName:GetText()
    if UI.selected and (not name or name == "") then name = UI.selected end
    local ok, err = PactDKP.Promote(name)
    if not ok then PactDKP.Print(PactDKP.L(err or "NOT_OFFICER")) else PactDKP.Print(string.format(PactDKP.L("PROMOTED"), name)) end
    PactDKP.RefreshUI()
  end)
  UI.promoteBtn:SetPoint("TOPLEFT", 400, -68)

  UI.demoteBtn = Btn(p, nil, PactDKP.L("DEMOTE"), 200, 24, function()
    local name = UI.offName:GetText()
    if UI.selected and (not name or name == "") then name = UI.selected end
    local ok, err = PactDKP.Demote(name)
    if not ok then PactDKP.Print(PactDKP.L(err or "NOT_OFFICER")) else PactDKP.Print(string.format(PactDKP.L("DEMOTED"), name)) end
    PactDKP.RefreshUI()
  end)
  UI.demoteBtn:SetPoint("TOPLEFT", 400, -98)

  UI.keyWarn = FS(p, "GameFontDisableSmall")
  UI.keyWarn:SetPoint("TOPLEFT", 12, -210)
  UI.keyWarn:SetWidth(720)
  UI.keyWarn:SetJustifyH("LEFT")
end

function PactDKP.BuildSettingsPage(p)
  UI.optAnnounce = CreateFrame("CheckButton", "PactDKPOptAnnounce", p, "UICheckButtonTemplate")
  UI.optAnnounce:SetPoint("TOPLEFT", 8, -8)
  local a1 = FS(p, "GameFontHighlight")
  a1:SetPoint("LEFT", UI.optAnnounce, "RIGHT", 0, 0)
  a1:SetText(PactDKP.L("SETTINGS_ANNOUNCE"))
  UI.optAnnounce:SetScript("OnClick", function()
    PactDKP_DB.announce = this:GetChecked() and 1 or 0
  end)

  UI.optMinimap = CreateFrame("CheckButton", "PactDKPOptMinimap", p, "UICheckButtonTemplate")
  UI.optMinimap:SetPoint("TOPLEFT", 8, -36)
  local a2 = FS(p, "GameFontHighlight")
  a2:SetPoint("LEFT", UI.optMinimap, "RIGHT", 0, 0)
  a2:SetText(PactDKP.L("SETTINGS_MINIMAP"))
  UI.optMinimap:SetScript("OnClick", function()
    PactDKP_Char.minimap.hide = this:GetChecked() and nil or 1
    PactDKP.UpdateMinimap()
  end)

  UI.optHud = CreateFrame("CheckButton", "PactDKPOptHud", p, "UICheckButtonTemplate")
  UI.optHud:SetPoint("TOPLEFT", 8, -64)
  local a3 = FS(p, "GameFontHighlight")
  a3:SetPoint("LEFT", UI.optHud, "RIGHT", 0, 0)
  a3:SetText(PactDKP.L("SETTINGS_HUD"))
  UI.optHud:SetScript("OnClick", function()
    PactDKP_DB.showHud = this:GetChecked() and 1 or 0
    PactDKP.UpdateHud()
  end)

  local lang = FS(p, "GameFontNormal")
  lang:SetPoint("TOPLEFT", 16, -104)
  lang:SetText(PactDKP.L("SETTINGS_LANGUAGE"))
  Btn(p, nil, PactDKP.L("LANG_RU"), 120, 22, function()
    PactDKP.SetLanguage("ruRU")
  end):SetPoint("TOPLEFT", 16, -126)
  Btn(p, nil, PactDKP.L("LANG_EN"), 120, 22, function()
    PactDKP.SetLanguage("enUS")
  end):SetPoint("TOPLEFT", 146, -126)

  Btn(p, nil, PactDKP.L("DELETE_PACT"), 200, 24, function()
    PactDKP.ShowDeletePact()
  end):SetPoint("TOPLEFT", 16, -168)
end

function PactDKP.CreateMinimap()
  local b = CreateFrame("Button", "PactDKPMinimapButton", Minimap)
  b:SetWidth(32)
  b:SetHeight(32)
  b:SetFrameStrata("MEDIUM")
  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  local icon = b:CreateTexture(nil, "BACKGROUND")
  icon:SetTexture("Interface\\Icons\\INV_Misc_Coin_01")
  icon:SetWidth(20)
  icon:SetHeight(20)
  icon:SetPoint("CENTER", 0, 1)
  b.icon = icon
  local ov = b:CreateTexture(nil, "OVERLAY")
  ov:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  ov:SetWidth(54)
  ov:SetHeight(54)
  ov:SetPoint("TOPLEFT", 0, 0)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:RegisterForDrag("LeftButton")
  b:SetScript("OnClick", function()
    if arg1 == "RightButton" then
      if PactDKPHud:IsShown() then PactDKPHud:Hide() else PactDKPHud:Show() end
    else
      PactDKP.ToggleUI()
    end
  end)
  b:SetScript("OnDragStart", function()
    this:SetScript("OnUpdate", function()
      local mx, my = GetCursorPosition()
      local cx, cy = Minimap:GetCenter()
      local scale = Minimap:GetScale() or 1
      local dx = mx / scale - cx
      local dy = my / scale - cy
      local ang = math.deg(math.atan2(dy, dx))
      if ang < 0 then ang = ang + 360 end
      PactDKP_Char.minimap.angle = ang
      PactDKP.UpdateMinimap()
    end)
  end)
  b:SetScript("OnDragStop", function() this:SetScript("OnUpdate", nil) end)
  b:SetScript("OnEnter", function()
    GameTooltip:SetOwner(this, "ANCHOR_LEFT")
    GameTooltip:SetText(PactDKP.L("MINIMAP_TIP"))
    GameTooltip:AddLine(string.format(PactDKP.L("YOU_HAVE"), PactDKP.FormatNum(PactDKP.MyDKP())), 1, 1, 1)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  UI.minimap = b
  PactDKP.UpdateMinimap()
end

function PactDKP.UpdateMinimap()
  if not UI.minimap then return end
  if PactDKP_Char.minimap and PactDKP_Char.minimap.hide then
    UI.minimap:Hide()
    return
  end
  UI.minimap:Show()
  local angle = (PactDKP_Char.minimap.angle or 220) * math.pi / 180
  local r = 80
  UI.minimap:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

function PactDKP.CreateHud()
  local f = CreateFrame("Button", "PactDKPHud", UIParent)
  f:SetWidth(140)
  f:SetHeight(36)
  f:SetPoint("TOP", 0, -180)
  f:SetMovable(1)
  f:EnableMouse(1)
  f:RegisterForDrag("LeftButton")
  f:RegisterForClicks("LeftButtonUp")
  f:SetScript("OnDragStart", function() this:StartMoving() end)
  f:SetScript("OnDragStop", function() this:StopMovingOrSizing() end)
  f:SetScript("OnClick", function() PactDKP.ToggleUI() end)
  Backdrop(f, nil)
  f:SetBackdropColor(0, 0, 0, 0.7)
  local icon = f:CreateTexture(nil, "ARTWORK")
  icon:SetTexture("Interface\\Icons\\INV_Misc_Coin_01")
  icon:SetWidth(22)
  icon:SetHeight(22)
  icon:SetPoint("LEFT", 8, 0)
  UI.hudText = FS(f, "GameFontNormal")
  UI.hudText:SetPoint("LEFT", 34, 0)
  UI.hudText:SetText("0 DKP")
  f:SetScript("OnEnter", function()
    GameTooltip:SetOwner(this, "ANCHOR_BOTTOM")
    GameTooltip:SetText(string.format(PactDKP.L("HUD_TIP"), PactDKP.FormatNum(PactDKP.MyDKP())))
    GameTooltip:Show()
  end)
  f:SetScript("OnLeave", function() GameTooltip:Hide() end)
  UI.hud = f
  f:Hide()
end

function PactDKP.CreateDialogs()
  local d = CreateFrame("Frame", "PactDKPDialog", UIParent)
  d:SetWidth(420)
  d:SetHeight(160)
  d:SetPoint("CENTER", 0, 80)
  d:SetFrameStrata("FULLSCREEN_DIALOG")
  Backdrop(d, 1)
  d:Hide()
  UI.dlgText = FS(d, "GameFontHighlight")
  UI.dlgText:SetPoint("TOP", 0, -28)
  UI.dlgText:SetWidth(360)
  UI.dlgYes = Btn(d, nil, PactDKP.L("YES"), 100, 24, function()
    if UI.dlgOnYes then UI.dlgOnYes() end
    PactDKPDialog:Hide()
  end)
  UI.dlgYes:SetPoint("BOTTOMLEFT", 70, 24)
  UI.dlgNo = Btn(d, nil, PactDKP.L("NO"), 100, 24, function()
    if UI.dlgOnNo then UI.dlgOnNo() end
    PactDKPDialog:Hide()
  end)
  UI.dlgNo:SetPoint("BOTTOMRIGHT", -70, 24)
  UI.dialog = d
end

function PactDKP.SetLanguage(loc)
  if not loc then return end
  if PactDKP_DB.language == loc then return end
  PactDKP_DB.language = loc
  PactDKP.locale = loc
  if not UI.built then PactDKP.CreateUI() end
  UI.dlgText:SetText(PactDKP.L("CONFIRM_RELOAD"))
  if UI.dlgYes then UI.dlgYes:SetText(PactDKP.L("YES")) end
  if UI.dlgNo then UI.dlgNo:SetText(PactDKP.L("NO")) end
  UI.dlgOnYes = function()
    if ReloadUI then ReloadUI() end
  end
  UI.dlgOnNo = function() end
  PactDKPDialog:Show()
end

function PactDKP.ShowJoinPrompt(from, name, id)
  if not UI.built then PactDKP.CreateUI() end
  PactDKP.ShowUI()
  UI.dlgText:SetText(string.format(PactDKP.L("JOIN_PROMPT"), from or "?", name or id or "?"))
  UI.dlgOnYes = function() PactDKP.AcceptJoin() end
  UI.dlgOnNo = function() PactDKP.DeclineJoin() end
  PactDKPDialog:Show()
end

function PactDKP.ShowDeletePact()
  if not UI.built then PactDKP.CreateUI() end
  local pact = PactDKP.GetPact()
  if not pact then
    PactDKP.Print(PactDKP.L("NEED_PACT"))
    return
  end
  UI.dlgText:SetText(string.format(PactDKP.L("CONFIRM_DELETE_PACT"), pact.name or pact.id))
  UI.dlgOnYes = function()
    local name = PactDKP.DeletePact()
    if name then PactDKP.Print(string.format(PactDKP.L("PACT_DELETED"), name)) end
    PactDKP.RefreshUI()
  end
  UI.dlgOnNo = function() end
  PactDKPDialog:Show()
end

function PactDKP.ShowPlayerPopup(name)
  if not name then return end
  UI.selected = name
  if UI.offName then UI.offName:SetText(name) end
  PactDKP.RefreshSelected()
end

function PactDKP.SetTab(id)
  if id ~= "raid" and id ~= "officers" and id ~= "settings" then id = "raid" end
  UI.tab = id
  if not PactDKP.GetPact() then
    PactDKP.RefreshUI()
    return
  end
  local k, page
  for k, page in pairs(UI.pages) do
    if k == id then page:Show() else page:Hide() end
  end
  PactDKP.RefreshUI()
end

function PactDKP.RefreshUI()
  if not UI.built then return end
  local pact = PactDKP.GetPact()
  local k
  if pact then
    if UI.firstRun then UI.firstRun:Hide() end
    if UI.tabs then
      for k in pairs(UI.tabs) do UI.tabs[k]:Show() end
    end
    if UI.pages then
      for k in pairs(UI.pages) do
        if k == (UI.tab or "raid") then UI.pages[k]:Show() else UI.pages[k]:Hide() end
      end
    end
    if UI.mydkp then
      UI.mydkp:Show()
      UI.mydkp:SetText(PactDKP.FormatNum(PactDKP.MyDKP()) .. " DKP")
    end
    if UI.title then UI.title:SetText("PactDKP  —  " .. (pact.name or "")) end
    if UI.status then
      UI.status:Show()
      local home = pact.homeGuild and pact.homeGuild ~= "" and (PactDKP.L("HOME_GUILD") .. ": " .. pact.homeGuild) or ""
      local sync = pact.lastSync and pact.lastSync > 0 and string.format(PactDKP.L("SYNC_AGO"), PactDKP.Ago(pact.lastSync)) or PactDKP.L("SYNC_WAIT")
      UI.status:SetText(PactDKP.L("PACT") .. ": " .. pact.name .. "   |   " .. home .. "   |   " .. sync)
    end
  else
    if UI.pages then
      for k in pairs(UI.pages) do UI.pages[k]:Hide() end
    end
    if UI.tabs then
      for k in pairs(UI.tabs) do UI.tabs[k]:Hide() end
    end
    if UI.mydkp then UI.mydkp:Hide() end
    if UI.status then UI.status:Hide() end
    if UI.title then UI.title:SetText("PactDKP") end
    if UI.firstRun then
      UI.firstRun:Show()
      if UI.firstHint then UI.firstHint:SetText(PactDKP.L("FIRST_RUN")) end
    end
  end
  local can = PactDKP.CanAward()
  local i
  if UI.offOnly then
    for i = 1, table.getn(UI.offOnly) do
      if can then UI.offOnly[i]:Enable() else UI.offOnly[i]:Disable() end
    end
  end
  if pact then
    PactDKP.RefreshRaidList()
    PactDKP.RefreshSelected()
    PactDKP.RefreshOfficers()
    PactDKP.RefreshSettings()
  end
  PactDKP.UpdateHud()
end

function PactDKP.RefreshRaidList()
  if not UI.raidLine then return end
  local members, gcount, missing = PactDKP.GroupMembers()
  local filter = string.lower(UI.raidSearch and UI.raidSearch:GetText() or "")
  local filtered = {}
  local n = 0
  local i
  for i = 1, table.getn(members) do
    local m = members[i]
    if filter == "" or string.find(string.lower(m.name), filter, 1, 1) or string.find(string.lower(m.guild or ""), filter, 1, 1) then
      n = n + 1
      filtered[n] = m
    end
  end
  if UI.raidOff < 0 then UI.raidOff = 0 end
  if UI.raidOff > n - UI.raidRows then UI.raidOff = math.max(0, n - UI.raidRows) end
  for i = 1, UI.raidRows do
    local row = UI.raidLine[i]
    local m = filtered[i + UI.raidOff]
    if m then
      row.player = m.name
      row.name:SetText(m.name)
      row.name:SetTextColor(ClassColor(m.class))
      row.guild:SetText(m.guild ~= "" and m.guild or "-")
      row.dkp:SetText(PactDKP.FormatNum(m.dkp))
      if m.dkp < 0 then row.dkp:SetTextColor(1, 0.35, 0.3) else row.dkp:SetTextColor(0.5, 1, 0.5) end
      row:Show()
      PactDKP.PaintRaidRow(row)
    else
      row.player = nil
      row:Hide()
    end
  end
  if UI.raidMeta then
    UI.raidMeta:SetText(string.format(PactDKP.L("RAID_COUNT"), table.getn(members)) .. "   " .. string.format(PactDKP.L("GUILD_COUNT"), gcount or 0))
  end
  local pact = PactDKP.GetPact()
  local last = pact and pact.lastActionText or ""
  if UI.footer then
    UI.footer:SetText(last)
  end
end

function PactDKP.RefreshSelected()
  if not UI.selTitle then return end
  local name = UI.selected
  if not name then
    UI.selTitle:SetText(PactDKP.L("SELECTED") .. ": -")
    UI.selDkp:SetText("")
    return
  end
  local pact = PactDKP.GetPact()
  local dkp = pact and PactDKP.GetBalance(pact, name) or 0
  UI.selTitle:SetText(PactDKP.L("SELECTED") .. ": " .. name)
  UI.selDkp:SetText(PactDKP.L("DKP") .. ": " .. PactDKP.FormatNum(dkp))
end

function PactDKP.RefreshOfficers()
  if not UI.offList then return end
  local pact = PactDKP.GetPact()
  if not pact then
    UI.offList:SetText("")
    return
  end
  local names = PactDKP.OfficerNames(pact)
  local lines = { PactDKP.L("OFFICER_LIST") .. ":" }
  local i
  for i = 1, table.getn(names) do
    local extra = PactDKP.PeerHasAddon(names[i]) and "  •" or ""
    lines[i + 1] = "  " .. i .. ". " .. names[i] .. extra
  end
  UI.offList:SetText(table.concat(lines, "\n"))
  if UI.keyWarn then
    UI.keyWarn:SetText(PactDKP.L("OFFICER_HINT"))
  end
  local can = PactDKP.CanInvite()
  if UI.promoteBtn then
    if can then
      UI.promoteBtn:Enable() UI.demoteBtn:Enable()
    else
      UI.promoteBtn:Disable() UI.demoteBtn:Disable()
    end
  end
end

function PactDKP.RefreshSettings()
  if not UI.optAnnounce then return end
  UI.optAnnounce:SetChecked(PactDKP_DB.announce == 1 and 1 or nil)
  UI.optMinimap:SetChecked((not PactDKP_Char.minimap.hide) and 1 or nil)
  UI.optHud:SetChecked(PactDKP_DB.showHud == 1 and 1 or nil)
end

function PactDKP.UpdateHud()
  if not UI.hud then return end
  local inGroup = (GetNumRaidMembers and GetNumRaidMembers() > 0) or (GetNumPartyMembers and GetNumPartyMembers() > 0)
  if PactDKP_DB.showHud == 1 and inGroup and PactDKP.GetPact() then
    UI.hud:Show()
    UI.hudText:SetText(PactDKP.FormatNum(PactDKP.MyDKP()) .. " DKP")
  else
    if PactDKP_DB.showHud ~= 1 then UI.hud:Hide() end
    if UI.hudText then UI.hudText:SetText(PactDKP.FormatNum(PactDKP.MyDKP()) .. " DKP") end
  end
end
