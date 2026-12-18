-- The bag window: categories with a title and a +/- toggle, a separator between them, the item
-- slots in a grid that fills the width, a scroll bar when needed, and a footer with the money
-- and the free slots.
local _, ns = ...
local L = ns.L
local Categories, Layout = ns.Categories, ns.Layout

local UI = {}
ns.UI = UI

local PAD = 8            -- inner margin
local TITLE_H = 26       -- title bar
local FOOTER_H = 24      -- money and free slots
local SCROLLBAR_W = 22   -- room taken by the scroll bar, when there is one
local BASE = 37          -- an item button's natural size; other sizes are made by scaling
local MIN_W, MIN_H = 200, 160
local EMPTY_TEXTURE = "Interface\\PaperDoll\\UI-Backpack-EmptySlot"
local QUEST_BANG = "Interface\\ContainerFrame\\UI-Icon-QuestBang"
local QUEST_BORDER = "Interface\\ContainerFrame\\UI-Icon-QuestBorder"

-- Windows during which the layout never moves (selling, trading, banking…): it is re-sorted
-- once they close.
local FREEZE_FRAMES = { "MerchantFrame", "BankFrame", "TradeFrame", "MailFrame", "AuctionFrame", "AuctionHouseFrame" }
local LOCK_ON = "Interface\\Buttons\\LockButton-Locked-Up"
local LOCK_RED = { 0.9, 0.1, 0.1 } -- lock mode: window border and locked items' outline
local DIM = 0.55                     -- lock mode: brightness of the items that are not locked
-- the lock texture has wide transparent margins: these sizes give a clearly visible padlock
local LOCK_BADGE = 26   -- on an item (37 px button, scaled with it)
local LOCK_BUTTON = 32  -- in the title bar, as tall as the close button
local LOCK_OFF = "Interface\\Buttons\\LockButton-Unlocked-Up"

local buttons, holders, headers = {}, {}, {}
local buttonCount = 0

------------------------------------------------------------------------------------------------
-- Item buttons. One per real bag slot (bag, slot), made from the game's own bag item button so
-- clicking, dragging, tooltips, selling and linking behave as in the default bags. The game's
-- button finds its bag from its parent's ID: each bag has a holder frame with that ID.

local function Holder(bag)
  local h = holders[bag]
  if not h then
    h = CreateFrame("Frame", "ForeverBagsBag" .. bag, UI.child)
    h:SetID(bag)
    h:SetSize(1, 1)
    h:SetPoint("TOPLEFT")
    holders[bag] = h
  end
  return h
end

