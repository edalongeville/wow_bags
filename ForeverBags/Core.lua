-- Saved settings, reading the bags through the game API, events, slash command, and the link
-- with the game's own bag windows (which stay hidden: ours is shown in their place).
local ADDON, ns = ...
local L = ns.L

local DEFAULTS = {
  slotSize = 37,   -- preferred slot size (the real size is stretched to fill the width)
  width = 400,
  height = 480,
  point = false,   -- { point, relativePoint, x, y } once the window was moved
  debug = false,
}
ns.MIN_SLOT, ns.MAX_SLOT = 24, 64

local Core = CreateFrame("Frame")
ns.Core = Core

function ns.Print(...)
  print("|cff33ff99ForeverBags|r:", ...)
end

function ns.Debug(...)
  if ns.db and ns.db.settings.debug then ns.Print("|cff888888[debug]|r", ...) end
end

-- Calls fn when it exists, never raises: Forever blocks some APIs, and a missing or failing one
-- must only leave a value out.
local function after(ok, ...)
  if ok then return ... end
  ns.Debug("API error:", tostring((...)))
end
local function Try(fn, ...)
  if type(fn) ~= "function" then return nil end
  return after(pcall(fn, ...))
end
ns.Try = Try

local function Container(name)
  return (C_Container and C_Container[name]) or _G[name]
end
ns.Container = Container

local function ItemAPI(name)
  return (C_Item and C_Item[name]) or _G[name]
end

-- { iconFileID, stackCount, isLocked, quality, isReadable, hyperlink, itemID, isBound } or nil.
function ns.ContainerItemInfo(bag, slot)
  if C_Container and C_Container.GetContainerItemInfo then
    return Try(C_Container.GetContainerItemInfo, bag, slot)
  end
  local tex, count, locked, quality, readable, _, link, _, _, itemID = Try(_G.GetContainerItemInfo, bag, slot)
  if not tex then return nil end
  return {
    iconFileID = tex, stackCount = count, isLocked = locked, quality = quality,
    isReadable = readable, hyperlink = link, itemID = itemID,
  }
end

-- isQuestItem, questID, isActive (table form in recent clients, three values in older ones).
function ns.QuestInfo(bag, slot)
  local a, b, c = Try(Container("GetContainerItemQuestInfo"), bag, slot)
  if type(a) == "table" then return a.isQuestItem, a.questID, a.isActive end
  return a, b, c
end

local function IsBound(bag, slot, info)
  if info.isBound ~= nil then return info.isBound end
  local loc = ItemLocation and Try(ItemLocation.CreateFromBagAndSlot, ItemLocation, bag, slot)
  return loc and Try(C_Item and C_Item.IsBound, loc) or false
end

------------------------------------------------------------------------------------------------
-- Locked items (per character, by item ID: every copy of a locked item is locked)

function ns.ItemID(info)
  if not info then return nil end
  return info.itemID or (info.hyperlink and tonumber(info.hyperlink:match("item:(%d+)")))
end

function ns.IsLocked(itemID)
  return itemID ~= nil and ns.locked ~= nil and ns.locked[itemID] == true
end

function ns.ToggleLock(itemID)
  if not itemID then return end
  ns.locked[itemID] = (not ns.locked[itemID]) or nil
  if ns.UpdateJunkGuard then ns.UpdateJunkGuard() end
end

-- Windows in which a locked item must not be dropped or used: vendor, trade, mail, auctions.
ns.PROTECTED_FRAMES = { "MerchantFrame", "TradeFrame", "MailFrame", "AuctionFrame", "AuctionHouseFrame" }
function ns.ProtectedWindowOpen()
  for _, name in ipairs(ns.PROTECTED_FRAMES) do
    local w = _G[name]
    if type(w) == "table" and w.IsShown and w:IsShown() then return true end
  end
  return false
end

function ns.WarnLocked(link)
  local msg = L["%s is locked: unlock it to sell or trade it."]:format(link or "?")
  if UIErrorsFrame and UIErrorsFrame.AddMessage then
    UIErrorsFrame:AddMessage(msg, 1, 0.1, 0.1)
  else
    ns.Print(msg)
  end
end

