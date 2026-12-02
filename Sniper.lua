-- CraftPost customer finder: watches Trade / General / LookingForGroup for people asking for something
-- you can craft ("LF enchanter", "need +7 agi boots", "anyone crusader?") and alerts you with a sound,
-- a clickable name and a ready-to-send whisper (/craftpost reply or the key binding). It never sends
-- anything by itself.
local _, ns = ...

-- what people type for each profession (whole words only)
ns.PROF_ALIASES = {
  Enchanting = { "enchanter", "enchanters", "enchant", "enchants", "enchanting", "ench", "chanter", "chant" },
  Alchemy = { "alchemist", "alchemy", "alch", "alchy" },
  Blacksmithing = { "blacksmith", "blacksmithing", "bs", "smith" },
  Tailoring = { "tailor", "tailoring" },
  Leatherworking = { "leatherworker", "leatherworking", "lw" },
  Engineering = { "engineer", "engineering", "engi", "engy" },
  Jewelcrafting = { "jewelcrafter", "jewelcrafting", "jc" },
  Inscription = { "scribe", "inscription" },
  Cooking = { "cook" },
}

-- someone asking (needed)
local INTENT = { lf = true, lfe = true, looking = true, need = true, needs = true, needing = true, wtb = true,
  anyone = true, any = true, anybody = true, someone = true, somebody = true, who = true }
