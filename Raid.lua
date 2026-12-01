-- CraftPost raid prep: for each class, the raid consumables and enchants your characters can make.
-- /craftpost raid (every class) or /craftpost raid warrior. Only recipes you have saved are shown,
-- so the lists below can name more than your version of the game has. Names are English recipe names.
local _, ns = ...

local CATS = { "Flasks", "Elixirs", "Potions", "Food", "Enchants", "Weapon buffs", "Engineering" }

-- for every class: resistance and emergency potions
local COMMON = {
  Potions = { "Major Healing Potion", "Free Action Potion", "Limited Invulnerability Potion",
    "Greater Fire Protection Potion", "Greater Nature Protection Potion", "Greater Shadow Protection Potion",
    "Greater Frost Protection Potion", "Greater Arcane Protection Potion", "Restorative Potion" },
  Enchants = { "Enchant Chest - Greater Stats", "Enchant Chest - Major Health",
    "Enchant Cloak - Greater Fire Resistance", "Enchant Cloak - Greater Nature Resistance",
    "Enchant Cloak - Greater Resistance" },
}

local MELEE = {
  Flasks = { "Flask of the Titans" },
  Elixirs = { "Elixir of the Mongoose", "Elixir of Giants", "Elixir of Greater Agility", "Elixir of Fortitude" },
  Food = { "Grilled Squid", "Smoked Desert Dumplings" },
  Enchants = { "Enchant Weapon - Crusader", "Enchant Weapon - Agility", "Enchant Weapon - Strength",
    "Enchant 2H Weapon - Agility", "Enchant Gloves - Greater Agility", "Enchant Gloves - Greater Strength",
    "Enchant Gloves - Minor Haste", "Enchant Bracer - Superior Strength", "Enchant Boots - Greater Agility",
    "Enchant Boots - Minor Speed" },
  ["Weapon buffs"] = { "Elemental Sharpening Stone", "Dense Sharpening Stone", "Dense Weightstone" },
  Engineering = { "Thorium Grenade", "Dense Dynamite", "Goblin Sapper Charge" },
}
local TANK = {
  Elixirs = { "Elixir of Superior Defense", "Elixir of Fortitude" },
  Potions = { "Greater Stoneshield Potion" },
  Food = { "Dirge's Kickin' Chimaerok Chops" },
  Enchants = { "Enchant Cloak - Greater Defense", "Enchant Bracer - Superior Stamina", "Enchant Boots - Greater Stamina",
    "Enchant Shield - Greater Stamina", "Enchant Gloves - Threat" },
}
local CASTER = {
  Flasks = { "Flask of Supreme Power" },
  Elixirs = { "Greater Arcane Elixir", "Elixir of Greater Intellect" },
  Potions = { "Major Mana Potion", "Mageblood Potion" },
  Food = { "Runn Tum Tuber Surprise", "Nightfin Soup" },
  Enchants = { "Enchant Weapon - Spell Power", "Enchant Bracer - Greater Intellect" },
  ["Weapon buffs"] = { "Brilliant Wizard Oil", "Wizard Oil" },
}
local HEALER = {
  Flasks = { "Flask of Distilled Wisdom" },
  Elixirs = { "Elixir of Greater Intellect" },
  Potions = { "Major Mana Potion", "Mageblood Potion" },
  Food = { "Nightfin Soup", "Sagefish Delight" },
  Enchants = { "Enchant Weapon - Healing Power", "Enchant Bracer - Healing", "Enchant Gloves - Healing Power",
    "Enchant Bracer - Superior Spirit", "Enchant Bracer - Greater Intellect" },
  ["Weapon buffs"] = { "Brilliant Mana Oil", "Lesser Mana Oil" },
}

