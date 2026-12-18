-- Strings shown in game. English is the base; French overrides it on a French client.
local _, ns = ...

local L = setmetatable({}, { __index = function(_, k) return k end })
ns.L = L

local base = {
  ["Bags"] = "Bags",
  ["Locked"] = "Locked",
  ["Bigger slots"] = "Bigger slots",
  ["Smaller slots"] = "Smaller slots",
  ["Quests"] = "Quests",
  ["Keyring"] = "Keyring",
  ["Click to put it in a free slot"] = "Click to put it in a free slot",
  ["No free slot."] = "No free slot.",
  ["Not possible in combat."] = "Not possible in combat.",
  ["Collapse all"] = "Collapse all",
  ["Expand all"] = "Expand all",
  ["Results"] = "Results",
  ["Sort bags"] = "Sort bags",
  ["SORT_HELP"] = "The game's bag cleanup, like the default bags' button: merges stacks and puts items in their special bags.",
  ["Quest starters"] = "Quest starters",
  ["Usable quest items"] = "Usable quest items",
  ["Sell all junk is blocked"] = "Sell all junk is blocked",
  ["SELL_JUNK_BLOCKED"] = "You carry a locked grey item (%s): selling all junk would sell it too. "
    .. "Unlock it, or sell the other grey items one by one.",
  ["Lock items"] = "Lock items",
  ["LOCK_HELP"] = "Click the lock, then click items to lock or unlock them. Locked items cannot be sold, "
    .. "traded, mailed or auctioned until unlocked. Click the lock again to finish.",
  ["Lock mode: click items to lock or unlock them."] = "Lock mode: click items to lock or unlock them.",
  ["%s is locked: unlock it to sell or trade it."] = "%s is locked: unlock it to sell or trade it.",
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
    .. "/fbags reset: reset the window's position and size. /fbags sort: sort and merge stacks. /fbags status, /fbags dump: diagnostics. /fbags debug: toggle debug messages.",
}

local frFR = {
  ["Bags"] = "Sacs",
  ["Locked"] = "Verrouillés",
  ["Bigger slots"] = "Emplacements plus grands",
  ["Smaller slots"] = "Emplacements plus petits",
  ["Quests"] = "Quêtes",
  ["Click to put it in a free slot"] = "Cliquez pour le poser dans un emplacement libre",
  ["No free slot."] = "Aucun emplacement libre.",
  ["Not possible in combat."] = "Impossible en combat.",
  ["Collapse all"] = "Tout replier",
  ["Expand all"] = "Tout déplier",
  ["Results"] = "Résultats",
  ["Sort bags"] = "Trier les sacs",
  ["SORT_HELP"] = "Le rangement du jeu, comme le bouton des sacs par défaut : regroupe les piles et range les objets dans leurs sacs spéciaux.",
  ["Quest starters"] = "Débutent une quête",
  ["Usable quest items"] = "Objets de quête utilisables",
  ["Sell all junk is blocked"] = "Vente de la camelote bloquée",
  ["SELL_JUNK_BLOCKED"] = "Vous portez un objet gris verrouillé (%s) : tout vendre le vendrait aussi. "
    .. "Déverrouillez-le, ou vendez les autres objets gris un par un.",
  ["Lock items"] = "Verrouiller des objets",
  ["LOCK_HELP"] = "Cliquez sur le cadenas, puis sur des objets pour les verrouiller ou les déverrouiller. Un objet "
    .. "verrouillé ne peut être ni vendu, ni échangé, ni envoyé par courrier, ni mis aux enchères. "
    .. "Cliquez de nouveau sur le cadenas pour terminer.",
  ["Lock mode: click items to lock or unlock them."] = "Mode verrouillage : cliquez sur des objets pour les verrouiller ou les déverrouiller.",
  ["%s is locked: unlock it to sell or trade it."] = "%s est verrouillé : déverrouillez-le pour le vendre ou l'échanger.",
  ["Quest items"] = "Objets de quête",
  ["Bound gear"] = "Équipement lié",
  ["Tradable gear"] = "Équipement échangeable",
  ["Consumables"] = "Consommables",
  ["Materials"] = "Matériaux",
  ["Keyring"] = "Trousseau",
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
    .. "/fbags reset : réinitialiser la position et la taille de la fenêtre. /fbags sort : trier et regrouper les piles. /fbags status, /fbags dump : diagnostic. /fbags debug : messages de débogage.",
}

for k, v in pairs(base) do L[k] = v end
local locale = type(GetLocale) == "function" and GetLocale() or "enUS"
if locale == "frFR" then
  for k, v in pairs(frFR) do L[k] = v end
end
