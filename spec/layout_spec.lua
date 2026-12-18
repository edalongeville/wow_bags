local ns = {}
assert(loadfile("ForeverBags/Layout.lua"))("ForeverBags", ns)
local Layout = ns.Layout

local function cat(key, n)
  local slots = {}
  for i = 1, n do slots[i] = { bag = 0, slot = i } end
  return { key = key, slots = slots }
end

describe("Layout.Grid", function()
  it("fills the width exactly", function()
    for _, w in ipairs({ 200, 333, 384, 517.5 }) do
      local cols, size = Layout.Grid(w, 37, 2)
      assert.is_true(cols >= 1)
      assert.is_near(w, cols * size + (cols - 1) * 2, 1e-9)
      assert.is_true(size >= 37 and size < 37 * 2 + 2)
    end
  end)

  it("keeps one column when even one slot does not fit", function()
    local cols, size = Layout.Grid(20, 37, 2)
    assert.equal(1, cols)
    assert.equal(20, size)
  end)
end)

describe("Layout.Compute", function()
  it("stacks headers and rows, with a separator between categories", function()
    local lay = Layout.Compute({ cat("a", 5), cat("b", 2) }, {}, 2 * 37 + 2, 37)
    assert.equal(2, lay.cols)
    local a, b = lay.blocks[1], lay.blocks[2]
    assert.equal(0, a.headerY)
    assert.is_nil(a.separatorY)
    assert.same({ 0, 20 }, { a.slots[1].x, a.slots[1].y })
    assert.same({ 39, 20 }, { a.slots[2].x, a.slots[2].y })
    assert.same({ 0, 20 + 2 * 39 }, { a.slots[5].x, a.slots[5].y })
    -- 3 rows: 20 + 3*37 + 2*2 = 135, then the gap
    assert.equal(135 + Layout.GAP, b.headerY)
    assert.equal(135 + Layout.GAP / 2, b.separatorY)
    assert.equal(b.headerY + 20 + 37, lay.height)
  end)

  it("shows only the title of a collapsed category", function()
    local lay = Layout.Compute({ cat("a", 5), cat("b", 2) }, { a = true }, 76, 37)
    assert.is_true(lay.blocks[1].collapsed)
    assert.equal(0, #lay.blocks[1].slots)
    assert.equal(20 + Layout.GAP, lay.blocks[2].headerY)
  end)
end)

describe("Layout.Fit", function()
  it("takes the scroll bar's width out only when the content is too tall", function()
    local cats = { cat("a", 40) }
    local short = Layout.Fit(cats, {}, 400, 10000, 37, 22)
    assert.is_nil(short.scroll)
    assert.equal(400, short.width)
    local tall = Layout.Fit(cats, {}, 400, 100, 37, 22)
    assert.is_true(tall.scroll)
    assert.equal(378, tall.width)
    assert.is_near(378, tall.cols * tall.size + (tall.cols - 1) * 2, 1e-9)
  end)
end)

describe("Layout.StepSize", function()
  it("gives one column less (bigger) or more (smaller), still filling the width", function()
    local width = 400
    local cols = Layout.Grid(width, 37, 2) -- 10
    local bigger = Layout.StepSize(width, 37, 1, 24, 64)
    assert.equal(cols - 1, (Layout.Grid(width, bigger, 2)))
    local smaller = Layout.StepSize(width, 37, -1, 24, 64)
    assert.equal(cols + 1, (Layout.Grid(width, smaller, 2)))
    local c, size = Layout.Grid(width, smaller, 2)
    assert.is_near(width, c * size + (c - 1) * 2, 1e-9)
  end)

  it("stops at the size limits and at one column", function()
    assert.is_nil(Layout.StepSize(400, 37, -1, 37, 64))     -- smaller than 37 refused
    assert.is_nil(Layout.StepSize(400, 60, 1, 24, 64))      -- 6 -> 5 columns would be 78 px
    assert.is_nil(Layout.StepSize(30, 30, 1, 1, 1000))      -- already one column
  end)
end)