-- Used only when the game's bag button template cannot be created.
local function FallbackScripts(b)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:RegisterForDrag("LeftButton")
  local function bagSlot(self) return self:GetParent():GetID(), self:GetID() end
  b:SetScript("OnClick", function(self, button)
    local bag, slot = bagSlot(self)
    local info = ns.ContainerItemInfo(bag, slot)
    if info and IsModifiedClick and IsModifiedClick() and HandleModifiedItemClick then
      HandleModifiedItemClick(info.hyperlink)
    elseif button == "RightButton" then
      ns.Try(ns.Container("UseContainerItem"), bag, slot)
    else
      ns.Try(ns.Container("PickupContainerItem"), bag, slot)
    end
  end)
  b:SetScript("OnDragStart", function(self) ns.Try(ns.Container("PickupContainerItem"), bagSlot(self)) end)
  b:SetScript("OnReceiveDrag", function(self) ns.Try(ns.Container("PickupContainerItem"), bagSlot(self)) end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetBagItem(bagSlot(self))
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function NewButton(bag, slot)
  buttonCount = buttonCount + 1
  local name = "ForeverBagsItem" .. buttonCount
  local parent = Holder(bag)
  local ok, b = pcall(CreateFrame, "ItemButton", name, parent, "ContainerFrameItemButtonTemplate")
  if not ok or not b then
    ok, b = pcall(CreateFrame, "Button", name, parent, "ContainerFrameItemButtonTemplate")
  end
  if not ok or not b then
    ns.Debug("bag button template unavailable, using the fallback button")
    b = CreateFrame("Button", name, parent, "ItemButtonTemplate")
    FallbackScripts(b)
  end
  b:SetID(slot)
  b.bagID = bag
  b:SetSize(BASE, BASE)

  -- lock badge, top right corner
  b.lockBadge = b:CreateTexture(nil, "OVERLAY", nil, 7)
  b.lockBadge:SetTexture(LOCK_ON)
  b.lockBadge:SetSize(LOCK_BADGE, LOCK_BADGE)
  b.lockBadge:SetPoint("TOPRIGHT", 5, 5)
  b.lockBadge:Hide()

  -- red outline of a locked item, shown in lock mode only (four 2 px edges, inside the button)
  b.lockOutline = {}
  local edges = {
    { "TOPLEFT", "TOPRIGHT", nil, 2 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 2 },
    { "TOPLEFT", "BOTTOMLEFT", 2, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 2, nil },
  }
  for i, e in ipairs(edges) do
    local t = b:CreateTexture(nil, "OVERLAY", nil, 6)
    t:SetColorTexture(LOCK_RED[1], LOCK_RED[2], LOCK_RED[3], 1)
    t:SetPoint(e[1])
    t:SetPoint(e[2])
    if e[3] then t:SetWidth(e[3]) else t:SetHeight(e[4]) end
    t:Hide()
    b.lockOutline[i] = t
  end

  -- shield over the button: catches clicks in lock mode (lock / unlock) and, on a locked item,
  -- while a vendor, trade, mail or auction window is open (blocked). Hidden otherwise.
  local shield = CreateFrame("Button", nil, b)
  shield:SetAllPoints(b)
  shield:SetFrameLevel(b:GetFrameLevel() + 10)
  shield:RegisterForClicks("AnyUp")
  shield:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  shield:SetScript("OnClick", function() UI:ShieldClick(b) end)
  shield:SetScript("OnEnter", function()
    local enter = b:GetScript("OnEnter")
    if enter then enter(b) end
  end)
  shield:SetScript("OnLeave", function()
    local leave = b:GetScript("OnLeave")
    if leave then leave(b) else GameTooltip:Hide() end
  end)
  shield:Hide()
  b.shield = shield
  return b
end

local function Button(bag, slot)
  local key = bag * 1000 + slot
  local b = buttons[key]
  if not b then
    b = NewButton(bag, slot)
    buttons[key] = b
  end
  return b
end

-- A child region of the game's button (a key in recent clients, a named global in older ones).
local function Part(b, field, suffix)
  local part = b[field]
  if type(part) ~= "table" then part = _G[b:GetName() .. suffix] end
  return type(part) == "table" and part or nil
end

-- The game's bag button glows on items the client marks "new" (retail-style clients mark every
-- item new at login, and the default bags clear the marks when they close). Our window does not
-- highlight new items: the glow and its animations are kept hidden.
local NEW_ITEM_PARTS = { "NewItemTexture", "BattlepayItemTexture" }
local NEW_ITEM_ANIMS = { "newitemglowAnim", "flashAnim" }
local function HideNewItemGlow(b)
  for _, key in ipairs(NEW_ITEM_PARTS) do
    local part = Part(b, key, key)
    if part then part:Hide() end
  end
  for _, key in ipairs(NEW_ITEM_ANIMS) do
    local anim = b[key]
    if type(anim) == "table" and type(anim.Stop) == "function" then anim:Stop() end
  end
end

-- For /fbags status: how many shown buttons have a new-item glow part visible.
function UI:GlowCount()
  local n = 0
  for _, b in pairs(buttons) do
    if b:IsShown() then
      for _, key in ipairs(NEW_ITEM_PARTS) do
        local part = Part(b, key, key)
        if part and part:IsShown() then n = n + 1 end
      end
    end
  end
  return n
end

