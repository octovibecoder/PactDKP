-- PactDKP comm: join + raid DKP feed from home-guild officer. 1.12 RAID/PARTY/GUILD.

PactDKP = PactDKP or {}

PactDKP.PREFIX = "PDKP"
PactDKP.MAXPAY = 240

local queue = {}
local qn = 0
local lastSend = 0
local lastHello = 0
local pendingJoin = nil
local knownPeers = {}

function PactDKP.RawSend(channel, payload)
  if not channel or channel == "WHISPER" then return end
  if SendAddonMessage then
    SendAddonMessage(PactDKP.PREFIX, payload, channel)
  end
end

function PactDKP.QueueSend(channel, payload)
  qn = qn + 1
  queue[qn] = { channel = channel, payload = payload }
end

function PactDKP.FlushQueue()
  local now = GetTime() or 0
  if now - lastSend < 0.12 then return end
  if qn < 1 then return end
  local item = table.remove(queue, 1)
  qn = qn - 1
  lastSend = now
  if item then PactDKP.RawSend(item.channel, item.payload) end
end

function PactDKP.HasGuildChannel()
  if IsInGuild and IsInGuild() then return 1 end
  if GetGuildInfo and GetGuildInfo("player") then return 1 end
end

function PactDKP.GroupChannel()
  if GetNumRaidMembers and GetNumRaidMembers() > 0 then return "RAID" end
  if GetNumPartyMembers and GetNumPartyMembers() > 0 then return "PARTY" end
end

function PactDKP.ForRaidChannels(fn)
  if not fn then return end
  if GetNumRaidMembers and GetNumRaidMembers() > 0 then
    fn("RAID")
  end
  if GetNumPartyMembers and GetNumPartyMembers() > 0 then
    fn("PARTY")
  end
end

function PactDKP.BroadcastNow(payload)
  if not payload or payload == "" then return end
  PactDKP.ForRaidChannels(function(ch)
    PactDKP.RawSend(ch, payload)
  end)
  if PactDKP.HasGuildChannel() then
    PactDKP.RawSend("GUILD", payload)
  end
end

function PactDKP.HelloMsg()
  local pact = PactDKP.GetPact()
  if not pact then return nil end
  return table.concat({
    "H",
    pact.id,
    pact.name or "",
    pact.homeGuild or "",
    PactDKP.IsSelfOfficer() and "1" or "0",
    UnitName("player"),
    PactDKP.MyClassFile(),
    PactDKP.SafeText(PactDKP.MyGuild()),
  }, "^")
end

function PactDKP.SendHello(force)
  local msg = PactDKP.HelloMsg()
  if not msg then return end
  local now = GetTime() or 0
  if not force and (now - (PactDKP.lastHelloSend or 0)) < 3 then return end
  PactDKP.lastHelloSend = now
  PactDKP.BroadcastNow(msg)
end

function PactDKP.JoinOfferPayload()
  local pact = PactDKP.GetPact()
  if not pact then return nil end
  return table.concat({
    "J",
    pact.id,
    pact.name or "",
    pact.realm or "",
    pact.founder or "",
    PactDKP.SafeText(pact.homeGuild or ""),
  }, "^")
end

function PactDKP.OfferJoin()
  local msg = PactDKP.JoinOfferPayload()
  if not msg or not PactDKP.CanInvite() then return end
  PactDKP.BroadcastNow(msg)
  PactDKP.SendHello(1)
  PactDKP.BroadcastOfficers()
  PactDKP.InviteNewMembers()
  if PactDKP.BroadcastDKP then PactDKP.BroadcastDKP(1) end
end

function PactDKP.InviteNewMembers()
  if not PactDKP.CanInvite() then return end
  local msg = PactDKP.JoinOfferPayload()
  if not msg then return end
  local now = GetTime() or 0
  if (now - (PactDKP.lastInvitePulse or 0)) < 8 then return end
  PactDKP.lastInvitePulse = now
  PactDKP.BroadcastNow(msg)
end

function PactDKP.RequestJoinFromGroup(force)
  if PactDKP.GetPact() then return end
  local grouped = (GetNumRaidMembers and GetNumRaidMembers() > 0) or (GetNumPartyMembers and GetNumPartyMembers() > 0)
  if not grouped then
    if force then PactDKP.Print(PactDKP.L("NO_RAID")) end
    return
  end
  if pendingJoin then
    if PactDKP.ShowJoinPrompt then PactDKP.ShowJoinPrompt(pendingJoin.from, pendingJoin.name, pendingJoin.id) end
    return
  end
  local now = GetTime() or 0
  if not force and (now - (PactDKP.lastJoinAsk or 0)) < 4 then return end
  PactDKP.lastJoinAsk = now
  PactDKP.BroadcastNow("JR^")
  if force then PactDKP.Print(PactDKP.L("JOIN_WAIT")) end
