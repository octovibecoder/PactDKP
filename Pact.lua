-- PactDKP pact, officers, local DKP cache. Lua 5.0 / 1.12.1

PactDKP = PactDKP or {}

function PactDKP.EnsureDB()
  if type(PactDKP_DB) ~= "table" then PactDKP_DB = {} end
  if type(PactDKP_DB.pacts) ~= "table" then PactDKP_DB.pacts = {} end
  if type(PactDKP_Char) ~= "table" then PactDKP_Char = {} end
  if PactDKP_Char.minimap == nil then
    PactDKP_Char.minimap = { angle = 220, hide = nil }
  end
  if PactDKP_DB.announce == nil then PactDKP_DB.announce = 1 end
  if PactDKP_DB.showHud == nil then PactDKP_DB.showHud = 1 end
  if not PactDKP_DB.language then
    local loc = GetLocale and GetLocale() or "enUS"
    if loc == "ruRU" then PactDKP_DB.language = "ruRU" else PactDKP_DB.language = "enUS" end
  end
  PactDKP.locale = PactDKP_DB.language
  local id, pact
  for id, pact in pairs(PactDKP_DB.pacts) do
    if type(pact.officers) ~= "table" then pact.officers = {} end
    if type(pact.roster) ~= "table" then pact.roster = {} end
    if type(pact.dkp) ~= "table" then pact.dkp = {} end
  end
end

function PactDKP.GetPact()
  PactDKP.EnsureDB()
  if not PactDKP_DB.active then return nil end
  return PactDKP_DB.pacts[PactDKP_DB.active]
end

function PactDKP.NewPactRecord(id, name, realm, founder, homeGuild)
  return {
    id = id,
    name = name,
    realm = realm,
    founder = founder,
    homeGuild = homeGuild or "",
    created = time() or 0,
    officers = {},
    roster = {},
    dkp = {},
    lastSync = 0,
    lastActionText = "",
  }
end

function PactDKP.NoteOfficer(pact, name)
  if not pact or not name then return end
  local key = PactDKP.NameKey(name)
  if not key then return end
  name = PactDKP.NormName(name)
  if not pact.officers then pact.officers = {} end
  pact.officers[key] = { name = name, active = 1 }
end

function PactDKP.IsOfficerName(pact, name)
  if not pact or not name then return nil end
  if pact.founder and PactDKP.NameKey(pact.founder) == PactDKP.NameKey(name) then
    return 1
  end
  local o = pact.officers and pact.officers[PactDKP.NameKey(name)]
  return o and o.active
end

function PactDKP.IsSelfOfficer()
  local pact = PactDKP.GetPact()
  if not pact then return nil end
  return PactDKP.IsOfficerName(pact, UnitName("player"))
end

function PactDKP.CanInvite()
  return PactDKP.IsSelfOfficer()
end

function PactDKP.CanAward()
  if not PactDKP.IsSelfOfficer() then return nil end
  if not PactDKP.CanEditNotes() then return nil end
  return 1
end

function PactDKP.CanBroadcastDKP()
  if not PactDKP.IsSelfOfficer() then return nil end
  if not PactDKP.CanViewNotes() then return nil end
  return 1
end

function PactDKP.OfficerNames(pact)
  local t = {}
  local n = 0
  local k, o
  for k, o in pairs((pact and pact.officers) or {}) do
    if o and o.active then
      n = n + 1
      t[n] = o.name or k
    end
  end
  table.sort(t)
  return t
end

function PactDKP.RememberDKP(name, amount, classFile, guild)
  local pact = PactDKP.GetPact()
  if not pact then return end
  name = PactDKP.NormName(name)
  local key = PactDKP.NameKey(name)
  if not key then return end
  amount = tonumber(amount) or 0
  if amount < 0 then amount = 0 end
  if not pact.dkp then pact.dkp = {} end
  pact.dkp[key] = amount
  if not pact.roster then pact.roster = {} end
  local r = pact.roster[key]
  if not r then
    r = { name = name, class = classFile or "", guild = guild or "", lastSeen = time() or 0 }
    pact.roster[key] = r
  else
    r.name = name
    if classFile and classFile ~= "" then r.class = classFile end
    if guild and guild ~= "" then r.guild = guild end
    r.lastSeen = time() or 0
  end
