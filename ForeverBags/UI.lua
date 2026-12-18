-- The bag window: categories with a title and a +/- toggle, a separator between them, the item
-- slots in a grid that fills the width, a scroll bar when needed, and a footer with the money
-- and the free slots.
local _, ns = ...
local L = ns.L
local Categories, Layout = ns.Categories, ns.Layout

local UI = {}
ns.UI = UI

local PAD = 10           -- inner margin
local TITLE_H = 66       -- title bar + search row, above the items
local FOOTER_H = 34      -- money bar, below the items
local SEARCH_Y = -36     -- search row, from the top
local PORTRAIT_W = 58    -- room taken by the portrait at the top left
local TAB_H = 18         -- tabs in the title bar
local SCROLLBAR_W = 22   -- room taken by the scroll bar, when there is one
local BASE = 37          -- an item button's natural size; other sizes are made by scaling
local MIN_W, MIN_H = 200, 160
local EMPTY_TEXTURE = "Interface\\PaperDoll\\UI-Backpack-EmptySlot"
local QUEST_BANG = "Interface\\ContainerFrame\\UI-Icon-QuestBang"
local QUEST_BORDER = "Interface\\ContainerFrame\\UI-Icon-QuestBorder"

local LOCK_ON = "Interface\\Buttons\\LockButton-Locked-Up"
local LOCK_RED = { 0.9, 0.1, 0.1 } -- lock mode: window border and locked items' outline
local DIM = 0.55                     -- lock mode: brightness of the items that are not locked
-- the lock texture has wide transparent margins: these sizes give a clearly visible padlock
local LOCK_BADGE = 26   -- on an item (37 px button, scaled with it)
local LOCK_BUTTON = 30  -- left of the search field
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

  -- search: items that do not match are dimmed, as in the default bags
  local filtered = UI.Filtered(info)
  b.filtered = filtered or nil
  if type(b.SetMatchesSearch) == "function" then
    ns.Try(b.SetMatchesSearch, b, not filtered)
  end
  local overlay = Part(b, "searchOverlay", "SearchOverlay")
  if overlay then overlay:SetShown(filtered) end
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
  h:SetScript("OnReceiveDrag", function() ns.PlaceCursorItem() end)
  h:SetScript("OnClick", function(self)
    if ns.PlaceCursorItem() then return end -- holding an item: drop it in a free slot
    if self.key == "search" then return end -- the results cannot be collapsed
    ns.collapsed[self.key] = (not ns.collapsed[self.key]) or nil
    UI:Relayout()
  end)
  return h
end

------------------------------------------------------------------------------------------------
-- Search. The game's bag search (C_Container.SetItemSearch) marks matching items itself
-- (GetContainerItemInfo().isFiltered = no match) and fires INVENTORY_SEARCH_UPDATE; without it,
-- the item name is matched here.

-- The game has (re)marked the items matching its search: show the new results.
function UI:SearchUpdated()
  if self.frame and self.frame:IsShown() and self.cats then
    if self:SearchText() ~= "" then self:Relayout() else self:UpdateButtons() end
  end
end

function UI:SearchText()
  local box = self.searchBox
  local text = box and box.GetText and box:GetText() or ""
  return (text or ""):match("^%s*(.-)%s*$")
end

-- true when the item does not match the search (it is dimmed, like in the default bags)
local function Filtered(info)
  if not info then return false end
  if C_Container and C_Container.SetItemSearch then return info.isFiltered and true or false end
  local text = UI:SearchText()
  if text == "" then return false end
  local name = ns.Try((C_Item and C_Item.GetItemInfo) or _G.GetItemInfo, info.hyperlink or info.itemID)
  return not (name and name:lower():find(text:lower(), 1, true))
end
UI.Filtered = Filtered

------------------------------------------------------------------------------------------------
-- The window's look: the game's portrait frame, then the default bag window's outline and
-- background copied onto it, so it looks like the default bags whatever Forever draws them with.
-- Falls back to a plain dark frame. `UI.look` says what was used (/fbags status).

