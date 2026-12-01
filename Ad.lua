-- CraftPost trade chat ad.
-- Blizzard only lets addons post to Trade/General from a click or key press, and one click sends one
-- channel message. So posting is one click (button, key binding, macro or /craftpost ad) per message;
-- a long ad that needs two messages takes two clicks. Nothing ever posts on its own.
local _, ns = ...

local DEFAULT_MSG = "Crafting {links} - your mats, tips welcome. /w me!"
local SECONDARY = { Cooking = true, ["First Aid"] = true, Fishing = true, Mining = true, Smelting = true }
local MIN_GAP = 30    -- seconds between ads, to stay clear of spam mutes
local PART_GAP = 3    -- seconds between the parts of one ad
local PART_TTL = 120  -- an unfinished multi-part ad is dropped after this long
local MAX_LEN = 255
ns.DEFAULT_MSG, ns.MAX_LEN = DEFAULT_MSG, MAX_LEN

function ns.adSettings()
  local db = ns.db()
  db.__ad = db.__ad or {}
  local k = ns.charKey()
  local a = db.__ad[k]
  if not a then
    a = { channel = "trade", every = 10, button = true }
    db.__ad[k] = a
  end
  return a
end

function ns.savedProfs()
  local c = ns.db()[ns.charKey()] or {}
  local names = {}
  for prof, data in pairs(c) do if type(data) == "table" then table.insert(names, prof) end end
  table.sort(names)
  return names, c
end

function ns.isIncluded(a, prof)
  if a.profs then return a.profs[prof] == true end
  return not SECONDARY[prof] -- default: main crafting professions
end

local function plainPiece(prof, data)
  return "[" .. prof .. (data.level and (" " .. data.level) or "") .. "]"
end

