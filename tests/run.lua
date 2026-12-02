-- Offline tests for CraftPost's pure logic, with WoW stubbed out.
-- Run from the addon folder:  luajit tests/run.lua   (LuaJIT = Lua 5.1, like WoW)

local NOOP = function() end
local frameMT = {}
local function newFrame() return setmetatable({}, frameMT) end
frameMT.__index = function() return newFrame end   -- every frame method returns another stub frame
function CreateFrame() return newFrame() end
UISpecialFrames = {}
tinsert = table.insert
function GetRealmName() return "Forever" end
local ME = { name = "Shandra", guid = "Player-1-0000AAAA" }
function UnitName() return ME.name end
function UnitGUID() return ME.guid end
function GetChannelName() return 0 end
date = os.date
time = os.time
hooksecurefunc = NOOP
UIParent = {}
SlashCmdList = {}
local printed = {}
print = function(s) table.insert(printed, s) end

local ns = {}
for _, f in ipairs({ "Core", "Scan", "Format", "UI", "Ad", "Sniper", "Tooltip", "Raid", "Commands" }) do
  local chunk = assert(loadfile(f .. ".lua"))
  chunk("CraftPost", ns)
end

local pass, fail = 0, 0
local function check(name, cond, detail)
  if cond then pass = pass + 1 else fail = fail + 1; io.stderr:write("FAIL " .. name .. (detail and (": " .. tostring(detail)) or "") .. "\n") end
end

local function group(name, items) return { name = name, items = items } end

-- 0. a 1.3.0 "Realm-Name" record moves to the GUID key once, with its ad settings
CraftPostDB = { ["Forever-Shandra"] = { Alchemy = { groups = { { name = "", items = { "Minor Healing Potion" } } }, count = 1 } },
  __ad = { ["Forever-Shandra"] = { channel = "general", every = 5, queue = { "old" } } } }
local G = ME.guid
check("migration key", ns.charKey() == G)
check("migration moved recipes", CraftPostDB[G].Alchemy and CraftPostDB["Forever-Shandra"] == nil)
check("migration moved ad settings", ns.adSettings().channel == "general" and ns.adSettings().queue == nil)
ns.charKey()
check("migration runs once", CraftPostDB[G].Alchemy.count == 1)
check("display name kept", ns.splitKey(G) == "Shandra" and select(2, ns.splitKey(G)) == "Forever")
-- a second character with the same first name gets its own list
ME.guid = "Player-1-0000BBBB"
check("same name, separate list", ns.charKey() ~= G and CraftPostDB["Player-1-0000BBBB"].Alchemy == nil)
ME.guid = G

