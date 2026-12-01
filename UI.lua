-- CraftPost copy box: a movable window with the text selected, ready for Ctrl+C.
local _, ns = ...

local box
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
    tinsert(UISpecialFrames, "CraftPostFrame")
  end
  box.title:SetText(title)
  box.edit:SetText(text)
  box.edit:HighlightText()
  box.edit:SetFocus()
  box:Show()
end

-- open the chat box with text already typed (the player presses Enter to send)
function ns.openChat(text)
  local open = ChatFrame_OpenChat or (ChatFrameUtil and ChatFrameUtil.OpenChat)
  if open then open(text) else ns.say(text) end
end
