-- CraftPost text output: the copy-box list, Discord mode, every character, and search.
local _, ns = ...

local PROF_EMOJI = {
  Enchanting = "🔮", Alchemy = "⚗️", Blacksmithing = "⚒️", Engineering = "⚙️",
  Leatherworking = "🧵", Tailoring = "🪡", Cooking = "🍳", ["First Aid"] = "🩹",
  Jewelcrafting = "💍", Inscription = "📜", Mining = "⛏️", Smelting = "⛏️",
  Poisons = "🧪", Fishing = "🎣",
}

-- Enchanting has no useful category headers in Classic, so group by item slot from the recipe name.
-- (English recipe names; on other languages everything lands under "Crafts".)
local ENCH_SLOTS = {
  { key = "2H Weapon", emoji = "⚔️" }, { key = "Weapon", emoji = "🗡" },
  { key = "Shield", emoji = "🛡" },    { key = "Chest", emoji = "👕" },
  { key = "Bracer", emoji = "💪" },    { key = "Gloves", emoji = "🧤" },
  { key = "Boots", emoji = "👢" },     { key = "Cloak", emoji = "🧥" },
}
ns.ENCH_SLOTS = ENCH_SLOTS

ns.DISCORD_MAX = 1900  -- Discord's limit is 2000; leave room for the "(1/2)" marker

-- style: "list" (emoji bullets), "plain" (no emoji), "discord" (bold headers, no bullets)
local function label(text, style)
  return style == "discord" and ("**" .. text .. ":** ") or (text .. ": ")
end

local function formatEnchanting(data, style, lines)
  local bySlot, other, seen = {}, {}, {}
  for _, s in ipairs(ENCH_SLOTS) do bySlot[s.key] = {} end
  for _, g in ipairs(data.groups) do
    for _, name in ipairs(g.items) do
      if not seen[name] then
        seen[name] = true
        local slot, rest = name:match("^Enchant (.-) %- (.+)$")
        if slot and bySlot[slot] then table.insert(bySlot[slot], rest) else table.insert(other, name) end
      end
    end
  end
  local emoji = style ~= "plain"
  for _, s in ipairs(ENCH_SLOTS) do
    if #bySlot[s.key] > 0 then
      table.insert(lines, (emoji and s.emoji .. " " or "") .. label(s.key, style) .. table.concat(bySlot[s.key], ", "))
    end
  end
  if #other > 0 then
    table.insert(lines, (emoji and "💎 " or "") .. label("Crafts", style) .. table.concat(other, ", "))
  end
end

local function formatGeneric(data, style, lines)
  for _, g in ipairs(data.groups) do
    local name = (g.name ~= "" and g.name) or "Recipes"
    table.insert(lines, (style == "list" and "• " or "") .. label(name, style) .. table.concat(g.items, ", "))
  end
end

-- one character's professions. Returns text, recipe total, profession count (nil if nothing saved).
function ns.build(key, filter, style)
  style = style or "list"
  local c = ns.db()[key or ns.charKey()]
  if not c then return nil end
  local names = {}
  for prof, data in pairs(c) do
    if type(data) == "table" and data.groups and (not filter or prof:lower():find(filter, 1, true)) then
      table.insert(names, prof)
    end
  end
  if #names == 0 then return nil end
  table.sort(names)
  local lines, total = {}, 0
  for idx, prof in ipairs(names) do
    local data = c[prof]
    total = total + data.count
    if idx > 1 then table.insert(lines, "") end
    local lvl = data.level and (" (" .. data.level .. ")") or ""
    local head = prof .. lvl
    if style == "discord" then head = "**" .. head .. "**" end
    table.insert(lines, (style ~= "plain" and ((PROF_EMOJI[prof] or "🛠") .. " ") or "") .. head
      .. " - " .. data.count .. " recipes")
    if prof == "Enchanting" then formatEnchanting(data, style, lines) else formatGeneric(data, style, lines) end
  end
  return table.concat(lines, "\n"), total, #names
end

-- Split text into Discord-sized messages on line breaks (a too-long line is split after a comma).
function ns.splitForDiscord(text, max)
  max = max or ns.DISCORD_MAX
  local parts, cur = {}, ""
  local function push(line)
    local add = (cur == "") and line or (cur .. "\n" .. line)
    if #add <= max then cur = add; return end
    if cur ~= "" then table.insert(parts, cur) end
    cur = line
  end
  for line in (text .. "\n"):gmatch("(.-)\n") do
    while #line > max do
      local cut = max
      local comma = line:sub(1, max):match(".*(), ")
      if comma and comma > max / 2 then cut = comma end
      push(line:sub(1, cut))
      line = line:sub(cut + 1):gsub("^%s+", "")
    end
    push(line)
  end
  if cur ~= "" then table.insert(parts, cur) end
  return parts
end

function ns.discordText(text)
  local parts = ns.splitForDiscord(text)
  if #parts == 1 then return parts[1], 1 end
  local out = {}
  for i, p in ipairs(parts) do
    table.insert(out, ("----- message %d of %d (paste separately) -----\n%s"):format(i, #parts, p))
  end
  return table.concat(out, "\n\n"), #parts
end

-- every saved character, this realm first
function ns.buildAll(filter, style)
  local me = ns.charKey()
  local _, myRealm = ns.splitKey(me)
  local keys = ns.characters()
  table.sort(keys, function(a, b)
    local _, ra = ns.splitKey(a)
    local _, rb = ns.splitKey(b)
    if (ra == myRealm) ~= (rb == myRealm) then return ra == myRealm end
    return a < b
  end)
  local blocks, total, chars = {}, 0, 0
  for _, key in ipairs(keys) do
    local text, n = ns.build(key, filter, style)
    if text then
      local name, realm = ns.splitKey(key)
      local head = name .. " (" .. realm .. ")"
      if style == "discord" then head = "__**" .. head .. "**__" else head = "== " .. head .. " ==" end
      table.insert(blocks, head .. "\n" .. text)
      total, chars = total + n, chars + 1
    end
  end
  if chars == 0 then return nil end
  return table.concat(blocks, "\n\n"), total, chars
end

-- recipes containing `text` on any character: { {char, prof, name}, ... } sorted by name
function ns.find(text)
  text = text:lower()
  local out = {}
  for lname, hits in pairs(ns.recipeIndex()) do
    if lname:find(text, 1, true) then
      for _, h in ipairs(hits) do table.insert(out, h) end
    end
  end
  table.sort(out, function(a, b)
    if a.name ~= b.name then return a.name < b.name end
    return a.char < b.char
  end)
  return out
end