-- someone selling or advertising (ignored: that's another crafter, not a customer)
-- ("tip" alone isn't here: "LF enchanter, will tip" is a customer. Sellers say it in the phrases below.)
local NOT_CUSTOMER = { wts = true, wtt = true, selling = true, lfw = true, crafting = true, lfwork = true }
local SELLER_PHRASES = { "tips? appreciated", "tips? welcome", "tips? accepted", "tips? optional", "for tips",
  "your mats", "ur mats", "free of charge", "taking orders" }
local RANKS = { minor = 1, lesser = 1, greater = 1, superior = 1, major = 1 }
-- words that name a crafted item: "LF tailor w/ runecloth bags" is a request for that item, so a
-- profession-only match isn't enough (you must know a recipe that matches it)
local ITEM_WORDS = {}
for w in ([[bag bags robe robes pants leggings shirt shirts vest tunic belt hat cap helm mantle shoulders
  potion potions pot pots flask flasks elixir elixirs oil oils scope scopes gun rifle bomb bombs
  sword axe mace dagger hammer staff ring rings necklace runecloth mageweave silk wool linen
  felcloth netherweave]]):gmatch("%a+") do ITEM_WORDS[w] = true end
-- below this skill, a bare "LF tailor" isn't a lead (an apprentice can't make what people ask for)
local MIN_GENERIC_LEVEL = 75

-- stat / slot words in enchant names, plus what people type for them
local WORD_ALIASES = {
  agility = { "agility", "agi" }, strength = { "strength", "str" }, stamina = { "stamina", "stam", "sta" },
  intellect = { "intellect", "int" }, spirit = { "spirit", "spi" }, health = { "health", "hp" },
  mana = { "mana", "mp" }, defense = { "defense", "def" }, armor = { "armor" },
  boots = { "boots", "boot", "feet" }, bracer = { "bracer", "bracers", "wrist", "wrists", "bracers" },
  gloves = { "gloves", "glove", "hands" }, cloak = { "cloak", "back", "cape" }, chest = { "chest" },
  shield = { "shield" }, weapon = { "weapon", "wep", "weap" }, ["2h"] = { "2h", "2hander", "2hand" },
}
local GENERIC = { agility = 1, strength = 1, stamina = 1, intellect = 1, spirit = 1, health = 1, mana = 1,
  defense = 1, armor = 1 }
local FILLER = { of = 1, the = 1, ["and"] = 1, a = 1 }
-- every word that names a slot, for spotting a request for a different slot
local SLOT_WORDS = {}
for _, slot in ipairs({ "boots", "bracer", "gloves", "cloak", "chest", "shield", "weapon", "2h" }) do
  for _, w in ipairs(WORD_ALIASES[slot]) do SLOT_WORDS[w] = slot end
end
SLOT_WORDS.back, SLOT_WORDS.hands, SLOT_WORDS.feet = nil, nil, nil   -- too common in normal chat

local function words(text)
  local list, set = {}, {}
  for w in text:lower():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|h%[", " "):gsub("|[hHr]", " "):gmatch("[%w']+") do
    table.insert(list, w); set[w] = true
  end
  return list, set
end

local function anyAlias(set, word)
  for _, alias in ipairs(WORD_ALIASES[word] or { word }) do
    if set[alias] then return true end
  end
  return false
end

-- per-recipe matchers for this character, rebuilt when the saved lists change
local rules, rulesFor
local function buildRules()
  local key = ns.charKey()
  if rules and rulesFor == key and not ns.rulesDirty then return rules end
  rules = { profs = {}, recipes = {} }
  local c = ns.db()[key] or {}
  for prof, data in pairs(c) do
    if type(data) == "table" and data.groups then
      if ns.PROF_ALIASES[prof] and not (tonumber(data.level) and tonumber(data.level) < MIN_GENERIC_LEVEL) then
        table.insert(rules.profs, prof)
      end
      for _, g in ipairs(data.groups) do
        for _, name in ipairs(g.items) do
          local slot, rest = name:match("^Enchant (.-) %- (.+)$")
          if slot then
            local need, rank = {}, nil
            for w in rest:lower():gmatch("[%w']+") do
              if RANKS[w] then rank = w elseif not FILLER[w] then table.insert(need, w) end
            end
            local distinctive = false
            for _, w in ipairs(need) do if not GENERIC[w] then distinctive = true end end
            local s = slot:lower()
            table.insert(rules.recipes, { name = name, prof = prof,
              slots = s == "2h weapon" and { "2h", "weapon" } or { s }, need = need, rank = rank,
              distinctive = distinctive })
          elseif #name >= 6 then
            table.insert(rules.recipes, { name = name, prof = prof, phrase = name:lower() })
          end
        end
      end
    end
  end
  rulesFor, ns.rulesDirty = key, false
  return rules
end

-- Returns nil, or { prof = "Enchanting", recipes = {names...} } when `msg` looks like a customer.
function ns.matchRequest(msg)
  local list, set = words(msg)
  if #list == 0 then return nil end
  for w in pairs(set) do if NOT_CUSTOMER[w] then return nil end end
  local low = msg:lower()
  for _, p in ipairs(SELLER_PHRASES) do if low:find(p) then return nil end end
  local asking = false
  for w in pairs(set) do if INTENT[w] then asking = true; break end end
  if not asking and not msg:find("?", 1, true) then return nil end
  local r = buildRules()
  local hit = { recipes = {} }
  local askedRank, askedSlots = nil, {}
  for w in pairs(set) do
    if RANKS[w] then askedRank = w end
    if SLOT_WORDS[w] then askedSlots[SLOT_WORDS[w]] = true end
  end
  local anySlot = next(askedSlots) ~= nil
  for _, rule in ipairs(r.recipes) do
    local ok = false
    if rule.phrase then
      ok = low:find(rule.phrase, 1, true) ~= nil
    elseif #rule.need > 0 then
      ok = true
      for _, w in ipairs(rule.need) do if not anyAlias(set, w) then ok = false; break end end
      if ok and not rule.distinctive then
        -- "agility" alone is too vague; it also needs the slot ("agi boots")
        local slotOk = false
        for _, s in ipairs(rule.slots) do if anyAlias(set, s) then slotOk = true end end
        ok = slotOk
      end
      -- "minor agi boots" must not match Greater Agility; "crusader gloves" must not match a weapon enchant
      if ok and askedRank and rule.rank ~= askedRank then ok = false end
      if ok and anySlot then
        local slotOk = false
        for _, s in ipairs(rule.slots) do if askedSlots[s] then slotOk = true end end
        ok = slotOk
      end
    end
    if ok then table.insert(hit.recipes, rule.name); hit.prof = hit.prof or rule.prof end
  end
  if not hit.prof then
    -- the message names an item (or links one) and none of your recipes is it: not your customer
    if msg:find("|Hitem:", 1, true) then return nil end
    for w in pairs(set) do if ITEM_WORDS[w] then return nil end end
    for _, prof in ipairs(r.profs) do
      for _, alias in ipairs(ns.PROF_ALIASES[prof]) do
        if set[alias] then hit.prof = prof; break end
      end
      if hit.prof then break end
    end
  end
  if not hit.prof then return nil end
  table.sort(hit.recipes)
  return hit
end

function ns.snipeSettings()
  local db = ns.db()
  db.__snipe = db.__snipe or { on = true, sound = true }
  return db.__snipe
end

local WATCH = { "trade", "general", "lookingforgroup", "services", "world" }
local recent = {}         -- sender -> time of last alert
local last                -- the last customer, for /craftpost reply

local function shortName(sender)
  return (Ambiguate and Ambiguate(sender, "short")) or sender:match("^[^%-]+") or sender
end

function ns.replyText(hit)
  local c = ns.db()[ns.charKey()] or {}
  local data = c[hit.prof] or {}
  local link = data.link or ("[" .. hit.prof .. (data.level and (" " .. data.level) or "") .. "]")
  local n = #hit.recipes
  if n == 1 then
    return ("Hi! I can do %s. %s - your mats, tips welcome."):format((hit.recipes[1]:gsub("^Enchant ", "")), link)
  elseif n > 1 then
    -- more than one fits: ask instead of promising the wrong one
    local names = {}
    for i = 1, math.min(3, n) do names[i] = (hit.recipes[i]:gsub("^Enchant ", "")) end
    return ("Hi! Which one do you need? I have %s. %s - your mats, tips welcome."):format(table.concat(names, " / "), link)
  end
  return ("Hi! I can help with %s. %s - your mats, tips welcome."):format(hit.prof:lower(), link)
end

local LEAD_TTL = 600   -- a customer lead is stale after 10 minutes
function ns.clearLead() last = nil end

local function alert(sender, msg, hit)
  local now = time()
  if recent[sender] and now - recent[sender] < 90 then return end
  recent[sender] = now
  last = { name = sender, hit = hit, msg = msg, at = now }
  local s = ns.snipeSettings()
  if s.sound and PlaySound then
    pcall(PlaySound, (SOUNDKIT and SOUNDKIT.TELL_MESSAGE) or 3081, "Master")
  end
  if FlashClientIcon then pcall(FlashClientIcon) end
  local who = shortName(sender)
  ns.say(("|cffffd100Customer!|r |Hplayer:%s|h[%s]|h: %s"):format(sender, who, msg))
  local can = #hit.recipes > 0 and table.concat(hit.recipes, ", ", 1, math.min(3, #hit.recipes)) or hit.prof
  ns.say("  you can: " .. can .. ". Reply: /craftpost reply (or the CraftPost key binding).")
end

function ns.reply()
  if not last then ns.say("no customer yet."); return end
  local age = time() - last.at
  if age > LEAD_TTL then last = nil; ns.say("the last customer was over 10 minutes ago, so that lead is dropped."); return end
  -- check again against what you know now (you may have reset or changed lists since)
  local hit = ns.matchRequest(last.msg)
  if not hit then last = nil; ns.say("you no longer match that customer's request."); return end
  ns.say(("replying to %s (%dm ago): %s"):format(shortName(last.name), math.floor(age / 60), last.msg))
  ns.openChat("/w " .. last.name .. " " .. ns.replyText(hit))
end
CraftPost_Reply = ns.reply   -- key binding

local f = CreateFrame("Frame")
f:RegisterEvent("CHAT_MSG_CHANNEL")
f:SetScript("OnEvent", function(_, _, msg, sender, _, channelName, _, _, _, _, baseName)
  local s = ns.snipeSettings()
  if not s.on or type(msg) ~= "string" or type(sender) ~= "string" then return end
  local me = UnitName("player")
  if me and shortName(sender) == me then return end
  local ch = ((baseName ~= "" and baseName) or channelName or ""):lower()
  local watched = false
  for _, w in ipairs(WATCH) do if ch:find(w, 1, true) then watched = true; break end end
  if not watched then return end
  local hit = ns.matchRequest(msg)
  if hit then alert(sender, msg, hit) end
end)

function ns.snipeCommand(rest)
  local s = ns.snipeSettings()
  local cmd, arg = rest:match("^(%S*)%s*(.-)$")
  cmd = (cmd or ""):lower()
  if cmd == "on" or cmd == "off" then
    s.on = cmd == "on"
    if not s.on then last = nil end
  elseif cmd == "sound" then
    s.sound = not s.sound
  elseif cmd == "test" then
    local hit = ns.matchRequest(arg)
    if not hit then ns.say("no match for: " .. arg); return end
    ns.say(("match: %s%s"):format(hit.prof, #hit.recipes > 0 and (" (" .. table.concat(hit.recipes, ", ") .. ")") or ""))
    ns.say("reply would be: " .. ns.replyText(hit))
    return
  end
  ns.say(("customer finder is %s, sound %s. Watches Trade, General and LookingForGroup. /craftpost snipe on|off|sound|test <message>")
    :format(s.on and "|cff33ff99ON|r" or "|cffff6666OFF|r", s.sound and "on" or "off"))
end
