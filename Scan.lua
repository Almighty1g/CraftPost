-- CraftPost scanning: reads the open profession window with whichever API the client has.
local _, ns = ...

ns.seenEvents = {}

-- skill level fallback: look the profession up in the character's skill list
function ns.skillFromSkillLines(prof)
  if not (GetNumSkillLines and GetSkillLineInfo) then return end
  for i = 1, GetNumSkillLines() do
    local name, isHeader, _, rank = GetSkillLineInfo(i)
    if not isHeader and name == prof then return rank end
  end
end

-- the clickable [Profession] link for the window that is open right now (nil if the client has none)
-- (a list with missing APIs has nil holes, and ipairs stops at the first one, so loop by count)
function ns.profLink()
  local T = C_TradeSkillUI
  local fns = { T and T.GetTradeSkillListLink, GetTradeSkillListLink, GetCraftListLink }
  for i = 1, 3 do
    local fn = fns[i]
    if fn then
      local ok, link = pcall(fn)
      if ok and type(link) == "string" and link:find("|H") then return link end
    end
  end
end

-- true when the open window is someone else's profession (their link), a guild view or an NPC
function ns.viewingOther()
  local T = C_TradeSkillUI
  local fns = { T and T.IsTradeSkillLinked, T and T.IsTradeSkillGuild, T and T.IsTradeSkillGuildMember,
    T and T.IsNPCCrafting, IsTradeSkillLinked, IsTradeSkillGuild }
  for i = 1, 6 do
    local fn = fns[i]
    if fn then
      local ok, v = pcall(fn)
      if ok and v then return true end
    end
  end
  return false
end

-- groups = ordered list of { name = "Header", items = {...} }
local function addItem(groups, current, header, name)
  if not current or current.name ~= header then
    current = { name = header, items = {} }
    table.insert(groups, current)
  end
  table.insert(current.items, name)
  return current
end

-- Classic Era Craft API (Enchanting)
local function scanCraft()
  if not GetNumCrafts then return end
  local prof, level
  if GetCraftDisplaySkillLine then prof, level = GetCraftDisplaySkillLine() end
  if not prof and GetCraftName then prof = GetCraftName() end
  if not prof or ns.SKIP[prof] then return end
  local groups, current, header, count = {}, nil, nil, 0
  for i = 1, GetNumCrafts() do
    local name, _, kind = GetCraftInfo(i)
    if kind == "header" then header = name
    elseif name then current = addItem(groups, current, header or "", name); count = count + 1 end
  end
  return ns.store(prof, groups, count, level)
end

-- Classic TradeSkill API (everything else)
local function scanTradeSkill(expand)
  if not GetNumTradeSkills then return end
  local prof, level
  if GetTradeSkillLine then prof, level = GetTradeSkillLine() end
  if not prof or prof == "UNKNOWN" then return end
  -- expand collapsed headers once when the window opens, so nothing is missed
  if expand and ExpandTradeSkillSubClass then pcall(ExpandTradeSkillSubClass, 0) end
  local groups, current, header, count = {}, nil, nil, 0
  for i = 1, GetNumTradeSkills() do
    local name, kind = GetTradeSkillInfo(i)
    if kind == "header" or kind == "subheader" then header = name
    elseif name then current = addItem(groups, current, header or "", name); count = count + 1 end
  end
  return ns.store(prof, groups, count, level)
end

-- Modern API (C_TradeSkillUI), used by WoW Forever and newer clients
function ns.modernProfName()
  local T = C_TradeSkillUI
  if not T then return end
  if T.GetBaseProfessionInfo then
    local ok, info = pcall(T.GetBaseProfessionInfo)
    if ok and type(info) == "table" and info.professionName and info.professionName ~= "" then
      return info.professionName, info.skillLevel
    end
  end
  if T.GetChildProfessionInfo then
    local ok, info = pcall(T.GetChildProfessionInfo)
    if ok and type(info) == "table" and info.parentProfessionName and info.parentProfessionName ~= "" then
      return info.parentProfessionName, info.skillLevel
    end
  end
  if T.GetTradeSkillLine then
    local ok, a, b, c = pcall(T.GetTradeSkillLine)
    if ok then
      if type(a) == "string" then return a, b end
      if type(b) == "string" then return b, c end
    end
  end
end

local function scanModern()
  local T = C_TradeSkillUI
  if not (T and T.GetAllRecipeIDs and T.GetRecipeInfo) then return end
  local prof, level = ns.modernProfName()
  if not prof or ns.SKIP[prof] then return end
  local ok, ids = pcall(T.GetAllRecipeIDs)
  if not ok or type(ids) ~= "table" then return end
  -- read each recipe once; if the client reports learned=true anywhere, only keep explicitly learned ones
  local infos, strict = {}, false
  for _, id in ipairs(ids) do
    local info = T.GetRecipeInfo(id)
    if info then
      table.insert(infos, info)
      if info.learned == true then strict = true end
    end
  end
  local groups, byCat, catName, count = {}, {}, {}, 0
  for _, info in ipairs(infos) do
    local learned = (strict and info.learned == true) or (not strict and info.learned ~= false)
    if learned and info.name then
      local cat = ""
      if info.categoryID and T.GetCategoryInfo then
        cat = catName[info.categoryID]
        if cat == nil then
          local ok2, ci = pcall(T.GetCategoryInfo, info.categoryID)
          cat = (ok2 and type(ci) == "table" and ci.name) or ""
          catName[info.categoryID] = cat
        end
      end
      local g = byCat[cat]
      if not g then g = { name = cat, items = {} }; byCat[cat] = g; table.insert(groups, g) end
      table.insert(g.items, info.name)
      count = count + 1
    end
  end
  -- GetAllRecipeIDs is the whole list, not what the window's filters show, so this scan replaces
  return ns.store(prof, groups, count, level, true)
end

-- Returns "updated" (with the recipe count), "other" (someone else's profession) or "none".
function ns.scanAll(expand)
  if ns.viewingOther() then return "other" end
  local best
  for _, fn in ipairs({ scanCraft, scanTradeSkill, scanModern }) do
    local ok, n = pcall(fn, expand)
    if ok and n and (not best or n > best) then best = n end
  end
  if best then return "updated", best end
  return "none"
end

-- Update events fire many times a second while crafting. Scan once, half a second after they stop.
local pending = false
local function scanSoon()
  if not (C_Timer and C_Timer.After) then ns.scanAll(false); return end
  if pending then return end
  pending = true
  C_Timer.After(0.5, function()
    pending = false
    ns.scanAll(false)
  end)
end

local f = CreateFrame("Frame")
for _, ev in ipairs({ "CRAFT_SHOW", "CRAFT_UPDATE", "TRADE_SKILL_SHOW", "TRADE_SKILL_UPDATE",
    "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED", "NEW_RECIPE_LEARNED" }) do
  pcall(f.RegisterEvent, f, ev)
end
f:SetScript("OnEvent", function(_, event)
  local known = false
  for _, e in ipairs(ns.seenEvents) do if e == event then known = true end end
  if not known then table.insert(ns.seenEvents, event) end
  if event == "TRADE_SKILL_SHOW" or event == "CRAFT_SHOW" then
    ns.scanAll(true)       -- right away (and expand collapsed headers), then again once the list settles
  end
  scanSoon()
end)