local function CopyTexture(from, to)
  if type(from) ~= "table" or type(to) ~= "table" or not from.GetObjectType then return false end
  local atlas = from.GetAtlas and from:GetAtlas()
  if atlas and to.SetAtlas then
    to:SetAtlas(atlas)
  elseif from.GetTexture and from:GetTexture() then
    to:SetTexture(from:GetTexture())
  else
    return false
  end
  if from.GetVertexColor then to:SetVertexColor(from:GetVertexColor()) end
  if from.GetAlpha then to:SetAlpha(from:GetAlpha()) end
  return true
end

local function DefaultBagFrame()
  local cb = _G.ContainerFrameCombinedBags
  if type(cb) == "table" then return cb end
  return _G.ContainerFrame1
end

function UI:CopyDefaultLook()
  local f, src = self.frame, DefaultBagFrame()
  self.look.source = src and src.GetName and src:GetName() or nil
  if not src then return end
  local layout = type(src.NineSlice) == "table" and src.NineSlice.layoutType
  if layout and f.NineSlice and NineSliceUtil and NineSliceUtil.ApplyLayoutByName then
    if ns.Try(function() NineSliceUtil.ApplyLayoutByName(f.NineSlice, layout) return true end) then
      self.look.layout = layout
    end
  end
  for _, key in ipairs({ "Bg", "Background" }) do
    if CopyTexture(src[key], f.Bg) then
      self.look.background = key
      break
    end
  end
end

function UI:SetTitle(text)
  self.titleText = text
  local f = self.frame
  if f.SetTitle then
    ns.Try(f.SetTitle, f, text)
  elseif f.title then
    f.title:SetText(text)
  end
end

-- Lock mode colours the outline red; nil = the normal outline.
function UI:SetBorderColor(r, g, b)
  local f = self.frame
  local ns9 = f.NineSlice
  if type(ns9) == "table" then
    if ns9.SetBorderColor then
      ns.Try(ns9.SetBorderColor, ns9, r or 1, g or 1, b or 1, 1)
    elseif ns9.GetRegions then
      for _, region in ipairs({ ns9:GetRegions() }) do
        if region.SetVertexColor then region:SetVertexColor(r or 1, g or 1, b or 1) end
      end
    end
  elseif f.SetBackdropBorderColor then
    f:SetBackdropBorderColor(r or 0.6, g or 0.6, b or 0.6, 1)
  end
end

local function Money(copper)
  return ns.Money.Format(copper)
end

------------------------------------------------------------------------------------------------
-- Window