local function UpdateButton(b)
  local bag, slot = b.bagID, b:GetID()
  local info = ns.ContainerItemInfo(bag, slot)
  b.hasItem = info and 1 or nil
  b.readable = info and info.isReadable
  local locked = info and ns.IsLocked(ns.ItemID(info))
  if b.lockBadge then b.lockBadge:SetShown(locked and true or false) end
  if b.shield then
    b.shield:SetShown(info ~= nil and (UI.lockMode or (locked and ns.ProtectedWindowOpen())) and true or false)
  end
  ns.Try(SetItemButtonTexture, b, info and info.iconFileID or EMPTY_TEXTURE)
  ns.Try(SetItemButtonCount, b, info and info.stackCount or 0)
  -- in lock mode, locked items get a red outline and the others are greyed out
  local dim = UI.lockMode and info ~= nil and not locked
  ns.Try(SetItemButtonDesaturated, b, (info and info.isLocked) or dim)
  local icon = Part(b, "icon", "IconTexture")
  if icon and icon.SetVertexColor then
    if dim then icon:SetVertexColor(DIM, DIM, DIM) else icon:SetVertexColor(1, 1, 1) end
  end
  b.dimmed = dim or nil
  for _, edge in ipairs(b.lockOutline or {}) do
    edge:SetShown((UI.lockMode and locked) and true or false)
  end
  if SetItemButtonQuality then
    ns.Try(SetItemButtonQuality, b, info and info.quality, info and info.hyperlink)
  end

  local quest = Part(b, "IconQuestTexture", "IconQuestTexture")
  if quest then
    local isQuest, questID, active
    if info then isQuest, questID, active = ns.QuestInfo(bag, slot) end
    if questID and not active then
      quest:SetTexture(TEXTURE_ITEM_QUEST_BANG or QUEST_BANG)
      quest:Show()
    elseif isQuest or questID then
      quest:SetTexture(TEXTURE_ITEM_QUEST_BORDER or QUEST_BORDER)
      quest:Show()
    else
      quest:Hide()
    end
  end

  HideNewItemGlow(b)

  local cd = Part(b, "Cooldown", "Cooldown")
  if cd then
    if info and CooldownFrame_Set then
      local start, duration, enable = ns.Try(ns.Container("GetContainerItemCooldown"), bag, slot)
      CooldownFrame_Set(cd, start or 0, duration or 0, enable)
    else
      cd:Hide()
    end
  end
end

------------------------------------------------------------------------------------------------
-- Category headers

local function NewHeader()
  local h = CreateFrame("Button", nil, UI.child)
  h:SetHeight(Layout.HEADER_H)
  h.toggle = h:CreateTexture(nil, "ARTWORK")
  h.toggle:SetSize(14, 14)
  h.toggle:SetPoint("LEFT", 0, 0)
  h.text = h:CreateFontString(nil, "ARTWORK", "GameFontNormal")
  h.text:SetPoint("LEFT", h.toggle, "RIGHT", 4, 0)
  h.text:SetJustifyH("LEFT")
  h.value = h:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  h.value:SetPoint("RIGHT", 0, 0)
  h.sep = UI.child:CreateTexture(nil, "ARTWORK")
  h.sep:SetHeight(1)
  h.sep:SetColorTexture(1, 1, 1, 0.2)
  h:SetScript("OnClick", function(self)
    ns.collapsed[self.key] = (not ns.collapsed[self.key]) or nil
    UI:Relayout()
  end)
  return h
end

local function Money(copper)
  return ns.Money.Format(copper)
end

------------------------------------------------------------------------------------------------
-- Window

