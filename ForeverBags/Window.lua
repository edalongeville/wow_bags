-- The window's frame and widgets: the default bags' look (portrait frame, outline and background
-- copied from the default bag window), tabs in the title bar, the search row (lock, search
-- field, +/-, sort), the scrolling content area, the money bar, the resize grip. What they show
-- and do is in View.lua.
local _, ns = ...
local L, UI, K, TEX = ns.L, ns.UI, ns.K, ns.TEX
local Categories = ns.Categories

------------------------------------------------------------------------------------------------
-- Look: the game's portrait frame, then the default bag window's outline and background copied
-- onto it, so it looks like the default bags whatever Forever draws them with. Falls back to a
-- plain dark frame. `UI.look` says what was used (/fbags dump).

local function NewWindow()
  for _, template in ipairs({ "PortraitFrameTemplate", "ButtonFrameTemplate" }) do
    local ok, f = pcall(CreateFrame, "Frame", "ForeverBagsFrame", UIParent, template)
    if ok and f then return f, template end
  end
  local f = CreateFrame("Frame", "ForeverBagsFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  if f.SetBackdrop then
    f:SetBackdrop({
      bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 16, edgeSize = 16,
      insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    f:SetBackdropColor(0.1, 0.07, 0.04, 0.9)
    f:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
  end
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 2, 2)
  return f, "backdrop"
end

local function CopyTexture(from, to)
  if type(from) ~= "table" or type(to) ~= "table" or not from.GetObjectType then return false end
  local atlas = from.GetAtlas and from:GetAtlas()
  if atlas and to.SetAtlas then
    to:SetAtlas(atlas)
  elseif from.GetTexture and from:GetTexture() then
    to:SetTexture(from:GetTexture())
  else
    return false
  end
  if from.GetVertexColor then to:SetVertexColor(from:GetVertexColor()) end
  if from.GetAlpha then to:SetAlpha(from:GetAlpha()) end
  return true
end

local function CopyDefaultLook(f, look)
  local src = _G.ContainerFrameCombinedBags or _G.ContainerFrame1
  if type(src) ~= "table" then return end
  local layout = type(src.NineSlice) == "table" and src.NineSlice.layoutType
  if layout and type(f.NineSlice) == "table" and NineSliceUtil and NineSliceUtil.ApplyLayoutByName then
    if ns.Try(function() NineSliceUtil.ApplyLayoutByName(f.NineSlice, layout) return true end) then
      look.layout = layout
    end
  end
  for _, key in ipairs({ "Bg", "Background" }) do
    if CopyTexture(src[key], f.Bg) then
      look.background = key
      break
    end
  end
end

-- The outline's pieces (NineSlice), or nil for the plain frame.
local function OutlinePieces(f)
  if type(f.NineSlice) ~= "table" or not f.NineSlice.GetRegions then return nil end
  return { f.NineSlice:GetRegions() }
end

-- Lock mode colours the outline red; no colour = the outline's own colour back.
function UI:SetOutlineColor(r, g, b)
  local f = self.frame
  local pieces = OutlinePieces(f)
  if pieces then
    if not self.outlineColor then -- the outline's own colour, read once before changing it
      local first = pieces[1]
      self.outlineColor = first and first.GetVertexColor and { first:GetVertexColor() } or { 1, 1, 1 }
    end
    local c = r and { r, g, b } or self.outlineColor
    for _, piece in ipairs(pieces) do
      if piece.SetVertexColor then piece:SetVertexColor(c[1], c[2], c[3]) end
    end
  elseif f.SetBackdropBorderColor then
    f:SetBackdropBorderColor(r or 0.6, g or 0.6, b or 0.6, 1)
  end
end

------------------------------------------------------------------------------------------------
-- Widgets

local function IconButton(parent, w, h)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, h)
  b:SetHighlightTexture(TEX.HIGHLIGHT, "ADD")
  return b
end

-- Tabs in the title bar, right of the portrait: text tabs, the open one in gold and underlined.
local function CreateTabs(f)
  f.tabs = {}
  for i, tab in ipairs(Categories.TABS) do
    local b = CreateFrame("Button", "ForeverBagsFrameTab" .. i, f)
    b:SetHeight(K.TAB_H)
    b:SetNormalFontObject("GameFontNormalSmall")
    b:SetHighlightFontObject("GameFontHighlightSmall")
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.bg:SetColorTexture(K.GOLD[1], K.GOLD[2], K.GOLD[3], 0.12)
    b.line = b:CreateTexture(nil, "ARTWORK")
    b.line:SetColorTexture(K.GOLD[1], K.GOLD[2], K.GOLD[3], 0.9)
    b.line:SetHeight(2)
    b.line:SetPoint("BOTTOMLEFT")
    b.line:SetPoint("BOTTOMRIGHT")
    if i == 1 then
      b:SetPoint("TOPLEFT", f, "TOPLEFT", K.PORTRAIT_W + 4, -3)
    else
      b:SetPoint("LEFT", f.tabs[i - 1], "RIGHT", 2, 0)
    end
    b:SetScript("OnClick", function()
      if PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB then
        ns.Try(PlaySound, SOUNDKIT.IG_CHARACTER_INFO_TAB)
      end
      UI:SetTab(tab)
    end)
    -- every tab has an icon, shown instead of the label when the window is too narrow for the
    -- labels; the keyring tab is always just its icon. The name and count are in the tooltip.
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(14, 14)
    b.icon:SetPoint("CENTER", 0, 1)
    b.icon:SetTexture(ns.TEX["TAB_" .. tab:upper()] or ns.TEX.KEYRING)
    b.iconOnly = tab == "keyring" or nil
    b:SetScript("OnEnter", function(self)
      if not self.compact then return end
      GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
      GameTooltip:SetText(self.tooltipTitle or "")
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b.tab = tab
    f.tabs[i] = b
  end
end

-- Search row, right of the portrait: lock | search field | +/- | sort (like the default bags).
local function CreateSearchRow(f, look)
  local lock = IconButton(f, K.LOCK_BUTTON, K.LOCK_BUTTON)
  lock:SetPoint("TOPLEFT", K.PORTRAIT_W, K.SEARCH_Y + 6)
  lock:SetNormalTexture(TEX.LOCK_OFF)
  lock:SetScript("OnClick", function() UI:SetLockMode(not UI.lockMode) end)
  ns.Tooltip(lock, L["Lock items"], L["LOCK_HELP"])
  f.lock = lock

  -- the game's bag cleanup; no button when the client has none
  local sort = IconButton(f, 26, 26)
  sort:SetPoint("TOPRIGHT", -K.PAD, K.SEARCH_Y + 4)
  local atlasOK = sort.SetNormalAtlas and ns.Try(function()
    sort:SetNormalAtlas("bags-button-autosort-up")
    sort:SetPushedAtlas("bags-button-autosort-down")
    return sort:GetNormalTexture() ~= nil
  end)
  if not atlasOK then sort:SetNormalTexture(TEX.BROOM) end
  sort:SetScript("OnClick", function() ns.SortBags() end)
  ns.Tooltip(sort, L["Sort bags"], L["SORT_HELP"])
  sort:SetShown(ns.CanSort())
  f.sort = sort

  local fold = IconButton(f, 18, 18)
  fold:SetPoint("RIGHT", sort:IsShown() and sort or f, sort:IsShown() and "LEFT" or "RIGHT", -6, 0)
  fold:SetNormalTexture(TEX.MINUS)
  fold:SetScript("OnClick", function() UI:ToggleAll() end)
  ns.Tooltip(fold, function() return UI:AnyExpanded() and L["Collapse all"] or L["Expand all"] end)
  f.fold = fold

  local box
  for _, t in ipairs({ "BagSearchBoxTemplate", "SearchBoxTemplate", "InputBoxTemplate" }) do
    local ok, b = pcall(CreateFrame, "EditBox", "ForeverBagsSearchBox", f, t)
    if ok and b then
      box = b
      look.search = t
      break
    end
  end
  box:SetHeight(20)
  box:SetAutoFocus(false)
  box:SetPoint("TOPLEFT", lock, "TOPRIGHT", 6, -4)
  box:SetPoint("RIGHT", fold, "LEFT", -8, 0)
  -- the game's search, set here whatever the template does (setting it twice is harmless)
  box:HookScript("OnTextChanged", function(eb)
    if C_Container and C_Container.SetItemSearch then
      ns.Try(C_Container.SetItemSearch, eb:GetText() or "")
    end
    UI:Relayout() -- show only the results (again when the game has marked the matches)
  end)
  box:HookScript("OnEscapePressed", function(eb) eb:ClearFocus() end)
  UI.searchBox = box
end

-- The scrolling content area. With an item on the cursor, a click or a drag release on an empty
-- part of the window puts it in the first free slot (drop anywhere): the content area takes the
-- mouse for that, and passes window drags on to the window.
local function CreateContent(f)
  local scroll = CreateFrame("ScrollFrame", "ForeverBagsScroll", f, "UIPanelScrollFrameTemplate")
  scroll.scrollBarHideable = 1
  scroll:SetPoint("TOPLEFT", K.PAD, -K.TITLE_H)
  scroll:SetPoint("BOTTOMRIGHT", -K.PAD, K.FOOTER_H)
  UI.scroll = scroll
  UI.scrollBar = scroll.ScrollBar or _G.ForeverBagsScrollScrollBar
  -- the scroll bar stays inside the content area, above the money bar: its arrow buttons (when it
  -- has them) sit outside the slider, so the slider is inset by their height
  local sb = UI.scrollBar
  if type(sb) == "table" then
    local arrows = sb.ScrollUpButton or _G.ForeverBagsScrollScrollBarScrollUpButton
    local inset = type(arrows) == "table" and 16 or 0
    sb:ClearAllPoints()
    sb:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 6, -inset)
    sb:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 6, inset)
  end

  local child = CreateFrame("Frame", nil, scroll)
  child:SetSize(1, 1)
  scroll:SetScrollChild(child)
  UI.child = child

  local function Drop() ns.PlaceCursorItem() end
  for _, area in ipairs({ f, child }) do
    area:EnableMouse(true)
    area:HookScript("OnMouseUp", function() UI:EndMove() end)
    area:HookScript("OnMouseUp", Drop)
    area:SetScript("OnReceiveDrag", Drop)
  end