-- Returns the list of chat messages for the ad (split when the links don't fit in one 255-character
-- message). A link counts its hidden codes toward the limit; one that can't fit even alone becomes text.
function ns.buildAd()
  local a = ns.adSettings()
  local names, c = ns.savedProfs()
  local tmpl = a.msg or DEFAULT_MSG
  if not tmpl:find("{links}", 1, true) then tmpl = "{links} " .. tmpl end
  local pre, post = tmpl:match("^(.-){links}(.*)$")
  local room = MAX_LEN - math.max(#pre, #post) - 1
  local pieces = {}
  for _, prof in ipairs(names) do
    if ns.isIncluded(a, prof) then
      local data = c[prof]
      local piece = data.link or plainPiece(prof, data)
      if #piece > room then piece = plainPiece(prof, data) end
      table.insert(pieces, piece)
    end
  end
  if #pieces == 0 then return nil end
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

function ns.findChannel(want)
  want = (want or "trade"):lower()
  if want == "say" or want == "yell" or want == "guild" then return want:upper() end
  local n = tonumber(want)
  if n then return "CHANNEL", n end
  for i = 1, 20 do
    local id, name = GetChannelName(i)
    if id and id > 0 and name and name:lower():find(want, 1, true) == 1 then return "CHANNEL", id end
  end
end

local function send(msg, kind, id)
  local fn = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  fn(msg, kind, nil, id)
end

-- one click = one message
function ns.postAd()
  local a = ns.adSettings()
  local now = time()
  if a.queue and (now - (a.partAt or 0) > PART_TTL) then a.queue = nil end
  local kind, id = ns.findChannel(a.channel)
  if not kind then
    ns.say("you're not in the '" .. (a.channel or "trade") .. "' channel. Trade only works in a capital city. Try: /craftpost ad channel general")
    return
  end
  if a.queue and #a.queue > 0 then
    local wait = PART_GAP - (now - (a.partAt or 0))
    if wait > 0 then ns.say(("next part in %ds."):format(wait)); return end
    send(table.remove(a.queue, 1), kind, id)
    a.partAt = now
    if #a.queue == 0 then a.queue = nil; ns.say("ad posted (all parts).") end
    ns.updateButton()
    return
  end
  local wait = MIN_GAP - (now - (a.last or 0))
  if wait > 0 then ns.say(("posted %ds ago. Wait %ds so you don't get muted for spam."):format(MIN_GAP - wait, wait)); return end
  local msgs = ns.buildAd()
  if not msgs then ns.say("nothing to post. Open a profession window first, or turn one on: /craftpost ad list"); return end
  send(msgs[1], kind, id)
  a.last, a.partAt, a.reminded = now, now, false
  if #msgs > 1 then
    a.queue, a.parts = {}, #msgs
    for i = 2, #msgs do table.insert(a.queue, msgs[i]) end
    ns.say(("part 1 of %d posted. Click Post Ad again for the next part."):format(#msgs))
  end
  ns.updateButton()
end
CraftPost_PostAd = ns.postAd   -- key binding

local adButton
function ns.updateButton()
  if not adButton then return end
  local a = ns.adSettings()
  local since = time() - (a.last or 0)
  if a.queue and #a.queue > 0 and time() - (a.partAt or 0) <= PART_TTL then
    local n = (a.parts or (#a.queue + 1))
    adButton:SetText(("|cffffd100Post %d/%d|r"):format(n - #a.queue + 1, n))
  elseif since < MIN_GAP then
    adButton:SetText(("Post Ad (%d)"):format(MIN_GAP - since))
  elseif a.every and a.every > 0 and a.last and since >= a.every * 60 then
    adButton:SetText("|cff33ff99Post Ad!|r")
    if not a.reminded then a.reminded = true; ns.say("time to post your trade ad again. Click Post Ad.") end
  else
    adButton:SetText("Post Ad")
  end
end

function ns.makeButton()
  if adButton then return adButton end
  local a = ns.adSettings()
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
    ns.adSettings().pos = { point, x, y }
  end)
  b:SetScript("OnClick", ns.postAd)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("CraftPost ad")
    local msgs = ns.buildAd()
    if msgs then for _, m in ipairs(msgs) do GameTooltip:AddLine(m, 1, 1, 1, true) end end
    GameTooltip:AddLine("Left-click: post   Right-drag: move", 0.6, 0.6, 0.6)
    GameTooltip:AddLine("Key binding: Options > Key Bindings > CraftPost", 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  local elapsed = 0
  b:SetScript("OnUpdate", function(_, dt)
    elapsed = elapsed + dt
    if elapsed >= 1 then elapsed = 0; ns.updateButton() end
  end)
  b:Hide()
  adButton = b
  ns.updateButton()
  return b
end

-- hide the button in combat; show it again after if it's turned on
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function(_, event)
  local a = ns.adSettings()
  if event == "PLAYER_REGEN_DISABLED" then
    if adButton then adButton:Hide() end
  elseif a.button then
    ns.makeButton():Show()
  end
end)

function ns.adCommand(raw)
  local a = ns.adSettings()
  local cmd, rest = raw:match("^(%S*)%s*(.-)$")
  cmd = (cmd or ""):lower()
  if cmd == "" then ns.postAd(); return end
  if cmd == "list" or cmd == "status" then
    local names, c = ns.savedProfs()
    ns.say("ad goes to: " .. (a.channel or "trade") .. ", reminder every " .. ((a.every or 0) > 0 and (a.every .. " min") or "off"))
    for _, prof in ipairs(names) do
      ns.say(("  %s %s%s"):format(ns.isIncluded(a, prof) and "|cff33ff99[on]|r " or "|cff888888[off]|r", prof,
        c[prof].link and "" or " (no link yet: open its window once)"))
    end
    ns.say("message: " .. (a.msg or DEFAULT_MSG))
    return
  end
  if cmd == "preview" then
    local msgs = ns.buildAd()
    if not msgs then ns.say("nothing to post yet."); return end
    for i, m in ipairs(msgs) do ns.say(("preview %d/%d: %s"):format(i, #msgs, m)) end
    return
  end
  if cmd == "msg" or cmd == "message" then
    if rest == "" or rest:lower() == "default" then a.msg = nil; ns.say("message reset to: " .. DEFAULT_MSG); return end
    a.msg = rest
    ns.say("message set. {links} is where your profession links go." .. (rest:find("{links}", 1, true) and "" or " (No {links} in it, so they go at the start.)"))
    return
  end
  if cmd == "channel" then
    a.channel = (rest ~= "" and rest:lower()) or "trade"
    ns.say("ad will post to: " .. a.channel)
    return
  end
  if cmd == "every" then
    a.every = tonumber(rest) or 0
    ns.say(a.every > 0 and ("button reminds you every " .. a.every .. " min.") or "reminder off.")
    return
  end
  -- anything else = toggle a profession by name
  local names = ns.savedProfs()
  local match
  for _, prof in ipairs(names) do
    if prof:lower():find(cmd, 1, true) then match = prof; break end
  end
  if not match then ns.say("no saved profession matches '" .. cmd .. "'. /craftpost ad list shows them."); return end
  if not a.profs then -- first toggle: copy the default selection, then flip
    local p = {}
    for _, prof in ipairs(names) do if ns.isIncluded(a, prof) then p[prof] = true end end
    a.profs = p
  end
  a.profs[match] = not a.profs[match] or nil
  ns.say(match .. (a.profs[match] and " is ON in your ad." or " is OFF in your ad."))
end

-- Backup link capture: when you click the profession window's link button (or shift-click it into chat),
-- grab that [Profession] link and save it for the ad.
local function captureLinks(text)
  if type(text) ~= "string" or not text:find("Htrade:", 1, true) then return end
  local c = ns.db()[ns.charKey()]
  if not c then return end
  local me = UnitGUID and UnitGUID("player")
  local function save(link, label)
    if link:find("Player%-") and me and not link:find(me, 1, true) then return end -- someone else's link
    for prof, data in pairs(c) do
      if type(data) == "table" and label:find(prof, 1, true) then
        if data.link ~= link then data.link = link; ns.say("saved your " .. prof .. " link for the trade ad.") end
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