function UI:Create()
  local f = CreateFrame("Frame", "ForeverBagsFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  self.frame = f
  f:SetFrameStrata("MEDIUM")
  f:SetToplevel(true)
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:SetResizable(true)
  f:EnableMouse(true)
  if f.SetResizeBounds then f:SetResizeBounds(MIN_W, MIN_H) elseif f.SetMinResize then f:SetMinResize(MIN_W, MIN_H) end
  if f.SetBackdrop then
    f:SetBackdrop({
      bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 16, edgeSize = 16,
      insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    f:SetBackdropColor(0.05, 0.05, 0.05, 0.92)
    f:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
  end

  f.title = f:CreateFontString(nil, "ARTWORK", "GameFontNormal")
  f.title:SetPoint("TOPLEFT", PAD + 2, -8)
  -- stops before the sort, lock and close buttons; a title too long for a narrow window ends with "…"
  f.title:SetPoint("TOPRIGHT", -86, -8)
  f.title:SetJustifyH("LEFT")
  f.title:SetWordWrap(false)
  f.title:SetText(L["Bags"])

  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 2, 2)

  local lock = CreateFrame("Button", nil, f)
  lock:SetSize(LOCK_BUTTON, LOCK_BUTTON)
  lock:SetPoint("RIGHT", close, "LEFT", 2, 0)
  lock:SetNormalTexture(LOCK_OFF)
  lock:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  lock:SetScript("OnClick", function() UI:SetLockMode(not UI.lockMode) end)
  lock:SetScript("OnEnter", function(btn)
    GameTooltip:SetOwner(btn, "ANCHOR_TOP")
    GameTooltip:SetText(L["Lock items"])
    GameTooltip:AddLine(L["LOCK_HELP"], 1, 1, 1, true)
    GameTooltip:Show()
  end)
  lock:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f.lock = lock

  -- sort button (left of the lock): the game's bag sort, which merges partial stacks
  local sort = CreateFrame("Button", nil, f)
  sort:SetSize(24, 24)
  sort:SetPoint("RIGHT", lock, "LEFT", 2, 0)
  local atlasOK = sort.SetNormalAtlas and ns.Try(function()
    sort:SetNormalAtlas("bags-button-autosort-up")
    sort:SetPushedAtlas("bags-button-autosort-down")
    return sort:GetNormalTexture() ~= nil
  end)
  if not atlasOK then
    sort:SetNormalTexture("Interface\\Icons\\INV_Pet_Broom")
  end
  sort:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  sort:SetScript("OnClick", function() ns.SortBags() end)
  sort:SetScript("OnEnter", function(btn)
    GameTooltip:SetOwner(btn, "ANCHOR_TOP")
    GameTooltip:SetText(L["Sort bags"])
    GameTooltip:AddLine(L["SORT_HELP"], 1, 1, 1, true)
    GameTooltip:Show()
  end)
  sort:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f.sort = sort

  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function(frame)
    frame:StopMovingOrSizing()
    UI:SaveGeometry()
  end)

  local scroll = CreateFrame("ScrollFrame", "ForeverBagsScroll", f, "UIPanelScrollFrameTemplate")
  scroll.scrollBarHideable = 1
  scroll:SetPoint("TOPLEFT", PAD, -TITLE_H)
  scroll:SetPoint("BOTTOMRIGHT", -PAD, FOOTER_H)
  self.scroll = scroll
  self.scrollBar = scroll.ScrollBar or _G.ForeverBagsScrollScrollBar

  local child = CreateFrame("Frame", nil, scroll)
  child:SetSize(1, 1)
  scroll:SetScrollChild(child)
  self.child = child

  f.free = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  f.free:SetPoint("BOTTOMLEFT", PAD + 2, 8)
  f.money = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  f.money:SetPoint("BOTTOMRIGHT", -PAD - 14, 8)

  local grip = CreateFrame("Button", nil, f)
  grip:SetSize(16, 16)
  grip:SetPoint("BOTTOMRIGHT", -2, 2)
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
  grip:SetScript("OnMouseDown", function() f:StartSizing("BOTTOMRIGHT") end)
  grip:SetScript("OnMouseUp", function()
    f:StopMovingOrSizing()
    UI:SaveGeometry()
  end)

  f:SetScript("OnSizeChanged", function() if f:IsShown() then UI:Relayout() end end)
  f:SetScript("OnShow", function() UI:Rebuild() end)
  f:SetScript("OnHide", function()
    UI:SetLockMode(false)
    UI.pendingRebuild = false
    -- like the default bags: closing the bags clears the "new item" marks
    if C_NewItems and C_NewItems.ClearAll then ns.Try(C_NewItems.ClearAll) end
    -- closed by Escape or the close button: close the game's bags too, so they stay in step
    if ns.AnyBagOpen() and CloseAllBags then CloseAllBags() end
  end)
  -- deferred re-sort (see Frozen): applied once the mouse has left and no item is held
  local wait = 0
  f:SetScript("OnUpdate", function(_, elapsed)
    if not UI.pendingRebuild then return end
    wait = wait + elapsed
    if wait < 0.2 then return end
    wait = 0
    if not UI:Frozen() then UI:Rebuild() end
  end)

  if UISpecialFrames then tinsert(UISpecialFrames, "ForeverBagsFrame") end
  self:RestoreGeometry()
  f:Hide()
end

function UI:RestoreGeometry()
  local f, s = self.frame, ns.db.settings
  f:SetSize(s.width, s.height)
  f:ClearAllPoints()
  if s.point then
    f:SetPoint(s.point[1], UIParent, s.point[2], s.point[3], s.point[4])
  else
    f:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -60, 110)
  end