-- 1. a filtered (smaller) scan never shrinks the saved list
CraftPostDB = {}
ns.store("Enchanting", { group("", { "Enchant Boots - Minor Agility", "Enchant Weapon - Crusader", "Enchant Bracer - Minor Health" }) }, 3, 300)
ns.store("Enchanting", { group("", { "Enchant Weapon - Crusader" }) }, 1, 300)
check("merge keeps old recipes", CraftPostDB[G].Enchanting.count == 3, CraftPostDB[G].Enchanting.count)
ns.store("Enchanting", { group("", { "Enchant Cloak - Minor Resistance" }) }, 1, 300)
check("merge adds new recipes", CraftPostDB[G].Enchanting.count == 4)
ns.store("Tailoring", { group("Bags", { "Linen Bag", "Woolen Bag" }), group("Cloth", { "Bolt of Linen Cloth" }) }, 3, 150)
ns.store("Tailoring", { group("Bags", { "Linen Bag" }) }, 1, 150)
local t = CraftPostDB[G].Tailoring
check("merge keeps groups", #t.groups == 2 and t.count == 3)

-- 2. list output
local text, total, n = ns.build(nil, nil, "list")
check("build totals", total == 7 and n == 2, tostring(total) .. "/" .. tostring(n))
check("enchant slot grouping", text:find("Boots: Minor Agility", 1, true) ~= nil, text)
local dtext = ns.build(nil, "ench", "discord")
check("discord bold", dtext:find("**Enchanting (300)**", 1, true) and dtext:find("**Boots:** Minor Agility", 1, true), dtext)

-- 3. Discord split: every part ≤ limit, nothing lost
local long = {}
for i = 1, 400 do table.insert(long, "Recipe number " .. i) end
local big = "**Tailoring** - 400 recipes\n" .. "• Things: " .. table.concat(long, ", ")
local parts = ns.splitForDiscord(big)
local ok = #parts > 1
for _, p in ipairs(parts) do if #p > ns.DISCORD_MAX then ok = false end end
check("discord parts fit", ok, #parts)
local joined = table.concat(parts, " ")
check("discord keeps every recipe", joined:find("Recipe number 400", 1, true) and joined:find("Recipe number 1,", 1, true))

-- 4. trade ad: split at 255, oversized link falls back to text
local function fakeLink(prof, pad) return "|cffffd000|Htrade:Player-1234-ABC:" .. string.rep("9", pad) .. "|h[" .. prof .. "]|h|r" end
CraftPostDB[G].Enchanting.link = fakeLink("Enchanting", 120)
CraftPostDB[G].Tailoring.link = fakeLink("Tailoring", 120)
local msgs = ns.buildAd()
local fits = true
for _, m in ipairs(msgs) do if #m > ns.MAX_LEN then fits = false end end
check("ad split fits 255", fits and #msgs == 2, #msgs)
CraftPostDB[G].Tailoring.link = fakeLink("Tailoring", 400)
msgs = ns.buildAd()
fits = true
for _, m in ipairs(msgs) do if #m > ns.MAX_LEN then fits = false end end
check("oversized link becomes text", fits and table.concat(msgs, " "):find("[Tailoring 150]", 1, true), table.concat(msgs, " | "))

-- 5. customer finder
local function hit(msg) return ns.matchRequest(msg) end
check("LF enchanter", hit("LF enchanter") and hit("LF enchanter").prof == "Enchanting")
local h = hit("need +7 agi boots pst")
check("agi boots -> recipe", h and h.recipes[1] == "Enchant Boots - Minor Agility", h and table.concat(h.recipes, ","))
h = hit("anyone have crusader?")
check("crusader by name", h and h.recipes[1] == "Enchant Weapon - Crusader")
check("question mark counts", hit("crusader?") ~= nil)
check("ignore sellers", hit("WTS enchanting, LF customers, tips appreciated") == nil)
check("ignore LFW", hit("LFW enchanting 300") == nil)
check("ignore unrelated", hit("LF tank for deadmines") == nil)
check("agility alone is too vague", hit("LF agi") == nil)
check("tailoring recipe phrase", hit("WTB Woolen Bag") and hit("WTB Woolen Bag").prof == "Tailoring")
check("no prof we lack", hit("LF alchemist") == nil)
check("reply has link", ns.replyText(hit("LF enchanter")):find("Htrade:", 1, true) ~= nil)

-- 6. alts, find and tooltip
CraftPostDB["Forever-Altmage"] = { Alchemy = { groups = { group("", { "Elixir of Lion's Strength" }) }, count = 1, level = 80 } }
CraftPostDB["Other-Farmer"] = { Enchanting = { groups = { group("", { "Enchant Weapon - Crusader" }) }, count = 1 } }
ns.indexDirty = true
local all, tot, chars = ns.buildAll(nil, "list")
check("all characters", chars == 3 and all:find("== Altmage (Forever) ==", 1, true) and all:find("== Shandra (Forever) ==", 1, true), all)
check("this realm first", all:find("Forever", 1, true) < all:find("Other", 1, true))
local f = ns.find("crusader")
check("find across alts", #f == 2, #f)
local line = ns.tooltipLine("Formula: Enchant Weapon - Crusader")
check("tooltip known by", line and line:find("Shandra", 1, true) and line:find("Farmer", 1, true), line)
check("tooltip no match wording", ns.tooltipLine("Formula: Enchant Chest - Major Health"):find("no match in your saved scans", 1, true))
check("tooltip crafted item", ns.tooltipLine("Elixir of Lion's Strength"):find("Can craft: Altmage", 1, true))
check("tooltip ignores others", ns.tooltipLine("Linen Cloth") == nil)

-- 7. 1.3.1 fixes
-- customer finder: "will tip" is a buyer; seller phrases still ignored
check("will tip is a customer", hit("LF enchanter will tip") ~= nil)
check("tips welcome is a seller", hit("enchanter here, tips welcome, anyone need crusader?") == nil)
check("for tips is a seller", hit("enchanting for tips, who needs crusader?") == nil)
-- rank and slot are kept
ns.store("Enchanting", { group("", { "Enchant Boots - Greater Agility", "Enchant Gloves - Minor Haste" }) }, 2, 300)
h = hit("need minor agi boots")
check("rank kept", h and #h.recipes == 1 and h.recipes[1] == "Enchant Boots - Minor Agility", h and table.concat(h.recipes, ","))
h = hit("need greater agi boots")
check("rank kept (greater)", h and #h.recipes == 1 and h.recipes[1] == "Enchant Boots - Greater Agility", h and table.concat(h.recipes, ","))
h = hit("anyone crusader for gloves?")
check("slot kept", not (h and #h.recipes > 0 and h.recipes[1] == "Enchant Weapon - Crusader"), h and table.concat(h.recipes, ","))
h = hit("need agi boots")
check("two fit: reply asks", h and #h.recipes == 2 and ns.replyText(h):find("Which one", 1, true), h and ns.replyText(h))
-- scans: a linked/guild view is skipped even when some APIs are missing (ipairs-nil bug)
C_TradeSkillUI = { IsTradeSkillGuild = function() return true end }
check("guild view skipped with API holes", ns.viewingOther() == true)
check("scan reports other", ns.scanAll(false) == "other")
-- the modern full list replaces the saved list
C_TradeSkillUI = {
  GetBaseProfessionInfo = function() return { professionName = "Tailoring", skillLevel = 160 } end,
  GetAllRecipeIDs = function() return { 1, 2 } end,
  GetRecipeInfo = function(id) return ({ { name = "Linen Bag", learned = true }, { name = "Woolen Bag", learned = true } })[id] end,
}
local before = CraftPostDB[G].Tailoring.count
local res, cnt = ns.scanAll(false)
check("complete scan replaces", before == 3 and res == "updated" and cnt == 2 and CraftPostDB[G].Tailoring.count == 2,
  tostring(before) .. " " .. tostring(res) .. " " .. tostring(cnt))
C_TradeSkillUI = nil
-- ad: exact channel match, payload cap, draft dropped on channel change, failed send keeps the part
local chans = { { 1, "General - Ironforge" }, { 2, "Trade (Services) - City" }, { 3, "Trade - City" } }
GetChannelName = function(i)
  for _, c in ipairs(chans) do if c[1] == i then return c[1], c[2] end end
  return 0
end
check("trade != trade (services)", select(2, ns.findChannel("trade")) == 3)
check("unknown channel number", ns.findChannel("9") == nil)
local a = ns.adSettings()
a.channel, a.msg = "trade", string.rep("x", 255)
local long1 = ns.buildAd()
local capOk = true
for _, m in ipairs(long1) do if #m > ns.MAX_LEN then capOk = false end end
check("payload never over 255", capOk)
a.msg = nil
CraftPostDB[G].Tailoring.link = fakeLink("Tailoring", 120)
local sent, failNext = {}, false
SendChatMessage = function(m, kind, _, id)
  if failNext then error("throttled") end
  table.insert(sent, { m = m, kind = kind, id = id })
end
a.last = 0
ns.postAd()
check("part 1 sent to trade", #sent == 1 and sent[1].id == 3 and ns.adDraft() ~= nil)
ns.adDraft().at = os.time() - 10
failNext = true
ns.postAd()
check("failed send keeps the part", ns.adDraft() and ns.adDraft().next == 2)
failNext = false
SlashCmdList.CRAFTPOST("ad channel guild")
check("channel change drops the draft", ns.adDraft() == nil)
-- Discord pages and UTF-8
local emo = string.rep("🔮", 700)
local okUtf = true
for _, p in ipairs(ns.splitForDiscord(emo, 100)) do
  if #p > 100 or (#p % 4) ~= 0 or p:byte(1) ~= 0xF0 then okUtf = false end
end
check("discord split keeps UTF-8 whole", okUtf)
check("discord pages is a list", type(ns.discordPages("a\nb")) == "table")
-- reply: dropped after snipe off
SlashCmdList.CRAFTPOST("snipe off")
SlashCmdList.CRAFTPOST("snipe on")
printed = {}
ns.reply()
check("lead dropped on snipe off", (printed[#printed] or ""):find("no customer yet", 1, true), printed[#printed])

-- 8. raid prep
CraftPostDB["Forever-Altmage"].Alchemy.groups[1].items = { "Elixir of the Mongoose", "Flask of Distilled Wisdom" }
ns.indexDirty = true
check("raid class prefix", ns.raidClass("warr") == "Warrior" and ns.raidClass("x") == nil)
local rt, rn = ns.buildRaid("Warrior", "list")
check("raid warrior", rt and rt:find("Elixir of the Mongoose (Altmage)", 1, true) and rt:find("Weapon - Crusader (Farmer, Shandra)", 1, true)
  and rt:find("Gloves - Minor Haste (Shandra)", 1, true) and not rt:find("Distilled Wisdom", 1, true), rt)
local pt = ns.buildRaid("Priest", "list")
check("raid healer", pt and pt:find("Flask of Distilled Wisdom", 1, true) and not pt:find("Crusader", 1, true), pt)
local at, _, ac = ns.buildRaid(nil, "discord")
check("raid every class", at and ac >= 5 and at:find("__**Rogue raid prep**__", 1, true), ac)
check("raid nothing", ns.buildRaid("Mage", "list") == nil or not ns.buildRaid("Mage", "list"):find("Crusader", 1, true))

-- 8b. 1.4.1: a named item you can't make isn't a lead; low skill isn't a lead
ns.store("Tailoring", { group("Bags", { "Linen Bag" }) }, 1, 150)
ns.rulesDirty = true
check("named item you lack", hit("LF Tailor w/ runecloth bags") == nil)
check("item link you lack", hit("LF tailor |cff1eff00|Hitem:14046::::::::60:::::|h[Runecloth Bag]|h|r") == nil)
h = hit("LF tailor for linen bag")
check("named item you know", h and h.recipes[1] == "Linen Bag", h and table.concat(h.recipes, ","))
check("bare LF tailor still pings", hit("LF tailor") ~= nil)
check("enchant slot still generic", hit("LF enchanter for boots") ~= nil)
ns.store("Tailoring", { group("Bags", { "Linen Bag" }) }, 1, 1)
ns.rulesDirty = true
check("level 1 tailor: no generic ping", hit("LF tailor") == nil)
check("level 1 tailor: known recipe still pings", hit("WTB Linen Bag") ~= nil)

-- 8c. 1.4.2: Fishing is never saved, and old Fishing lists are purged
check("fishing not stored", ns.store("Fishing", { group("Fish", { "Baked Salmon" }) }, 1, 1) == nil and CraftPostDB[G].Fishing == nil)
CraftPostDB.__skipPurged = nil
CraftPostDB[G].Fishing = { groups = { group("", { "Baked Salmon" }) }, count = 1, level = 1 }
ns.db()
check("old fishing purged", CraftPostDB[G].Fishing == nil and CraftPostDB[G].Tailoring ~= nil)

-- 9. slash command smoke test (no errors)
local okCmd, err = pcall(function()
  for _, c in ipairs({ "help", "find crusader", "snipe test LF enchanter", "ad preview", "ad list", "version", "raid", "raid war discord", "raid bogus" }) do
    SlashCmdList.CRAFTPOST(c)
  end
end)
check("slash commands run", okCmd, err)

print = io.write
io.write(("%d passed, %d failed\n"):format(pass, fail))
os.exit(fail == 0 and 0 or 1)
