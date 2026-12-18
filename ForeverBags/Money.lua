-- Pure logic (no WoW API): money as the default bags show it, numbers followed by the gold,
-- silver and copper coin icons. Unit-tested in spec/money_spec.lua.
local _, ns = ...

local Money = {}
ns.Money = Money

Money.GOLD = "Interface\\MoneyFrame\\UI-GoldIcon"
Money.SILVER = "Interface\\MoneyFrame\\UI-SilverIcon"
Money.COPPER = "Interface\\MoneyFrame\\UI-CopperIcon"

local function Icon(texture, size)
  return string.format("|T%s:%d:%d:2:0|t", texture, size, size)
end

-- "14 [g] 43 [s] 85 [c]": units from the highest non-zero one down to copper (so 14 g 0 s 5 c
-- keeps its "0 [s]"), copper alone for less than one silver, "0 [c]" for nothing.
-- size: icon size in pixels (default 0 = the text's height).
function Money.Format(copper, size)
  copper = math.max(0, math.floor(tonumber(copper) or 0))
  size = size or 0
  local gold = math.floor(copper / 10000)
  local silver = math.floor(copper / 100) % 100
  local cop = copper % 100
  local parts = {}
  if gold > 0 then
    parts[#parts + 1] = gold .. Icon(Money.GOLD, size)
  end
  if gold > 0 or silver > 0 then
    parts[#parts + 1] = silver .. Icon(Money.SILVER, size)
  end
  parts[#parts + 1] = cop .. Icon(Money.COPPER, size)
  return table.concat(parts, " ")
end
