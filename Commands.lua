-- CraftPost slash commands: /craftpost and /cpost
local _, ns = ...

local HELP = {
  "/craftpost = copy box with this character's recipes. /craftpost <prof> = one profession (ench, alch).",
  "Add 'plain' for no emojis or 'discord' for Discord formatting (split into 2,000-character messages).",
  "/craftpost all = every character. /craftpost find <text> = which character knows a recipe.",
  "Trade ad: /craftpost ad = post, ad list, ad <prof> = on/off, ad msg <text with {links}>, ad channel <trade|general|guild>, ad every <min>, ad preview. /craftpost button = show/hide the button.",
  "Customer finder: /craftpost snipe on|off|sound|test <message>. /craftpost reply = whisper the last customer.",
  "Raid prep: /craftpost raid = what your characters can make for each class. /craftpost raid warrior = one class. Add 'discord' for Discord.",
  "Also: scan, debug, reset (clears this character), version.",
}

local function showFind(text)
  if text == "" then ns.say("usage: /craftpost find crusader"); return end
  local hits = ns.find(text)
  if #hits == 0 then ns.say("no saved recipe matches '" .. text .. "'."); return end
  for i, h in ipairs(hits) do
    if i > 25 then ns.say(("...and %d more."):format(#hits - 25)); break end
    local name, realm = ns.splitKey(h.char)
    ns.say(("%s - %s (%s, %s)"):format(h.name, name, h.prof, realm))
  end
end

local function debug()
  local function has(x) return x and "yes" or "no" end
  ns.say("version " .. ns.VERSION)
  ns.say("Craft API: " .. has(GetNumCrafts) .. (GetNumCrafts and (" (" .. tostring(GetNumCrafts()) .. ", " .. tostring(GetCraftDisplaySkillLine and GetCraftDisplaySkillLine()) .. ")") or ""))
  ns.say("TradeSkill API: " .. has(GetNumTradeSkills) .. (GetNumTradeSkills and (" (" .. tostring(GetNumTradeSkills()) .. ", " .. tostring(GetTradeSkillLine and GetTradeSkillLine()) .. ")") or ""))
  local T = C_TradeSkillUI
  ns.say("C_TradeSkillUI: " .. has(T) .. (T and (" GetAllRecipeIDs=" .. has(T.GetAllRecipeIDs) .. " prof=" .. tostring(ns.modernProfName())) or ""))
  if T and T.GetAllRecipeIDs then local ok, ids = pcall(T.GetAllRecipeIDs); ns.say("recipe ids: " .. tostring(ok and ids and #ids)) end
  ns.say(("link API: C_TradeSkillUI.GetTradeSkillListLink=%s GetTradeSkillListLink=%s GetCraftListLink=%s"):format(
    has(T and T.GetTradeSkillListLink), has(GetTradeSkillListLink), has(GetCraftListLink)))
  ns.say("link now: " .. tostring(ns.profLink()) .. "  viewing someone else: " .. tostring(ns.viewingOther()))
  local c = ns.db()[ns.charKey()] or {}
  for prof, data in pairs(c) do
    if type(data) == "table" and data.groups then
      ns.say("  saved " .. prof .. ": " .. data.count .. " recipes, " .. (data.link and "has link" or "no link"))
    end
  end
  ns.say("events seen: " .. table.concat(ns.seenEvents, ", "))
end

local function show(text, total, n, what)
  if not text then return false end
  local title = ("CraftPost - %d recipes in %d %s"):format(total, n, what)
  ns.showBox(text, title .. " - Ctrl+C to copy")
  return true
end

SLASH_CRAFTPOST1 = "/craftpost"
SLASH_CRAFTPOST2 = "/cpost"
SlashCmdList.CRAFTPOST = function(msg)
  local raw = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local first, rest = raw:match("^(%S*)%s*(.-)$")
  first = first:lower()
  if first == "ad" then ns.adCommand(rest); return end
  if first == "snipe" or first == "customers" then ns.snipeCommand(rest); return end
  if first == "reply" then ns.reply(); return end
  if first == "find" or first == "who" then showFind(rest); return end
  if first == "raid" then
    local low = rest:lower()
    local style = low:find("%f[%w]discord%f[%W]") and "discord" or (low:find("%f[%w]plain%f[%W]") and "plain" or "list")
    local word = low:gsub("%f[%w]discord%f[%W]", ""):gsub("%f[%w]plain%f[%W]", ""):match("%S+")
    local class = ns.raidClass(word)
    if word and not class then
      ns.say("no class '" .. word .. "'. Try: " .. table.concat(ns.RAID_CLASSES, ", "):lower()); return
    end
    local text, total, n = ns.buildRaid(class, style)
    if not text then
      ns.say("none of your saved recipes are raid prep" .. (class and (" for " .. class) or "") .. ". Open your profession windows first.")
      return
    end
    if style == "discord" then text = ns.discordPages(text) end
    show(text, total, n, n == 1 and "class" or "classes")
    return
  end
  if first == "help" then for _, l in ipairs(HELP) do ns.say(l) end; return end
  if first == "version" then ns.say("version " .. ns.VERSION); return end
  if first == "debug" then debug(); return end
  if first == "button" then
    local a = ns.adSettings()
    local b = ns.makeButton()
    a.button = not b:IsShown()
    if a.button then b:Show() else b:Hide() end
    ns.say(a.button and "ad button shown (right-drag to move)." or "ad button hidden. /craftpost button brings it back.")
    return
  end
  if first == "scan" then
    local result, n = ns.scanAll(true)
    if result == "updated" then ns.say(("scanned: %d recipes saved."):format(n))
    elseif result == "other" then ns.say("this window is someone else's profession (a link, guild or NPC view), so nothing was saved.")
    else ns.say("nothing scanned. Open one of your profession windows first.") end
    return
  end
  if first == "reset" then
    ns.db()[ns.charKey()] = nil
    if ns.clearLead then ns.clearLead() end
    ns.indexDirty, ns.rulesDirty = true, true
    ns.say("cleared saved recipes for this character.")
    return
  end

  -- list output: optional "all", a profession filter, and "plain" / "discord"
  local low = raw:lower()
  local style = "list"
  if low:find("%f[%w]discord%f[%W]") then style = "discord" elseif low:find("%f[%w]plain%f[%W]") then style = "plain" end
  local everyone = low:find("^all%f[%W]") ~= nil
  local filter = low:gsub("%f[%w]discord%f[%W]", ""):gsub("%f[%w]plain%f[%W]", ""):gsub("^all%f[%W]", "")
  filter = filter:gsub("^%s+", ""):gsub("%s+$", "")
  if filter == "" then filter = nil end

  local text, total, n, what
  if everyone then
    text, total, n = ns.buildAll(filter, style)
    what = n and (n == 1 and "character" or "characters")
  else
    text, total, n = ns.build(nil, filter, style)
    what = n and (n == 1 and "profession" or "professions")
  end
  if not text then
    ns.say(filter and ("nothing saved for '" .. filter .. "'. Open that profession window once, then try again.")
      or "nothing saved yet. Open a profession window once, then try again.")
    return
  end
  if style == "discord" then text = ns.discordPages(text) end
  show(text, total, n, what)
end
