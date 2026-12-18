-- Pure logic (no WoW API): which stack to move next to merge partial stacks.
-- Unit-tested in spec/stacks_spec.lua.
local _, ns = ...

local Stacks = {}
ns.Stacks = Stacks

-- Two stacks can merge when they are the same item (same link when known, else the same ID).
local function Key(item)
  return item.link or item.itemID
end

-- slots: as Categories.Build takes them (item.count, item.maxStack, item.link / itemID).
-- Returns { from = rec, to = rec } (move the smallest partial stack onto the fullest partial stack
-- of the same item), or nil when no two partial stacks of an item are left.
function Stacks.NextMove(slots)
  local partial, order = {}, {}
  for _, rec in ipairs(slots) do
    local item = rec.item
    local max = item and tonumber(item.maxStack)
    if item and max and max > 1 and (item.count or 1) < max and Key(item) then
      local k = Key(item)
      if not partial[k] then
        partial[k] = {}
        order[#order + 1] = k
      end
      table.insert(partial[k], rec)
    end
  end
  for _, k in ipairs(order) do
    local list = partial[k]
    if #list >= 2 then
      table.sort(list, function(a, b)
        if a.item.count ~= b.item.count then return a.item.count > b.item.count end
        if a.bag ~= b.bag then return a.bag < b.bag end
        return a.slot < b.slot
      end)
      return { from = list[#list], to = list[1] }
    end
  end
  return nil
end