local function NewWindow()
  for _, template in ipairs({ "PortraitFrameTemplate", "ButtonFrameTemplate" }) do
    local ok, f = pcall(CreateFrame, "Frame", "ForeverBagsFrame", UIParent, template)
    if ok and f then return f, template end
  end
  local f = CreateFrame("Frame", "ForeverBagsFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  if f.SetBackdrop then
    f:SetBackdrop({
      bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 16, edgeSize = 16,
      insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    f:SetBackdropColor(0.1, 0.07, 0.04, 0.9)
    f:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
  end
  f.title = f:CreateFontString(nil, "ARTWORK", "GameFontNormal")
  f.title:SetPoint("TOP", 0, -8)
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 2, 2)
  return f, "backdrop"
end

local function IconButton(parent, w, h)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, h)
  b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  return b
end

local function Tooltip(b, title, text)
  b:SetScript("OnEnter", function(btn)
    GameTooltip:SetOwner(btn, "ANCHOR_TOP")
    GameTooltip:SetText(title)
    GameTooltip:AddLine(text, 1, 1, 1, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function UI:Create()
  local f, template = NewWindow()
  self.frame = f
  self.look = { template = template }
  f:SetFrameStrata("MEDIUM")
  f:SetToplevel(true)
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:SetResizable(true)
  f:EnableMouse(true)
  if f.SetResizeBounds then f:SetResizeBounds(MIN_W, MIN_H) elseif f.SetMinResize then f:SetMinResize(MIN_W, MIN_H) end

  -- portrait: the backpack, like the default bags
  if f.SetPortraitToAsset then
    ns.Try(f.SetPortraitToAsset, f, "Interface\\Buttons\\Button-Backpack-Up")
  elseif f.portrait and SetPortraitToTexture then
    ns.Try(SetPortraitToTexture, f.portrait, "Interface\\Buttons\\Button-Backpack-Up")
  end
  self:SetTitle("") -- the title bar holds the tabs
  if type(f.Bg) == "table" and f.Bg.SetAlpha then f.Bg:SetAlpha(0.9) end
  self:CopyDefaultLook()

  -- search row: lock | search field | sort, right of the portrait (like the default bags)
  local lock = IconButton(f, LOCK_BUTTON, LOCK_BUTTON)
  lock:SetPoint("TOPLEFT", PORTRAIT_W, SEARCH_Y + 6)
  lock:SetNormalTexture(LOCK_OFF)
  lock:SetScript("OnClick", function() UI:SetLockMode(not UI.lockMode) end)
  Tooltip(lock, L["Lock items"], L["LOCK_HELP"])
  f.lock = lock

  local sort = IconButton(f, 26, 26)
  sort:SetPoint("TOPRIGHT", -PAD, SEARCH_Y + 4)
  local atlasOK = sort.SetNormalAtlas and ns.Try(function()
    sort:SetNormalAtlas("bags-button-autosort-up")
    sort:SetPushedAtlas("bags-button-autosort-down")
    return sort:GetNormalTexture() ~= nil
  end)
  if not atlasOK then sort:SetNormalTexture("Interface\\Icons\\INV_Pet_Broom") end
  sort:SetScript("OnClick", function() ns.SortBags() end)
  Tooltip(sort, L["Sort bags"], L["SORT_HELP"])
  -- only the game's own sort: no button without it
  sort:SetShown(ns.CanSort())
  f.sort = sort

  -- collapse all / expand all, left of the sort button
  local fold = IconButton(f, 18, 18)
  fold:SetPoint("RIGHT", sort:IsShown() and sort or f, sort:IsShown() and "LEFT" or "RIGHT", -6, 0)
  fold:SetNormalTexture("Interface\\Buttons\\UI-MinusButton-Up")
  fold:SetScript("OnClick", function() UI:ToggleAll() end)
  fold:SetScript("OnEnter", function(btn)
    GameTooltip:SetOwner(btn, "ANCHOR_TOP")
    GameTooltip:SetText(UI:AnyExpanded() and L["Collapse all"] or L["Expand all"])
    GameTooltip:Show()
  end)
  fold:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f.fold = fold

  local box
  for _, t in ipairs({ "BagSearchBoxTemplate", "SearchBoxTemplate", "InputBoxTemplate" }) do
    local ok, b = pcall(CreateFrame, "EditBox", "ForeverBagsSearchBox", f, t)
    if ok and b then
      box = b
      self.look.search = t
      break
    end
  end
  box:SetHeight(20)
  box:SetAutoFocus(false)
  box:SetPoint("TOPLEFT", lock, "TOPRIGHT", 6, -4)
  box:SetPoint("RIGHT", fold, "LEFT", -8, 0)
  -- the game's search, set here whatever the template does (setting it twice is harmless)
  box:HookScript("OnTextChanged", function(eb)
    if C_Container and C_Container.SetItemSearch then
      ns.Try(C_Container.SetItemSearch, eb:GetText() or "")
    end
    UI:Relayout() -- show only the results (again when the game has marked the matches)
  end)
  box:HookScript("OnEscapePressed", function(eb) eb:ClearFocus() end)
  self.searchBox = box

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

  -- drop anywhere: a click or a drag release on an empty part of the window, with an item on
  -- the cursor, puts it in the first free slot. The content area takes the mouse for that, and
  -- passes window drags on to the window.
  local function Drop() ns.PlaceCursorItem() end
  for _, area in ipairs({ f, child }) do
    area:EnableMouse(true)
    area:HookScript("OnMouseUp", Drop)
    area:SetScript("OnReceiveDrag", Drop)
  end
  child:RegisterForDrag("LeftButton")
  child:SetScript("OnDragStart", function() f:StartMoving() end)
  child:SetScript("OnDragStop", function()
    f:StopMovingOrSizing()
    UI:SaveGeometry()
  end)

  -- money bar at the bottom, in its own inset like the default bags
  local bar
  local ok, inset = pcall(CreateFrame, "Frame", nil, f, "InsetFrameTemplate3")
  if ok and inset then
    bar = inset
  else
    bar = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    if bar.SetBackdrop then
      bar:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", tile = true, tileSize = 16 })
      bar:SetBackdropColor(0, 0, 0, 0.5)
    end
  end
  bar:SetPoint("BOTTOMLEFT", PAD, 6)
  bar:SetPoint("BOTTOMRIGHT", -PAD - 14, 6)
  bar:SetHeight(FOOTER_H - 10)
  f.moneyBar = bar

  -- tabs in the title bar, right of the portrait: text tabs, the open one in gold and underlined
  f.tabs = {}
  for i, tab in ipairs(Categories.TABS) do
    local b = CreateFrame("Button", "ForeverBagsFrameTab" .. i, f)
    b:SetHeight(TAB_H)
    b:SetNormalFontObject("GameFontNormalSmall")
    b:SetHighlightFontObject("GameFontHighlightSmall")
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.bg:SetColorTexture(1, 0.82, 0, 0.12)
    b.line = b:CreateTexture(nil, "ARTWORK")
    b.line:SetColorTexture(1, 0.82, 0, 0.9)
    b.line:SetHeight(2)
    b.line:SetPoint("BOTTOMLEFT")
    b.line:SetPoint("BOTTOMRIGHT")
    if i == 1 then
      b:SetPoint("TOPLEFT", f, "TOPLEFT", PORTRAIT_W + 4, -3)
    else
      b:SetPoint("LEFT", f.tabs[i - 1], "RIGHT", 2, 0)
    end
    b:SetScript("OnClick", function()
      if PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB then
        ns.Try(PlaySound, SOUNDKIT.IG_CHARACTER_INFO_TAB)
      end
      UI:SetTab(tab)
    end)
    b.tab = tab
    f.tabs[i] = b
  end
  self:RaiseTabs()
  f.money = bar:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
  f.money:SetPoint("RIGHT", -8, 0)
  f.free = bar:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  f.free:SetPoint("LEFT", 8, 0)
  f.free:SetPoint("RIGHT", f.money, "LEFT", -8, 0) -- a long message ends with "…"
  f.free:SetJustifyH("LEFT")
  f.free:SetWordWrap(false)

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
-- slot) and the re-sort waits. True while the mouse is over the window (selling by right-click
-- at a vendor never moves items under the cursor), an item is held, or lock mode is on.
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

-- After the player drops an item (split stack placed, item moved), they moved it on purpose: for
-- a moment the window re-sorts even with the mouse over it, so the stack joins its category at
-- once.
local DROP_WINDOW = 1
function UI:ItemDropped()
  self.dropUntil = Now() + DROP_WINDOW
  self:RequestUpdate(true)
end

function UI:Frozen()
  if self.lockMode then return true end
  if GetCursorInfo and GetCursorInfo() then return true end
  if self:Sorting() then return false end
  local dropped = self.dropUntil ~= nil and Now() < self.dropUntil
  if self.frame:IsMouseOver() and not dropped then return true end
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
  self:UpdateFooter() -- the bottom bar says lock mode is on
  if on then self:SetBorderColor(LOCK_RED[1], LOCK_RED[2], LOCK_RED[3]) else self:SetBorderColor() end
  if not on and self.pendingRebuild and f:IsShown() then
    -- leaving lock mode is the player's own click: sort the newly locked items in at once
    self:Rebuild()
  else
    self:UpdateButtons()
  end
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
-- While searching: one "Results (n)" category with only the matching items, in the usual
-- category and item order; no other category, no empty slot. Otherwise the categories.
function UI:Tab()
  local tab = ns.char and ns.char.tab
  for _, t in ipairs(Categories.TABS) do
    if t == tab then return tab end
  end
  return "bags"
end

-- The tab left open is the one found when the bags reopen (per character).
function UI:SetTab(tab)
  ns.char.tab = tab
  self.scroll:SetVerticalScroll(0)
  self:Relayout()
end

local TAB_TITLES = { bags = "Bags", quests = "Quests", materials = "Materials" }

-- The frame template draws its border and title bar (NineSlice, title container, portrait) in
-- child frames above the window's own level: the tabs must be above them to be seen.
function UI:RaiseTabs()
  local f = self.frame
  local top = f:GetFrameLevel()
  for _, key in ipairs({ "NineSlice", "TitleContainer", "PortraitContainer", "TopTileStreaks", "Inset" }) do
    local part = f[key]
    if type(part) == "table" and type(part.GetFrameLevel) == "function" then
      top = math.max(top, part:GetFrameLevel() or 0)
    end
  end
  self.tabLevel = top + 5
  for _, b in ipairs(f.tabs or {}) do
    b:SetFrameLevel(self.tabLevel)
  end
end

function UI:UpdateTabs()
  local f = self.frame
  if not f.tabs then return end
  self:RaiseTabs() -- again at each layout: the template may move its parts when shown
  local current = self:Tab()
  for i, tab in ipairs(Categories.TABS) do
    local b = f.tabs[i]
    local n = self.cats and Categories.TabCount(self.cats, tab) or 0
    b:SetText(string.format("%s (%d)", L[TAB_TITLES[tab]], n))
    local w = b.GetTextWidth and b:GetTextWidth() or 0
    b:SetWidth(math.max(w or 0, 50) + 16)
    local selected = tab == current
    b.selected = selected or nil
    b.bg:SetShown(selected)
    b.line:SetShown(selected)
    local fs = b.GetFontString and b:GetFontString()
    if fs and fs.SetTextColor then
      if selected then fs:SetTextColor(1, 0.82, 0) else fs:SetTextColor(0.65, 0.65, 0.65) end
    end
  end
end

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

-- +/- button: collapses every category when at least one is open, else expands them all.
-- Not while searching (the results cannot be collapsed).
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

function UI:UpdateFoldButton()
  local fold = self.frame and self.frame.fold
  if not fold then return end
  fold:SetNormalTexture(self:AnyExpanded() and "Interface\\Buttons\\UI-MinusButton-Up"
    or "Interface\\Buttons\\UI-PlusButton-Up")
  if fold.SetEnabled then fold:SetEnabled(self:SearchText() == "") end
end

function UI:Relayout()
  if not self.cats or not self.frame then return end
  local f = self.frame
  local width = f:GetWidth() - 2 * PAD
  local view = f:GetHeight() - TITLE_H - FOOTER_H
  local cats, collapsed = self:ShownCategories()
  local lay = Layout.Fit(cats, collapsed, width, view, ns.db.settings.slotSize, SCROLLBAR_W)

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
  self:UpdateFoldButton()
  self:UpdateTabs()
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
  if self.lockMode then
    f.free:SetText("|cffff3333" .. L["Lock mode: click items to lock or unlock them."] .. "|r")
  elseif ns.HoldingItem() then
    f.free:SetText("|cff33ff99" .. L["Click to put it in a free slot"] .. "|r")
  else
    f.free:SetText(L["Free: %d/%d"]:format(free, total))
  end
  f.money:SetText(Money(GetMoney and GetMoney() or 0))
end
