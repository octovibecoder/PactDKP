-- PactDKP bootstrap. WoW 1.12.1 / Lua 5.0

PactDKP = PactDKP or {}
PactDKP.version = "2.0.8"

local evf = CreateFrame("Frame", "PactDKPEventFrame", UIParent)
evf:SetWidth(1)
evf:SetHeight(1)
evf:SetPoint("TOPLEFT", 0, 0)
evf:Show()
evf:RegisterEvent("ADDON_LOADED")
evf:RegisterEvent("PLAYER_ENTERING_WORLD")
evf:RegisterEvent("CHAT_MSG_ADDON")
evf:RegisterEvent("RAID_ROSTER_UPDATE")
evf:RegisterEvent("PARTY_MEMBERS_CHANGED")
evf:RegisterEvent("PLAYER_GUILD_UPDATE")
evf:RegisterEvent("GUILD_ROSTER_UPDATE")
evf:SetScript("OnEvent", function()
  PactDKP.OnEvent(event, arg1, arg2, arg3, arg4)
end)
evf:SetScript("OnUpdate", function()
  if PactDKP.OnCommTick then PactDKP.OnCommTick() end
end)

function PactDKP.OnEvent(event, a1, a2, a3, a4)
  if event == "ADDON_LOADED" then
    if a1 == "PactDKP" then
      PactDKP.EnsureDB()
      PactDKP.locale = PactDKP_DB.language
      PactDKP.CreateUI()
      PactDKP.Print(PactDKP.version .. " " .. PactDKP.L("LOADED"))
      PactDKP.RequestGuildRoster()
    end
    return
  end
  if event == "PLAYER_ENTERING_WORLD" then
    PactDKP.UpdateHud()
    PactDKP.RequestGuildRoster()
    if PactDKP.GetPact() then
      PactDKP.SendHello(1)
    end
    return
  end
  if event == "CHAT_MSG_ADDON" then
    PactDKP.HandleAddonMessage(a1, a2, a3, a4)
    return
  end
  if event == "GUILD_ROSTER_UPDATE" then
    if PactDKP.RunNoteJobs then PactDKP.RunNoteJobs() end
    if PactDKP.FlushDKPBroadcast then PactDKP.FlushDKPBroadcast() end
    if PactDKP.GetPact() and PactDKP.CanViewNotes() and not PactDKP.HasPendingNotes() then
      PactDKP.RefreshGuildCache(1)
      if PactDKPFrame and PactDKPFrame:IsShown() then PactDKP.RefreshUI() end
    end
    return
  end
  if event == "RAID_ROSTER_UPDATE" or event == "PARTY_MEMBERS_CHANGED" then
    if PactDKP.GetPact() then
      PactDKP.GroupMembers()
      PactDKP.InviteNewMembers()
      PactDKP.SendHello(1)
      if PactDKP.CanBroadcastDKP() and PactDKP.ScheduleDKPBroadcast then
        PactDKP.ScheduleDKPBroadcast()
      end
      PactDKP.UpdateHud()
      if PactDKPFrame and PactDKPFrame:IsShown() then PactDKP.RefreshUI() end
    elseif (GetNumRaidMembers and GetNumRaidMembers() > 0) or (GetNumPartyMembers and GetNumPartyMembers() > 0) then
      PactDKP.RequestJoinFromGroup()
    end
    return
  end
  if event == "PLAYER_GUILD_UPDATE" then
    PactDKP.RequestGuildRoster()
  end
end

local function restAfter(msg, nparts)
  local from = 1
  local i
  for i = 1, nparts do
    while from <= string.len(msg) and string.sub(msg, from, from) == " " do
      from = from + 1
    end
    local s, e = string.find(msg, "%S+", from)
    if not s then return "" end
    from = e + 1
  end
  while from <= string.len(msg) and string.sub(msg, from, from) == " " do
    from = from + 1
  end
  return string.sub(msg, from)
end

local function word(msg, idx)
  local n = 0
  local from = 1
  while 1 do
    local s, e = string.find(msg, "%S+", from)
    if not s then return nil end
    n = n + 1
    if n == idx then return string.sub(msg, s, e) end
    from = e + 1
  end
end

function PactDKP.OnSlash(msg)
  msg = PactDKP.Trim(msg or "")
  local cmd = string.lower(word(msg, 1) or "")
  if cmd == "" then
    PactDKP.ToggleUI()
    return
  end
  if cmd == "help" or cmd == "?" then
    PactDKP.Print(PactDKP.L("HELP"))
    return
  end
  if cmd == "dkp" then
    local who = word(msg, 2) or UnitName("player")
    local pact = PactDKP.GetPact()
    if not pact then PactDKP.Print(PactDKP.L("NEED_PACT")) return end
    PactDKP.Print(string.format(PactDKP.L("DKP_OF"), who, PactDKP.FormatNum(PactDKP.GetBalance(pact, who))))
    return
  end
  if cmd == "create" then
    local name = restAfter(msg, 1)
    local pact, err = PactDKP.CreatePact(name)
    if not pact then PactDKP.Print(PactDKP.L(err or "NEED_PACT")) return end
    PactDKP.Print(string.format(PactDKP.L("PACT_CREATED"), pact.name))
    PactDKP.OfferJoin()
    PactDKP.RefreshUI()
    return
  end
  if cmd == "raid" then
    local ok, err = PactDKP.AwardRaid(word(msg, 2))
    if not ok then PactDKP.Print(PactDKP.L(err or "NEED_AMOUNT")) end
    return
  end
  if cmd == "+" or cmd == "plus" then
    local ok, err = PactDKP.AwardPlayer(word(msg, 2), tonumber(word(msg, 3)))
    if not ok then PactDKP.Print(PactDKP.L(err or "NEED_AMOUNT")) end
    return
  end
  if cmd == "-" or cmd == "minus" then
    local ok, err = PactDKP.DeductPlayer(word(msg, 2), tonumber(word(msg, 3)))
    if not ok then PactDKP.Print(PactDKP.L(err or "NEED_AMOUNT")) end
    return
  end
  if cmd == "promote" then
    local who = word(msg, 2)
    local ok, err = PactDKP.Promote(who)
    if ok then PactDKP.Print(string.format(PactDKP.L("PROMOTED"), who)) else PactDKP.Print(PactDKP.L(err or "NOT_OFFICER")) end
    return
  end
  if cmd == "demote" then
    local who = word(msg, 2)
    local ok, err = PactDKP.Demote(who)
    if ok then PactDKP.Print(string.format(PactDKP.L("DEMOTED"), who)) else PactDKP.Print(PactDKP.L(err or "NOT_OFFICER")) end
    return
  end
  if cmd == "sync" then
    PactDKP.RequestGuildRoster()
    PactDKP.SendHello(1)
    if PactDKP.CanBroadcastDKP() then PactDKP.BroadcastDKP(1) end
    PactDKP.Print(PactDKP.L("SYNC_OK"))
    return
  end
  if cmd == "offer" then
    PactDKP.OfferJoin()
    return
  end
  if cmd == "leave" or cmd == "delete" then
    PactDKP.ShowDeletePact()
    return
  end
  PactDKP.Print(PactDKP.L("HELP"))
end

SLASH_PACTDKP1 = "/pact"
SLASH_PACTDKP2 = "/pactdkp"
SLASH_PACTDKP3 = "/pdkp"
SlashCmdList["PACTDKP"] = function(msg)
  PactDKP.OnSlash(msg)
end
