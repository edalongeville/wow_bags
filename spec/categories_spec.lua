local function load()
  _G.GetLocale = function() return "enUS" end
  local ns = {}
  assert(loadfile("ForeverBags/Locales.lua"))("ForeverBags", ns)
  assert(loadfile("ForeverBags/Categories.lua"))("ForeverBags", ns)
  return ns.Categories
end

describe("Categories.Classify", function()
  local C = load()
  local CL = C.CLASS

  it("puts quest starters before the other quest items, and locked items before both", function()
    assert.equal("quest_start", C.Classify({ classID = CL.Miscellaneous, isQuest = true, startsQuest = true, quality = 1 }))
    assert.equal("quest_start", C.Classify({ classID = CL.Questitem, startsQuest = true, quality = 0 }))
    assert.equal("locked_quests", C.Classify({ classID = CL.Questitem, startsQuest = true, locked = true }))
    assert.equal("locked_materials", C.Classify({ classID = CL.Tradegoods, quality = 1, locked = true }))
    assert.equal("locked", C.Classify({ classID = CL.Weapon, quality = 2, locked = true }))
  end)

  it("puts usable quest items in their own category, after locked items only", function()
    assert.equal("quest_usable", C.Classify({ classID = CL.Questitem, usable = true, quality = 1 }))
    assert.equal("quest_usable", C.Classify({ classID = CL.Miscellaneous, isQuest = true, usable = true, startsQuest = true }))
    assert.equal("consumables", C.Classify({ classID = CL.Consumable, usable = true, quality = 1 })) -- not a quest item
    assert.equal("quest", C.Classify({ classID = CL.Questitem, usable = false, quality = 1 }))
    assert.equal("locked_quests", C.Classify({ classID = CL.Questitem, usable = true, locked = true }))
  end)

  it("puts quest items first, even grey ones", function()
    assert.equal("quest", C.Classify({ classID = CL.Questitem, quality = 1 }))
    assert.equal("quest", C.Classify({ classID = CL.Miscellaneous, isQuest = true, quality = 0 }))
  end)

  it("treats every grey item as trash, gear included", function()
    assert.equal("trash", C.Classify({ classID = CL.Armor, quality = 0, isBound = true }))
    assert.equal("trash", C.Classify({ classID = CL.Miscellaneous, quality = 0 }))
  end)

  it("splits gear by soulbound state (an unbound BoE is tradable)", function()
    assert.equal("gear_bound", C.Classify({ classID = CL.Weapon, quality = 2, isBound = true }))
    assert.equal("gear_tradable", C.Classify({ classID = CL.Armor, quality = 2, isBound = false }))
  end)

  it("sorts the other classes", function()
    assert.equal("ammo", C.Classify({ classID = CL.Projectile, quality = 1 }))
    assert.equal("materials", C.Classify({ classID = CL.Tradegoods, quality = 1 }))
    assert.equal("consumables", C.Classify({ classID = CL.Consumable, quality = 1 }))
    assert.equal("consumables", C.Classify({ classID = CL.Reagent, quality = 1 }))
    -- a reagent of class Reagent that the tooltip calls a crafting reagent (Light Feather)
    assert.equal("materials", C.Classify({ classID = CL.Reagent, quality = 1, isCraftingReagent = true }))
    assert.equal("other", C.Classify({ classID = CL.Recipe, quality = 1 }))
    assert.equal("other", C.Classify({ quality = 1 })) -- not cached yet
  end)
end)

