-- Loads the whole addon against the stubbed API (spec/helpers.lua) and drives it.
local H = require("spec.helpers")

local ITEMS = {
  [1] = { classID = 4, quality = 0, sellPrice = 12, name = "Torn shirt" },
  [2] = { classID = 2, quality = 2, name = "Sword" },
  [3] = { classID = 12, quality = 1, name = "Quest thing" },
  [4] = { classID = 7, quality = 1, name = "Peacebloom" },
  [5] = { classID = 15, quality = 1, name = "Not cached", uncached = true },
  [7] = { classID = 12, quality = 1, name = "Usable quest thing", spell = "Use it" },
  [8] = { classID = 13, quality = 1, name = "Skeleton Key" },
}

local function setup(opts)
  opts = opts or {}
  local ns = H.load({
    charDB = opts.charDB,
    items = ITEMS,
    noItemButtonType = opts.noItemButtonType,
    combined = opts.combined,
    reagentBag = opts.reagentBag,
    bags = {
      [-2] = opts.keyring and { size = 4, family = 9, items = { [1] = H.info(8) } } or nil,
      [0] = { size = 4, items = { [1] = H.info(1), [2] = H.info(2, { isBound = true }), [4] = H.info(3) } },
      [1] = { size = 3, family = 32, name = "Herb Bag", items = { [2] = H.info(4) } },
      [5] = opts.reagentBag and { size = 4, family = 0, name = "Sac de composants", items = { [1] = H.info(4) } } or nil,
    },
  })
  H.fire("ADDON_LOADED", "ForeverBags")
  H.fire("PLAYER_LOGIN")
  H.runTimers()
  return ns
end

local function keys(ns)
  local k = {}
  for i, c in ipairs(ns.UI.cats) do k[i] = c.key end
  return k
end

