-- What the window shows and when: the open tab, the search results, the category titles, the
-- layout of the buttons, the money bar, lock mode, and the rules that keep items from moving
-- under the cursor. The frame and its widgets are made in Window.lua.
local _, ns = ...
local L, UI, K, TEX = ns.L, ns.UI, ns.K, ns.TEX
local Categories, Layout = ns.Categories, ns.Layout

local function Money(copper)
  return ns.Money.Format(copper)
end

------------------------------------------------------------------------------------------------
-- Stable layout. While UI:Frozen() is true, slots keep their place: contents update in place (a
-- sold item leaves an empty slot) and the re-sort waits (UI.pendingRebuild, applied by the
-- window's OnUpdate). Frozen while lock mode is on, an item is held, or the mouse is over the
-- window (selling by right-click at a vendor never moves items under the cursor), except right
-- after a click on the sort button or after an item is dropped: the player asked for the move.

local Now = ns.Now
local SORT_WINDOW, SORT_EXTEND = 3, 1.5 -- seconds; extended while the sort keeps moving items
local DROP_WINDOW = 1

function UI:StartSorting()
  self.sortUntil = Now() + SORT_WINDOW
end

function UI:Sorting()
  return self.sortUntil ~= nil and Now() < self.sortUntil
end

function UI:ItemDropped()
  self.dropUntil = Now() + DROP_WINDOW
  self:RequestUpdate(true)
end

function UI:Frozen()
  if self.lockMode then return true end
  if ns.HoldingItem() then return true end
  if self:Sorting() then return false end
  local dropped = self.dropUntil ~= nil and Now() < self.dropUntil
  return self.frame:IsMouseOver() and not dropped
end

-- contentsChanged: items moved, appeared or left (else only locks, cooldowns or marks changed).
-- Coalesced into one update.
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
      self.sortUntil = math.max(self.sortUntil, Now() + SORT_EXTEND)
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
  self.hasKeyring = false
  for _, bag in ipairs(bags) do
    if bag.keyring then self.hasKeyring = true end
  end
  self.cats = Categories.Build(bags, slots)
  self:Relayout()
end

------------------------------------------------------------------------------------------------
-- Lock mode: clicking an item locks or unlocks it (all copies of that item, this character).
-- Items keep their place during lock mode; the window re-sorts as soon as it ends.

function UI:SetLockMode(on)
  on = on and true or false
  if self.lockMode == on then return end
  self.lockMode = on
  local f = self.frame
  f.lock:SetNormalTexture(on and TEX.LOCK_ON or TEX.LOCK_OFF)
  if on then self:SetOutlineColor(K.LOCK_RED[1], K.LOCK_RED[2], K.LOCK_RED[3]) else self:SetOutlineColor() end
  if not on and self.pendingRebuild and f:IsShown() then
    self:Rebuild() -- the player's own click: sort the newly locked items in at once
  else
    self:UpdateButtons() -- red outlines, dimming, and the bottom bar message
  end
end

-- A click on an item's shield: lock or unlock in lock mode, else a locked item in a vendor,
-- trade, mail or auction window: blocked.
function UI:ShieldClick(b)
  local info = ns.ContainerItemInfo(b.fbBag, b:GetID())
  if not info then return end
  if self.lockMode then
    ns.ToggleLock(ns.ItemID(info))
    self.pendingRebuild = true
    self:UpdateButtons()
  else
    ns.WarnLocked(info.hyperlink)
  end
end

------------------------------------------------------------------------------------------------
-- Search. The game's bag search (C_Container.SetItemSearch) marks the items that do not match
-- (GetContainerItemInfo().isFiltered) and fires INVENTORY_SEARCH_UPDATE; without it, the item
-- name is matched here. While searching, only the matching items are shown (ShownCategories).

function UI:SearchText()
  local box = self.searchBox
  local text = box and box:GetText() or ""
  return (text or ""):match("^%s*(.-)%s*$")
end

-- true when the item does not match the search
function UI.Filtered(info)
  if not info then return false end
  if C_Container and C_Container.SetItemSearch then return info.isFiltered and true or false end
  local text = UI:SearchText()
  if text == "" then return false end
  local name = ns.Try(ns.ItemAPI("GetItemInfo"), info.hyperlink or info.itemID)
  return not (name and name:lower():find(text:lower(), 1, true))
end

-- The game has (re)marked the items matching its search: show the new results.
function UI:SearchUpdated()
  if self.frame and self.frame:IsShown() and self.cats then
    if self:SearchText() ~= "" then self:Relayout() else self:UpdateButtons() end
  end
end

------------------------------------------------------------------------------------------------
-- Tabs. The tab left open is the one found when the bags reopen (per character).

local TAB_TITLES = { bags = "Bags", quests = "Quests", materials = "Materials", keyring = "Keyring" }

function UI:Tab()
  local tab = ns.char and ns.char.tab
  for _, t in ipairs(Categories.TABS) do
    if t == tab and (t ~= "keyring" or self.hasKeyring) then return tab end
  end
  return "bags"
end

function UI:SetTab(tab)
  ns.char.tab = tab
  self.scroll:SetVerticalScroll(0)
  self:Relayout()
end

-- Labels ("Bags (26)") when they fit between the portrait and the close button, else icons only.
function UI:UpdateTabs()
  local f = self.frame
  self:RaiseTabs() -- again at each layout: the template may move its parts when shown
  local current = self:Tab()
  local textWidth, shown = 0, 0
  for i, tab in ipairs(Categories.TABS) do
    local b = f.tabs[i]
    local n = self.cats and Categories.TabCount(self.cats, tab) or 0
    b.tooltipTitle = string.format("%s (%d)", L[TAB_TITLES[tab]], n)
    b.visible = tab ~= "keyring" or self.hasKeyring
    if b.visible then
      shown = shown + 1
      if b.iconOnly then
        textWidth = textWidth + K.TAB_ICON_W
      else
        b:SetText(b.tooltipTitle)
        textWidth = textWidth + math.max(b:GetTextWidth() or 0, 50) + 16
      end
    end
  end
  textWidth = textWidth + 2 * math.max(shown - 1, 0)
  local room = (f:GetWidth() or 0) - K.PORTRAIT_W - 4 - K.TAB_CLOSE
  local compact = textWidth > room
  for i, tab in ipairs(Categories.TABS) do
    local b = f.tabs[i]
    local selected = tab == current
    b:SetShown(b.visible and true or false)
    b.compact = (compact or b.iconOnly) and true or false
    if b.compact then
      b:SetText("")
      b:SetWidth(K.TAB_ICON_W)
    else
      b:SetWidth(math.max(b:GetTextWidth() or 0, 50) + 16)
    end
    b.icon:SetShown(b.compact)
    b.icon:SetAlpha(selected and 1 or 0.55)
    b.selected = selected or nil
    b.bg:SetShown(selected)
    b.line:SetShown(selected)
    local fs = b:GetFontString()
    if fs then
      if selected then fs:SetTextColor(K.GOLD[1], K.GOLD[2], K.GOLD[3]) else fs:SetTextColor(0.65, 0.65, 0.65) end
    end
  end
  self.tabsCompact = compact
end

-- The categories to show and their collapsed state: those of the open tab, or while searching
-- one "Results (n)" category with only the matching items of every tab, in the usual order.
function UI:ShownCategories()
  if self:SearchText() == "" then return Categories.InTab(self.cats, self:Tab()), ns.collapsed end
  local results = {}
  for _, cat in ipairs(self.cats) do
    for _, rec in ipairs(cat.slots) do
      local info = ns.ContainerItemInfo(rec.bag, rec.slot)
      if info and not UI.Filtered(info) then results[#results + 1] = rec end
    end
  end
  return { { key = "search", title = L["Results"], slots = results } }, {}
end

------------------------------------------------------------------------------------------------
-- Collapsing: a category title toggles its category; the +/- button collapses every category of
-- the open tab when at least one is open, else expands them all. Not while searching.

function UI:AnyExpanded()
  if not self.cats then return false end
  for _, cat in ipairs(Categories.InTab(self.cats, self:Tab())) do
    if not ns.collapsed[cat.key] then return true end
  end
  return false
end

function UI:ToggleAll()
  if not self.cats or self:SearchText() ~= "" then return end
  local collapse = self:AnyExpanded()
  for _, cat in ipairs(Categories.InTab(self.cats, self:Tab())) do
    ns.collapsed[cat.key] = collapse or nil
  end
  self:Relayout()
end

local function UpdateFoldButton()
  local fold = UI.frame.fold
  fold:SetNormalTexture(UI:AnyExpanded() and TEX.MINUS or TEX.PLUS)
  fold:SetEnabled(UI:SearchText() == "")
end

-- Category titles: +/- toggle, "Title (n)", the trash value on the right, a separator line above.
-- With an item on the cursor, a click on a title only drops it in a free slot.
local headers = {}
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
  h:SetScript("OnReceiveDrag", function() ns.PlaceCursorItem() end)
  h:SetScript("OnClick", function(self)
    if ns.PlaceCursorItem() then return end
    if self.key == "search" then return end -- the results cannot be collapsed
    ns.collapsed[self.key] = (not ns.collapsed[self.key]) or nil
    UI:Relayout()
  end)
  return h
end

------------------------------------------------------------------------------------------------
-- Layout: places the shown categories (no re-sort): after a Rebuild, a resize, a collapse, a tab
-- change or a search.
-- `resizing` (the window's size changed, nothing else): only positions and sizes move, so the
-- items, headers and footer are not refreshed again (that cost about half the frame rate while
-- dragging the corner). A button that was hidden and becomes shown is still refreshed.

function UI:Relayout(resizing)
  if not self.cats or not self.frame then return end
  local f = self.frame
  local width = f:GetWidth() - 2 * K.PAD
  local view = f:GetHeight() - K.TITLE_H - K.FOOTER_H
  local cats, collapsed = self:ShownCategories()
  local lay = Layout.Fit(cats, collapsed, width, view, ns.db.settings.slotSize, K.SCROLLBAR_W)
  self.gridWidth = lay.width

  self.scroll:SetPoint("BOTTOMRIGHT", -(K.PAD + (lay.scroll and K.SCROLLBAR_W or 0)), K.FOOTER_H)
  if self.scrollBar then self.scrollBar:SetShown(lay.scroll and true or false) end
  if not lay.scroll then self.scroll:SetVerticalScroll(0) end
  self.child:SetSize(lay.width, math.max(lay.height, 1))

  local used, scale = {}, lay.size / K.BASE
  for i, block in ipairs(lay.blocks) do
    local h = headers[i] or NewHeader()
    headers[i] = h
    h.key = block.cat.key
    h:ClearAllPoints()
    h:SetPoint("TOPLEFT", self.child, "TOPLEFT", 0, -block.headerY)
    h:SetWidth(lay.width)
    h.toggle:SetTexture(block.collapsed and TEX.PLUS or TEX.MINUS)
    if not resizing then
      h.text:SetText(Categories.Title(block.cat))
      h.value:SetText(block.cat.value and block.cat.value > 0 and Money(block.cat.value) or "")
    end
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
      local b = UI.Button(p.rec.bag, p.rec.slot)
      used[b] = true
      b:SetScale(scale) -- a button's offsets are in its own (scaled) units
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", self.child, "TOPLEFT", p.x / scale, -p.y / scale)
      local wasShown = b:IsShown()
      b:Show()
      if resizing and not wasShown then UI.UpdateButton(b) end
    end
  end
  for i = #lay.blocks + 1, #headers do
    headers[i]:Hide()
    headers[i].sep:Hide()
  end
  for _, b in pairs(UI.Buttons()) do
    if not used[b] then b:Hide() end
  end
  self:UpdateTabs() -- the labels or icons depend on the width
  if resizing then return end
  UpdateFoldButton()
  self:UpdateButtons()
end

-- Zoom buttons: one column less (delta = 1, bigger slots) or more (-1, smaller), the slots
-- stretched to fill the width. The new size is saved (account-wide), so resizing the window keeps
-- about that size. Nothing happens past the 24-64 px limits.
function UI:Zoom(delta)
  if not self.gridWidth then return end
  local size = Layout.StepSize(self.gridWidth, ns.db.settings.slotSize, delta, ns.MIN_SLOT, ns.MAX_SLOT)
  if not size then return end
  ns.db.settings.slotSize = size
  self:Relayout()
end

function UI:UpdateButtons()
  for _, b in pairs(UI.Buttons()) do
    if b:IsShown() then UI.UpdateButton(b) end
  end
  self:UpdateFooter()
end

-- Money bar: the money, and on the left the free slots, or what lock mode or a held item does.
function UI:UpdateFooter()
  local f = self.frame
  if not f then return end
  if self.lockMode then
    f.free:SetText("|cffff3333" .. L["Lock mode: click items to lock or unlock them."] .. "|r")
  elseif ns.HoldingItem() then
    f.free:SetText("|cff33ff99" .. L["Click to put it in a free slot"] .. "|r")
  else
    local free, total = 0, 0
    for _, bag in ipairs(self.bags or {}) do
      if not bag.keyring then -- the keyring is not counted: nothing else goes in it
        total = total + bag.size
        free = free + ns.NumFreeSlots(bag.bag)
      end
    end
    f.free:SetText(L["Free: %d/%d"]:format(free, total))
  end
  f.money:SetText(Money(GetMoney and GetMoney() or 0))
end
