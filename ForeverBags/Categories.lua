-- Pure logic (no WoW API): which category each bag slot goes to, and the order of the
-- categories and of the items inside them. Unit-tested in spec/categories_spec.lua.
local _, ns = ...
local L = ns.L

local C = {}
ns.Categories = C

-- Item class IDs (Enum.ItemClass), fixed numbers so this file runs without the game.
local CLASS = {
  Consumable = 0, Container = 1, Weapon = 2, Armor = 4, Reagent = 5, Projectile = 6,
  Tradegoods = 7, Recipe = 9, Quiver = 11, Questitem = 12, Key = 13, Miscellaneous = 15,
}
C.CLASS = CLASS

-- Categories of the normal bags, in display order. Special bags come after them, then
-- the trash and the empty slots, always last.
C.ORDER = {
  "locked", "quest_start", "quest", "gear_bound", "gear_tradable", "consumables", "materials", "ammo", "other",
}
C.TAIL = { "trash", "empty" }

C.TITLES = {
  locked = L["Locked"],
  quest_start = L["Quest starters"],
  quest = L["Quest items"],
  gear_bound = L["Bound gear"],
  gear_tradable = L["Tradable gear"],
  consumables = L["Consumables"],
  materials = L["Materials"],
  ammo = L["Ammunition"],
  other = L["Other"],
  trash = L["Trash"],
  empty = L["Empty slots"],
}

-- The category of an item of a normal bag. First match wins:
-- locked > quest starter (starts a quest not taken yet) > quest > trash (grey, gear included) > ammo
-- > gear > materials > consumables > other.
function C.Classify(item)
  local class = item.classID
  if item.locked then return "locked" end
  if item.startsQuest then return "quest_start" end
  if item.isQuest or class == CLASS.Questitem then return "quest" end
  if item.quality == 0 then return "trash" end
  if class == CLASS.Projectile then return "ammo" end
  if class == CLASS.Weapon or class == CLASS.Armor then
    return item.isBound and "gear_bound" or "gear_tradable"
  end
  if class == CLASS.Tradegoods then return "materials" end
  if class == CLASS.Consumable or class == CLASS.Reagent then return "consumables" end
  return "other"
end

-- Item order inside a category: quality (best first), type (class, subclass), item level
-- (highest first), name, stack size (biggest first), then the bag and slot so the order is stable.
function C.Compare(a, b)
  local ia, ib = a.item, b.item
  if ia and not ib then return true end -- items before empty slots (special bags)
  if ib and not ia then return false end
  if ia then
    local qa, qb = ia.quality or -1, ib.quality or -1
    if qa ~= qb then return qa > qb end
    local ca, cb = ia.classID or 99, ib.classID or 99
    if ca ~= cb then return ca < cb end
    local sa, sb = ia.subclassID or 99, ib.subclassID or 99
    if sa ~= sb then return sa < sb end
    local la, lb = ia.ilvl or 0, ib.ilvl or 0
    if la ~= lb then return la > lb end
    local na, nb = ia.name or "", ib.name or ""
    if na ~= nb then return na < nb end
    local ka, kb = ia.count or 1, ib.count or 1
    if ka ~= kb then return ka > kb end
  end
  if a.bag ~= b.bag then return a.bag < b.bag end
  return a.slot < b.slot
end

-- Builds the categories to show.
--   bags:  ordered list of { bag = id, size = n, family = 0 for a normal bag, name = "..." }
--   slots: list of { bag = id, slot = n, item = nil (empty) or {
--            itemID, link, count, quality, classID, subclassID, ilvl, name, sellPrice, isBound, isQuest,
--            startsQuest, locked } }
-- Returns the ordered list of { key, title, special, slots = { slot records }, value = trash value }.
-- A category without any slot is left out. A special bag (family ~= 0) gets its own category,
-- named after the bag, with its empty slots; special bags of the same name share one category.
function C.Build(bags, slots)
  local familyOf, nameOf = {}, {}
  for _, b in ipairs(bags) do
    familyOf[b.bag] = b.family or 0
    nameOf[b.bag] = b.name
  end

  local groups, special = {}, {}
  local function add(key, title, isSpecial, rec)
    local g = groups[key]
    if not g then
      g = { key = key, title = title, special = isSpecial, slots = {} }
      groups[key] = g
      if isSpecial then special[#special + 1] = key end
    end
    g.slots[#g.slots + 1] = rec
  end

  for _, rec in ipairs(slots) do
    if (familyOf[rec.bag] or 0) ~= 0 then
      local name = nameOf[rec.bag] or L["Special bag"]
      add("bag:" .. name, name, true, rec)
    elseif rec.item then
      local key = C.Classify(rec.item)
      add(key, C.TITLES[key], false, rec)
    else
      add("empty", C.TITLES.empty, false, rec)
    end
  end

  local out = {}
  local function emit(key)
    local g = groups[key]
    if not g then return end
    table.sort(g.slots, C.Compare)
    if key == "trash" then
      local value = 0
      for _, rec in ipairs(g.slots) do
        value = value + (rec.item.sellPrice or 0) * (rec.item.count or 1)
      end
      g.value = value
    end
    out[#out + 1] = g
  end
  for _, key in ipairs(C.ORDER) do emit(key) end
  for _, key in ipairs(special) do emit(key) end
  for _, key in ipairs(C.TAIL) do emit(key) end
  return out
end

-- "Title (n)": n is the number of slots of the category.
function C.Title(cat)
  return string.format("%s (%d)", cat.title or cat.key, #cat.slots)
end
