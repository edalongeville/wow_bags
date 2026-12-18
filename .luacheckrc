-- luacheck configuration for the ForeverBags addon (Lua 5.1, as embedded in the WoW client).
std = "lua51"
max_line_length = 120
self = false -- methods are declared with ":" even when they do not use self

-- Globals the addon defines.
globals = {
  "ForeverBagsDB",     -- SavedVariables (account)
  "ForeverBagsCharDB", -- SavedVariablesPerCharacter
  "SlashCmdList",
  "SLASH_FOREVERBAGS1",
  "UISpecialFrames",   -- the window is added so Escape closes it
}

-- WoW API and global strings used (read only).
read_globals = {
  "BackdropTemplateMixin", "C_AddOns", "C_Container", "C_Item", "C_NewItems", "C_Timer", "CloseAllBags", "CooldownFrame_Set",
  "ClearCursor", "CreateFrame", "MerchantFrame", "Enum", "GameTooltip", "UIErrorsFrame", "GetCoinTextureString", "GetCursorInfo", "GetLocale", "GetTime", "GetMoney",
  "HandleModifiedItemClick", "IsModifiedClick", "ItemLocation", "NUM_BAG_SLOTS", "PanelTemplates_DeselectTab", "PanelTemplates_SelectTab", "PanelTemplates_TabResize",
  "PlaySound", "SOUNDKIT", "NineSliceUtil", "SetPortraitToTexture", "NUM_CONTAINER_FRAMES", "NUM_REAGENTBAG_SLOTS",
  "SetItemButtonCount", "SetItemButtonDesaturated", "SetItemButtonQuality", "SetItemButtonTexture",
  "TEXTURE_ITEM_QUEST_BANG", "TEXTURE_ITEM_QUEST_BORDER", "ToggleAllBags", "UIParent",
  "UpdateContainerFrameAnchors", "hooksecurefunc", "tinsert",
}

files["ForeverBags/Locales.lua"] = { max_line_length = false }

-- the specs stub the game's API, so they write the game's globals
files["spec/"] = { std = "+busted", globals = { "_G" }, allow_defined_top = true, max_line_length = 150,
  read_globals = { "ToggleAllBags", "ContainerFrame1", "ContainerFrame2", "ContainerFrameCombinedBags", "C_Container", "MerchantFrame", "SlashCmdList", "MerchantSellAllJunkButton" } }