end

-- The window moves only when dragged by its title bar (around the tabs) or its portrait (v0.15.5):
-- two invisible handles, raised above the template's parts and below the tabs (RaiseTabs).
local function CreateMoveHandles(f)
  local function Handle()
    local h = CreateFrame("Frame", nil, f)
    h:EnableMouse(true)
    h:RegisterForDrag("LeftButton")
    h:SetScript("OnDragStart", function() UI:BeginMove() end)
    h:SetScript("OnDragStop", function() UI:EndMove() end)
    h:SetScript("OnMouseUp", function() UI:EndMove() end)
    return h
  end
  local title = Handle()
  title:SetPoint("TOPLEFT", f, "TOPLEFT", K.PORTRAIT_W, 0)
  title:SetPoint("TOPRIGHT", f, "TOPRIGHT", -K.TAB_CLOSE, 0) -- the close button stays clickable
  title:SetHeight(K.TAB_H + 6)
  local portrait = Handle()
  local pc = f.PortraitContainer
  if type(pc) == "table" and pc.GetWidth then
    portrait:SetAllPoints(pc)
  else
    portrait:SetPoint("TOPLEFT", f, "TOPLEFT", -5, 7)
    portrait:SetSize(K.PORTRAIT_W + 4, K.PORTRAIT_W + 4)
  end
  f.moveHandles = { title, portrait }