end

function PactDKP.GetCachedDKP(name)
  local pact = PactDKP.GetPact()
  if not pact or not pact.dkp then return 0 end
  return pact.dkp[PactDKP.NameKey(name)] or 0
end

function PactDKP.GetBalance(pact, name)
  pact = pact or PactDKP.GetPact()
  if not pact then return 0 end
  if PactDKP.CanViewNotes() then
    if PactDKP.GetLiveDKP then
      return PactDKP.GetLiveDKP(name) or 0
    end
    return PactDKP.GetStoredDKP(name) or 0
  end
  return PactDKP.GetCachedDKP(name)
end

function PactDKP.MyDKP()
  return PactDKP.GetBalance(PactDKP.GetPact(), UnitName("player"))
end

function PactDKP.CreatePact(name)
  PactDKP.EnsureDB()
  name = PactDKP.Trim(name)
  if name == "" then return nil, "NEED_PACT" end
  if PactDKP.GetPact() then return nil, "PACT_EXISTS" end
  local guild = PactDKP.MyGuild()
  if guild == "" then return nil, "NEED_GUILD" end
  if not (CanEditOfficerNote and CanEditOfficerNote()) then return nil, "NEED_NOTE_PERM" end
  local founder = UnitName("player")
  local realm = (GetRealmName and GetRealmName()) or ""
  local id = PactDKP.ShortId(name .. "|" .. founder .. "|" .. tostring(time() or 0))
  local pact = PactDKP.NewPactRecord(id, name, realm, founder, guild)
  PactDKP.NoteOfficer(pact, founder)
  PactDKP.RememberDKP(founder, 0, PactDKP.MyClassFile(), guild)
  PactDKP_DB.pacts[id] = pact
  PactDKP_DB.active = id
  PactDKP.RequestGuildRoster()
  return pact
end

function PactDKP.DeletePact()
  local pact = PactDKP.GetPact()
  if not pact then return nil, "NEED_PACT" end
  local id = pact.id
  local name = pact.name
  PactDKP_DB.pacts[id] = nil
  PactDKP_DB.active = nil
  return name or id
end

function PactDKP.Promote(name)
  local pact = PactDKP.GetPact()
  if not PactDKP.CanInvite() then return nil, "NOT_OFFICER" end
  name = PactDKP.NormName(name)
  if not name then return nil, "NEED_PLAYER" end
  PactDKP.NoteOfficer(pact, name)
  if PactDKP.BroadcastOfficers then PactDKP.BroadcastOfficers() end
  return 1
end

function PactDKP.Demote(name)
  local pact = PactDKP.GetPact()
  if not PactDKP.CanInvite() then return nil, "NOT_OFFICER" end
  name = PactDKP.NormName(name)
  if not name then return nil, "NEED_PLAYER" end
  if PactDKP.NameKey(name) == PactDKP.NameKey(UnitName("player")) then
    return nil, "NEED_PLAYER"
  end
  if pact.founder and PactDKP.NameKey(name) == PactDKP.NameKey(pact.founder) then
    return nil, "NEED_PLAYER"
  end
  local key = PactDKP.NameKey(name)
  if pact.officers[key] then pact.officers[key].active = nil end
  if PactDKP.BroadcastOfficers then PactDKP.BroadcastOfficers() end
  return 1
end

function PactDKP.SetLastAction(text)
  local pact = PactDKP.GetPact()
  if pact then pact.lastActionText = text end
end

function PactDKP.MaybeAnnounce(text)
  if not PactDKP_DB or PactDKP_DB.announce ~= 1 then return end
  if GetNumRaidMembers and GetNumRaidMembers() > 0 then
    SendChatMessage("PactDKP: " .. text, "RAID")
  elseif GetNumPartyMembers and GetNumPartyMembers() > 0 then
    SendChatMessage("PactDKP: " .. text, "PARTY")
  end
end
