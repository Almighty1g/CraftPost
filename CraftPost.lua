-- CraftPost: remembers the recipes each profession knows and builds a copy-ready list.
-- Open a profession window once to scan it. Lists update every time you open the window.
--   /craftpost              -> all professions for this character
--   /craftpost enchanting   -> one profession (any part of the name works: "ench", "black", "alch")
--   add "plain" to drop emojis, e.g. /craftpost alch plain

CraftPostDB = CraftPostDB or {}

local PROF_EMOJI = {
  Enchanting = "🔮", Alchemy = "⚗️", Blacksmithing = "⚒️", Engineering = "⚙️",
  Leatherworking = "🧵", Tailoring = "🪡", Cooking = "🍳", ["First Aid"] = "🩹",
  Jewelcrafting = "💍", Inscription = "📜", Mining = "⛏️", Smelting = "⛏️",
  Poisons = "🧪", Fishing = "🎣",
}

-- Enchanting has no category headers in Classic, so group by item slot from the recipe name.
local ENCH_SLOTS = {
  { key = "2H Weapon", emoji = "⚔️" }, { key = "Weapon", emoji = "🗡" },
  { key = "Shield", emoji = "🛡" },    { key = "Chest", emoji = "👕" },
  { key = "Bracer", emoji = "💪" },    { key = "Gloves", emoji = "🧤" },
  { key = "Boots", emoji = "👢" },     { key = "Cloak", emoji = "🧥" },
}

local SKIP = { ["Beast Training"] = true }
local seenEvents = {}

local function charKey()
  return (GetRealmName() or "?") .. "-" .. (UnitName("player") or "?")
end

-- skill level fallback: look the profession up in the character's skill list
local function skillFromSkillLines(prof)
  if not (GetNumSkillLines and GetSkillLineInfo) then return end
  for i = 1, GetNumSkillLines() do
    local name, isHeader, _, rank = GetSkillLineInfo(i)
    if not isHeader and name == prof then return rank end
  end
end

-- the clickable [Profession] link for the window that is open right now (nil if the client has none)
local function profLink()
  local T = C_TradeSkillUI
  for _, fn in ipairs({ T and T.GetTradeSkillListLink, GetTradeSkillListLink, GetCraftListLink }) do
    if fn then
      local ok, link = pcall(fn)
      if ok and type(link) == "string" and link:find("|H") then return link end
    end
  end
end

-- true when the open window is someone else's profession (their link) or a guild view
local function viewingOther()
  local T = C_TradeSkillUI
  for _, fn in ipairs({ T and T.IsTradeSkillLinked, T and T.IsTradeSkillGuild, T and T.IsNPCCrafting, IsTradeSkillLinked }) do
    if fn then
      local ok, v = pcall(fn)
      if ok and v then return true end
    end
  end
  return false
end

local function store(prof, groups, count, level)
  if not prof or SKIP[prof] or count == 0 then return end
  level = tonumber(level) or skillFromSkillLines(prof)
  local c = CraftPostDB[charKey()] or {}
  local old = c[prof]
  c[prof] = { groups = groups, count = count, level = level, updated = date("%Y-%m-%d %H:%M"),
    link = profLink() or (old and old.link) }
  CraftPostDB[charKey()] = c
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
  if not prof or SKIP[prof] then return end
  local groups, current, header, count = {}, nil, nil, 0
  for i = 1, GetNumCrafts() do
    local name, _, kind = GetCraftInfo(i)
    if kind == "header" then header = name
    elseif name then current = addItem(groups, current, header or "", name); count = count + 1 end
  end
  store(prof, groups, count, level)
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
  store(prof, groups, count, level)
end


-- Modern API (C_TradeSkillUI), used by newer clients
local function modernProfName()
  local T = C_TradeSkillUI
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
  local prof, level = modernProfName()
  if not prof or SKIP[prof] then return end
  local ok, ids = pcall(T.GetAllRecipeIDs)
  if not ok or type(ids) ~= "table" then return end
  -- if the client reports learned=true anywhere, only count recipes explicitly learned
  local strict = false
  for _, id in ipairs(ids) do
    local info = T.GetRecipeInfo(id)
    if info and info.learned == true then strict = true; break end
  end
  local groups, byCat, count = {}, {}, 0
  for _, id in ipairs(ids) do
    local info = T.GetRecipeInfo(id)
    local learned = info and ((strict and info.learned == true) or (not strict and info.learned ~= false))
    if learned and info.name then
      local cat = ""
      if info.categoryID and T.GetCategoryInfo then
        local ok2, ci = pcall(T.GetCategoryInfo, info.categoryID)
        if ok2 and type(ci) == "table" and ci.name then cat = ci.name end
      end
      local g = byCat[cat]
      if not g then g = { name = cat, items = {} }; byCat[cat] = g; table.insert(groups, g) end
      table.insert(g.items, info.name)
      count = count + 1
    end
  end
  store(prof, groups, count, level)
