-- A stubbed WoW API, enough to load the addon files and drive them through events.
local M = {}

local FrameMethods = {}
M.noop = function() end
M.NOOP = {}
for _, name in ipairs({
  "EnableMouse", "RegisterForClicks", "RegisterForDrag", "SetAllPoints", "SetAutoFocus", "SetClampedToScreen",
  "SetColorTexture", "SetEnabled", "SetFrameStrata", "SetHighlightFontObject", "SetHighlightTexture",
  "SetJustifyH", "SetMovable", "SetNormalFontObject", "SetNormalTexture", "SetPushedTexture", "SetResizable",
  "SetScrollChild", "SetToplevel", "SetWordWrap", "SetTextColor", "StopMovingOrSizing", "StartSizing",
  "ClearFocus", "SetDrawLayer",
}) do M.NOOP[name] = true end
local function newFrame(kind, name, parent)
  local f = {
    _kind = kind, _name = name, _parent = parent, _scripts = {}, _shown = true, _width = 0, _height = 0,
    _points = {}, _id = 0, _alpha = 1, _scale = 1,
  }
  setmetatable(f, {
    __index = function(_, k)
      local m = FrameMethods[k]
      if m then return m end
      -- real widget methods whose effect the specs do not look at; anything else is missing,
      -- like on a plain frame of the game (a template's parts are added by CreateFrame below)
      if M.NOOP[k] then return M.noop end
    end,
  })
  if name then _G[name] = f end
  M.frames[#M.frames + 1] = f
  return f
end
M.newFrame = newFrame

function FrameMethods.SetScript(self, n, fn) self._scripts[n] = fn end
function FrameMethods.GetScript(self, n) return self._scripts[n] end
function FrameMethods.HookScript(self, n, fn)
  local prev = self._scripts[n]
  self._scripts[n] = prev and function(...) prev(...); fn(...) end or fn
end
function FrameMethods.RegisterEvent(self, e)
  if e == "UNKNOWN_EVENT" then error("unknown event") end
  M.events[e] = self
end
function FrameMethods.EnableMouse(self, on) self._mouse = on and true or false end
function FrameMethods.UnregisterEvent(self, e) if M.events[e] == self then M.events[e] = nil end end
function FrameMethods.Show(self)
  local was = self._shown
  self._shown = true
  if not was and self._scripts.OnShow then self._scripts.OnShow(self) end
end
function FrameMethods.Hide(self)
  local was = self._shown
  self._shown = false
  if was and self._scripts.OnHide then self._scripts.OnHide(self) end
end
function FrameMethods.SetShown(self, v) if v then self:Show() else self:Hide() end end
function FrameMethods.IsShown(self) return self._shown end
function FrameMethods.SetID(self, id) self._id = id end
function FrameMethods.GetID(self) return self._id end
function FrameMethods.GetName(self) return self._name end
function FrameMethods.GetParent(self) return self._parent end
function FrameMethods.SetSize(self, w, h)
  self._width, self._height = w, h
  if self._scripts.OnSizeChanged then self._scripts.OnSizeChanged(self, w, h) end
end
function FrameMethods.SetWidth(self, w) self._width = w end
function FrameMethods.SetHeight(self, h) self._height = h end
function FrameMethods.GetWidth(self) return self._width end
function FrameMethods.GetHeight(self) return self._height end
function FrameMethods.SetPoint(self, ...)
  self._points[#self._points + 1] = { ... }
  local point, _, rel, x, y = ...
  if point == "TOPLEFT" and rel == "BOTTOMLEFT" then self._left, self._top = x, y end
end
-- screen position, in the frame's units (the window move uses it); 1:1 with the screen here
function FrameMethods.GetLeft(self) return self._left or 100 end
function FrameMethods.GetTop(self) return self._top or 600 end
function FrameMethods.GetEffectiveScale() return 1 end
function FrameMethods.ClearAllPoints(self) self._points = {} end
function FrameMethods.GetPoint(self) local p = self._points[1]; if p then return p[1], p[2], p[3], p[4], p[5] end end
function FrameMethods.SetText(self, t) self._text = t end
function FrameMethods.GetTextWidth(self) return #(self._text or "") * 6 end
function FrameMethods.GetFontString(self)
  self._fontString = self._fontString or newFrame("FontString", nil, self)
  return self._fontString
end
function FrameMethods.GetNormalTexture(self)
  self._normal = self._normal or newFrame("Texture", nil, self)
  return self._normal
end
function FrameMethods.SetAtlas(self, a) self._atlas = a end
function FrameMethods.GetAtlas(self) return self._atlas end
function FrameMethods.SetVertexColor(self, r, g, b) self._color = { r, g, b } end
function FrameMethods.GetVertexColor(self) local c = self._color or { 1, 1, 1 } return c[1], c[2], c[3] end
function FrameMethods.GetRegions(self) return unpack(self._regions or {}) end
function FrameMethods.GetText(self) return self._text end
function FrameMethods.SetTexture(self, t) self._texture = t end
function FrameMethods.SetAlpha(self, a) self._alpha = a end
function FrameMethods.SetScale(self, s) self._scale = s end
function FrameMethods.SetFrameLevel(self, l) self._level = l end
function FrameMethods.GetFrameLevel(self) return self._level or 1 end
function FrameMethods.IsMouseOver(self) return self._mouseOver or false end
function FrameMethods.CreateTexture(self) return newFrame("Texture", nil, self) end
function FrameMethods.CreateFontString(self) return newFrame("FontString", nil, self) end
function FrameMethods.SetVerticalScroll(self, v) self._scrollV = v end
function FrameMethods.StartMoving() end

-- bags: { [bag] = { size = n, family = 0, name = "...", items = { [slot] = info table } } }
function M.load(opts)
  opts = opts or {}
  M.frames, M.events, M.timers, M.printed, M.errors, M.cursor, M.cursorSpell = {}, {}, {}, {}, {}, nil, nil
  local bags = opts.bags or {}
  M.bags = bags

  _G.ForeverBagsDB, _G.ForeverBagsCharDB = opts.db, opts.charDB
  -- windows a previous test may have opened
  for _, name in ipairs({ "MerchantFrame", "BankFrame", "TradeFrame", "MailFrame", "AuctionFrame",
    "AuctionHouseFrame", "MerchantSellAllJunkButton", "ContainerFrameCombinedBags" }) do
    _G[name] = nil
  end
  _G.SlashCmdList = {}
  _G.UISpecialFrames = {}
  _G.UIParent = newFrame("Frame", "UIParent")
  _G.UIParent:SetSize(1920, 1080)
  M.mouseX, M.mouseY, M.mouseDown = 0, 0, false
  _G.GetCursorPosition = function() return M.mouseX, M.mouseY end
  _G.IsMouseButtonDown = function() return M.mouseDown end
  _G.NUM_BAG_SLOTS = 4
  _G.Enum = opts.reagentBag and { BagIndex = { ReagentBag = 5 } } or nil
  _G.NUM_CONTAINER_FRAMES = 13
  _G.GetLocale = function() return opts.locale or "enUS" end
  _G.print = function(...) M.printed[#M.printed + 1] = table.concat({ ... }, " ") end
  _G.tinsert = table.insert
  _G.GetMoney = function() return 123456 end
  M.now = 100
  _G.GetTime = function() return M.now end
  _G.GetCoinTextureString = function(c) return c .. "c" end
  _G.GetCursorInfo = function()
    if M.cursor then return "item", M.cursor, "[locked thing]" end
    if M.cursorSpell then return "spell", M.cursorSpell end
  end
  _G.ClearCursor = function() M.cursor = nil end
  M.combat = false
  _G.InCombatLockdown = function() return M.combat end
  _G.UIErrorsFrame = { AddMessage = function(_, msg) M.errors[#M.errors + 1] = msg end }
  _G.hooksecurefunc = function(a, b, c)
    local t, name, fn = _G, a, b
    if type(a) == "table" then t, name, fn = a, b, c end
    local orig = t[name]
    t[name] = function(...) local r = { orig(...) }; fn(...); return unpack(r) end
  end
  M.clearedNew = 0
  _G.C_NewItems = { ClearAll = function() M.clearedNew = M.clearedNew + 1 end }
  _G.C_Timer = { After = function(_, fn) M.timers[#M.timers + 1] = fn end }
  _G.CreateFrame = function(kind, name, parent, template)
    if template == "ContainerFrameItemButtonTemplate" and kind == "ItemButton" and opts.noItemButtonType then
      error("unknown frame type")
    end
    local f = newFrame(kind, name, parent)
    f._template = template
    if template == "ContainerFrameItemButtonTemplate" then
      f.NewItemTexture = newFrame("Texture", nil, f) -- shown, like a glowing new item
      f.newitemglowAnim = { playing = true, Stop = function(a) a.playing = false end }
      f.icon = newFrame("Texture", nil, f)
      f.SetMatchesSearch = function(b, matches) b._matches = matches end
    end
    if template == "PortraitFrameTemplate" then
      -- the outline (two pieces, in the template's own colour), background, title and portrait
      f.NineSlice = newFrame("Frame", nil, f)
      f.NineSlice._regions = { newFrame("Texture", nil, f.NineSlice), newFrame("Texture", nil, f.NineSlice) }
      for _, piece in ipairs(f.NineSlice._regions) do piece._color = { 0.8, 0.7, 0.5 } end
      f.Bg = newFrame("Texture", nil, f)
      f.SetTitle = function(frame, t) frame._title = t end
      f.SetPortraitToAsset = function(frame, t) frame._portrait = t end
    end
    if template == "UIPanelScrollFrameTemplate" then f.ScrollBar = newFrame("Slider", nil, f) end
    return f
  end
  _G.SetItemButtonTexture = function(b, t) b._icon = t end
  _G.SetItemButtonCount = function(b, c) b._count = c end
  _G.SetItemButtonDesaturated = function(b, d) b._desat = d end
  _G.SetItemButtonQuality = function(b, q) b._quality = q end
  _G.CooldownFrame_Set = function() end
  _G.CloseAllBags = function()
    if opts.combined then _G.ContainerFrameCombinedBags:Hide(); _G.ContainerFrame2:Hide() end
    for i = 1, 13 do local cf = _G["ContainerFrame" .. i]; if cf:IsShown() and cf:GetID() <= 4 then cf:Hide() end end
  end
  _G.ToggleAllBags = function()
    if opts.combined then
      local cb = _G.ContainerFrameCombinedBags
      local open = not cb:IsShown()
      cb:SetShown(open)
      if opts.reagentBag then -- retail opens the reagent bag in its own window
        local rf = _G.ContainerFrame2
        if open then rf:SetID(5); rf:Show() else rf:Hide() end
      end
      return
    end
    local open = _G.ContainerFrame1:IsShown()
    for i = 1, 5 do
      local cf = _G["ContainerFrame" .. i]
      if open then cf:Hide() else cf:SetID(i - 1); cf:Show() end
    end
  end
  _G.UpdateContainerFrameAnchors = function() end
  if opts.combined then
    local cb = newFrame("Frame", "ContainerFrameCombinedBags", _G.UIParent)
    cb._shown = false
    cb._id = 0
  end
  for i = 1, 13 do
    local cf = newFrame("Frame", "ContainerFrame" .. i, _G.UIParent)
    cf._shown = false
  end

  _G.C_Container = {
    GetContainerNumSlots = function(bag) return bags[bag] and bags[bag].size or 0 end,
    GetContainerNumFreeSlots = function(bag)
      local b = bags[bag]
      if not b then return 0, 0 end
      local used = 0
      for _ in pairs(b.items or {}) do used = used + 1 end
      return b.size - used, b.family or 0
    end,
    GetBagName = function(bag) return bags[bag] and bags[bag].name end,
    GetContainerItemInfo = function(bag, slot)
      local b = bags[bag]
      return b and b.items and b.items[slot]
    end,
    GetContainerItemQuestInfo = function(bag, slot)
      local i = bags[bag] and bags[bag].items and bags[bag].items[slot]
      return { isQuestItem = i and i._quest or false, questID = i and i._questID, isActive = i and i._questActive or false }
    end,
    GetContainerItemCooldown = function() return 0, 0, 1 end,
    PickupContainerItem = function(bag, slot)
      local b = bags[bag]
      local i = b and b.items and b.items[slot]
      if M.cursor and not i and b then -- drop the held item in this empty slot
        b.items = b.items or {}
        b.items[slot] = M.info(M.cursor)
        M.cursor = nil
        return
      end
      if i then M.cursor = i.itemID end
    end,
  }
  -- items by id: { classID, subclassID, quality, ilvl, sellPrice, name }
  local db = opts.items or {}
  _G.C_Item = {
    GetItemInfoInstant = function(id)
      local d = db[id]
      if d then return id, "", "", "", 0, d.classID, d.subclassID or 0 end
    end,
    GetItemSpell = function(ref)
      local id = type(ref) == "number" and ref or tonumber(tostring(ref):match("item:(%d+)"))
      local d = db[id]
      if d and d.spell then return d.spell, 1 end
    end,
    GetItemInfo = function(ref)
      local id = type(ref) == "number" and ref or tonumber(tostring(ref):match("item:(%d+)"))
      local d = db[id]
      if d and not d.uncached then return d.name, ref, d.quality, d.ilvl or 1, 1, "", "", 1, "", 0, d.sellPrice or 0 end
    end,
  }

  local ns = {}
  local toc = io.open("ForeverBags/ForeverBags.toc"):read("*a")
  for file in toc:gmatch("\n([%w_]+%.lua)") do
    local chunk = assert(loadfile("ForeverBags/" .. file))
    chunk("ForeverBags", ns)
  end
  M.ns = ns
  return ns
end

function M.fire(event, ...)
  local f = M.events[event]
  if f then f._scripts.OnEvent(f, event, ...) end
end

function M.runTimers()
  for _ = 1, 10 do
    local t = M.timers
    if #t == 0 then return end
    M.timers = {}
    for _, fn in ipairs(t) do fn() end
  end
end

-- A container item info for item id, as C_Container.GetContainerItemInfo returns it.
function M.info(id, extra)
  local i = { iconFileID = 100 + id, stackCount = 1, itemID = id, hyperlink = "|Hitem:" .. id .. "|h[x]|h", isBound = false }
  for k, v in pairs(extra or {}) do i[k] = v end
  return i
end

return M
