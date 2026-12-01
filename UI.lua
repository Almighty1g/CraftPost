-- CraftPost copy box: a movable window with the text selected, ready for Ctrl+C.
-- `text` can be a list of pages (Discord messages); then only the current page is in the box and
-- Prev / Next buttons move between them, so one copy is always one message.
local _, ns = ...

local box
local function showPage()
  local pages, i = box.pages, box.page
  local multi = #pages > 1
  box.title:SetText(box.baseTitle .. (multi and (" - message %d of %d"):format(i, #pages) or ""))
  box.edit:SetText(pages[i])
  box.edit:HighlightText()
  box.edit:SetFocus()
  if multi then box.prev:Show(); box.next:Show() else box.prev:Hide(); box.next:Hide() end
  if box.prev.SetEnabled then box.prev:SetEnabled(i > 1); box.next:SetEnabled(i < #pages) end
end

function ns.showBox(text, title)
  if not box then
    box = CreateFrame("Frame", "CraftPostFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    box:SetSize(600, 400)
    box:SetPoint("CENTER")
    box:SetFrameStrata("DIALOG")
    box:SetMovable(true); box:EnableMouse(true); box:SetClampedToScreen(true)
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
    local prev = CreateFrame("Button", nil, box, "UIPanelButtonTemplate")
    prev:SetSize(70, 22); prev:SetPoint("BOTTOMLEFT", 18, 14); prev:SetText("< Prev")
    prev:SetScript("OnClick", function() if box.page > 1 then box.page = box.page - 1; showPage() end end)
    local nxt = CreateFrame("Button", nil, box, "UIPanelButtonTemplate")
    nxt:SetSize(70, 22); nxt:SetPoint("BOTTOMRIGHT", -18, 14); nxt:SetText("Next >")
    nxt:SetScript("OnClick", function() if box.page < #box.pages then box.page = box.page + 1; showPage() end end)
    box.prev, box.next = prev, nxt
    tinsert(UISpecialFrames, "CraftPostFrame")
  end
  box.pages = type(text) == "table" and text or { text }
  box.page, box.baseTitle = 1, title
  showPage()
  box:Show()
end

-- open the chat box with text already typed (the player presses Enter to send)
function ns.openChat(text)
  local open = ChatFrame_OpenChat or (ChatFrameUtil and ChatFrameUtil.OpenChat)
  if open then open(text) else ns.say(text) end
end