end

function UI:SaveGeometry()
  local f, s = self.frame, ns.db.settings
  s.width, s.height = math.floor(f:GetWidth() + 0.5), math.floor(f:GetHeight() + 0.5)
  local point, _, relativePoint, x, y = f:GetPoint()
  if point then s.point = { point, relativePoint, x, y } end
end

-- While true, slots keep their place: contents update in place (a sold item leaves an empty
-- slot) and the re-sort waits. True while the mouse is over the window, an item is held, or a
-- vendor, bank, trade, mail or auction window is open.
local function Now()
  return GetTime and GetTime() or 0
end

-- After a click on the sort button, the player expects items to move: for a few seconds (more
-- while the bags keep changing) the window re-sorts even with the mouse over it. Holding an item
-- or lock mode still freeze it.
local SORT_WINDOW, SORT_EXTEND = 3, 1.5
function UI:StartSorting()
  self.sortUntil = Now() + SORT_WINDOW
end

function UI:Sorting()
  return self.sortUntil ~= nil and Now() < self.sortUntil
end

function UI:Frozen()
  if self.lockMode then return true end
  if GetCursorInfo and GetCursorInfo() then return true end
  if self:Sorting() then return false end
  if self.frame:IsMouseOver() then return true end
  for _, name in ipairs(FREEZE_FRAMES) do
    local w = _G[name]
    if w and w.IsShown and w:IsShown() then return true end
  end
  return false
end

-- Lock mode: clicking an item locks or unlocks it (all copies of that item, this character).
-- Items keep their place until lock mode ends; the window re-sorts then.
function UI:SetLockMode(on)
  on = on and true or false
  if self.lockMode == on then return end
  self.lockMode = on
  local f = self.frame
  f.lock:SetNormalTexture(on and LOCK_ON or LOCK_OFF)
  f.title:SetText(on and L["Lock mode"] or L["Bags"])
  if f.SetBackdropBorderColor then
    if on then
      f:SetBackdropBorderColor(LOCK_RED[1], LOCK_RED[2], LOCK_RED[3], 1)
    else
      f:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
    end
  end
  self:UpdateButtons()
end

function UI:ShieldClick(b)
  local info = ns.ContainerItemInfo(b.bagID, b:GetID())
  if not info then return end
  if self.lockMode then
    ns.ToggleLock(ns.ItemID(info))
    self.pendingRebuild = true
    self:UpdateButtons()
  else
    ns.WarnLocked(info.hyperlink)
  end
end