describe("Categories.Build", function()
  local C = load()
  local CL = C.CLASS
  local function item(t) return t end

  local bags = {
    { bag = 0, size = 4, family = 0 },
    { bag = 1, size = 3, family = 32, name = "Herb Bag" },
    { bag = 2, size = 2, family = 32, name = "Herb Bag" },
    { bag = 3, size = 2, family = 0, name = "Bag" },
  }
  local slots = {
    { bag = 0, slot = 1, item = item({ classID = CL.Armor, quality = 0, sellPrice = 15, count = 1 }) },
    { bag = 0, slot = 2, item = item({ classID = CL.Miscellaneous, quality = 0, sellPrice = 5, count = 3 }) },
    { bag = 0, slot = 3 },
    { bag = 0, slot = 4, item = item({ classID = CL.Weapon, quality = 3, isBound = true }) },
    { bag = 1, slot = 1 },
    { bag = 1, slot = 2, item = item({ classID = CL.Tradegoods, quality = 1, name = "Peacebloom" }) },
    { bag = 1, slot = 3 },
    { bag = 2, slot = 1 },
    { bag = 2, slot = 2 },
    { bag = 3, slot = 1 },
    { bag = 3, slot = 2, item = item({ classID = CL.Consumable, quality = 1 }) },
  }

  local cats = C.Build(bags, slots)
  local keys = {}
  for i, c in ipairs(cats) do keys[i] = c.key end

  it("orders categories: items, trash, special bags, then the empty slots", function()
    assert.same({ "gear_bound", "consumables", "materials", "trash", "bag:Herb Bag", "empty" }, keys)
  end)

  it("puts items of a special bag in their own category", function()
    assert.equal("Peacebloom", cats[3].slots[1].item.name)
    assert.equal(1, cats[3].slots[1].bag)
  end)

  it("gives a special bag only its free slots, titled with its total slots (same-name bags merged)", function()
    local herb = cats[5]
    assert.equal("Herb Bag", herb.title)
    assert.equal(4, #herb.slots)
    for _, rec in ipairs(herb.slots) do assert.is_nil(rec.item) end
    assert.equal(5, herb.total)
    assert.equal("Herb Bag (5)", C.Title(herb))
  end)

  it("shows the sell value of the sellable categories only", function()
    local cs = C.Build({ { bag = 0, size = 4, family = 0 } }, {
      { bag = 0, slot = 1, item = { itemID = 1, quality = 1, classID = 7, count = 4, sellPrice = 10 } }, -- materials
      { bag = 0, slot = 2, item = { itemID = 2, quality = 2, classID = 2, isBound = false, count = 1, sellPrice = 50 } }, -- gear
      { bag = 0, slot = 3, item = { itemID = 3, quality = 1, isQuest = true, count = 1, sellPrice = 99 } }, -- quest
      { bag = 0, slot = 4 },
    })
    local byKey = {}
    for _, c in ipairs(cs) do byKey[c.key] = c end
    assert.equal(40, byKey.materials.value)
    assert.equal(50, byKey.gear_tradable.value)
    assert.is_nil(byKey.quest.value)
    assert.is_nil(byKey.empty.value)
  end)

  it("sums the trash sell value, stacks counted", function()
    assert.equal(15 + 5 * 3, cats[4].value)
    assert.equal("Trash (2)", C.Title(cats[4]))
  end)

  it("puts the normal bags' empty slots in the last category", function()
    assert.equal(2, #cats[6].slots)
  end)

  it("leaves out a full special bag", function()
    local full = C.Build({ { bag = 0, size = 1, family = 0 }, { bag = 1, size = 1, family = 8, name = "Quiver" } }, {
      { bag = 0, slot = 1, item = { classID = CL.Consumable, quality = 1 } },
      { bag = 1, slot = 1, item = { classID = CL.Projectile, quality = 1 } },
    })
    local k = {}
    for i, c in ipairs(full) do k[i] = c.key end
    assert.same({ "consumables", "ammo" }, k)
  end)

  it("puts the free slots of a quiver or ammo pouch in Ammunition, after the ammo", function()
    local ac = C.Build({
      { bag = 0, size = 2, family = 0 },
      { bag = 1, size = 3, family = 1, name = "Quiver" },
      { bag = 2, size = 1, family = 2, name = "Ammo Pouch" },
    }, {
      { bag = 0, slot = 1, item = { classID = CL.Projectile, quality = 1, count = 200, sellPrice = 1 } },
      { bag = 0, slot = 2 },
      { bag = 1, slot = 1 },
      { bag = 1, slot = 2, item = { classID = CL.Projectile, quality = 1, count = 200, sellPrice = 1 } },
      { bag = 1, slot = 3 },
      { bag = 2, slot = 1 },
    })
    local k = {}
    for i, c in ipairs(ac) do k[i] = c.key end
    assert.same({ "ammo", "empty" }, k) -- no Quiver / Ammo Pouch category
    local ammo = ac[1]
    assert.equal("Ammunition (5)", C.Title(ammo))
    assert.is_truthy(ammo.slots[1].item)
    assert.is_truthy(ammo.slots[2].item)
    assert.is_nil(ammo.slots[3].item)
    assert.equal(400, ammo.value)
    assert.equal(1, #ac[2].slots) -- the normal bag's free slot stays in Empty slots
    assert.is_false(C.IsAmmoBag(-1)) -- the reagent bag
    assert.is_false(C.IsAmmoBag(32))
  end)

  it("sorts the materials tab by name", function()
    local mc = C.Build({ { bag = 0, size = 3, family = 0 } }, {
      { bag = 0, slot = 1, item = { classID = CL.Tradegoods, quality = 2, name = "Silk Cloth" } },
      { bag = 0, slot = 2, item = { classID = CL.Tradegoods, quality = 1, name = "copper Bar" } },
      { bag = 0, slot = 3, item = { classID = CL.Tradegoods, quality = 3, name = "Light Feather" } },
    })
    local names = {}
    for i, rec in ipairs(mc[1].slots) do names[i] = rec.item.name end
    assert.same({ "copper Bar", "Light Feather", "Silk Cloth" }, names)
  end)
end)

describe("Categories.Compare", function()
  local C = load()
  it("sorts by quality, class, item level, name, then stack and position", function()
    local recs = {
      { bag = 0, slot = 1, item = { quality = 1, classID = 4, ilvl = 10, name = "B" } },
      { bag = 0, slot = 2, item = { quality = 3, classID = 4, ilvl = 5, name = "Z" } },
      { bag = 0, slot = 3, item = { quality = 1, classID = 2, ilvl = 1, name = "C" } },
      { bag = 0, slot = 4, item = { quality = 1, classID = 4, ilvl = 20, name = "A" } },
      { bag = 0, slot = 5, item = { quality = 1, classID = 4, ilvl = 10, name = "A" } },
    }
    table.sort(recs, C.Compare)
    local order = {}
    for i, r in ipairs(recs) do order[i] = r.slot end
    assert.same({ 2, 3, 4, 5, 1 }, order)
  end)
end)
