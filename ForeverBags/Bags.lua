-- Reading the bags through the game API: which bags are ours, what each slot holds, free slots.
local _, ns = ...
local Try, Container, ItemAPI = ns.Try, ns.Container, ns.ItemAPI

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

-- The keyring (bag -2) is not one of ns.BAGS: the game's sorting, the free-slot count and "drop
-- anywhere" never use it. It has its own tab, shown when the client has a keyring.
ns.KEYRING = (type(Enum) == "table" and type(Enum.BagIndex) == "table" and Enum.BagIndex.Keyring)
  or _G.KEYRING_CONTAINER or -2

function ns.NumSlots(bag)
  return Try(Container("GetContainerNumSlots"), bag) or 0
end

-- Number of keyring slots, 0 when the client has none or does not show it.
function ns.KeyringSize()
  local show = C_ActionBar and C_ActionBar.ShouldShowKeyring
  if show and not Try(show) then return 0 end
  local size = ns.NumSlots(ns.KEYRING)
  if size == 0 and _G.GetKeyRingSize then size = Try(_G.GetKeyRingSize) or 0 end
  return size
end

function ns.NumFreeSlots(bag)
  return Try(Container("GetContainerNumFreeSlots"), bag) or 0
end

-- The bag's item family: 0 for a normal bag. A special bag (herb bag, quiver…) has another one;
-- the reagent bag only takes reagents, so it is special whatever family it reports (-1).
function ns.BagFamily(bag)
  if bag == 0 then return 0 end
  local family = select(2, Try(Container("GetContainerNumFreeSlots"), bag)) or 0
  if bag == ns.REAGENT_BAG and family == 0 then family = -1 end
  return family
end

-- { iconFileID, stackCount, isLocked, quality, isReadable, hyperlink, itemID, isBound,
--   isFiltered } or nil for an empty slot.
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

function ns.ItemID(info)
  if not info then return nil end
  return info.itemID or ns.ItemIDFromLink(info.hyperlink)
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

-- The item record Categories.Build sorts, and whether the client did not have the item's data
-- yet (GET_ITEM_INFO_RECEIVED will follow).
local function BuildItem(bag, slot, info)
  local link = info.hyperlink
  local id = ns.ItemID(info)
  local _, _, _, equipLoc, _, classID, subclassID = Try(ItemAPI("GetItemInfoInstant"), id or link)
  local name, _, quality, ilvl, _, _, _, _, _, _, sellPrice, _, _, _, _, _, isReagent =
    Try(ItemAPI("GetItemInfo"), link or id)
  local isQuest, questID, questActive = ns.QuestInfo(bag, slot)
  local q = info.quality
  if q == nil or q < 0 then q = quality end
  local item = {
    itemID = id, link = link, count = info.stackCount or 1, quality = q,
    classID = classID, subclassID = subclassID, equipLoc = equipLoc,
    name = name, ilvl = ilvl, sellPrice = sellPrice or 0,
    -- the "Crafting Reagent" mark of the tooltip (a Light Feather is class Reagent, not Trade Goods)
    isCraftingReagent = isReagent and true or false,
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

-- Reads every bag of ns.BAGS. Returns bags, slots (see Categories.Build) and whether some item
-- was not in the client's cache yet.
function ns.Collect()
  local bags, slots, pending = {}, {}, false
  local function read(bag, size, keyring)
    local name = bag > 0 and Try(Container("GetBagName"), bag) or nil
    bags[#bags + 1] = {
      bag = bag, size = size, family = keyring and 0 or ns.BagFamily(bag), name = name, keyring = keyring,
    }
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
  for _, bag in ipairs(ns.BAGS) do
    local size = ns.NumSlots(bag)
    if size > 0 then read(bag, size) end
  end
  local keys = ns.KeyringSize()
  if keys > 0 then read(ns.KEYRING, keys, true) end
  return bags, slots, pending
end

-- The first free slot: the normal bags first (backpack, then bags 1-4), then the special bags
-- (the game refuses an item that does not fit there). nil when every bag is full.
function ns.FirstFreeSlot()
  local special
  for _, bag in ipairs(ns.BAGS) do
    local isSpecial = ns.BagFamily(bag) ~= 0
    for slot = 1, ns.NumSlots(bag) do
      if not ns.ContainerItemInfo(bag, slot) then
        if not isSpecial then return bag, slot end
        special = special or { bag, slot }
      end
    end
  end
  if special then return special[1], special[2] end
end

-- An item (not a spell, money…) is on the cursor.
function ns.HoldingItem()
  return GetCursorInfo ~= nil and GetCursorInfo() == "item"
end

-- Drop anywhere: puts the item on the cursor in the first free slot. Returns true when an item
-- was on the cursor (placed, or no room left: an error is shown and it stays on the cursor).
function ns.PlaceCursorItem()
  if not ns.HoldingItem() then return false end
  if ns.InCombat() then
    ns.ShowError(ns.L["Not possible in combat."]) -- the item stays on the cursor
    return true
  end
  local bag, slot = ns.FirstFreeSlot()
  if not bag then
    ns.ShowError(ns.L["No free slot."])
    return true
  end
  Try(Container("PickupContainerItem"), bag, slot)
  return true
end
