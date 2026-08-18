-- PactDKP raid list and award/deduct against home-guild officer notes.

PactDKP = PactDKP or {}

function PactDKP.UnitClassFile(unit)
  if not unit then return "" end
  if string.find(unit, "raid") and GetRaidRosterInfo then
    local _, _, _, _, _, fileName = GetRaidRosterInfo(tonumber(string.sub(unit, 5)))
    if fileName and fileName ~= "" then return string.upper(fileName) end
  end
  local loc = UnitClass(unit)
  return (loc and PactDKP_ClassFileFromLocal[loc]) or ""
end

function PactDKP.PlayerInGroup(name)
  name = PactDKP.NameKey(name)
  if not name then return nil end
  local members = PactDKP.GroupMembers()
  local i
  for i = 1, table.getn(members) do
    if PactDKP.NameKey(members[i].name) == name then return 1 end
  end
end

function PactDKP.GroupUnits()
  local t = {}
  local n = 0
  if GetNumRaidMembers and GetNumRaidMembers() > 0 then
    local i
    for i = 1, GetNumRaidMembers() do
      n = n + 1
      t[n] = "raid" .. i
    end
  elseif GetNumPartyMembers and GetNumPartyMembers() > 0 then
    n = 1
    t[1] = "player"
    local i
    for i = 1, GetNumPartyMembers() do
      n = n + 1
      t[n] = "party" .. i
    end
  else
    t[1] = "player"
    n = 1
  end
  return t
end

function PactDKP.GroupMembers()
  local pact = PactDKP.GetPact()
  local list = {}
  local n = 0
  local units = PactDKP.GroupUnits()
  local guilds = {}
  local i
  for i = 1, table.getn(units) do
    local unit = units[i]
    if UnitExists(unit) and UnitIsPlayer(unit) then
      local name = UnitName(unit)
      if name then
        local classFile = PactDKP.UnitClassFile(unit)
        local guild = GetGuildInfo(unit) or ""
        n = n + 1
        list[n] = {
          name = name,
          unit = unit,
          class = classFile,
          guild = guild,
          online = UnitIsConnected(unit) and 1 or nil,
          dkp = pact and PactDKP.GetBalance(pact, name) or 0,
        }
        if guild ~= "" then guilds[guild] = 1 end
        if pact then
          local keep = PactDKP.GetCachedDKP(name)
          if PactDKP.CanEditNotes and PactDKP.CanEditNotes() then
            keep = list[n].dkp
          end
          PactDKP.RememberDKP(name, keep, classFile, guild)
        end
      end
    end
  end
  table.sort(list, function(a, b)
    if a.dkp ~= b.dkp then return a.dkp > b.dkp end
    return a.name < b.name
  end)
  return list, PactDKP.TableCount(guilds)
end

local function needAward()
  if not PactDKP.GetPact() then return nil, "NEED_PACT" end
  if not PactDKP.IsSelfOfficer() then return nil, "NOT_OFFICER" end
  if not PactDKP.InHomeGuild() then return nil, "NEED_HOME_GUILD" end
  if not PactDKP.CanEditNotes() then return nil, "NEED_NOTE_PERM" end
  return 1
end

function PactDKP.AwardRaid(amount)
  local ok, err = needAward()
  if not ok then return nil, err end
  amount = PactDKP.ParseDKP(amount)
  if not amount then return nil, "NEED_AMOUNT" end
  local members = PactDKP.GroupMembers()
  if table.getn(members) < 1 then return nil, "NO_RAID" end
  local names = {}
  local i
  for i = 1, table.getn(members) do
    names[i] = members[i].name
  end
  PactDKP.AddNoteJob(function(job)
    local list = job[2]
    local amt = job[3]
    local done = 0
    local missing = 0
    local k
    for k = 1, table.getn(list) do
      if PactDKP.ApplyPlayerDKP(list[k], amt) then
        done = done + 1
      else
        missing = missing + 1
      end
    end
    if done < 1 then
      PactDKP.Print(PactDKP.L("NOT_IN_NOTES"))
      return
    end
    local msg = string.format(PactDKP.L("AWARDED_RAID"), PactDKP.FormatNum(amt), done)
    PactDKP.SetLastAction(msg)
    PactDKP.Print(msg)
    if missing > 0 then PactDKP.Print(string.format(PactDKP.L("MISSING_NOTES"), missing)) end
    PactDKP.MaybeAnnounce(msg)
  end, names, amount)
  PactDKP.RequestNoteJobs()
  return 1
end

function PactDKP.AwardPlayer(name, amount)
  local ok, err = needAward()
  if not ok then return nil, err end
  name = PactDKP.NormName(name)
  amount = PactDKP.ParseDKP(amount)
  if not name then return nil, "NEED_PLAYER" end
  if not PactDKP.PlayerInGroup(name) then return nil, "NEED_IN_RAID" end
  if not amount then return nil, "NEED_AMOUNT" end
  PactDKP.AddNoteJob(function(job)
    local who = job[2]
    local amt = job[3]
    local n, recName, how = PactDKP.ApplyPlayerDKP(who, amt)
    if not n then
      PactDKP.Print(PactDKP.L("NOT_IN_NOTES"))
      return
    end
    local msg = string.format(PactDKP.L("AWARDED_PLAYER"), PactDKP.FormatNum(amt), who)
    if how == "alt" and recName then
      msg = msg .. " [" .. recName .. "]"
    end
    PactDKP.SetLastAction(msg)
    PactDKP.Print(msg)
    PactDKP.MaybeAnnounce(string.format(PactDKP.L("AWARDED_PLAYER"), PactDKP.FormatNum(amt), who))
  end, name, amount)
  PactDKP.RequestNoteJobs()
  return 1
end

function PactDKP.DeductPlayer(name, amount)
  local ok, err = needAward()
  if not ok then return nil, err end
  name = PactDKP.NormName(name)
  amount = PactDKP.ParseDKP(amount)
  if not name then return nil, "NEED_PLAYER" end
  if not PactDKP.PlayerInGroup(name) then return nil, "NEED_IN_RAID" end
  if not amount then return nil, "NEED_AMOUNT" end
  PactDKP.AddNoteJob(function(job)
    local who = job[2]
    local amt = job[3]
    local n, recName, how = PactDKP.ApplyPlayerDKP(who, -amt)
    if not n then
      PactDKP.Print(PactDKP.L("NOT_IN_NOTES"))
      return
    end
    local msg = string.format(PactDKP.L("DEDUCTED_PLAYER"), PactDKP.FormatNum(amt), who)
    if how == "alt" and recName then
      msg = msg .. " [" .. recName .. "]"
    end
    PactDKP.SetLastAction(msg)
    PactDKP.Print(msg)
    PactDKP.MaybeAnnounce(string.format(PactDKP.L("DEDUCTED_PLAYER"), PactDKP.FormatNum(amt), who))
  end, name, amount)
  PactDKP.RequestNoteJobs()
  return 1
end