end

-- Money bar at the bottom, in its own inset like the default bags: free slots (or the lock-mode
-- and drop messages) on the left, money on the right.
local function CreateMoneyBar(f)
  local ok, bar = pcall(CreateFrame, "Frame", nil, f, "InsetFrameTemplate3")
  if not ok or not bar then
    bar = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    if bar.SetBackdrop then
      bar:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", tile = true, tileSize = 16 })
      bar:SetBackdropColor(0, 0, 0, 0.5)
    end
  end
  bar:SetPoint("BOTTOMLEFT", K.PAD, 6)
  bar:SetPoint("BOTTOMRIGHT", -K.PAD, 6) -- full width: the scroll bar stops above it
  bar:SetHeight(K.FOOTER_H - 10)
  f.moneyBar = bar
  f.money = bar:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
  f.money:SetPoint("RIGHT", -8, 0)

  -- zoom: a - and a + button left of the money, one column more or less per click. They use the
  -- game's square minus / plus textures (clearly visible).
  local function Zoom(texUp, texDown, delta, title)
    local b = CreateFrame("Button", nil, bar)
    b:SetSize(16, 16)
    b:SetNormalTexture(texUp)
    b:SetPushedTexture(texDown)
    b:SetHighlightTexture(TEX.HIGHLIGHT, "ADD")
    b:SetScript("OnClick", function() UI:Zoom(delta) end)
    ns.Tooltip(b, title)
    return b
  end
  f.zoomIn = Zoom(TEX.PLUS, TEX.PLUS_DOWN, 1, L["Bigger slots"])
  f.zoomIn:SetPoint("RIGHT", f.money, "LEFT", -10, 0)
  f.zoomOut = Zoom(TEX.MINUS, TEX.MINUS_DOWN, -1, L["Smaller slots"])
  f.zoomOut:SetPoint("RIGHT", f.zoomIn, "LEFT", -2, 0)

  f.free = bar:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  f.free:SetPoint("LEFT", 8, 0)
  f.free:SetPoint("RIGHT", f.zoomOut, "LEFT", -8, 0) -- a long message ends with "…"
  f.free:SetJustifyH("LEFT")
  f.free:SetWordWrap(false)
