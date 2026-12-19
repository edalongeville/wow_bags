-- Shared helpers and constants: printing, error-safe API calls, textures, sizes. Loaded right
-- after the locales; every other file uses it.
local _, ns = ...

ns.UI = {} -- the window (Buttons.lua, Window.lua, View.lua)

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
function ns.Try(fn, ...)
  if type(fn) ~= "function" then return nil end
  return after(pcall(fn, ...))
end

-- An API function from its C_ namespace (retail-style clients), else the old global.
function ns.Container(name)
  return (C_Container and C_Container[name]) or _G[name]
end

function ns.ItemAPI(name)
  return (C_Item and C_Item[name]) or _G[name]
end

function ns.ItemIDFromLink(link)
  return link and tonumber(link:match("item:(%d+)")) or nil
end

-- A message in the game's red error area (top of the screen), else in the chat.
-- In combat the game refuses to move items: C_Container.PickupContainerItem and SortBags are
-- protected there (a call from an addon opens the "action blocked" popup), so we do not call them.
function ns.InCombat()
  return InCombatLockdown ~= nil and InCombatLockdown() and true or false
end

function ns.ShowError(msg)
  if UIErrorsFrame and UIErrorsFrame.AddMessage then
    UIErrorsFrame:AddMessage(msg, 1, 0.1, 0.1)
  else
    ns.Print(msg)
  end
end

-- Tooltip on hover: a title (or a function giving it) and an optional white text.
function ns.Tooltip(frame, title, text, anchor)
  frame:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, anchor or "ANCHOR_TOP")
    GameTooltip:SetText(type(title) == "function" and title() or title)
    if text then GameTooltip:AddLine(text, 1, 1, 1, true) end
    GameTooltip:Show()
  end)
  frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function ns.Now()
  return GetTime and GetTime() or 0
end

ns.TEX = {
  LOCK_ON = "Interface\\Buttons\\LockButton-Locked-Up",
  LOCK_OFF = "Interface\\Buttons\\LockButton-Unlocked-Up",
  HIGHLIGHT = "Interface\\Buttons\\ButtonHilight-Square",
  PLUS = "Interface\\Buttons\\UI-PlusButton-Up",
  MINUS = "Interface\\Buttons\\UI-MinusButton-Up",
  TAB_BAGS = "Interface\\Icons\\ui-hud-actionbar-bag",
  TAB_MATERIALS = "Interface\\Icons\\INV_Fabric_Linen_01",
  TAB_QUESTS = "Interface\\GossipFrame\\AvailableQuestIcon",
  KEYRING = "Interface\\ICONS\\ui-hud-actionbar-keyring", -- the game's keyring icon
  PLUS_DOWN = "Interface\\Buttons\\UI-PlusButton-Down",
  MINUS_DOWN = "Interface\\Buttons\\UI-MinusButton-Down",
  BACKPACK = "Interface\\Icons\\ui-hud-actionbar-bag", -- the game's own backpack icon (ContainerFrame.lua)
  EMPTY_SLOT = "Interface\\PaperDoll\\UI-Backpack-EmptySlot",
  QUEST_BANG = "Interface\\ContainerFrame\\UI-Icon-QuestBang",
  QUEST_BORDER = "Interface\\ContainerFrame\\UI-Icon-QuestBorder",
  BROOM = "Interface\\Icons\\INV_Pet_Broom",
}

-- Window sizes and colours.
ns.K = {
  PAD = 10,           -- inner margin
  TITLE_H = 66,       -- title bar + search row, above the items
  FOOTER_H = 34,      -- money bar, below the items
  SEARCH_Y = -36,     -- search row, from the top
  PORTRAIT_W = 58,    -- room taken by the portrait at the top left
  TAB_H = 18,         -- tabs in the title bar
  SCROLLBAR_W = 22,   -- room taken by the scroll bar, when there is one
  BASE = 37,          -- an item button's natural size; other sizes are made by scaling
  MIN_W = 260, MIN_H = 160, -- 260: the four icon tabs, the search row and the close button fit
  TAB_ICON_W = 30,    -- a tab shown as an icon
  TAB_CLOSE = 36,     -- room kept free at the right of the tabs for the close button
  SIZE_STEP = 0.15,   -- seconds between two layouts while the corner is dragged
  -- the lock texture has wide transparent margins: these sizes give a clearly visible padlock
  LOCK_BADGE = 26,    -- on an item (37 px button, scaled with it) and on the sell-junk cover
  LOCK_BUTTON = 30,   -- left of the search field
  LOCK_RED = { 0.9, 0.1, 0.1 }, -- lock mode: window outline and locked items' outline
  DIM = 0.55,         -- lock mode: brightness of the items that are not locked
  GOLD = { 1, 0.82, 0 },
}
