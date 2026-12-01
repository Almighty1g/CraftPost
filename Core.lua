-- CraftPost core: saved data, merging scans, the all-characters recipe index.
local _, ns = ...

ns.VERSION = "1.3.0"
ns.SKIP = { ["Beast Training"] = true }

function ns.db()
  CraftPostDB = CraftPostDB or {}
  return CraftPostDB
end

function ns.charKey()
  return (GetRealmName() or "?") .. "-" .. (UnitName("player") or "?")
end

-- "Realm-Name" -> "Name", "Realm"
function ns.splitKey(key)
  local realm, name = key:match("^(.*)%-([^%-]+)$")
  return name or key, realm or ""
end

function ns.say(msg)
  print("|cff33ff99CraftPost|r: " .. msg)
end

-- every saved character key ("Realm-Name"), sorted. Keys starting with "__" are settings.
function ns.characters()
  local out = {}
  for k, v in pairs(ns.db()) do
    if type(k) == "string" and type(v) == "table" and k:sub(1, 2) ~= "__" then table.insert(out, k) end
  end
  table.sort(out)
  return out
end

-- Recipes are never unlearned, so a new scan is merged into the saved list instead of replacing it.
-- This keeps the full list when the profession window was filtered ("Have Materials", a search,
-- collapsed categories). The new scan's grouping wins; anything only in the old list keeps its old group.
-- /craftpost reset is the way to start over.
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

function ns.store(prof, groups, count, level)
  if not prof or ns.SKIP[prof] or count == 0 then return end
  local db, k = ns.db(), ns.charKey()
  local c = db[k] or {}
  local old = c[prof]
  local merged, n = ns.merge(old, groups)
  c[prof] = {
    groups = merged, count = n,
    level = tonumber(level) or (ns.skillFromSkillLines and ns.skillFromSkillLines(prof)) or (old and old.level),
    updated = date("%Y-%m-%d %H:%M"),
    link = (ns.profLink and ns.profLink()) or (old and old.link),
  }
  db[k] = c
  ns.indexDirty, ns.rulesDirty = true, true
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