end

local function scanAll(expand)
  if viewingOther() then return end
  pcall(scanCraft)
  pcall(scanTradeSkill, expand)
  pcall(scanModern)
end

local function formatEnchanting(data, plain, lines)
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
  for _, s in ipairs(ENCH_SLOTS) do
    if #bySlot[s.key] > 0 then
      table.insert(lines, (plain and "" or s.emoji .. " ") .. s.key .. ": " .. table.concat(bySlot[s.key], ", "))
    end
  end
  if #other > 0 then table.insert(lines, (plain and "" or "💎 ") .. "Crafts: " .. table.concat(other, ", ")) end
end

local function formatGeneric(data, plain, lines)
  for _, g in ipairs(data.groups) do
    local label = (g.name ~= "" and g.name) or "Recipes"
    table.insert(lines, (plain and "" or "• ") .. label .. ": " .. table.concat(g.items, ", "))
  end
end

local function build(filter, plain)
  local c = CraftPostDB[charKey()]
  if not c then return nil end
  local names = {}
  for prof in pairs(c) do
    if not filter or prof:lower():find(filter, 1, true) then table.insert(names, prof) end
  end
  if #names == 0 then return nil end
  table.sort(names)
  local lines, total = {}, 0
  for idx, prof in ipairs(names) do
    local data = c[prof]
    total = total + data.count
    if idx > 1 then table.insert(lines, "") end
    local lvl = data.level and (" (" .. data.level .. ")") or ""
    table.insert(lines, (plain and "" or (PROF_EMOJI[prof] or "🛠") .. " ") .. prof .. lvl .. " - " .. data.count .. " recipes")
    if prof == "Enchanting" then formatEnchanting(data, plain, lines) else formatGeneric(data, plain, lines) end
  end
  return table.concat(lines, "\n"), total, #names
end

-- Copy box
local box
local function showBox(text, title)
  if not box then
    box = CreateFrame("Frame", "CraftPostFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    box:SetSize(600, 400)
    box:SetPoint("CENTER")
    box:SetFrameStrata("DIALOG")
    box:SetMovable(true); box:EnableMouse(true)
    box:RegisterForDrag("LeftButton")
    box:SetScript("OnDragStart", box.StartMoving)
    box:SetScript("OnDragStop", box.StopMovingOrSizing)
    if box.SetBackdrop then
      box:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 11, right = 12, top = 12, bottom = 11 } })
    end
    box.title = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    box.title:SetPoint("TOP", 0, -16)
    local close = CreateFrame("Button", nil, box, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -6, -6)
    local scroll = CreateFrame("ScrollFrame", "CraftPostScroll", box, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 20, -40)
    scroll:SetPoint("BOTTOMRIGHT", -40, 20)
    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true); edit:SetAutoFocus(true)
    edit:SetFontObject(ChatFontNormal)
    edit:SetWidth(530)
    edit:SetScript("OnEscapePressed", function() box:Hide() end)
    scroll:SetScrollChild(edit)
    box.edit = edit
    tinsert(UISpecialFrames, "CraftPostFrame")
  end
  box.title:SetText(title)
  box.edit:SetText(text)
  box.edit:HighlightText()
  box.edit:SetFocus()
  box:Show()
end

local function say(msg) print("|cff33ff99CraftPost|r: " .. msg) end

-- ===================== Trade chat ad =====================
-- Blizzard only lets addons post to Trade/General from a click or key press, so posting is
-- one click per ad (button, macro or /craftpost ad). The button reminds you when it's time again.

local DEFAULT_MSG = "Crafting {links} - your mats, tips welcome. /w me!"
local SECONDARY = { Cooking = true, ["First Aid"] = true, Fishing = true, Mining = true, Smelting = true }
local MIN_GAP = 30 -- seconds between posts, to stay clear of spam mutes
local MAX_LEN = 255