-- contentsChanged: items moved, appeared or left (else only locks or cooldowns changed).
-- Coalesced to one update per frame.
function UI:RequestUpdate(contentsChanged)
  if not self.frame or not self.frame:IsShown() then return end
  self.wantRebuild = self.wantRebuild or contentsChanged
  if self.updateQueued then return end
  self.updateQueued = true
  local function run()
    self.updateQueued = false
    local rebuild = self.wantRebuild
    self.wantRebuild = false
    if rebuild and self:Sorting() then
      self.sortUntil = math.max(self.sortUntil, Now() + SORT_EXTEND) -- the sort is still moving items
    end
    if not self.frame:IsShown() then return end
    if rebuild and not self:Frozen() then
      self:Rebuild()
    else
      if rebuild then self.pendingRebuild = true end
      self:UpdateButtons()
    end
  end
  if C_Timer and C_Timer.After then C_Timer.After(0.05, run) else run() end
end

-- Reads the bags, sorts them into categories, and lays them out.
function UI:Rebuild()
  local bags, slots, pending = ns.Collect()
  self.bags, self.pendingInfo, self.pendingRebuild = bags, pending, false
  self.cats = Categories.Build(bags, slots)
  self:Relayout()
end

-- Places the current categories (no re-sort): after a resize, a collapse, or a Rebuild.
function UI:Relayout()
  if not self.cats or not self.frame then return end
  local f = self.frame
  local width = f:GetWidth() - 2 * PAD
  local view = f:GetHeight() - TITLE_H - FOOTER_H
  local lay = Layout.Fit(self.cats, ns.collapsed, width, view, ns.db.settings.slotSize, SCROLLBAR_W)

  self.scroll:SetPoint("BOTTOMRIGHT", -(PAD + (lay.scroll and SCROLLBAR_W or 0)), FOOTER_H)
  if self.scrollBar then self.scrollBar:SetShown(lay.scroll and true or false) end
  if not lay.scroll then self.scroll:SetVerticalScroll(0) end
  self.child:SetSize(lay.width, math.max(lay.height, 1))

  local usedButtons, scale = {}, lay.size / BASE
  for i, block in ipairs(lay.blocks) do
    local h = headers[i] or NewHeader()
    headers[i] = h
    h.key = block.cat.key
    h:ClearAllPoints()
    h:SetPoint("TOPLEFT", self.child, "TOPLEFT", 0, -block.headerY)
    h:SetWidth(lay.width)
    h.toggle:SetTexture(block.collapsed and "Interface\\Buttons\\UI-PlusButton-Up"
      or "Interface\\Buttons\\UI-MinusButton-Up")
    h.text:SetText(Categories.Title(block.cat))
    h.value:SetText(block.cat.value and block.cat.value > 0 and Money(block.cat.value) or "")
    h:Show()
    if block.separatorY then
      h.sep:ClearAllPoints()
      h.sep:SetPoint("TOPLEFT", self.child, "TOPLEFT", 0, -block.separatorY)
      h.sep:SetWidth(lay.width)
      h.sep:Show()
    else
      h.sep:Hide()
    end
    for _, p in ipairs(block.slots) do
      local b = Button(p.rec.bag, p.rec.slot)
      usedButtons[b] = true
      b:SetScale(scale)
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", self.child, "TOPLEFT", p.x / scale, -p.y / scale)
      b:Show()
    end
  end
  for i = #lay.blocks + 1, #headers do
    headers[i]:Hide()
    headers[i].sep:Hide()
  end
  for _, b in pairs(buttons) do
    if not usedButtons[b] then b:Hide() end
  end
  self:UpdateButtons()
end

function UI:UpdateButtons()
  for _, b in pairs(buttons) do
    if b:IsShown() then UpdateButton(b) end
  end
  self:UpdateFooter()
end

function UI:UpdateFooter()
  local f = self.frame
  if not f then return end
  local free, total = 0, 0
  for _, bag in ipairs(self.bags or {}) do
    total = total + bag.size
    free = free + (ns.Try(ns.Container("GetContainerNumFreeSlots"), bag.bag) or 0)
  end
  f.free:SetText(L["Free: %d/%d"]:format(free, total))
  f.money:SetText(Money(GetMoney and GetMoney() or 0))
end