describe("ForeverBags", function()
  it("loads, creates its saved variables and stays closed", function()
    local ns = setup()
    assert.is_table(ForeverBagsDB.settings)
    assert.equal(37, ForeverBagsDB.settings.slotSize)
    assert.is_table(ForeverBagsCharDB.collapsed)
    assert.is_false(ns.UI.frame:IsShown())
  end)

  it("opens with the game's bags, hides theirs, and builds the categories", function()
    local ns = setup()
    ToggleAllBags()
    H.runTimers()
    assert.is_true(ns.UI.frame:IsShown())
    assert.equal(0, ContainerFrame1._alpha)
    assert.same({ "quest", "gear_bound", "materials", "trash", "bag:Herb Bag", "empty" }, keys(ns))
    assert.equal(12, ns.UI.cats[4].value)
    -- the main tab's slots have a shown button: the shirt, the sword and the backpack's free slot
    local shown = 0
    for _, f in ipairs(H.frames) do
      if f._template == "ContainerFrameItemButtonTemplate" and f._shown then shown = shown + 1 end
    end
    assert.equal(3, shown)
    assert.matches("Free: 3/7", ns.UI.frame.free:GetText(), 1, true)
  end)

  it("closes with the game's bags, and closes them when closed itself", function()
    local ns = setup()
    ToggleAllBags(); H.runTimers()
    ToggleAllBags(); H.runTimers()
    assert.is_false(ns.UI.frame:IsShown())
    ToggleAllBags(); H.runTimers()
    ns.UI.frame:Hide() -- Escape
    assert.is_false(ContainerFrame1:IsShown())
  end)

  it("does not re-sort while frozen, then does once unfrozen", function()
    local ns = setup()
    ToggleAllBags(); H.runTimers()
    ns.UI.frame._mouseOver = true
    H.bags[0].items[1] = nil -- the trash item is sold
    H.fire("BAG_UPDATE", 0)
    H.runTimers()
    assert.equal("trash", ns.UI.cats[4].key) -- layout kept
    assert.is_true(ns.UI.pendingRebuild)
    ns.UI.frame._mouseOver = false
    ns.UI.frame:GetScript("OnUpdate")(ns.UI.frame, 0.5)
    assert.same({ "quest", "gear_bound", "materials", "bag:Herb Bag", "empty" }, keys(ns))
  end)

  it("re-sorts with a vendor window open once the mouse is off the window", function()
    local ns = setup()
    ToggleAllBags(); H.runTimers()
    _G.MerchantFrame = H.newFrame("Frame", "MerchantFrame")
    assert.is_false(ns.UI:Frozen())
    ns.UI.frame._mouseOver = true -- selling by right-click: nothing moves under the cursor
    assert.is_true(ns.UI:Frozen())
  end)

  it("keeps the collapsed state per character", function()
    local ns = setup()
    ToggleAllBags(); H.runTimers()
    ns.collapsed.trash = true
    ns.UI:Relayout()
    assert.is_true(ForeverBagsCharDB.collapsed.trash)
    assert.is_nil(ForeverBagsDB.collapsed)
  end)

  it("rebuilds when uncached item info arrives", function()
    local ns = setup()
    H.bags[0].items[3] = H.info(5)
    ToggleAllBags(); H.runTimers()
    assert.is_true(ns.UI.pendingInfo)
    ITEMS[5].uncached = false
    H.fire("GET_ITEM_INFO_RECEIVED", 5)
    H.runTimers()
    assert.is_false(ns.UI.pendingInfo)
    ITEMS[5].uncached = true
  end)

  it("falls back to a Button frame when the ItemButton type is unknown", function()
    local ns = setup({ noItemButtonType = true })
    ToggleAllBags(); H.runTimers()
    assert.is_true(ns.UI.frame:IsShown())
  end)

  it("replaces the combined bags window of retail-style clients", function()
    local ns = setup({ combined = true })
    ToggleAllBags(); H.runTimers()
    assert.is_true(ns.UI.frame:IsShown())
    assert.equal(0, ContainerFrameCombinedBags._alpha)
    ToggleAllBags(); H.runTimers()
    assert.is_false(ns.UI.frame:IsShown())
    ToggleAllBags(); H.runTimers()
    ns.UI.frame:Hide() -- Escape
    assert.is_false(ContainerFrameCombinedBags:IsShown())
  end)

  it("shows the reagent bag as its own category and hides its game window", function()
    local ns = setup({ combined = true, reagentBag = true })
    ToggleAllBags(); H.runTimers()
    assert.same({ "quest", "gear_bound", "materials", "trash", "bag:Herb Bag", "bag:Sac de composants", "empty" },
      keys(ns))
    assert.equal(2, #ns.UI.cats[3].slots) -- the reagent bag's Peacebloom is with the herb bag's
    assert.equal(3, #ns.UI.cats[6].slots) -- free slots only
    assert.equal("Sac de composants (4)", ns.Categories.Title(ns.UI.cats[6]))
    assert.equal(0, ContainerFrame2._alpha)
    assert.matches("Free: 6/11", ns.UI.frame.free:GetText(), 1, true)
    ToggleAllBags(); H.runTimers()
    assert.is_false(ns.UI.frame:IsShown())
  end)

  it("reports what it sees with /fbags status", function()
    setup({ combined = true })
    SlashCmdList.FOREVERBAGS("status")
    local out = table.concat(H.printed, "\n")
    assert.matches("14 bag windows found", out, 1, true)
    assert.matches("ContainerFrameCombinedBags id=0 shown=false managed=true hooked=true", out, 1, true)
  end)

  local function buttonOf(bag, slot)
    for _, f in ipairs(H.frames) do
      if f._template == "ContainerFrameItemButtonTemplate" and f.fbBag == bag and f:GetID() == slot then return f end
    end
  end

  it("locks and unlocks items in lock mode, per character, by item ID", function()
    local ns = setup()
    ToggleAllBags(); H.runTimers()
    local sword = buttonOf(0, 2)
    assert.is_false(sword.shield:IsShown())
    ns.UI:SetLockMode(true)
    assert.matches("Lock mode", ns.UI.frame.free:GetText(), 1, true) -- said in the bottom bar
    assert.is_true(sword.shield:IsShown())
    assert.is_true(ns.UI:Frozen())
    sword.shield:GetScript("OnClick")(sword.shield)
    assert.is_true(ForeverBagsCharDB.locked[2])
    assert.is_true(sword.lockBadge:IsShown())
    assert.is_true(sword.lockOutline[1]:IsShown()) -- red outline in lock mode
    assert.is_nil(sword.dimmed)
    local shirt = buttonOf(0, 1)
    assert.is_true(shirt.dimmed)                    -- not locked: greyed out
    assert.is_true(shirt._desat)
    assert.is_false(shirt.lockOutline[1]:IsShown())
    assert.same({ "quest", "gear_bound", "materials", "trash", "bag:Herb Bag", "empty" }, keys(ns)) -- no move yet
    ns.UI.frame._mouseOver = true -- the player just clicked the lock button
    ns.UI:SetLockMode(false)
    assert.is_false(sword.lockOutline[1]:IsShown()) -- outline only in lock mode
    assert.is_true(sword.lockBadge:IsShown())
    assert.is_nil(shirt.dimmed)
    -- re-sorted at once, mouse over the window or not
    assert.same({ "locked", "quest", "materials", "trash", "bag:Herb Bag", "empty" }, keys(ns))
    assert.is_false(sword.shield:IsShown())
    -- unlock
    ns.UI:SetLockMode(true)
    sword.shield:GetScript("OnClick")(sword.shield)
    assert.is_nil(ForeverBagsCharDB.locked[2])
    assert.is_false(sword.lockBadge:IsShown())
  end)

  it("blocks locked items while a vendor is open", function()
    setup({ charDB = { locked = { [2] = true } } })
    ToggleAllBags(); H.runTimers()
    local sword = buttonOf(0, 2)
    assert.is_false(sword.shield:IsShown())
    _G.MerchantFrame = H.newFrame("Frame", "MerchantFrame")
    H.fire("MERCHANT_SHOW"); H.runTimers()
    assert.is_true(sword.shield:IsShown())
    sword.shield:GetScript("OnClick")(sword.shield)
    assert.matches("is locked", H.errors[1], 1, true)
    -- picked up by any other path: put back
    C_Container.PickupContainerItem(0, 2)
    assert.is_nil(H.cursor)
    C_Container.PickupContainerItem(0, 4) -- not locked
    assert.equal(3, H.cursor)
    MerchantFrame:Hide()
    H.fire("MERCHANT_CLOSED"); H.runTimers()
    assert.is_false(sword.shield:IsShown())
  end)

  it("covers the game's sell-all-junk button while a locked grey item is carried", function()
    local ns = setup()
    _G.MerchantFrame = H.newFrame("Frame", "MerchantFrame")
    _G.MerchantSellAllJunkButton = H.newFrame("Button", "MerchantSellAllJunkButton")
    H.fire("MERCHANT_SHOW"); H.runTimers()
    assert.is_false(ns.JunkGuardShown()) -- the grey item is not locked
    ns.ToggleLock(2) -- a locked green sword: not junk
    assert.is_false(ns.JunkGuardShown())
    ns.ToggleLock(1) -- the grey shirt
    assert.is_true(ns.JunkGuardShown())
    local cover
    for _, f in ipairs(H.frames) do if f._parent == MerchantSellAllJunkButton then cover = f end end
    cover:GetScript("OnClick")(cover)
    assert.matches("locked grey item", H.errors[1], 1, true)
    H.bags[0].items[1] = nil -- sold by hand / moved away
    H.fire("BAG_UPDATE", 0)
    assert.is_false(ns.JunkGuardShown())
    _G.MerchantSellAllJunkButton = nil
  end)

  it("puts items that start a quest not taken yet in their own category, after the locked ones", function()
    local ns = setup({ charDB = { locked = { [2] = true } } })
    H.bags[0].items[3] = H.info(4, { _questID = 77 })   -- starts quest 77
    H.bags[1].items[1] = H.info(6, { _questID = 78, _questActive = true }) -- quest already taken: herb bag
    ToggleAllBags(); H.runTimers()
    assert.same({ "locked", "quest_start", "quest", "materials", "trash", "bag:Herb Bag" }, keys(ns))
    assert.equal("Quest starters (1)", ns.Categories.Title(ns.UI.cats[2]))
  end)

  it("hides the game's new-item glow and clears the new marks on close", function()
    local ns = setup()
    ToggleAllBags(); H.runTimers()
    local b = buttonOf(0, 1)
    assert.is_false(b.NewItemTexture:IsShown())
    assert.is_false(b.newitemglowAnim.playing)
    assert.equal(0, ns.UI:GlowCount())
    local before = H.clearedNew
    ToggleAllBags(); H.runTimers()
    assert.equal(before + 1, H.clearedNew)
  end)

  it("sorts with the game's bag sort when it exists", function()
    local ns = setup()
    local sorted = 0
    _G.C_Container.SortBags = function() sorted = sorted + 1 end
    ToggleAllBags(); H.runTimers()
    ns.UI.frame.sort:GetScript("OnClick")(ns.UI.frame.sort)
    SlashCmdList.FOREVERBAGS("sort")
    assert.equal(2, sorted)
  end)

  it("re-sorts at once after the sort button, even with the mouse over the window", function()
    local ns = setup()
    _G.C_Container.SortBags = function() H.bags[0].items[1] = nil end -- the sort empties a slot
    ToggleAllBags(); H.runTimers()
    ns.UI.frame._mouseOver = true
    ns.UI.frame.sort:GetScript("OnClick")(ns.UI.frame.sort)
    H.fire("BAG_UPDATE", 0); H.runTimers()
    assert.same({ "quest", "gear_bound", "materials", "bag:Herb Bag", "empty" }, keys(ns))
    -- later, an ordinary change with the mouse over the window is frozen again
    H.now = H.now + 10
    H.bags[0].items[2] = nil
    H.fire("BAG_UPDATE", 0); H.runTimers()
    assert.is_true(ns.UI.pendingRebuild)
  end)

  it("has no sort button without the game's bag sort", function()
    local ns = setup()
    assert.is_false(ns.UI.frame.sort:IsShown())
    SlashCmdList.FOREVERBAGS("sort") -- nothing to do, no error
  end)

  it("shows only the matching items while searching", function()
    local ns = setup()
    ToggleAllBags(); H.runTimers()
    ns.UI.searchBox:SetText("sword")
    ns.UI:Relayout()
    assert.same({ "search" }, (function() local k = {} for i, c in ipairs(ns.UI:ShownCategories()) do k[i] = c.key end return k end)())
    local results = ns.UI:ShownCategories()[1]
    assert.equal(1, #results.slots)
    assert.equal(2, results.slots[1].slot)
    assert.equal("Results (1)", ns.Categories.Title(results))
    assert.is_true(buttonOf(0, 2):IsShown())
    assert.is_false(buttonOf(0, 1):IsShown()) -- Torn shirt hidden
    assert.is_false(buttonOf(0, 3):IsShown()) -- empty slot hidden
    ns.UI.searchBox:SetText("")
    ns.UI:Relayout()
    assert.is_true(buttonOf(0, 1):IsShown())
    assert.is_true(#ns.UI:ShownCategories() > 1)
  end)

  it("uses the game's search marks when the client has a bag search", function()
    local ns = setup()
    _G.C_Container.SetItemSearch = function() end
    H.bags[0].items[1].isFiltered = true
    ToggleAllBags(); H.runTimers()
    ns.UI.searchBox:SetText("x")
    H.fire("INVENTORY_SEARCH_UPDATE"); H.runTimers()
    assert.is_false(buttonOf(0, 1):IsShown()) -- marked by the game as not matching
    assert.is_true(buttonOf(0, 2):IsShown())
  end)

  it("prints the default bag window's parts with /fbags dump", function()
    setup({ combined = true })
    SlashCmdList.FOREVERBAGS("dump")
    local out = table.concat(H.printed, "\n")
    assert.matches("default bag window: ContainerFrameCombinedBags", out, 1, true)
    assert.matches("ours: template=PortraitFrameTemplate", out, 1, true)
  end)

  it("re-sorts at once after an item is dropped from the cursor, even with the mouse over the window", function()
    local ns = setup()
    ToggleAllBags(); H.runTimers()
    ns.UI.frame._mouseOver = true
    H.cursor = 2                         -- the player picks the sword up…
    H.fire("CURSOR_CHANGED")
    H.cursor = nil                       -- …and drops it in a free slot
    H.bags[0].items[3], H.bags[0].items[2] = H.bags[0].items[2], nil
    H.fire("CURSOR_CHANGED")
    H.fire("BAG_UPDATE", 0); H.runTimers()
    assert.is_falsy(ns.UI.pendingRebuild)
    assert.equal(3, ns.UI.cats[2].slots[1].slot) -- gear_bound now shows slot 3
    -- with a vendor window open too
    _G.MerchantFrame = H.newFrame("Frame", "MerchantFrame")
    H.cursor = 2; H.fire("CURSOR_CHANGED"); H.cursor = nil; H.fire("CURSOR_CHANGED")
    assert.is_false(ns.UI:Frozen())
  end)

  it("collapses all categories, then expands them all, with the +/- button", function()
    local ns = setup()
    ToggleAllBags(); H.runTimers()
    local fold = ns.UI.frame.fold
    assert.is_true(ns.UI:AnyExpanded())
    fold:GetScript("OnClick")(fold)
    local inTab = ns.Categories.InTab(ns.UI.cats, "bags")
    for _, cat in ipairs(inTab) do assert.is_true(ForeverBagsCharDB.collapsed[cat.key]) end
    assert.is_nil(ForeverBagsCharDB.collapsed.quest) -- another tab: untouched
    assert.is_false(buttonOf(0, 2):IsShown())
    fold:GetScript("OnClick")(fold)
    for _, cat in ipairs(inTab) do assert.is_nil(ForeverBagsCharDB.collapsed[cat.key]) end
    assert.is_true(buttonOf(0, 2):IsShown())
    -- one collapsed category: the button collapses the others
    ns.collapsed.trash = true
    fold:GetScript("OnClick")(fold)
    assert.is_false(ns.UI:AnyExpanded())
  end)

  it("drops the held item in the first free slot on a click on a title or an empty area", function()
    local ns = setup()
    ToggleAllBags(); H.runTimers()
    H.cursor = 4 -- a split stack of Peacebloom on the cursor
    H.fire("CURSOR_CHANGED")
    assert.matches("free slot", ns.UI.frame.free:GetText(), 1, true)
    local header
    for _, f in ipairs(H.frames) do if f.key == "trash" then header = f end end
    header:GetScript("OnClick")(header)
    assert.is_nil(H.cursor)
    assert.equal(4, H.bags[0].items[3].itemID) -- the backpack's free slot, before the herb bag's
    assert.is_nil(ForeverBagsCharDB.collapsed.trash) -- not collapsed by that click
    H.fire("CURSOR_CHANGED")
    assert.matches("Free:", ns.UI.frame.free:GetText(), 1, true)
    -- the next one goes to the herb bag (no free normal slot left), from an empty area
    H.cursor = 4
    ns.UI.child:GetScript("OnMouseUp")(ns.UI.child)
    assert.equal(4, H.bags[1].items[1].itemID)
  end)

  it("says when there is no free slot", function()
    local ns = setup()
    H.bags[0].items[3] = H.info(6)
    H.bags[1].items[1], H.bags[1].items[3] = H.info(6), H.info(6)
    ToggleAllBags(); H.runTimers()
    H.cursor = 4
    ns.UI.frame:GetScript("OnMouseUp")(ns.UI.frame)
    assert.equal(4, H.cursor)
    assert.matches("No free slot", H.errors[1], 1, true)
  end)

  it("resizes from the grip only when it is dragged, not on a plain click", function()
    local ns = setup()
    local f = ns.UI.frame
    local started, stopped = 0, 0
    f.StartSizing = function() started = started + 1 end
    f.StopMovingOrSizing = function() stopped = stopped + 1 end
    local grip
    for _, h in ipairs(H.frames) do
      if h:GetParent() == f and h:GetScript("OnDragStart") and h:GetScript("OnMouseUp") and h ~= f.child then grip = h end
    end
    assert.is_truthy(grip)
    grip:GetScript("OnMouseDown") -- a press has no handler: nothing starts
    assert.is_nil(grip:GetScript("OnMouseDown"))
    grip:GetScript("OnMouseUp")(grip) -- release of a plain click
    assert.equal(0, started)
    grip:GetScript("OnDragStart")(grip)
    assert.equal(1, started)
    grip:GetScript("OnDragStop")(grip)
    assert.is_true(stopped >= 2)
  end)

  it("makes the item buttons before the window is ever opened, and not in combat", function()
    local ns = setup()
    local count = 0
    for _ in pairs(ns.UI.Buttons()) do count = count + 1 end
    assert.is_true(count >= 7) -- every slot of every bag, at login (the setup has 7 + the reagent bag)
    for _, b in pairs(ns.UI.Buttons()) do assert.is_false(b:IsShown()) end
    -- in combat nothing is made (a bag that grew gets its buttons when the fight ends)
    local before = count
    H.combat = true
    H.bags[1].size = H.bags[1].size + 2
    H.fire("BAG_UPDATE", 1)
    local mid = 0
    for _ in pairs(ns.UI.Buttons()) do mid = mid + 1 end
    assert.equal(before, mid)
    H.combat = false
    H.fire("PLAYER_REGEN_ENABLED")
    local after = 0
    for _ in pairs(ns.UI.Buttons()) do after = after + 1 end
    assert.equal(before + 2, after)
  end)

  it("never moves items or sorts in combat: the game blocks those calls", function()
    local ns = setup()
    local sorted, picked = 0, 0
    _G.C_Container.SortBags = function() sorted = sorted + 1 end
    local pickup = _G.C_Container.PickupContainerItem
    _G.C_Container.PickupContainerItem = function(...) picked = picked + 1; return pickup(...) end
    ToggleAllBags(); H.runTimers()
    H.combat = true
    H.cursor = 4
    ns.UI.frame:GetScript("OnMouseUp")(ns.UI.frame)
    assert.equal(0, picked)
    assert.equal(4, H.cursor) -- still on the cursor
    assert.matches("combat", H.errors[1], 1, true)
    ns.UI.frame.sort:GetScript("OnClick")(ns.UI.frame.sort)
    assert.equal(0, sorted)
    H.combat = false
    ns.UI.frame:GetScript("OnMouseUp")(ns.UI.frame)
    assert.equal(1, picked) -- out of combat, it works as before
    ns.UI.frame.sort:GetScript("OnClick")(ns.UI.frame.sort)
    assert.equal(1, sorted)
  end)

  it("puts usable quest items right after the locked items", function()
    local ns = setup({ charDB = { locked = { [2] = true } } })
    H.bags[0].items[3] = H.info(7)
    ToggleAllBags(); H.runTimers()
    assert.same({ "locked", "quest_usable", "quest", "materials", "trash", "bag:Herb Bag" }, keys(ns))
    assert.equal("Usable quest items (1)", ns.Categories.Title(ns.UI.cats[2]))
  end)

  it("splits the categories into the Bags, Materials and Quests tabs, locked items in their own tab", function()
    local ns = setup({ charDB = { locked = { [3] = true, [2] = true } } }) -- a locked quest item and sword
    ToggleAllBags(); H.runTimers()
    local function shownKeys()
      local k = {}
      for i, c in ipairs(ns.UI:ShownCategories()) do k[i] = c.key end
      return k
    end
    assert.same({ "locked", "trash", "empty" }, shownKeys()) -- the locked sword
    local tabs = ns.UI.frame.tabs
    assert.equal("Bags (2)", tabs[1]:GetText())
    assert.equal("Materials (1)", tabs[2]:GetText())
    assert.equal("Quests (1)", tabs[3]:GetText())
    tabs[2]:GetScript("OnClick")(tabs[2])
    assert.same({ "materials", "bag:Herb Bag" }, shownKeys())
    assert.is_true(buttonOf(1, 2):IsShown())   -- Peacebloom
    assert.is_false(buttonOf(0, 2):IsShown())  -- the sword is in another tab
    assert.equal("materials", ForeverBagsCharDB.tab) -- kept for next time
    tabs[3]:GetScript("OnClick")(tabs[3])
    assert.same({ "locked_quests" }, shownKeys()) -- the locked quest item, in its own tab
    assert.equal("Locked (1)", ns.Categories.Title(ns.UI:ShownCategories()[1]))
  end)

  it("has a keyring tab, an icon only, when the client has a keyring", function()
    local ns = setup({ keyring = true })
    ToggleAllBags(); H.runTimers()
    local tabs = ns.UI.frame.tabs
    assert.equal(4, #tabs)
    assert.is_true(tabs[4]:IsShown())
    assert.equal(ns.TEX.KEYRING, tabs[4].icon._texture)
    assert.equal("Keyring (1)", tabs[4].tooltipTitle)
    -- its items and free slots are in one category of their own, not in the bags tab or the count
    assert.same({ "quest", "gear_bound", "materials", "keyring", "trash", "bag:Herb Bag", "empty" }, keys(ns))
    assert.matches("Free: 3/7", ns.UI.frame.free:GetText(), 1, true)
    tabs[4]:GetScript("OnClick")(tabs[4])
    assert.same({ "keyring" }, (function()
      local k = {}
      for i, c in ipairs(ns.UI:ShownCategories()) do k[i] = c.key end
      return k
    end)())
    assert.equal("Keyring (1)", ns.Categories.Title(ns.UI:ShownCategories()[1])) -- the key only, no free slot
    assert.equal("keyring", ForeverBagsCharDB.tab)
  end)

  it("shows the tabs as icons when the window is too narrow for the labels", function()
    local ns = setup({ keyring = true })
    ToggleAllBags(); H.runTimers()
    local f = ns.UI.frame
    local tabs = f.tabs
    assert.is_false(ns.UI.tabsCompact)
    assert.equal("Bags (2)", tabs[1]:GetText())
    assert.is_false(tabs[1].icon:IsShown())
    f:SetWidth(ns.K.MIN_W)
    f:GetScript("OnSizeChanged")(f)
    assert.is_true(ns.UI.tabsCompact)
    for i = 1, 4 do
      assert.equal("", tabs[i]:GetText() or "")
      assert.is_true(tabs[i].icon:IsShown())
      assert.equal(ns.K.TAB_ICON_W, tabs[i]:GetWidth())
    end
    assert.equal("Bags (2)", tabs[1].tooltipTitle)
    -- the four icon tabs fit at the minimum width
    assert.is_true(4 * ns.K.TAB_ICON_W + 6 + ns.K.PORTRAIT_W + 4 + ns.K.TAB_CLOSE <= ns.K.MIN_W)
    f:SetWidth(400)
    f:GetScript("OnSizeChanged")(f)
    assert.equal("Bags (2)", tabs[1]:GetText())
  end)

  it("only moves the slots while the window is resized, without refreshing every item", function()
    local ns = setup()
    ToggleAllBags(); H.runTimers()
    local f = ns.UI.frame
    local updates, footers = 0, 0
    local orig, origFooter = ns.UI.UpdateButton, ns.UI.UpdateFooter
    ns.UI.UpdateButton = function(...) updates = updates + 1; return orig(...) end
    ns.UI.UpdateFooter = function(...) footers = footers + 1; return origFooter(...) end
    f:SetWidth(f:GetWidth() + 40)
    f:GetScript("OnSizeChanged")(f)
    assert.equal(0, updates)
    assert.equal(0, footers)
    ns.UI:Relayout() -- a tab change, collapse or search still refreshes the items
    assert.is_true(updates > 0)
    assert.is_true(footers > 0)
    ns.UI.UpdateButton, ns.UI.UpdateFooter = orig, origFooter
  end)

  it("lays the window out a few times a second while the corner is dragged, then once at the end", function()
    local ns = setup()
    ToggleAllBags(); H.runTimers()
    local f = ns.UI.frame
    local grip
    for _, h in ipairs(H.frames) do
      if h:GetParent() == f and h:GetScript("OnDragStart") and h:GetScript("OnDragStop") and h ~= f.child then grip = h end
    end
    local n, orig = 0, ns.UI.Relayout
    ns.UI.Relayout = function(...) n = n + 1; return orig(...) end
    grip:GetScript("OnDragStart")(grip)
    for _ = 1, 10 do -- ten frames of drag in 0.1 s
      f:SetWidth(f:GetWidth() + 2)
      f:GetScript("OnSizeChanged")(f)
      f:GetScript("OnUpdate")(f, 0.01)
    end
    assert.equal(0, n)
    f:GetScript("OnUpdate")(f, 0.1)
    assert.equal(1, n)
    grip:GetScript("OnDragStop")(grip)
    assert.equal(2, n)
    f:SetWidth(f:GetWidth() + 2) -- not dragging: at once
    f:GetScript("OnSizeChanged")(f)
    assert.equal(3, n)
    ns.UI.Relayout = orig
  end)

  it("moves only by the title bar or the portrait, not by the background or the items", function()
    local ns = setup()
    local f = ns.UI.frame
    assert.is_nil(f:GetScript("OnDragStart"))
    assert.is_nil(ns.UI.child:GetScript("OnDragStart"))
    assert.equal(2, #f.moveHandles)
    for _, h in ipairs(f.moveHandles) do assert.is_truthy(h:GetScript("OnDragStart")) end
  end)

  it("moves the window with the cursor, keeping the grab offset, after a zoom too", function()
    local ns = setup()
    ToggleAllBags(); H.runTimers()
    local f = ns.UI.frame
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 300, 700)
    ns.UI:Zoom(-1)
    H.mouseX, H.mouseY, H.mouseDown = 350, 650, true -- 50 right of, 50 below the corner
    local handle = f.moveHandles[1]
    handle:GetScript("OnDragStart")(handle)
    H.mouseX, H.mouseY = 351, 650 -- one pixel: the window moves one pixel, no jump
    f:GetScript("OnUpdate")(f, 0.01)
    assert.equal(301, f:GetLeft())
    assert.equal(700, f:GetTop())
    H.mouseX, H.mouseY = 450, 500
    f:GetScript("OnUpdate")(f, 0.01)
    assert.equal(400, f:GetLeft())
    assert.equal(550, f:GetTop())
    H.mouseX = 5000 -- stays on the screen
    f:GetScript("OnUpdate")(f, 0.01)
    assert.equal(1920 - f:GetWidth(), f:GetLeft())
    H.mouseX, H.mouseDown = 450, false -- released elsewhere: the move ends and is saved
    f:GetScript("OnUpdate")(f, 0.01)
    assert.is_nil(ns.UI.moving)
    assert.same({ "TOPLEFT", "BOTTOMLEFT", 400, 550 }, ForeverBagsDB.settings.point)
  end)

  it("keeps a concealed game bag window off screen and away from the mouse", function()
    local ns = setup({ combined = true })
    ToggleAllBags(); H.runTimers()
    local cf = ContainerFrameCombinedBags
    assert.equal(0, cf._alpha)
    assert.is_false(cf._mouse)
    -- the game anchors it back on screen: sent off screen again
    cf:ClearAllPoints()
    cf:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -60, 100)
    local point, _, _, x, y = cf:GetPoint()
    assert.equal("TOPRIGHT", point)
    assert.equal(-5000, x)
    assert.equal(5000, y)
    ToggleAllBags(); H.runTimers()
    assert.equal(1, cf._alpha)
    assert.is_true(cf._mouse)
    cf:ClearAllPoints()
    cf:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -60, 100) -- not concealed: left alone
    assert.equal("BOTTOMRIGHT", (cf:GetPoint()))
    assert.is_truthy(ns)
  end)

  it("hides the keyring tab, and falls back to the bags tab, without a keyring", function()
    local ns = setup({ charDB = { tab = "keyring" } })
    ToggleAllBags(); H.runTimers()
    assert.is_false(ns.UI.frame.tabs[4]:IsShown())
    assert.equal("bags", ns.UI:Tab())
  end)

  it("puts the tabs above the frame's title bar art", function()
    local ns = setup()
    -- the template's border and title bar sit in child frames above the window
    local f = ns.UI.frame
    f.NineSlice = H.newFrame("Frame", nil, f); f.NineSlice:SetFrameLevel(500)
    f.TitleContainer = H.newFrame("Frame", nil, f); f.TitleContainer:SetFrameLevel(502)
    ns.UI:RaiseTabs()
    for _, b in ipairs(f.tabs) do assert.is_true(b:GetFrameLevel() > 502) end
  end)

  it("searches in every tab, whatever the open one", function()
    local ns = setup()
    ToggleAllBags(); H.runTimers()
    ns.UI:SetTab("quests")
    ns.UI.searchBox:SetText("peace")
    ns.UI:Relayout()
    local results = ns.UI:ShownCategories()[1]
    assert.equal("search", results.key)
    assert.equal(1, #results.slots)
    assert.equal(1, results.slots[1].bag)
  end)

  it("reopens on the tab left open", function()
    local ns = setup({ charDB = { tab = "quests" } })
    ToggleAllBags(); H.runTimers()
    assert.equal("quests", ns.UI:Tab())
    assert.same({ "quest" }, (function() local k = {} for i, c in ipairs(ns.UI:ShownCategories()) do k[i] = c.key end return k end)())
  end)

  it("turns the outline red in lock mode, then back to its own colour", function()
    local ns = setup()
    ToggleAllBags(); H.runTimers()
    local piece = ns.UI.frame.NineSlice._regions[1]
    ns.UI:SetLockMode(true)
    assert.same({ 0.9, 0.1, 0.1 }, piece._color)
    ns.UI:SetLockMode(false)
    assert.same({ 0.8, 0.7, 0.5 }, piece._color)
  end)

  it("freezes the layout for an item on the cursor, not for a spell", function()
    local ns = setup()
    ToggleAllBags(); H.runTimers()
    H.cursorSpell = 133
    assert.is_false(ns.UI:Frozen())
    H.cursorSpell, H.cursor = nil, 2
    assert.is_true(ns.UI:Frozen())
  end)

  it("uses the portrait frame and gives it the backpack portrait and no title", function()
    local ns = setup()
    assert.equal("PortraitFrameTemplate", ns.UI.look.template)
    assert.equal(ns.TEX.BACKPACK, ns.UI.frame._portrait)
    assert.equal("Interface\\Icons\\ui-hud-actionbar-bag", ns.TEX.BACKPACK)
    assert.equal("", ns.UI.frame._title)
  end)

  it("never writes the game button's bagID (it would taint right-click use)", function()
    setup()
    ToggleAllBags(); H.runTimers()
    local n = 0
    for _, f in ipairs(H.frames) do
      if f._template == "ContainerFrameItemButtonTemplate" then
        n = n + 1
        assert.is_nil(rawget(f, "bagID"))
        assert.equal(f.fbBag, f:GetParent():GetID()) -- the game reads the bag from the parent
      end
    end
    assert.is_true(n > 0)
  end)

  it("zooms by one column with the - and + buttons, and saves the size", function()
    local ns = setup()
    ToggleAllBags(); H.runTimers()
    local f = ns.UI.frame
    assert.is_nil(f.zoomIcon)
    local cols = ns.Layout.Grid(ns.UI.gridWidth, ForeverBagsDB.settings.slotSize, 2)
    f.zoomIn:GetScript("OnClick")(f.zoomIn)
    assert.equal(cols - 1, (ns.Layout.Grid(ns.UI.gridWidth, ForeverBagsDB.settings.slotSize, 2)))
    f.zoomOut:GetScript("OnClick")(f.zoomOut)
    f.zoomOut:GetScript("OnClick")(f.zoomOut)
    assert.equal(cols + 1, (ns.Layout.Grid(ns.UI.gridWidth, ForeverBagsDB.settings.slotSize, 2)))
  end)

  it("shows money with coin icons", function()
    local ns = setup()
    ToggleAllBags(); H.runTimers()
    assert.matches("12|TInterface\\MoneyFrame\\UI%-GoldIcon", ns.UI.frame.money:GetText())
    assert.matches("56|TInterface\\MoneyFrame\\UI%-CopperIcon", ns.UI.frame.money:GetText())
  end)

  it("handles the slash command", function()
    local ns = setup()
    SlashCmdList.FOREVERBAGS("size 99")
    assert.equal(37, ForeverBagsDB.settings.slotSize)
    SlashCmdList.FOREVERBAGS("size 30")
    assert.equal(30, ForeverBagsDB.settings.slotSize)
    SlashCmdList.FOREVERBAGS("")
    H.runTimers()
    assert.is_true(ns.UI.frame:IsShown())
    SlashCmdList.FOREVERBAGS("reset")
    assert.is_false(ForeverBagsDB.settings.point)
  end)
end)
