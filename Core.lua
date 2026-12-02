-- CraftPost core: saved data, merging scans, the all-characters recipe index.
local _, ns = ...

ns.VERSION = "1.4.2"
-- Not real recipe lists. Fishing has no recipes; on WoW Forever its window shows the Cooking list,
-- which was saved a second time as "Fishing (1)".
ns.SKIP = { ["Beast Training"] = true, Fishing = true }

function ns.db()
  CraftPostDB = CraftPostDB or {}
  if not CraftPostDB.__skipPurged then
    -- remove lists saved by older versions under a skipped name, on every character
    for _, c in pairs(CraftPostDB) do
      if type(c) == "table" then
        for prof in pairs(ns.SKIP) do c[prof] = nil end
      end
    end
    CraftPostDB.__skipPurged = true
  end
  return CraftPostDB
end

-- Characters are saved under their GUID ("Player-1234-0ABCDEF"), which never changes and can't collide.
-- (1.3.0 and earlier used "Realm-Name", so two WoW Forever characters with the same first name shared
-- one list.) The display name and realm are kept inside the record as __name / __realm.
local function legacyKey()
  return (GetRealmName() or "?") .. "-" .. (UnitName("player") or "?")
end

function ns.charKey()
  local guid = UnitGUID and UnitGUID("player")
  if type(guid) ~= "string" or guid == "" then return legacyKey() end
  local db = ns.db()
  local c = db[guid]
  if not c then
    -- first login on 1.3.1: move the old "Realm-Name" record (and its ad settings) over, once
    local old = legacyKey()
    c = db[old]
    if type(c) == "table" and not c.__guid then
      db[old] = nil
      if db.__ad and db.__ad[old] then db.__ad[guid] = db.__ad[old]; db.__ad[old] = nil end
    else
      c = {}
    end
    db[guid] = c
    ns.indexDirty, ns.rulesDirty = true, true
  end
  c.__guid, c.__name, c.__realm = guid, UnitName("player") or c.__name, GetRealmName() or c.__realm
  return guid
end

-- character key -> "Name", "Realm"
function ns.splitKey(key)
  local c = ns.db()[key]
  if type(c) == "table" and c.__name then return c.__name, c.__realm or "" end
  local realm, name = key:match("^(.*)%-([^%-]+)$")
  return name or key, realm or ""
end

-- true when a character record has at least one saved profession
function ns.hasProfs(c)
  if type(c) ~= "table" then return false end
  for _, v in pairs(c) do if type(v) == "table" and v.groups then return true end end
  return false
end

-- cut a string to at most `max` bytes without splitting a UTF-8 character
function ns.utf8cut(s, max)
  if #s <= max then return s end
  local cut = max
  while cut > 0 do
    local b = s:byte(cut + 1)
    if not b or b < 0x80 or b >= 0xC0 then break end
    cut = cut - 1
  end
  return s:sub(1, cut)
end

function ns.say(msg)
  print("|cff33ff99CraftPost|r: " .. msg)
end

-- every saved character key, sorted. Keys starting with "__" are settings.
function ns.characters()
  local out = {}
  for k, v in pairs(ns.db()) do
    if type(k) == "string" and k:sub(1, 2) ~= "__" and ns.hasProfs(v) then table.insert(out, k) end
  end
  table.sort(out)
  return out
end

-- Recipes are never unlearned, so a scan from the classic APIs (which only see what the window shows)
-- is merged into the saved list instead of replacing it. This keeps the full list when the window was
-- filtered ("Have Materials", a search, collapsed categories). The new scan's grouping wins; anything
-- only in the old list keeps its old group. /craftpost reset is the way to start over.
function ns.merge(old, groups)
  local out, byName, seen, count = {}, {}, {}, 0
  local function add(gname, item)
    if seen[item] then return end
    seen[item] = true
    local g = byName[gname]
    if not g then
      g = { name = gname, items = {} }
      byName[gname] = g
      table.insert(out, g)
    end
    table.insert(g.items, item)
    count = count + 1
  end
  for _, g in ipairs(groups or {}) do
    for _, item in ipairs(g.items) do add(g.name, item) end
  end
  if old and old.groups then
    for _, g in ipairs(old.groups) do
      for _, item in ipairs(g.items) do add(g.name, item) end
    end
  end
  return out, count
end

-- complete = true when the scan saw every recipe regardless of filters (the modern C_TradeSkillUI list).
-- A complete scan replaces the saved list, which also clears anything wrongly saved earlier.
-- Returns the number of recipes saved, or nil when nothing was written.
function ns.store(prof, groups, count, level, complete)
  if not prof or ns.SKIP[prof] or count == 0 then return end
  local db, k = ns.db(), ns.charKey()
  local c = db[k] or {}
  local old = c[prof]
  local merged, n
  if complete then merged, n = ns.merge(nil, groups) else merged, n = ns.merge(old, groups) end
  c[prof] = {
    groups = merged, count = n,
    level = tonumber(level) or (ns.skillFromSkillLines and ns.skillFromSkillLines(prof)) or (old and old.level),
    updated = date("%Y-%m-%d %H:%M"),
    link = (ns.profLink and ns.profLink()) or (old and old.link),
  }
  db[k] = c
  ns.indexDirty, ns.rulesDirty = true, true
  return n
end

-- lower-case recipe name -> { {char = key, prof = prof, name = name}, ... } across every saved character
local index
function ns.recipeIndex()
  if index and not ns.indexDirty then return index end
  index = {}
  local db = ns.db()
  for _, key in ipairs(ns.characters()) do
    for prof, data in pairs(db[key]) do
      if type(data) == "table" and data.groups then
        for _, g in ipairs(data.groups) do
          for _, name in ipairs(g.items) do
            local lk = name:lower()
            index[lk] = index[lk] or {}
            table.insert(index[lk], { char = key, prof = prof, name = name })
          end
        end
      end
    end
  end
  ns.indexDirty = false
  return index
end

-- Key bindings (Bindings.xml)
BINDING_HEADER_CRAFTPOST = "CraftPost"
BINDING_NAME_CRAFTPOST_POSTAD = "Post trade ad"
BINDING_NAME_CRAFTPOST_REPLY = "Reply to last customer"
