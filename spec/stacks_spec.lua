local ns = {}
assert(loadfile("ForeverBags/Stacks.lua"))("ForeverBags", ns)
local Stacks = ns.Stacks

local function rec(bag, slot, id, count, max, link)
  return { bag = bag, slot = slot, item = { itemID = id, count = count, maxStack = max, link = link } }
end

-- Simulates the game: dropping `from` on `to` fills `to`, the rest stays in `from`.
local function apply(move)
  local room = move.to.item.maxStack - move.to.item.count
  local n = math.min(room, move.from.item.count)
  move.to.item.count = move.to.item.count + n
  move.from.item.count = move.from.item.count - n
  if move.from.item.count == 0 then move.from.item = nil end
end

local function merge(slots)
  for _ = 1, 100 do
    local move = Stacks.NextMove(slots)
    if not move then return end
    apply(move)
  end
  error("did not finish")
end

local function counts(slots)
  local out = {}
  for _, r in ipairs(slots) do if r.item then out[#out + 1] = r.item.count end end
  table.sort(out, function(a, b) return a > b end)
  return out
end

describe("Stacks.NextMove", function()
  it("moves the smallest partial stack onto the fullest one", function()
    local slots = { rec(0, 1, 7, 15, 20), rec(0, 2, 7, 2, 20), rec(1, 1, 7, 10, 20) }
    local move = Stacks.NextMove(slots)
    assert.equal(slots[2], move.from)
    assert.equal(slots[1], move.to)
  end)

  it("merges 20/20/20/15/10/2 of a 20-stack item into 20/20/20/20/7", function()
    local slots = {
      rec(0, 1, 7, 20, 20), rec(0, 2, 7, 20, 20), rec(0, 3, 7, 20, 20),
      rec(0, 4, 7, 15, 20), rec(1, 1, 7, 10, 20), rec(1, 2, 7, 2, 20),
    }
    merge(slots)
    assert.same({ 20, 20, 20, 20, 7 }, counts(slots))
  end)

  it("never merges different items, unstackable items or links that differ", function()
    assert.is_nil(Stacks.NextMove({ rec(0, 1, 7, 5, 20), rec(0, 2, 8, 5, 20) }))
    assert.is_nil(Stacks.NextMove({ rec(0, 1, 9, 1, 1), rec(0, 2, 9, 1, 1) }))
    assert.is_nil(Stacks.NextMove({ rec(0, 1, 7, 5, 20, "a"), rec(0, 2, 7, 5, 20, "b") }))
    assert.is_nil(Stacks.NextMove({ rec(0, 1, 7, 5, nil), rec(0, 2, 7, 5, nil) })) -- max unknown
  end)

  it("returns nil when every item has at most one partial stack", function()
    assert.is_nil(Stacks.NextMove({ rec(0, 1, 7, 20, 20), rec(0, 2, 7, 3, 20), { bag = 0, slot = 3 } }))
  end)
end)
