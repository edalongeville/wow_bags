-- Locked items (per character, by item ID: every copy of a locked item is locked) and their
-- protection: in a vendor, trade, mail or auction window, a locked item cannot be clicked in our
-- window, a locked item picked up by any path is put back, and the game's "sell all junk"
-- button is covered while a locked grey item is carried. The window's lock mode is in View.lua.
local _, ns = ...
local L, Try = ns.L, ns.Try

function ns.IsLocked(itemID)
  return itemID ~= nil and ns.locked ~= nil and ns.locked[itemID] == true
end

function ns.ToggleLock(itemID)
  if not itemID then return end
  ns.locked[itemID] = (not ns.locked[itemID]) or nil
  ns.UpdateJunkGuard()
end

ns.PROTECTED_FRAMES = { "MerchantFrame", "TradeFrame", "MailFrame", "AuctionFrame", "AuctionHouseFrame" }
function ns.ProtectedWindowOpen()
  for _, name in ipairs(ns.PROTECTED_FRAMES) do
    local w = _G[name]
    if type(w) == "table" and w.IsShown and w:IsShown() then return true end
  end
  return false
end

function ns.WarnLocked(link)
  ns.ShowError(L["%s is locked: unlock it to sell or trade it."]:format(link or "?"))
end

-- A locked item held on the cursor while such a window is open goes back to its slot.
function ns.DropLockedCursor()
  if not (GetCursorInfo and ns.ProtectedWindowOpen()) then return end
  local kind, itemID, link = GetCursorInfo()
  if kind == "item" and ns.IsLocked(itemID) then
    Try(ClearCursor)
    ns.WarnLocked(link)
  end
end

-- Any pickup (ours, the game's, another addon's) of a locked item in such a window is undone.
function ns.HookPickup()
  if C_Container and type(C_Container.PickupContainerItem) == "function" then
    hooksecurefunc(C_Container, "PickupContainerItem", ns.DropLockedCursor)
  elseif type(_G.PickupContainerItem) == "function" then
    hooksecurefunc("PickupContainerItem", ns.DropLockedCursor)
  end
end

------------------------------------------------------------------------------------------------
-- The game's "sell all junk" button (vendor window) sells every grey item from the server, so it
-- would sell a locked grey item too. While the bags hold one, a cover of ours sits over the
-- button: it catches the click and says why. The game's button itself is never changed.

local function Quality(info)
  if info.quality ~= nil and info.quality >= 0 then return info.quality end
  return (select(3, Try(ns.ItemAPI("GetItemInfo"), info.hyperlink or info.itemID)))
end

-- The link of a locked grey item in the bags, or nil.
function ns.LockedJunk()
  for _, bag in ipairs(ns.BAGS) do
    for slot = 1, ns.NumSlots(bag) do
      local info = ns.ContainerItemInfo(bag, slot)
      if info and ns.IsLocked(ns.ItemID(info)) and Quality(info) == 0 then
        return info.hyperlink or "?"
      end
    end
  end
end

function ns.JunkButton()
  local b = _G.MerchantSellAllJunkButton
  return type(b) == "table" and b.IsShown and b or nil
end

local junkCover
local function JunkCover(button)
  if junkCover then return junkCover end
  local c = CreateFrame("Button", nil, button)
  c:SetAllPoints(button)
  c:SetFrameLevel(button:GetFrameLevel() + 10)
  c:RegisterForClicks("AnyUp")
  local shade = c:CreateTexture(nil, "OVERLAY")
  shade:SetAllPoints()
  shade:SetColorTexture(0, 0, 0, 0.6)
  local badge = c:CreateTexture(nil, "OVERLAY", nil, 7)
  badge:SetTexture(ns.TEX.LOCK_ON)
  badge:SetSize(ns.K.LOCK_BADGE, ns.K.LOCK_BADGE)
  badge:SetPoint("TOPRIGHT", 7, 7)
  local function Message() return L["SELL_JUNK_BLOCKED"]:format(c.link or "?") end
  c:SetScript("OnClick", function() ns.ShowError(Message()) end)
  c:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(L["Sell all junk is blocked"], 1, 0.1, 0.1)
    GameTooltip:AddLine(Message(), 1, 1, 1, true)
    GameTooltip:Show()
  end)
  c:SetScript("OnLeave", function() GameTooltip:Hide() end)
  c:Hide()
  junkCover = c
  return c
end

function ns.UpdateJunkGuard()
  local button = ns.JunkButton()
  if not button then return end
  local link = ns.LockedJunk()
  local c = JunkCover(button)
  c.link = link
  c:SetShown(link ~= nil)
end

function ns.JunkGuardShown()
  return junkCover ~= nil and junkCover:IsShown() or false
end

-- The vendor window refreshes its buttons on every page and tab change.
function ns.HookMerchant()
  for _, name in ipairs({ "MerchantFrame_Update", "MerchantFrame_UpdateJunkButton" }) do
    if type(_G[name]) == "function" then hooksecurefunc(name, function() ns.UpdateJunkGuard() end) end
  end
end
