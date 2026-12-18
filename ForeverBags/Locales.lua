-- Strings shown in game. English is the base; French overrides it on a French client.
local _, ns = ...

local L = setmetatable({}, { __index = function(_, k) return k end })
ns.L = L

local base = {
  ["Bags"] = "Bags",
  ["Quest items"] = "Quest items",
  ["Bound gear"] = "Bound gear",
  ["Tradable gear"] = "Tradable gear",
  ["Consumables"] = "Consumables",
  ["Materials"] = "Materials",
  ["Ammunition"] = "Ammunition",
  ["Other"] = "Other",
  ["Trash"] = "Trash",
  ["Empty slots"] = "Empty slots",
  ["Special bag"] = "Special bag",
  ["Free: %d/%d"] = "Free: %d/%d",
  ["Slot size set to %d."] = "Slot size set to %d.",
  ["Slot size must be between %d and %d."] = "Slot size must be between %d and %d.",
  ["Window position and size reset."] = "Window position and size reset.",
  ["Debug %s."] = "Debug %s.",
  ["on"] = "on",
  ["off"] = "off",
  ["HELP"] = "/fbags: open or close the bags. /fbags size <24-64>: preferred slot size. "
    .. "/fbags reset: reset the window's position and size. /fbags status: diagnostics. /fbags debug: toggle debug messages.",
}

local frFR = {
  ["Bags"] = "Sacs",
  ["Quest items"] = "Objets de quête",
  ["Bound gear"] = "Équipement lié",
  ["Tradable gear"] = "Équipement échangeable",
  ["Consumables"] = "Consommables",
  ["Materials"] = "Matériaux",
  ["Ammunition"] = "Munitions",
  ["Other"] = "Divers",
  ["Trash"] = "Camelote",
  ["Empty slots"] = "Emplacements libres",
  ["Special bag"] = "Sac spécial",
  ["Free: %d/%d"] = "Libres : %d/%d",
  ["Slot size set to %d."] = "Taille des emplacements : %d.",
  ["Slot size must be between %d and %d."] = "La taille des emplacements doit être comprise entre %d et %d.",
  ["Window position and size reset."] = "Position et taille de la fenêtre réinitialisées.",
  ["Debug %s."] = "Débogage %s.",
  ["on"] = "activé",
  ["off"] = "désactivé",
  ["HELP"] = "/fbags : ouvrir ou fermer les sacs. /fbags size <24-64> : taille souhaitée des emplacements. "
    .. "/fbags reset : réinitialiser la position et la taille de la fenêtre. /fbags status : diagnostic. /fbags debug : messages de débogage.",
}

for k, v in pairs(base) do L[k] = v end
local locale = type(GetLocale) == "function" and GetLocale() or "enUS"
if locale == "frFR" then
  for k, v in pairs(frFR) do L[k] = v end
end