end

local function CreateGrip(f)
  local grip = CreateFrame("Button", nil, f)
  grip:SetSize(16, 16)
  grip:SetPoint("BOTTOMRIGHT", -2, 2)
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
  -- Sizing starts when the mouse is dragged, not on the press: the corner follows the cursor
  -- from the first pixel, so a plain click (press and release in place) must not resize.
  grip:RegisterForDrag("LeftButton")
  local function stop()
    f:StopMovingOrSizing()
    if UI.sizing then
      UI.sizing, UI.sizeDirty = false, false
      if f:IsShown() then UI:Relayout(true) end -- the final layout, at the size kept
    end
    UI:SaveGeometry()
  end
  grip:SetScript("OnDragStart", function()
    UI.sizing, UI.sizeWait = true, 0
    f:StartSizing("BOTTOMRIGHT")
  end)
  grip:SetScript("OnDragStop", stop)
  grip:SetScript("OnMouseUp", stop) -- also ends a sizing whose release was missed
end

------------------------------------------------------------------------------------------------
-- Moving the window. Done here rather than with the game's StartMoving: after the slot size
-- changed (zoom), StartMoving made the window jump away from the cursor on the next drag
-- (v0.15.4). The window keeps the offset between its top left corner and the cursor found when
-- the drag starts, follows the cursor on each frame, stays on the screen, and is anchored
-- TOPLEFT to UIParent's BOTTOMLEFT.

local function CursorIn(f)
  local x, y = GetCursorPosition()
  local scale = f:GetEffectiveScale()
  return x / scale, y / scale
end

function UI:BeginMove()
  local f = self.frame
  if self.moving or not f then return end
  local x, y = CursorIn(f)
  self.moving = { dx = (f:GetLeft() or 0) - x, dy = (f:GetTop() or 0) - y }
end

function UI:MoveStep()
  local f, m = self.frame, self.moving
  if not m then return end
  local x, y = CursorIn(f)
  local w, h = f:GetWidth() or 0, f:GetHeight() or 0
  local ratio = UIParent:GetEffectiveScale() / f:GetEffectiveScale()
  local sw, sh = (UIParent:GetWidth() or w) * ratio, (UIParent:GetHeight() or h) * ratio
  local left = math.max(0, math.min(x + m.dx, sw - w))
  local top = math.max(h, math.min(y + m.dy, sh))
  f:ClearAllPoints()
  f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
end

function UI:EndMove()
  if not self.moving then return end
  self:MoveStep()
  self.moving = nil
  self:SaveGeometry()
end

------------------------------------------------------------------------------------------------

