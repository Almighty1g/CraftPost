-- Offline tests for CraftPost's pure logic, with WoW stubbed out.
-- Run from the addon folder:  luajit tests/run.lua   (LuaJIT = Lua 5.1, like WoW)

local NOOP = function() end
local frameMT = { __index = function() return NOOP end }
function CreateFrame() return setmetatable({}, frameMT) end
function GetRealmName() return "Forever" end
function UnitName() return "Shandra" end
function GetChannelName() return 0 end
date = os.date
time = os.time
hooksecurefunc = NOOP
UIParent = {}
SlashCmdList = {}
local printed = {}
print = function(s) table.insert(printed, s) end

local ns = {}
for _, f in ipairs({ "Core", "Scan", "Format", "UI", "Ad", "Sniper", "Tooltip", "Commands" }) do
  local chunk = assert(loadfile(f .. ".lua"))
  chunk("CraftPost", ns)
end

local pass, fail = 0, 0
local function check(name, cond, detail)
  if cond then pass = pass + 1 else fail = fail + 1; io.stderr:write("FAIL " .. name .. (detail and (": " .. tostring(detail)) or "") .. "\n") end
end

local function group(name, items) return { name = name, items = items } end

-- 1. a filtered (smaller) scan never shrinks the saved list
CraftPostDB = {}
ns.store("Enchanting", { group("", { "Enchant Boots - Minor Agility", "Enchant Weapon - Crusader", "Enchant Bracer - Minor Health" }) }, 3, 300)
ns.store("Enchanting", { group("", { "Enchant Weapon - Crusader" }) }, 1, 300)
check("merge keeps old recipes", CraftPostDB["Forever-Shandra"].Enchanting.count == 3, CraftPostDB["Forever-Shandra"].Enchanting.count)
ns.store("Enchanting", { group("", { "Enchant Cloak - Minor Resistance" }) }, 1, 300)
check("merge adds new recipes", CraftPostDB["Forever-Shandra"].Enchanting.count == 4)
ns.store("Tailoring", { group("Bags", { "Linen Bag", "Woolen Bag" }), group("Cloth", { "Bolt of Linen Cloth" }) }, 3, 150)
ns.store("Tailoring", { group("Bags", { "Linen Bag" }) }, 1, 150)
local t = CraftPostDB["Forever-Shandra"].Tailoring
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
CraftPostDB["Forever-Shandra"].Enchanting.link = fakeLink("Enchanting", 120)
CraftPostDB["Forever-Shandra"].Tailoring.link = fakeLink("Tailoring", 120)
local msgs = ns.buildAd()
local fits = true
for _, m in ipairs(msgs) do if #m > ns.MAX_LEN then fits = false end end
check("ad split fits 255", fits and #msgs == 2, #msgs)
CraftPostDB["Forever-Shandra"].Tailoring.link = fakeLink("Tailoring", 400)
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
check("tooltip not learned", ns.tooltipLine("Formula: Enchant Chest - Major Health"):find("not learned", 1, true))
check("tooltip crafted item", ns.tooltipLine("Elixir of Lion's Strength"):find("Can craft: Altmage", 1, true))
check("tooltip ignores others", ns.tooltipLine("Linen Cloth") == nil)

-- 7. slash command smoke test (no errors)
local okCmd, err = pcall(function()
  for _, c in ipairs({ "help", "find crusader", "snipe test LF enchanter", "ad preview", "ad list", "version" }) do
    SlashCmdList.CRAFTPOST(c)
  end
end)
check("slash commands run", okCmd, err)

print = io.write
io.write(("%d passed, %d failed\n"):format(pass, fail))
os.exit(fail == 0 and 0 or 1)