-- class -> list of the sets above plus its own items
local CLASSES = {
  Warrior = { MELEE, TANK, { Potions = { "Mighty Rage Potion", "Great Rage Potion" } } },
  Rogue = { MELEE, { ["Weapon buffs"] = { "Instant Poison VI", "Deadly Poison V", "Crippling Poison II",
    "Wound Poison IV", "Mind-numbing Poison III" } } },
  Hunter = { { Elixirs = { "Elixir of the Mongoose", "Elixir of Greater Agility" }, Potions = { "Major Mana Potion" },
    Food = { "Grilled Squid" },
    Enchants = { "Enchant 2H Weapon - Agility", "Enchant Weapon - Agility", "Enchant Gloves - Greater Agility",
      "Enchant Boots - Greater Agility", "Enchant Bracer - Greater Intellect" },
    Engineering = { "Sniper Scope", "Deadly Scope", "Hi-Impact Mithril Slugs", "Thorium Shells", "Thorium Grenade" } } },
  Mage = { CASTER, { Elixirs = { "Elixir of Greater Firepower", "Elixir of Frost Power" },
    Enchants = { "Enchant Gloves - Fire Power", "Enchant Gloves - Frost Power" } } },
  Warlock = { CASTER, { Elixirs = { "Elixir of Shadow Power" }, Enchants = { "Enchant Gloves - Shadow Power" } } },
  Priest = { HEALER, CASTER, { Elixirs = { "Elixir of Shadow Power" } } },
  Druid = { HEALER, TANK, { Elixirs = { "Elixir of the Mongoose" } } },
  Paladin = { HEALER, MELEE },
  Shaman = { HEALER, MELEE, CASTER },
}
local ORDER = { "Warrior", "Rogue", "Hunter", "Mage", "Warlock", "Priest", "Druid", "Paladin", "Shaman" }
ns.RAID_CLASSES = ORDER

-- class -> { category -> {names, deduped} }
local function itemsFor(class)
  local out, seen = {}, {}
  for _, c in ipairs(CATS) do out[c] = {} end
  local sets = {}
  for _, s in ipairs(CLASSES[class]) do table.insert(sets, s) end
  table.insert(sets, COMMON)
  for _, s in ipairs(sets) do
    for _, c in ipairs(CATS) do
      for _, name in ipairs(s[c] or {}) do
        if not seen[name] then seen[name] = true; table.insert(out[c], name) end
      end
    end
  end
  return out
end

-- "warr" -> "Warrior"
function ns.raidClass(text)
  text = (text or ""):lower()
  if text == "" then return end
  for _, c in ipairs(ORDER) do if c:lower():find(text, 1, true) == 1 then return c end end
end

local function crafters(name)
  local hits = ns.recipeIndex()[name:lower()]
  if not hits then return end
  local who, seen = {}, {}
  for _, h in ipairs(hits) do
    if not seen[h.char] then seen[h.char] = true; table.insert(who, (ns.splitKey(h.char))) end
  end
  return table.concat(who, ", ")
end

-- one class (or every class when nil). Returns text, item count, class count; nil when nothing matches.
function ns.buildRaid(class, style)
  style = style or "list"
  local blocks, total, classes = {}, 0, 0
  for _, cl in ipairs(class and { class } or ORDER) do
    local lines, n = {}, 0
    local items = itemsFor(cl)
    for _, cat in ipairs(CATS) do
      local got = {}
      for _, name in ipairs(items[cat]) do
        local who = crafters(name)
        if who then table.insert(got, (name:gsub("^Enchant ", "")) .. " (" .. who .. ")"); n = n + 1 end
      end
      if #got > 0 then
        local label = style == "discord" and ("**" .. cat .. ":** ") or (cat .. ": ")
        table.insert(lines, (style == "list" and "• " or "") .. label .. table.concat(got, ", "))
      end
    end
    if n > 0 then
      local head = cl .. " raid prep"
      if style == "discord" then head = "__**" .. head .. "**__" else head = "== " .. head .. " ==" end
      table.insert(blocks, head .. "\n" .. table.concat(lines, "\n"))
      total, classes = total + n, classes + 1
    end
  end
  if classes == 0 then return nil end
  return table.concat(blocks, "\n\n"), total, classes
end
