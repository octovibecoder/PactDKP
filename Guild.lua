-- PactDKP: officer-note DKP, SotA write path. Lua 5.0 / 1.12.1

PactDKP = PactDKP or {}

PactDKP.NOTE_MAX = 31

local guildCache = { ts = 0, byName = {}, byNote = {}, list = {} }
local jobQueue = {}
local jobQn = 0
local jobRunning = nil
local lastRosterAsk = 0
local showOfflineOn = nil
local needBroadcast = nil
local lastApplied = {}

function PactDKP.ParseDkpTag(note)
  if type(note) ~= "string" then return 0 end
  local _, _, d = string.find(note, "<(-?%d*)>")
  if d and d ~= "" and tonumber(d) then
    local n = tonumber(d)
    if n < 0 then n = 0 end
    return n
  end
  return 0
end

function PactDKP.FormatDkpTag(n)
  n = tonumber(n) or 0
  if n < 0 then n = 0 end
  if n > 99999 then n = 99999 end
  n = math.floor(n)
  local s = tostring(n)
  while string.len(s) < 5 do
    s = "0" .. s
  end
  return "<" .. s .. ">"
end

-- SotA: name, rank, rankIndex, level, class, zone, publicNote, officerNote, online
function PactDKP.ReadGuildNotes(n)
  local name, rank, rankIndex, level, class, zone, publicNote, officerNote, online = GetGuildRosterInfo(n)
  if type(publicNote) ~= "string" then publicNote = "" end
  if type(officerNote) ~= "string" then officerNote = "" end
  return name, publicNote, officerNote, class, online
end

function PactDKP.InHomeGuild()
  local pact = PactDKP.GetPact()
  if not pact or not pact.homeGuild or pact.homeGuild == "" then return nil end
  return PactDKP.NameKey(PactDKP.MyGuild()) == PactDKP.NameKey(pact.homeGuild)
end

function PactDKP.CanViewNotes()
  if not PactDKP.InHomeGuild() then return nil end
  if CanViewOfficerNote and CanViewOfficerNote() then return 1 end
end

function PactDKP.CanEditNotes()
  if not PactDKP.InHomeGuild() then return nil end
  if CanEditOfficerNote and CanEditOfficerNote() then return 1 end
end

function PactDKP.RequestGuildRoster()
  if GuildRoster then GuildRoster() end
end

function PactDKP.NoteMainName(pub)
  pub = PactDKP.Trim(pub or "")
  if pub == "" then return nil end
  local _, _, first = string.find(pub, "^([^%s]+)")
  return PactDKP.NormName(first)
end

function PactDKP.HasPendingNotes()
  return jobQn > 0 or jobRunning
end

function PactDKP.EnsureShowOffline()
  if showOfflineOn or not SetGuildRosterShowOffline then return end
  local cur = GetGuildRosterShowOffline and GetGuildRosterShowOffline()
  if cur == 1 or cur == true then
    showOfflineOn = 1
    return
  end
  SetGuildRosterShowOffline(1)
  showOfflineOn = 1
end

function PactDKP.GuildMemberCount()
  PactDKP.EnsureShowOffline()
  local n = 0
  local a, b = GetNumGuildMembers(true)
  if type(a) == "number" and a > n then n = a end
  if type(b) == "number" and b > n then n = b end
  a, b = GetNumGuildMembers()
  if type(a) == "number" and a > n then n = a end
  if type(b) == "number" and b > n then n = b end
  return n
end

function PactDKP.RefreshGuildCache(force)
  if not force then
    if jobQn > 0 and guildCache.ts > 0 then return guildCache end
    local now = GetTime() or 0
    if guildCache.ts > 0 and (now - guildCache.ts) < 0.4 then return guildCache end
  end
  guildCache.byName = {}
  guildCache.byNote = {}
  guildCache.list = {}
  guildCache.ts = GetTime() or 0
  if not GetNumGuildMembers then return guildCache end
  local n = 0
  local i
  local max = PactDKP.GuildMemberCount()
  for i = 1, max do
    local name, pub, officernote, class, online = PactDKP.ReadGuildNotes(i)
    if name and name ~= "" then
      n = n + 1
      local rec = {
        index = i,
        name = PactDKP.NormName(name),
        class = (class and PactDKP_ClassFileFromLocal[class]) or "",
        pub = pub or "",
        off = officernote or "",
        online = online and 1 or nil,
        dkp = PactDKP.ParseDkpTag(officernote),
      }
      rec.key = PactDKP.NameKey(rec.name)
      guildCache.list[n] = rec
      if rec.key then guildCache.byName[rec.key] = rec end
      local main = PactDKP.NoteMainName(rec.pub)
      local mk = PactDKP.NameKey(main)
      if mk and mk ~= rec.key then
        guildCache.byNote[mk] = rec
      end
    end
  end
  return guildCache
end

function PactDKP.GuildCache()
  return guildCache
end

function PactDKP.ResolveMember(raidName)
  local key = PactDKP.NameKey(raidName)
  if not key then return nil end
  PactDKP.RefreshGuildCache()
  if guildCache.byName[key] then return guildCache.byName[key], "guild" end
  if guildCache.byNote[key] then return guildCache.byNote[key], "alt" end
end