function UI:Create()
  local f, template = NewWindow()
  self.frame = f
  self.look = { template = template }
  f:SetFrameStrata("MEDIUM")
  f:SetToplevel(true)
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:SetResizable(true)
  f:EnableMouse(true)
  if f.SetResizeBounds then
    f:SetResizeBounds(K.MIN_W, K.MIN_H)
  elseif f.SetMinResize then
    f:SetMinResize(K.MIN_W, K.MIN_H)
  end

  -- portrait: the backpack, like the default bags; no title (the title bar holds the tabs)
  if f.SetPortraitToAsset then
    ns.Try(f.SetPortraitToAsset, f, TEX.BACKPACK)
  elseif f.portrait and SetPortraitToTexture then
    ns.Try(SetPortraitToTexture, f.portrait, TEX.BACKPACK)
  end
  if f.SetTitle then ns.Try(f.SetTitle, f, "") end
  if type(f.Bg) == "table" and f.Bg.SetAlpha then f.Bg:SetAlpha(0.9) end
  CopyDefaultLook(f, self.look)

  CreateTabs(f)
  CreateSearchRow(f, self.look)
  CreateContent(f)
  CreateMoveHandles(f)
  CreateMoneyBar(f)
  CreateGrip(f)
  self:RaiseTabs()

  -- While the corner is dragged, the layout follows at most every K.SIZE_STEP seconds (see the
  -- OnUpdate below) instead of on every frame; the grip's release lays it out once more.
  f:SetScript("OnSizeChanged", function()
    if not f:IsShown() then return end
    if UI.sizing then UI.sizeDirty = true else UI:Relayout(true) end
  end)
  f:SetScript("OnShow", function() UI:Rebuild() end)
  f:SetScript("OnHide", function()
    UI.moving = nil
    UI:SetLockMode(false)
    UI.pendingRebuild = false
    -- like the default bags: closing the bags clears the "new item" marks
    if C_NewItems and C_NewItems.ClearAll then ns.Try(C_NewItems.ClearAll) end
    -- closed by Escape or the close button: close the game's bags too, so they stay in step
    if ns.AnyBagOpen() and CloseAllBags then CloseAllBags() end
  end)
  -- deferred re-sort (see UI:Frozen): applied once nothing holds the layout still
  local wait = 0
  f:SetScript("OnUpdate", function(_, elapsed)
    if UI.moving then
      -- a release the window did not see (over another frame) ends the move too
      if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then UI:EndMove() else UI:MoveStep() end
    end
    if UI.sizing then
      UI.sizeWait = (UI.sizeWait or 0) + elapsed
      if UI.sizeDirty and UI.sizeWait >= K.SIZE_STEP then
        UI.sizeWait, UI.sizeDirty = 0, false
        UI:Relayout(true)
      end
    end
    if not UI.pendingRebuild then return end
    wait = wait + elapsed
    if wait < 0.2 then return end
    wait = 0
    if not UI:Frozen() then UI:Rebuild() end
  end)

  if UISpecialFrames then tinsert(UISpecialFrames, "ForeverBagsFrame") end
  self:RestoreGeometry()
  f:Hide()
end

function UI:RestoreGeometry()
  local f, s = self.frame, ns.db.settings
  f:SetSize(math.max(s.width, K.MIN_W), math.max(s.height, K.MIN_H)) -- a saved size from before the minimum
  f:ClearAllPoints()
  if s.point then
    f:SetPoint(s.point[1], UIParent, s.point[2], s.point[3], s.point[4])
  else
    f:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -60, 110)
  end
end

function UI:SaveGeometry()
  local f, s = self.frame, ns.db.settings
  s.width, s.height = math.floor(f:GetWidth() + 0.5), math.floor(f:GetHeight() + 0.5)
  local point, _, relativePoint, x, y = f:GetPoint()
  if point then s.point = { point, relativePoint, x, y } end
end

-- The frame template draws its border and title bar (NineSlice, title container, portrait) in
-- child frames above the window's own level: the tabs must be above them to be seen.
function UI:RaiseTabs()
  local f = self.frame
  local top = f:GetFrameLevel()
  for _, key in ipairs({ "NineSlice", "TitleContainer", "PortraitContainer", "TopTileStreaks", "Inset" }) do
    local part = f[key]
    if type(part) == "table" and type(part.GetFrameLevel) == "function" then
      top = math.max(top, part:GetFrameLevel() or 0)
    end
  end
  for _, h in ipairs(f.moveHandles or {}) do
    h:SetFrameLevel(top + 2)
  end
  for _, b in ipairs(f.tabs or {}) do
    b:SetFrameLevel(top + 5)
  end
end

-- For /fbags dump.
function UI:LookReport()
  local f, look = self.frame, self.look or {}
  local lines = {}
  for i, b in ipairs(f.tabs or {}) do
    lines[#lines + 1] = string.format("  tab %d: %s shown=%s level=%s width=%s", i, tostring(b:GetText()),
      tostring(b:IsShown()), tostring(b:GetFrameLevel()), tostring(b:GetWidth()))
  end
  local levels = {}
  for _, key in ipairs({ "NineSlice", "TitleContainer", "PortraitContainer" }) do
    local part = f[key]
    if type(part) == "table" and part.GetFrameLevel then levels[#levels + 1] = key .. "=" .. part:GetFrameLevel() end
  end
  lines[#lines + 1] = "  window level=" .. f:GetFrameLevel() .. " " .. table.concat(levels, " ")
  lines[#lines + 1] = "ours: template=" .. tostring(look.template) .. " layout=" .. tostring(look.layout)
    .. " background=" .. tostring(look.background) .. " search=" .. tostring(look.search)
  return lines
end
