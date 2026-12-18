-- Pure logic (no WoW API): where each category header and each slot goes in the window.
-- Unit-tested in spec/layout_spec.lua.
local _, ns = ...

local Layout = {}
ns.Layout = Layout

Layout.HEADER_H = 20 -- height of a category title
Layout.SPACING = 2   -- space between two slots
Layout.GAP = 8       -- space between two categories (the separator line is in the middle)

-- Columns and slot size for a width: as many columns of the preferred size as fit, then the
-- slots are stretched so the columns fill the width exactly (no empty space on the right).
function Layout.Grid(width, preferred, spacing)
  spacing = spacing or Layout.SPACING
  local cols = math.floor((width + spacing) / (preferred + spacing))
  if cols < 1 then cols = 1 end
  local size = (width + spacing) / cols - spacing
  return cols, size
end

-- Positions for the categories (Categories.Build) at this width.
-- Returns { cols, size, width, height, blocks = { {
--   cat, collapsed, headerY, separatorY (nil for the first), slots = { { rec, x, y } } } } }
-- with y growing downwards from the top of the content.
function Layout.Compute(cats, collapsed, width, preferred)
  local sp = Layout.SPACING
  local cols, size = Layout.Grid(width, preferred, sp)
  local y = 0
  local blocks = {}
  for i, cat in ipairs(cats) do
    local block = { cat = cat, collapsed = collapsed[cat.key] and true or false, slots = {} }
    if i > 1 then
      y = y + Layout.GAP
      block.separatorY = y - Layout.GAP / 2
    end
    block.headerY = y
    y = y + Layout.HEADER_H
    if not block.collapsed then
      local n = #cat.slots
      for j, rec in ipairs(cat.slots) do
        local col, row = (j - 1) % cols, math.floor((j - 1) / cols)
        block.slots[j] = { rec = rec, x = col * (size + sp), y = y + row * (size + sp) }
      end
      local rows = math.ceil(n / cols)
      if rows > 0 then y = y + rows * (size + sp) - sp end
    end
    blocks[i] = block
  end
  return { cols = cols, size = size, width = width, height = y, blocks = blocks }
end

-- The zoom buttons: one column less (delta = 1, bigger slots) or more (delta = -1, smaller slots)
-- than the grid has at this width, with the slots stretched to fill it exactly. Returns the new
-- preferred size (a hair under the exact slot size, so Grid gives that number of columns), or nil
-- when the slots would leave [minSize, maxSize] or no column can be removed.
function Layout.StepSize(width, preferred, delta, minSize, maxSize, spacing)
  spacing = spacing or Layout.SPACING
  local cols = Layout.Grid(width, preferred, spacing)
  local newCols = cols - delta
  if newCols < 1 then return nil end
  local size = (width + spacing) / newCols - spacing
  if size < minSize or size > maxSize then return nil end
  return size - 0.01
end

-- Compute at the full width; when that is taller than the visible height, compute again with
-- the scroll bar's width taken out, and say a scroll bar is needed (scroll = true).
function Layout.Fit(cats, collapsed, width, viewHeight, preferred, scrollbarWidth)
  local lay = Layout.Compute(cats, collapsed, width, preferred)
  if lay.height > viewHeight then
    lay = Layout.Compute(cats, collapsed, width - scrollbarWidth, preferred)
    lay.scroll = true
  end
  return lay
end
