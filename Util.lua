-- PactDKP helpers. Lua 5.0 / WoW 1.12.1

PactDKP = PactDKP or {}

function PactDKP.L(key)
  local loc = PactDKP.locale or "ruRU"
  local t = PactDKP_Locales[loc] or PactDKP_Locales["ruRU"]
  return t[key] or PactDKP_Locales["enUS"][key] or key
end

function PactDKP.Print(msg)
  DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffPactDKP|r: " .. (msg or ""))
end

function PactDKP.Split(s, sep)
  local t = {}
  local n = 0
  if s == nil or s == "" then return t end
  sep = sep or "|"
  local from = 1
  local sepLen = string.len(sep)
  while 1 do
    local i = string.find(s, sep, from, 1)
    n = n + 1
    if not i then
      t[n] = string.sub(s, from)
      break
    end
    t[n] = string.sub(s, from, i - 1)
    from = i + sepLen
  end
  return t
end

function PactDKP.SplitHead(s, sep, n)
  local t = {}
  local from = 1
  local i
  sep = sep or "^"
  local sepLen = string.len(sep)
  s = s or ""
  for i = 1, n do
    local a = string.find(s, sep, from, 1)
    if not a then
      t[i] = string.sub(s, from)
      return t
    end
    t[i] = string.sub(s, from, a - 1)
    from = a + sepLen
  end
  t[n + 1] = string.sub(s, from)
  return t
end

function PactDKP.Trim(s)
  if not s then return "" end
  local _, _, inner = string.find(s, "^%s*(.-)%s*$")
  return inner or s
end

function PactDKP.NormName(name)
  if not name or name == "" then return nil end
  local _, _, n = string.find(name, "([^%-]+)")
  n = PactDKP.Trim(n or name)
  if n == "" then return nil end
  return n
end

function PactDKP.NameKey(name)
  name = PactDKP.NormName(name)
  if not name then return nil end
  return string.lower(name)
end

function PactDKP.SafeText(s)
  if not s then return "" end
  s = string.gsub(s, "[%^%|%\t\n\r]", " ")
  if string.len(s) > 80 then
    s = string.sub(s, 1, 80)
  end
  return s
end

function PactDKP.TableCount(t)
  local n = 0
  if not t then return 0 end
  local k
  for k in pairs(t) do
    n = n + 1
  end
  return n
end

function PactDKP.FormatNum(n)
  n = tonumber(n) or 0
  return string.format("%d", math.floor(n + 0.0000001))
end

function PactDKP.Ago(ts)
  if not ts or ts == 0 then return "-" end
  local d = (time() or 0) - ts
  if d < 0 then d = 0 end
  if d < 60 then return d .. "s" end
  if d < 3600 then return math.floor(d / 60) .. "m" end
  if d < 86400 then return math.floor(d / 3600) .. "h" end
  return math.floor(d / 86400) .. "d"
end

function PactDKP.ShortId(s)
  local h = 5381
  local i
  for i = 1, string.len(s or "") do
    h = math.mod(h * 33 + string.byte(s, i), 1000000007)
  end
  return string.format("%08X", h)
end

function PactDKP.MyClassFile()
  local loc = UnitClass("player")
  return (loc and PactDKP_ClassFileFromLocal[loc]) or ""
end

function PactDKP.MyGuild()
  return GetGuildInfo("player") or ""
end

function PactDKP.ParseDKP(v)
  if v == nil then return nil end
  if type(v) == "string" then
    v = PactDKP.Trim(v)
    if v == "" or not string.find(v, "^%d+$") then return nil end
  end
  local n = tonumber(v)
  if not n then return nil end
  n = math.floor(n)
  if n < 1 then return nil end
  return n
end
