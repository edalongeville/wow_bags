-- The item buttons: one per real bag slot (bag, slot), made from the game's own bag item button
-- so clicking, dragging, tooltips, selling and linking behave as in the default bags, plus our
-- lock badge, lock-mode outline and click shield. Placed by View.lua.
local _, ns = ...
local UI, K, TEX = ns.UI, ns.K, ns.TEX

local buttons, holders = {}, {}
local buttonCount = 0

-- The game's button finds its bag from its parent's ID: each bag has a holder frame with that ID.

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
  -- Never set b.bagID: the game's button returns it from GetBagID(), and a value written by an
  -- addon taints the protected C_Container.UseContainerItem call of a right-click (the click
  -- is then refused). Without it, the button takes its bag from the holder's ID. Ours: fbBag.
  b.fbBag = bag
  b:SetSize(K.BASE, K.BASE)

  -- lock badge, top right corner
  b.lockBadge = b:CreateTexture(nil, "OVERLAY", nil, 7)
  b.lockBadge:SetTexture(TEX.LOCK_ON)
  b.lockBadge:SetSize(K.LOCK_BADGE, K.LOCK_BADGE)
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
    t:SetColorTexture(K.LOCK_RED[1], K.LOCK_RED[2], K.LOCK_RED[3], 1)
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
  shield:SetHighlightTexture(TEX.HIGHLIGHT, "ADD")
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
  b:Hide() -- placed and shown by the layout
  return b
end

-- The button of a bag slot, made on first use.
function UI.Button(bag, slot)
  local key = bag * 1000 + slot
  local b = buttons[key]
  if not b then
    b = NewButton(bag, slot)
    buttons[key] = b
  end
  return b
end

-- Makes every slot's button now, before any combat. A button made during combat is not
-- initialised properly by the game: its right-click then fails with "action blocked"
-- (UseContainerItem). Run at login, at each bag change and when a combat ends; nothing is done in
-- combat, where the bags cannot change size anyway. A slot first shown in combat (a login during
-- a fight) still gets its button made then, since showing the item matters more.
function UI.PreloadButtons()
  if ns.InCombat() then return end
  local function load(bag, size)
    for slot = 1, size do UI.Button(bag, slot) end
  end
  for _, bag in ipairs(ns.BAGS) do load(bag, ns.NumSlots(bag)) end
  load(ns.KEYRING, ns.KeyringSize())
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

-- Shows what the slot holds now: icon, count, quality, quest mark, cooldown, lock badge and
-- outline, lock-mode dimming, search marks.
function UI.UpdateButton(b)
  local bag, slot = b.fbBag, b:GetID()
  local info = ns.ContainerItemInfo(bag, slot)
  b.hasItem = info and 1 or nil
  b.readable = info and info.isReadable
  local locked = info and ns.IsLocked(ns.ItemID(info))
  if b.lockBadge then b.lockBadge:SetShown(locked and true or false) end
  if b.shield then
    b.shield:SetShown(info ~= nil and (UI.lockMode or (locked and ns.ProtectedWindowOpen())) and true or false)
  end
  ns.Try(SetItemButtonTexture, b, info and info.iconFileID or TEX.EMPTY_SLOT)
  ns.Try(SetItemButtonCount, b, info and info.stackCount or 0)
  -- in lock mode, locked items get a red outline and the others are greyed out
  local dim = UI.lockMode and info ~= nil and not locked
  ns.Try(SetItemButtonDesaturated, b, (info and info.isLocked) or dim)
  local icon = Part(b, "icon", "IconTexture")
  if icon and icon.SetVertexColor then
    if dim then icon:SetVertexColor(K.DIM, K.DIM, K.DIM) else icon:SetVertexColor(1, 1, 1) end
  end
  b.dimmed = dim or nil

  -- search marks (the items that do not match are not shown while searching, see View.lua)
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
      quest:SetTexture(TEXTURE_ITEM_QUEST_BANG or TEX.QUEST_BANG)
      quest:Show()
    elseif isQuest or questID then
      quest:SetTexture(TEXTURE_ITEM_QUEST_BORDER or TEX.QUEST_BORDER)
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

-- Every button made so far (shown or not).
function UI.Buttons()
  return buttons
end