end

function PactDKP.OfferPactToPlayer(from, id, name, realm, founder, homeGuild)
  if PactDKP.GetPact() then return end
  if not id or id == "" then return end
  if PactDKP.declinedPacts and PactDKP.declinedPacts[id] then return end
  pendingJoin = {
    from = from,
    id = id,
    name = name,
    realm = realm,
    founder = founder,
    homeGuild = homeGuild,
  }
  if PactDKP.ShowJoinPrompt then PactDKP.ShowJoinPrompt(from, name, id) end
end

function PactDKP.AcceptJoin()
  if not pendingJoin then return end
  PactDKP.EnsureDB()
  local j = pendingJoin
  pendingJoin = nil
  local pact = PactDKP_DB.pacts[j.id] or PactDKP.NewPactRecord(j.id, j.name, j.realm, j.founder, j.homeGuild)
  if j.name and j.name ~= "" then pact.name = j.name end
  if j.homeGuild and j.homeGuild ~= "" then pact.homeGuild = j.homeGuild end
  if j.founder and j.founder ~= "" then pact.founder = j.founder end
  PactDKP.NoteOfficer(pact, pact.founder or j.from)
  PactDKP_DB.pacts[j.id] = pact
  PactDKP_DB.active = j.id
  PactDKP.Print(string.format(PactDKP.L("JOINED"), pact.name or j.id))
  PactDKP.SendHello(1)
  PactDKP.RememberDKP(UnitName("player"), PactDKP.GetCachedDKP(UnitName("player")), PactDKP.MyClassFile(), PactDKP.MyGuild())
  if PactDKP.RefreshUI then PactDKP.RefreshUI() end
end

function PactDKP.DeclineJoin()
  if pendingJoin and pendingJoin.id then
    if not PactDKP.declinedPacts then PactDKP.declinedPacts = {} end
    PactDKP.declinedPacts[pendingJoin.id] = 1
  end
  pendingJoin = nil
  PactDKP.Print(PactDKP.L("DECLINED"))
end

function PactDKP.BroadcastOfficers()
  local pact = PactDKP.GetPact()
  if not pact or not PactDKP.IsSelfOfficer() then return end
  local names = PactDKP.OfficerNames(pact)
  PactDKP.BroadcastNow("O^" .. table.concat(names, ","))
end

function PactDKP.OnOfficers(sender, payload)
  local pact = PactDKP.GetPact()
  if not pact then return end
  if sender and not PactDKP.IsOfficerName(pact, sender) then
    if not (PactDKP.PlayerInGroup and PactDKP.PlayerInGroup(sender)) then return end
  end
  local body = string.sub(payload, 3)
  local parts = PactDKP.Split(body, ",")
  local seen = {}
  local n = 0
  local i
  for i = 1, table.getn(parts) do
    local name = PactDKP.NormName(parts[i])
    if name then
      n = n + 1
      PactDKP.NoteOfficer(pact, name)
      seen[PactDKP.NameKey(name)] = 1
    end
  end
  if n < 1 then return end
  local k, o
  for k, o in pairs(pact.officers) do
    if o and not seen[k] then o.active = nil end
  end
end

function PactDKP.BroadcastDKP(force)
  if not PactDKP.CanBroadcastDKP() then return end
  local now = GetTime() or 0
  if not force and (now - (PactDKP.lastDkpSend or 0)) < 2 then return end
  PactDKP.lastDkpSend = now
  local pact = PactDKP.GetPact()
  if not pact then return end
  if PactDKP.BroadcastOfficers then PactDKP.BroadcastOfficers() end
  local sent = {}
  local function push(name, classFile, guild)
    local key = PactDKP.NameKey(name)
    if not key or sent[key] then return end
    sent[key] = 1
    local dkp = PactDKP.GetLiveDKP and PactDKP.GetLiveDKP(name) or PactDKP.GetStoredDKP(name)
    PactDKP.RememberDKP(name, dkp, classFile, guild)
    PactDKP.ForRaidChannels(function(ch)
      PactDKP.RawSend(ch, table.concat({
        "D",
        name,
        PactDKP.FormatDkpTag(dkp),
        classFile or "",
        PactDKP.SafeText(guild or ""),
      }, "^"))
    end)
  end
  local members = PactDKP.GroupMembers()
  local i
  for i = 1, table.getn(members) do
    push(members[i].name, members[i].class, members[i].guild)
  end
  PactDKP.ForRaidChannels(function(ch)
    PactDKP.RawSend(ch, "D^$")
  end)
  pact.lastSync = time() or 0
end