function PactDKP.GetStoredDKP(raidName)
  local rec = PactDKP.ResolveMember(raidName)
  if rec then return PactDKP.ParseDkpTag(rec.off), rec end
  return 0, nil
end

function PactDKP.NoteApplied(raidName, amount)
  local key = PactDKP.NameKey(raidName)
  if not key then return end
  amount = tonumber(amount) or 0
  if amount < 0 then amount = 0 end
  lastApplied[key] = amount
  if PactDKP.RememberDKP then
    PactDKP.RememberDKP(raidName, amount)
  end
end

function PactDKP.GetLiveDKP(raidName)
  local key = PactDKP.NameKey(raidName)
  if key and lastApplied[key] ~= nil then
    return lastApplied[key]
  end
  return PactDKP.GetStoredDKP(raidName)
end

function PactDKP.ScheduleDKPBroadcast()
  needBroadcast = 1
  lastRosterAsk = GetTime() or 0
  if jobQn < 1 then
    PactDKP.EnsureShowOffline()
    PactDKP.RequestGuildRoster()
  end
end

-- SotA SOTA_ApplyPlayerDKP: same roster pass as GetGuildRosterInfo, then SetOfficerNote(n, note).
function PactDKP.ApplyDkpToIndex(n, officerNote, delta)
  local note = officerNote or ""
  local _, _, dkp = string.find(note, "<(-?%d*)>")
  local amount
  if dkp and dkp ~= "" and tonumber(dkp) then
    amount = tonumber(dkp) + (tonumber(delta) or 0)
  else
    amount = tonumber(delta) or 0
  end
  if amount < 0 then amount = 0 end
  if amount > 99999 then amount = 99999 end
  amount = math.floor(amount)
  local tag = PactDKP.FormatDkpTag(amount)
  if string.find(note, "<(-?%d*)>") then
    note = string.gsub(note, "<(-?%d*)>", tag, 1)
  else
    note = note .. tag
  end
  if string.len(note) > PactDKP.NOTE_MAX then
    note = string.sub(note, 1, PactDKP.NOTE_MAX)
  end
  if GuildRosterSetOfficerNote then
    GuildRosterSetOfficerNote(n, note)
  end
  return amount, note
end

function PactDKP.ApplyPlayerDKP(playername, delta)
  playername = PactDKP.NormName(playername)
  if not playername then return nil end
  PactDKP.EnsureShowOffline()
  local max = PactDKP.GuildMemberCount()
  local n
  for n = 1, max do
    local name, pub, off = PactDKP.ReadGuildNotes(n)
    if PactDKP.NameKey(name) == PactDKP.NameKey(playername) then
      local amount = PactDKP.ApplyDkpToIndex(n, off, delta)
      PactDKP.NoteApplied(playername, amount)
      return amount, PactDKP.NormName(name), "guild"
    end
  end
  for n = 1, max do
    local name, pub, off = PactDKP.ReadGuildNotes(n)
    local main = PactDKP.NoteMainName(pub)
    if main and PactDKP.NameKey(main) == PactDKP.NameKey(playername) then
      local amount = PactDKP.ApplyDkpToIndex(n, off, delta)
      PactDKP.NoteApplied(playername, amount)
      return amount, PactDKP.NormName(name), "alt"
    end
  end
end

function PactDKP.AddNoteJob(method, arg1, arg2)
  jobQn = jobQn + 1
  jobQueue[jobQn] = { method, arg1, arg2 }
end

function PactDKP.GetNextNoteJob()
  if jobQn < 1 then return nil end
  local job = jobQueue[1]
  local n
  for n = 2, jobQn do
    jobQueue[n - 1] = jobQueue[n]
  end
  jobQueue[jobQn] = nil
  jobQn = jobQn - 1
  return job
end

function PactDKP.RequestNoteJobs()
  needBroadcast = 1
  lastRosterAsk = GetTime() or 0
  PactDKP.EnsureShowOffline()
  PactDKP.RequestGuildRoster()
end

function PactDKP.FlushDKPBroadcast()
  if not needBroadcast then return end
  if jobQn > 0 or jobRunning then return end
  needBroadcast = nil
  if PactDKP.BroadcastDKP then PactDKP.BroadcastDKP(1) end
  if PactDKP.RefreshUI then PactDKP.RefreshUI() end
  if PactDKP.UpdateHud then PactDKP.UpdateHud() end
end

function PactDKP.RunNoteJobs()
  if jobQn < 1 then return end
  if jobRunning then return end
  jobRunning = 1
  local job = PactDKP.GetNextNoteJob()
  while job do
    if job[1] then job[1](job) end
    job = PactDKP.GetNextNoteJob()
  end
  jobRunning = nil
  PactDKP.FlushDKPBroadcast()
end

function PactDKP.KickNoteJobs()
  if jobRunning then return end
  local now = GetTime() or 0
  if jobQn > 0 and lastRosterAsk > 0 and (now - lastRosterAsk) >= 1 then
    PactDKP.RunNoteJobs()
  end
  if needBroadcast and jobQn < 1 and lastRosterAsk > 0 and (now - lastRosterAsk) >= 0.4 then
    PactDKP.FlushDKPBroadcast()
  end
end

function PactDKP.ScanNotesIntoPact()
  if PactDKP.CanViewNotes() then
    PactDKP.RefreshGuildCache(1)
  end
end