local function adSettings()
  CraftPostDB.__ad = CraftPostDB.__ad or {}
  local k = charKey()
  local a = CraftPostDB.__ad[k]
  if not a then
    a = { channel = "trade", every = 10, button = true }
    CraftPostDB.__ad[k] = a
  end
  return a
end

local function savedProfs()
  local c = CraftPostDB[charKey()] or {}
  local names = {}
  for prof in pairs(c) do table.insert(names, prof) end
  table.sort(names)
  return names, c
end

local function isIncluded(a, prof)
  if a.profs then return a.profs[prof] == true end
  return not SECONDARY[prof] -- default: main crafting professions
end

local function profPiece(prof, data)
  if data.link then return data.link end
  return "[" .. prof .. (data.level and (" " .. data.level) or "") .. "]"
end

-- returns a list of chat lines (split if the links don't fit in one 255-character message)
local function buildAd()
  local a = adSettings()
  local names, c = savedProfs()
  local pieces = {}
  for _, prof in ipairs(names) do
    if isIncluded(a, prof) then table.insert(pieces, profPiece(prof, c[prof])) end
  end
  if #pieces == 0 then return nil end
  local tmpl = a.msg or DEFAULT_MSG
  if not tmpl:find("{links}", 1, true) then tmpl = "{links} " .. tmpl end
  local pre, post = tmpl:match("^(.-){links}(.*)$")
  local msgs, cur, started = {}, pre, false
  for _, piece in ipairs(pieces) do
    local sep = started and " " or ""
    if started and #cur + #sep + #piece > MAX_LEN then
      table.insert(msgs, cur); cur, sep = "", ""
    end
    cur = cur .. sep .. piece; started = true
  end
  if #cur + #post > MAX_LEN then
    table.insert(msgs, cur); cur = (post:gsub("^%s+", ""))
  else
    cur = cur .. post
  end
  if cur ~= "" then table.insert(msgs, cur) end
  return msgs
end

local function findChannel(want)
  want = (want or "trade"):lower()
  if want == "say" or want == "yell" or want == "guild" then return want:upper() end
  local n = tonumber(want)
  if n then return "CHANNEL", n end
  for i = 1, 20 do
    local id, name = GetChannelName(i)
    if id and id > 0 and name and name:lower():find(want, 1, true) == 1 then return "CHANNEL", id end
  end
end

local sendChat = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
local adButton

local function postAd()
  local a = adSettings()
  local wait = MIN_GAP - (time() - (a.last or 0))
  if wait > 0 then say(("posted %ds ago. Wait %ds so you don't get muted for spam."):format(MIN_GAP - wait, wait)); return end
  local msgs = buildAd()
  if not msgs then say("nothing to post. Open a profession window first, or turn one on: /craftpost ad list"); return end
  local kind, id = findChannel(a.channel)
  if not kind then
    say("you're not in the '" .. (a.channel or "trade") .. "' channel. Trade only works in a capital city. Try: /craftpost ad channel general")
    return
  end
  for _, m in ipairs(msgs) do sendChat(m, kind, nil, id) end
  a.last, a.reminded = time(), false
end

local function updateButton()
  if not adButton then return end
  local a = adSettings()
  local since = time() - (a.last or 0)
  if since < MIN_GAP then
    adButton:SetText(("Post Ad (%d)"):format(MIN_GAP - since))
  elseif a.every and a.every > 0 and a.last and since >= a.every * 60 then
    adButton:SetText("|cff33ff99Post Ad!|r")
    if not a.reminded then a.reminded = true; say("time to post your trade ad again. Click Post Ad.") end
  else
    adButton:SetText("Post Ad")
  end
end

local function makeButton()
  if adButton then return adButton end
  local a = adSettings()
  local b = CreateFrame("Button", "CraftPostAdButton", UIParent, "UIPanelButtonTemplate")
  b:SetSize(110, 24)
  if a.pos then b:SetPoint(a.pos[1], UIParent, a.pos[1], a.pos[2], a.pos[3]) else b:SetPoint("CENTER", 0, -200) end
  b:SetMovable(true); b:SetClampedToScreen(true)
  b:RegisterForClicks("LeftButtonUp")
  b:RegisterForDrag("RightButton")
  b:SetScript("OnDragStart", b.StartMoving)
  b:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, _, x, y = self:GetPoint()
    adSettings().pos = { point, x, y }
  end)
  b:SetScript("OnClick", postAd)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("CraftPost ad")
    local msgs = buildAd()
    if msgs then for _, m in ipairs(msgs) do GameTooltip:AddLine(m, 1, 1, 1, true) end end
    GameTooltip:AddLine("Left-click: post   Right-drag: move", 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  local elapsed = 0
  b:SetScript("OnUpdate", function(_, dt)
    elapsed = elapsed + dt
    if elapsed >= 1 then elapsed = 0; updateButton() end
  end)
  b:Hide()
  adButton = b
  updateButton()
  return b
end

local function adCommand(raw)
  local a = adSettings()
  local cmd, rest = raw:match("^(%S*)%s*(.-)$")
  cmd = (cmd or ""):lower()
  if cmd == "" then postAd(); return end
  if cmd == "list" or cmd == "status" then
    local names, c = savedProfs()
    say("ad goes to: " .. (a.channel or "trade") .. ", reminder every " .. ((a.every or 0) > 0 and (a.every .. " min") or "off"))
    for _, prof in ipairs(names) do
      say(("  %s %s%s"):format(isIncluded(a, prof) and "|cff33ff99[on]|r " or "|cff888888[off]|r", prof,
        c[prof].link and "" or " (no link yet: open its window once)"))
    end
    say("message: " .. (a.msg or DEFAULT_MSG))
    return
  end
  if cmd == "preview" then
    local msgs = buildAd()
    if not msgs then say("nothing to post yet."); return end
    for _, m in ipairs(msgs) do say("preview: " .. m) end
    return
  end
  if cmd == "msg" or cmd == "message" then
    if rest == "" or rest:lower() == "default" then a.msg = nil; say("message reset to: " .. DEFAULT_MSG); return end
    a.msg = rest
    say("message set. {links} is where your profession links go." .. (rest:find("{links}", 1, true) and "" or " (No {links} in it, so they go at the start.)"))
    return
  end
  if cmd == "channel" then
    a.channel = (rest ~= "" and rest:lower()) or "trade"
    say("ad will post to: " .. a.channel)
    return
  end
  if cmd == "every" then
    a.every = tonumber(rest) or 0
    say(a.every > 0 and ("button reminds you every " .. a.every .. " min.") or "reminder off.")
    return
  end
  -- anything else = toggle a profession by name
  local names = savedProfs()
  local match
  for _, prof in ipairs(names) do
    if prof:lower():find(cmd, 1, true) then match = prof; break end
  end
  if not match then say("no saved profession matches '" .. cmd .. "'. /craftpost ad list shows them."); return end
  if not a.profs then -- first toggle: copy the default selection, then flip
    local p = {}
    for _, prof in ipairs(names) do if isIncluded(a, prof) then p[prof] = true end end
    a.profs = p
  end
  a.profs[match] = not a.profs[match] or nil
  say(match .. (a.profs[match] and " is ON in your ad." or " is OFF in your ad."))
end

SLASH_CRAFTPOST1 = "/craftpost"
SLASH_CRAFTPOST2 = "/cpost"
SlashCmdList.CRAFTPOST = function(msg)
  local raw = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local first, rest = raw:match("^(%S*)%s*(.-)$")
  if first:lower() == "ad" then adCommand(rest); return end
  if first:lower() == "button" then
    local a = adSettings()
    local b = makeButton()
    a.button = not b:IsShown()
    if a.button == nil then a.button = true end
    if a.button then b:Show() else b:Hide() end
    say(a.button and "ad button shown (right-drag to move)." or "ad button hidden. /craftpost button brings it back.")
    return
  end
  msg = raw:lower()
  local plain = msg:find("plain") ~= nil
  local filter = msg:gsub("plain", ""):gsub("^%s+", ""):gsub("%s+$", "")
  if filter == "" then filter = nil end
  if filter == "help" then
    say("/craftpost = copy box with all professions, /craftpost <name> = one (ench, alch), add 'plain' for no emojis, /craftpost reset = clear this character.")
    say("Trade ad: /craftpost ad = post now, /craftpost ad list, /craftpost ad <prof> = turn on/off, /craftpost ad msg <text with {links}>, /craftpost ad channel <trade|general|guild>, /craftpost ad every <min>, /craftpost ad preview, /craftpost button = show/hide button.")
    return
  end
  if filter == "scan" then
    scanAll(true)
    local c = CraftPostDB[charKey()]
    local n = 0; if c then for _ in pairs(c) do n = n + 1 end end
    say("scanned. Professions saved: " .. n)
    return
  end
  if filter == "debug" then
    local function has(x) return x and "yes" or "no" end
    say("Craft API: " .. has(GetNumCrafts) .. (GetNumCrafts and (" (" .. tostring(GetNumCrafts()) .. ", " .. tostring(GetCraftDisplaySkillLine and GetCraftDisplaySkillLine()) .. ")") or ""))
    say("TradeSkill API: " .. has(GetNumTradeSkills) .. (GetNumTradeSkills and (" (" .. tostring(GetNumTradeSkills()) .. ", " .. tostring(GetTradeSkillLine and GetTradeSkillLine()) .. ")") or ""))
    local T = C_TradeSkillUI
    say("C_TradeSkillUI: " .. has(T) .. (T and (" GetAllRecipeIDs=" .. has(T.GetAllRecipeIDs) .. " prof=" .. tostring(modernProfName())) or ""))
    if T and T.GetAllRecipeIDs then local ok, ids = pcall(T.GetAllRecipeIDs); say("recipe ids: " .. tostring(ok and ids and #ids)) end
    say(("link API: C_TradeSkillUI.GetTradeSkillListLink=%s GetTradeSkillListLink=%s GetCraftListLink=%s"):format(
      has(T and T.GetTradeSkillListLink), has(GetTradeSkillListLink), has(GetCraftListLink)))
    say("link now: " .. tostring(profLink()) .. "  viewing someone else: " .. tostring(viewingOther()))
    local c = CraftPostDB[charKey()] or {}
    for prof, data in pairs(c) do say("  saved " .. prof .. ": " .. (data.link and "has link" or "no link")) end
    say("events seen: " .. table.concat(seenEvents, ", "))
    return
  end
  if filter == "reset" then CraftPostDB[charKey()] = nil; say("cleared saved recipes for this character."); return end
  local text, total, n = build(filter, plain)
  if not text then
    say(filter and ("nothing saved for '" .. filter .. "'. Open that profession window once, then try again.")
      or "nothing saved yet. Open a profession window once, then try again.")
    return
  end
  showBox(text, ("CraftPost - %d recipes in %d profession%s - Ctrl+C to copy"):format(total, n, n == 1 and "" or "s"))
end

-- Backup link capture: when you click the profession window's link button (or shift-click it into chat),
-- grab that [Profession] link and save it for the ad.
local function captureLinks(text)
  if type(text) ~= "string" or not text:find("Htrade:", 1, true) then return end
  local c = CraftPostDB[charKey()]
  if not c then return end
  local me = UnitGUID and UnitGUID("player")
  local function save(link, label)
    if link:find("Player%-") and me and not link:find(me, 1, true) then return end -- someone else's link
    for prof, data in pairs(c) do
      if type(data) == "table" and label:find(prof, 1, true) then
        if data.link ~= link then data.link = link; say("saved your " .. prof .. " link for the trade ad.") end
      end
    end
  end
  for link, label in text:gmatch("(|c%x%x%x%x%x%x%x%x|Htrade:[^|]*|h%[([^%]]*)%]|h|r)") do save(link, label) end
  if not text:find("|c%x%x%x%x%x%x%x%x|Htrade:") then
    for link, label in text:gmatch("(|Htrade:[^|]*|h%[([^%]]*)%]|h)") do save(link, label) end
  end
end
for _, fn in ipairs({ "ChatEdit_InsertLink", "ChatFrame_OpenChat" }) do
  if _G[fn] then pcall(hooksecurefunc, fn, function(a, b) captureLinks(a); captureLinks(b) end) end
end

local f = CreateFrame("Frame")
for _, ev in ipairs({ "CRAFT_SHOW", "CRAFT_UPDATE", "TRADE_SKILL_SHOW", "TRADE_SKILL_UPDATE",
    "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED", "NEW_RECIPE_LEARNED" }) do
  pcall(f.RegisterEvent, f, ev)
end
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LOGIN" then
    if adSettings().button then makeButton():Show() end
    return
  end
  local known = false
  for _, e in ipairs(seenEvents) do if e == event then known = true end end
  if not known then table.insert(seenEvents, event) end
  scanAll(event == "TRADE_SKILL_SHOW")
end)