function PactDKP.AcceptsDKPFrom(sender)
  local pact = PactDKP.GetPact()
  if not pact then return nil end
  if sender and sender ~= "" then
    if PactDKP.IsOfficerName(pact, sender) then return 1 end
    if PactDKP.PlayerInGroup and PactDKP.PlayerInGroup(sender) then return 1 end
    return nil
  end
  if PactDKP.GroupChannel and PactDKP.GroupChannel() then return 1 end
end

function PactDKP.OnDKPLine(sender, payload)
  local pact = PactDKP.GetPact()
  if not pact then return end
  if not PactDKP.AcceptsDKPFrom(sender) then return end
  if payload == "D^$" or string.sub(payload, 1, 3) == "D^$" then
    pact.lastSync = time() or 0
    if PactDKP.UpdateHud then PactDKP.UpdateHud() end
    if PactDKP.RefreshUI then PactDKP.RefreshUI() end
    return
  end
  local p = PactDKP.SplitHead(payload, "^", 4)
  local name = p[2]
  local tag = p[3] or ""
  local dkp = PactDKP.ParseDkpTag(tag)
  if string.find(tag, "^%d+$") then dkp = tonumber(tag) or dkp end
  PactDKP.RememberDKP(name, dkp, p[4], p[5])
  if PactDKP.UpdateHud then PactDKP.UpdateHud() end
  if PactDKP.RefreshUI then PactDKP.RefreshUI() end
end

function PactDKP.OnHello(sender, p)
  knownPeers[sender] = { ts = time() or 0 }
  local pactId = p[2]
  local pactName = p[3]
  local homeGuild = p[4]
  local isOff = p[5] == "1"
  local classFile = p[7] or ""
  local guild = p[8] or ""
  local my = PactDKP.GetPact()
  if not my then
    if isOff then
      PactDKP.OfferPactToPlayer(sender, pactId, pactName, nil, sender, homeGuild)
    end
    return
  end
  if my.id ~= pactId then return end
  PactDKP.RememberDKP(sender, PactDKP.GetCachedDKP(sender), classFile, guild)
  if isOff then PactDKP.NoteOfficer(my, sender) end
  if PactDKP.CanBroadcastDKP() then
    PactDKP.BroadcastOfficers()
    if PactDKP.ScheduleDKPBroadcast then
      PactDKP.ScheduleDKPBroadcast()
    else
      PactDKP.BroadcastDKP(1)
    end
  end
end

function PactDKP.OnJoinRequest(sender)
  if not PactDKP.CanInvite() then return end
  local msg = PactDKP.JoinOfferPayload()
  if msg then PactDKP.BroadcastNow(msg) end
  PactDKP.SendHello(1)
end

function PactDKP.OnPayload(sender, dist, payload)
  if not payload or payload == "" then return end
  if sender and sender ~= "" and sender == UnitName("player") then return end
  local tag = string.sub(payload, 1, 2)
  if tag == "H^" then
    PactDKP.OnHello(sender, PactDKP.Split(payload, "^"))
    return
  end
  if tag == "J^" then
    local p = PactDKP.Split(payload, "^")
    PactDKP.OfferPactToPlayer(sender, p[2], p[3], p[4], p[5], p[6])
    return
  end
  if tag == "JR" then
    PactDKP.OnJoinRequest(sender)
    return
  end
  if tag == "O^" then
    PactDKP.OnOfficers(sender, payload)
    return
  end
  if tag == "D^" then
    PactDKP.OnDKPLine(sender, payload)
    return
  end
end

function PactDKP.HandleAddonMessage(prefix, text, dist, sender)
  prefix = prefix or arg1
  text = text or arg2
  dist = dist or arg3
  sender = sender or arg4
  if (not prefix or prefix == "") and arg1 then prefix = arg1 end
  if (not text or text == "") and arg2 then text = arg2 end
  if (not sender or sender == "") and arg4 then sender = arg4 end
  if prefix ~= PactDKP.PREFIX then return end
  if not text or text == "" then return end
  PactDKP.OnPayload(sender, dist or arg3 or "RAID", text)
end

function PactDKP.PeerHasAddon(name)
  local rec = knownPeers[name]
  return rec and ((time() or 0) - (rec.ts or 0) < 90)
end

function PactDKP.OnCommTick()
  PactDKP.FlushQueue()
  if PactDKP.KickNoteJobs then PactDKP.KickNoteJobs() end
  local now = GetTime() or 0
  if now - lastHello > 10 then
    lastHello = now
    local grouped = (GetNumRaidMembers and GetNumRaidMembers() > 0) or (GetNumPartyMembers and GetNumPartyMembers() > 0)
    if PactDKP.GetPact() then
      PactDKP.SendHello()
      if grouped then
        PactDKP.InviteNewMembers()
      end
    elseif grouped then
      PactDKP.RequestJoinFromGroup()
    end
  end
end