-- A locked item held on the cursor while such a window is open goes back to its slot.
function ns.DropLockedCursor()
  if not (GetCursorInfo and ns.ProtectedWindowOpen()) then return end
  local kind, itemID, link = GetCursorInfo()
  if kind == "item" and ns.IsLocked(itemID) then
    ns.Try(ClearCursor)
    ns.WarnLocked(link)
  end
end

------------------------------------------------------------------------------------------------
-- The game's "sell all junk" button (vendor window) sells every grey item from the server, so
-- it would sell a locked grey item too. While the bags hold one, a cover of ours sits over the
-- button: it catches the click and says why. The game's button itself is never changed.

ns.LOCK_TEXTURE = "Interface\\Buttons\\LockButton-Locked-Up"

local function Quality(info)
  if info.quality ~= nil and info.quality >= 0 then return info.quality end
  return (select(3, Try(ItemAPI("GetItemInfo"), info.hyperlink or info.itemID)))
end

-- The link of a locked grey item in the bags, or nil.
function ns.LockedJunk()
  for _, bag in ipairs(ns.BAGS) do
    for slot = 1, (Try(Container("GetContainerNumSlots"), bag) or 0) do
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
  badge:SetTexture(ns.LOCK_TEXTURE)
  badge:SetSize(26, 26)
  badge:SetPoint("TOPRIGHT", 7, 7)
  c:SetScript("OnClick", function(self)
    local msg = L["SELL_JUNK_BLOCKED"]:format(self.link or "?")
    if UIErrorsFrame and UIErrorsFrame.AddMessage then UIErrorsFrame:AddMessage(msg, 1, 0.1, 0.1) else ns.Print(msg) end
  end)
  c:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(L["Sell all junk is blocked"], 1, 0.1, 0.1)
    GameTooltip:AddLine(L["SELL_JUNK_BLOCKED"]:format(self.link or "?"), 1, 1, 1, true)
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

local function BuildItem(bag, slot, info)
  local link = info.hyperlink
  local id = info.itemID or (link and tonumber(link:match("item:(%d+)")))
  local _, _, _, equipLoc, _, classID, subclassID = Try(ItemAPI("GetItemInfoInstant"), id or link)
  local name, _, quality, ilvl, _, _, _, _, _, _, sellPrice = Try(ItemAPI("GetItemInfo"), link or id)
  local isQuest, questID, questActive = ns.QuestInfo(bag, slot)
  local q = info.quality
  if q == nil or q < 0 then q = quality end
  local item = {
    itemID = id, link = link, count = info.stackCount or 1, quality = q,
    classID = classID, subclassID = subclassID, equipLoc = equipLoc,
    name = name, ilvl = ilvl, sellPrice = sellPrice or 0,
    isBound = IsBound(bag, slot, info) and true or false,
    isQuest = (isQuest or questID) and true or false,
    -- starts a quest the character has not accepted yet (the "!" on the icon)
    startsQuest = (questID ~= nil and questID ~= 0 and not questActive) and true or false,
    locked = ns.IsLocked(id),
    -- has a "Use:" effect (the game gives the item a spell)
    usable = Try(ItemAPI("GetItemSpell"), link or id) ~= nil,
  }
  return item, name == nil
end

-- The bags this addon shows: the backpack (0), bags 1-4 and, on retail-style clients, the
-- reagent bag (Enum.BagIndex.ReagentBag, 5; "Sac de composants"). Bank bags are not ours.
ns.BAGS, ns.IS_BAG = {}, {}
ns.REAGENT_BAG = nil
local function AddBag(id)
  if id and not ns.IS_BAG[id] then
    ns.BAGS[#ns.BAGS + 1] = id
    ns.IS_BAG[id] = true
  end
end
for bag = 0, (NUM_BAG_SLOTS or 4) do AddBag(bag) end
do
  local index = type(Enum) == "table" and type(Enum.BagIndex) == "table" and Enum.BagIndex.ReagentBag
  if not index and (tonumber(NUM_REAGENTBAG_SLOTS) or 0) > 0 then
    index = (NUM_BAG_SLOTS or 4) + 1
  end
  if index then
    ns.REAGENT_BAG = index
    AddBag(index)
  end
end

-- Reads the backpack and the four bags. Returns bags, slots (see Categories.Build) and
-- whether some item was not in the client's cache yet (GET_ITEM_INFO_RECEIVED will follow).
function ns.Collect()
  local bags, slots, pending = {}, {}, false
  for _, bag in ipairs(ns.BAGS) do
    local size = Try(Container("GetContainerNumSlots"), bag) or 0
    if size > 0 then
      local family = 0
      if bag > 0 then family = select(2, Try(Container("GetContainerNumFreeSlots"), bag)) or 0 end
      -- the reagent bag only takes reagents: always its own category, whatever family it reports
      if bag == ns.REAGENT_BAG and family == 0 then family = -1 end
      local name = bag > 0 and Try(Container("GetBagName"), bag) or nil
      bags[#bags + 1] = { bag = bag, size = size, family = family, name = name }
      for slot = 1, size do
        local info = ns.ContainerItemInfo(bag, slot)
        local item
        if info and (info.itemID or info.hyperlink) then
          local missing
          item, missing = BuildItem(bag, slot, info)
          pending = pending or missing
        end
        slots[#slots + 1] = { bag = bag, slot = slot, item = item }
      end
    end
  end
  return bags, slots, pending
end

------------------------------------------------------------------------------------------------
-- The game's bag windows (ContainerFrame1..N). They keep working as usual (B key, bag buttons,
-- opening at a vendor, the mailbox, the bank…), but those showing the backpack or bags 1-4 are
-- made invisible and moved off screen. Our window is open exactly while one of them is open, so
-- every way the game opens and closes bags drives ours. Bank bags and the keyring are left alone.

-- The retail-style client can show every bag in one combined window instead of one window per
-- bag: that window is always ours to replace, whatever its ID.
local function Combined(cf)
  return cf == _G.ContainerFrameCombinedBags
    or (type(cf.IsCombinedBagContainer) == "function" and ns.Try(cf.IsCombinedBagContainer, cf))
end

local function Managed(cf)
  if Combined(cf) then return true end
  local id = cf:GetID()
  return id and ns.IS_BAG[id] or false
end

-- Every bag window the client has: ContainerFrame1..N, the frames listed by the container
-- manager (retail-style clients) and the combined bags window. Each frame once.
local function ContainerFrames()
  local list, seen = {}, {}
  local function add(cf)
    if type(cf) == "table" and cf.IsShown and not seen[cf] then
      seen[cf] = true
      list[#list + 1] = cf
    end
  end
  for i = 1, (NUM_CONTAINER_FRAMES or 13) do add(_G["ContainerFrame" .. i]) end
  local container = _G.ContainerFrameContainer
  if type(container) == "table" and type(container.ContainerFrames) == "table" then
    for _, cf in ipairs(container.ContainerFrames) do add(cf) end
  end
  add(_G.ContainerFrameCombinedBags)
  return list
end
ns.ContainerFrames = ContainerFrames
ns.ManagedFrame = Managed

function ns.AnyBagOpen()
  for _, cf in ipairs(ContainerFrames()) do
    if cf:IsShown() and Managed(cf) then return true end
  end
  return false
end

local function Conceal(cf)
  cf:SetAlpha(0)
  if cf.SetClampedToScreen then cf:SetClampedToScreen(false) end
  cf:ClearAllPoints()
  cf:SetPoint("TOPRIGHT", UIParent, "TOPLEFT", -5000, 5000)
end

local function ConcealOpen()
  for _, cf in ipairs(ContainerFrames()) do
    if cf:IsShown() then
      if Managed(cf) then Conceal(cf) else cf:SetAlpha(1) end
    end
  end
end

local syncQueued = false
local function Sync()
  syncQueued = false
  ConcealOpen()
  local f = ns.UI.frame
  local open = ns.AnyBagOpen()
  if open and not f:IsShown() then
    f:Show()
  elseif not open and f:IsShown() then
    f:Hide()
  end
end
function ns.QueueSync()
  if syncQueued then return end
  syncQueued = true
  -- next frame: a toggle hides and shows several frames in a row, act on where it ends
  if C_Timer and C_Timer.After then C_Timer.After(0, Sync) else Sync() end
end

local hooked = {}
local function HookContainerFrames()
  for _, cf in ipairs(ContainerFrames()) do
    if not hooked[cf] then
      hooked[cf] = true
      cf:HookScript("OnShow", function(self)
        if Managed(self) then Conceal(self) else self:SetAlpha(1) end
        ns.QueueSync()
      end)
      cf:HookScript("OnHide", function(self)
        self:SetAlpha(1)
        ns.QueueSync()
      end)
    end
  end
end
ns.HookContainerFrames = HookContainerFrames

local function HookGlobals()
  if type(UpdateContainerFrameAnchors) == "function" then
    hooksecurefunc("UpdateContainerFrameAnchors", ConcealOpen)
  end
  -- Every way the game opens or closes bags: hook frames created late, then follow them.
  for _, name in ipairs({ "ToggleAllBags", "OpenAllBags", "CloseAllBags", "ToggleBackpack", "OpenBackpack",
    "CloseBackpack", "ToggleBag", "OpenBag", "CloseBag" }) do
    if type(_G[name]) == "function" then
      hooksecurefunc(name, function()
        HookContainerFrames()
        ns.QueueSync()
      end)
    end
  end
end

-- Opens or closes the bags the way the game does, so its windows and ours stay in step.
function ns.Toggle()
  if type(ToggleAllBags) == "function" then
    ToggleAllBags()
  else
    local f = ns.UI.frame
    f:SetShown(not f:IsShown())
  end
end

------------------------------------------------------------------------------------------------
-- Events

local function InitDB()
  ForeverBagsDB = type(ForeverBagsDB) == "table" and ForeverBagsDB or {}
  local db = ForeverBagsDB
  db.settings = type(db.settings) == "table" and db.settings or {}
  for k, v in pairs(DEFAULTS) do
    if db.settings[k] == nil then db.settings[k] = v end
  end
  ns.db = db
  -- collapsed categories are per character (SavedVariablesPerCharacter)
  ForeverBagsCharDB = type(ForeverBagsCharDB) == "table" and ForeverBagsCharDB or {}
  local char = ForeverBagsCharDB
  char.collapsed = type(char.collapsed) == "table" and char.collapsed or {}
  ns.collapsed = char.collapsed
  ns.char = char
  char.locked = type(char.locked) == "table" and char.locked or {}
  ns.locked = char.locked
end

local handlers = {}

function handlers.ADDON_LOADED(name)
  if name ~= ADDON then return end
  Core:UnregisterEvent("ADDON_LOADED")
  InitDB()
  ns.UI:Create()
end

local function HookPickup()
  -- any pickup (ours, the game's, another addon's) of a locked item while a vendor, trade,
  -- mail or auction window is open is undone at once
  if C_Container and type(C_Container.PickupContainerItem) == "function" then
    hooksecurefunc(C_Container, "PickupContainerItem", ns.DropLockedCursor)
  elseif type(_G.PickupContainerItem) == "function" then
    hooksecurefunc("PickupContainerItem", ns.DropLockedCursor)
  end
end

function handlers.PLAYER_LOGIN()
  HookContainerFrames()
  HookGlobals()
  HookPickup()
  -- the vendor window refreshes its buttons on every page and tab change
  for _, name in ipairs({ "MerchantFrame_Update", "MerchantFrame_UpdateJunkButton" }) do
    if type(_G[name]) == "function" then hooksecurefunc(name, function() ns.UpdateJunkGuard() end) end
  end
  ns.QueueSync()
end

local function BagsChanged()
  ns.UI:RequestUpdate(true)
  if MerchantFrame and MerchantFrame.IsShown and MerchantFrame:IsShown() then ns.UpdateJunkGuard() end
end
local function Visuals() ns.UI:RequestUpdate(false) end
handlers.BAG_UPDATE = BagsChanged
handlers.BAG_UPDATE_DELAYED = BagsChanged
handlers.QUEST_ACCEPTED = BagsChanged
handlers.QUEST_REMOVED = BagsChanged
handlers.ITEM_LOCK_CHANGED = Visuals
handlers.BAG_UPDATE_COOLDOWN = Visuals
function handlers.INVENTORY_SEARCH_UPDATE() ns.UI:SearchUpdated() end

function handlers.GET_ITEM_INFO_RECEIVED()
  if ns.UI.pendingInfo then BagsChanged() end
end

-- a vendor, trade, mail or auction window opened or closed: guard the locked items
local function ProtectedChanged()
  ns.DropLockedCursor()
  ns.UpdateJunkGuard()
  ns.UI:RequestUpdate(false)
end
for _, e in ipairs({ "MERCHANT_SHOW", "MERCHANT_CLOSED", "TRADE_SHOW", "TRADE_CLOSED", "MAIL_SHOW", "MAIL_CLOSED",
  "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED" }) do
  handlers[e] = ProtectedChanged
end

-- An item leaving the cursor (a split stack or a moved item dropped in the bags) re-sorts the
-- window at once (UI:ItemDropped). CURSOR_CHANGED on retail-style clients, CURSOR_UPDATE on older.
local heldItem = false
local function CursorChanged()
  local kind = GetCursorInfo and GetCursorInfo()
  local holding = kind == "item"
  if heldItem and not holding then ns.UI:ItemDropped() end
  if holding ~= heldItem then
    heldItem = holding
    ns.UI:UpdateFooter() -- the drop hint
  end
end
handlers.CURSOR_CHANGED = CursorChanged
handlers.CURSOR_UPDATE = CursorChanged

function handlers.PLAYER_MONEY()
  ns.UI:UpdateFooter()
end

Core:SetScript("OnEvent", function(_, event, ...)
  local h = handlers[event]
  if h then h(...) end
end)
for event in pairs(handlers) do
  -- an event this client does not know must not stop the others
  pcall(Core.RegisterEvent, Core, event)
end

-- /fbags status: what the addon sees, to diagnose in game.
function ns.Status()
  local version = ns.Try(C_AddOns and C_AddOns.GetAddOnMetadata or _G.GetAddOnMetadata, ADDON, "Version")
  ns.Print("version " .. tostring(version) .. ", window " .. (ns.UI.frame:IsShown() and "shown" or "hidden"))
  local frames = ContainerFrames()
  ns.Print(#frames .. " bag windows found")
  for _, cf in ipairs(frames) do
    ns.Print(string.format("  %s id=%s shown=%s managed=%s hooked=%s", tostring(cf:GetName()),
      tostring(cf:GetID()), tostring(cf:IsShown()), tostring(Managed(cf) and true or false),
      tostring(hooked[cf] or false)))
  end
  local bags = 0
  local list = {}
  for _, bag in ipairs(ns.BAGS) do
    local n = Try(Container("GetContainerNumSlots"), bag) or 0
    bags = bags + n
    list[#list + 1] = bag .. ":" .. n
  end
  ns.Print(bags .. " slots in bags " .. table.concat(list, " "))
  ns.Print("sort: " .. (ns.CanSort() and "game's C_Container.SortBags" or "not available (no button)"))
  ns.Print("new-item glows shown: " .. ns.UI:GlowCount())
  ns.Print("sell-all-junk button " .. (ns.JunkButton() and "found" or "not found")
    .. ", cover " .. (ns.JunkGuardShown() and "shown" or "hidden")
    .. ", locked grey item: " .. tostring(ns.LockedJunk() or "none"))
end

------------------------------------------------------------------------------------------------
-- Drop anywhere: with an item on the cursor, a click on a category title or an empty part of the
-- window puts it in the first free slot: normal bags first (backpack, then bags 1-4), then the
-- special bags (the game refuses an item that does not fit there).

function ns.FirstFreeSlot()
  local special = {}
  for _, bag in ipairs(ns.BAGS) do
    local size = Try(Container("GetContainerNumSlots"), bag) or 0
    local family = 0
    if bag > 0 then family = select(2, Try(Container("GetContainerNumFreeSlots"), bag)) or 0 end
    local isSpecial = family ~= 0 or bag == ns.REAGENT_BAG
    for slot = 1, size do
      if not ns.ContainerItemInfo(bag, slot) then
        if not isSpecial then return bag, slot end
        special[#special + 1] = { bag, slot }
      end
    end
  end
  if special[1] then return special[1][1], special[1][2] end
end

function ns.HoldingItem()
  return GetCursorInfo ~= nil and GetCursorInfo() == "item"
end

-- true when an item was on the cursor (placed, or no room: the game's error is shown)
function ns.PlaceCursorItem()
  if not ns.HoldingItem() then return false end
  local bag, slot = ns.FirstFreeSlot()
  if not bag then
    local msg = L["No free slot."]
    if UIErrorsFrame and UIErrorsFrame.AddMessage then UIErrorsFrame:AddMessage(msg, 1, 0.1, 0.1) else ns.Print(msg) end
    return true
  end
  Try(Container("PickupContainerItem"), bag, slot)
  return true
end

------------------------------------------------------------------------------------------------
-- Sort button: the game's own bag sort (C_Container.SortBags, what the default bags' cleanup
-- button calls: merges stacks, fills special bags, tidies). Only on a click: nothing is ever
-- sorted or merged otherwise. No button when the client has no such function.

function ns.CanSort()
  return C_Container ~= nil and type(C_Container.SortBags) == "function"
end

function ns.SortBags()
  if not ns.CanSort() then return end
  ns.UI:StartSorting()
  ns.Try(C_Container.SortBags)
end

-- /fbags dump: the default bag window's parts (keys, types, atlas or texture), to match its look.
function ns.Dump()
  local src = _G.ContainerFrameCombinedBags or _G.ContainerFrame1
  if not src then ns.Print("no default bag window") return end
  ns.Print("default bag window: " .. tostring(src:GetName()))
  local lines = 0
  for key, v in pairs(src) do
    if type(v) == "table" and type(v.GetObjectType) == "function" and lines < 40 then
      local kind = ns.Try(v.GetObjectType, v) or "?"
      local extra = ""
      if kind == "Texture" then
        extra = " atlas=" .. tostring(ns.Try(v.GetAtlas, v)) .. " tex=" .. tostring(ns.Try(v.GetTexture, v))
      elseif v.layoutType then
        extra = " layout=" .. tostring(v.layoutType)
      end
      ns.Print("  " .. tostring(key) .. " " .. kind .. extra)
      lines = lines + 1
    end
  end
  for i, b in ipairs(ns.UI.frame.tabs or {}) do
    ns.Print(string.format("  tab %d: %s shown=%s level=%s width=%s", i, tostring(b:GetText()),
      tostring(b:IsShown()), tostring(b:GetFrameLevel()), tostring(b:GetWidth())))
  end
  local levels = {}
  for _, key in ipairs({ "NineSlice", "TitleContainer", "PortraitContainer" }) do
    local part = ns.UI.frame[key]
    if type(part) == "table" and part.GetFrameLevel then levels[#levels + 1] = key .. "=" .. part:GetFrameLevel() end
  end
  ns.Print("  window level=" .. ns.UI.frame:GetFrameLevel() .. " " .. table.concat(levels, " "))
  local look = ns.UI.look or {}
  ns.Print("ours: template=" .. tostring(look.template) .. " layout=" .. tostring(look.layout)
    .. " background=" .. tostring(look.background) .. " search=" .. tostring(look.search))
end

------------------------------------------------------------------------------------------------
-- /fbags

SLASH_FOREVERBAGS1 = "/fbags"
SlashCmdList.FOREVERBAGS = function(msg)
  local cmd, arg = (msg or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
  if cmd == "" then
    ns.Toggle()
  elseif cmd == "size" then
    local n = tonumber(arg)
    if not n or n < ns.MIN_SLOT or n > ns.MAX_SLOT then
      ns.Print(L["Slot size must be between %d and %d."]:format(ns.MIN_SLOT, ns.MAX_SLOT))
      return
    end
    ns.db.settings.slotSize = math.floor(n)
    ns.Print(L["Slot size set to %d."]:format(ns.db.settings.slotSize))
    ns.UI:Relayout()
  elseif cmd == "reset" then
    ns.db.settings.point = false
    ns.db.settings.width, ns.db.settings.height = DEFAULTS.width, DEFAULTS.height
    ns.UI:RestoreGeometry()
    ns.Print(L["Window position and size reset."])
  elseif cmd == "sort" then
    ns.SortBags()
  elseif cmd == "dump" then
    ns.Dump()
  elseif cmd == "status" then
    ns.Status()
  elseif cmd == "debug" then
    ns.db.settings.debug = not ns.db.settings.debug
    ns.Print(L["Debug %s."]:format(ns.db.settings.debug and L["on"] or L["off"]))
  else
    ns.Print(L["HELP"])
  end
end
