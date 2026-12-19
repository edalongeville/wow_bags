-- The game's own bag windows (ContainerFrame1..N, the combined bags window). They keep working as
-- usual (B key, bag buttons, opening at a vendor, the mailbox, the bank…), but those showing our
-- bags are made invisible and moved off screen. Our window is open exactly while one of them is
-- open, so every way the game opens and closes bags drives ours. Bank bags and the keyring keep
-- the game's windows.
local _, ns = ...

-- The retail-style client can show every bag in one combined window: always ours to replace.
local function Combined(cf)
  return cf == _G.ContainerFrameCombinedBags
    or (type(cf.IsCombinedBagContainer) == "function" and ns.Try(cf.IsCombinedBagContainer, cf))
end

local function Managed(cf)
  if Combined(cf) then return true end
  local id = cf:GetID()
  return id and ns.IS_BAG[id] or false
end

-- Every bag window the client has: ContainerFrame1..N, the frames listed by the container
-- manager (retail-style clients) and the combined bags window. Each frame once.
local function ContainerFrames()
  local list, seen = {}, {}
  local function add(cf)
    if type(cf) == "table" and cf.IsShown and not seen[cf] then
      seen[cf] = true
      list[#list + 1] = cf
    end
  end
  for i = 1, (NUM_CONTAINER_FRAMES or 13) do add(_G["ContainerFrame" .. i]) end
  local container = _G.ContainerFrameContainer
  if type(container) == "table" and type(container.ContainerFrames) == "table" then
    for _, cf in ipairs(container.ContainerFrames) do add(cf) end
  end
  add(_G.ContainerFrameCombinedBags)
  return list
end

function ns.AnyBagOpen()
  for _, cf in ipairs(ContainerFrames()) do
    if cf:IsShown() and Managed(cf) then return true end
  end
  return false
end

-- A concealed window is invisible but still shown, so it must also stay off screen and ignore the
-- mouse: when the game anchored it back on screen (its own layout code), its invisible item
-- buttons sat over our window and caught clicks and drags, which picked items up (v0.15.6). Any
-- later SetPoint by the game sends it off screen again.
local concealed, placing = {}, false
local function Conceal(cf)
  concealed[cf] = true
  cf:SetAlpha(0)
  if cf.SetClampedToScreen then cf:SetClampedToScreen(false) end
  if cf.EnableMouse then cf:EnableMouse(false) end
  placing = true
  cf:ClearAllPoints()
  cf:SetPoint("TOPRIGHT", UIParent, "TOPLEFT", -5000, 5000)
  placing = false
end

local function Reveal(cf)
  concealed[cf] = nil
  cf:SetAlpha(1)
  if cf.EnableMouse then cf:EnableMouse(true) end
end

local function ConcealOpen()
  for _, cf in ipairs(ContainerFrames()) do
    if cf:IsShown() then
      if Managed(cf) then Conceal(cf) else Reveal(cf) end
    end
  end
end

local syncQueued = false
local function Sync()
  syncQueued = false
  ConcealOpen()
  local f = ns.UI.frame
  local open = ns.AnyBagOpen()
  if open and not f:IsShown() then
    f:Show()
  elseif not open and f:IsShown() then
    f:Hide()
  end
end

local function QueueSync()
  if syncQueued then return end
  syncQueued = true
  -- next frame: a toggle hides and shows several frames in a row, act on where it ends
  if C_Timer and C_Timer.After then C_Timer.After(0, Sync) else Sync() end
end

local hooked = {}
local function HookContainerFrames()
  for _, cf in ipairs(ContainerFrames()) do
    if not hooked[cf] then
      hooked[cf] = true
      cf:HookScript("OnShow", function(self)
        if Managed(self) then Conceal(self) else Reveal(self) end
        QueueSync()
      end)
      cf:HookScript("OnHide", function(self)
        Reveal(self)
        QueueSync()
      end)
      hooksecurefunc(cf, "SetPoint", function(self)
        if concealed[self] and not placing then Conceal(self) end
      end)
    end
  end
end

-- At login: hook the bag windows, and every function that opens or closes bags (to hook the
-- windows created later and follow them).
function ns.HookGameBags()
  HookContainerFrames()
  if type(UpdateContainerFrameAnchors) == "function" then
    hooksecurefunc("UpdateContainerFrameAnchors", ConcealOpen)
  end
  for _, name in ipairs({ "ToggleAllBags", "OpenAllBags", "CloseAllBags", "ToggleBackpack", "OpenBackpack",
    "CloseBackpack", "ToggleBag", "OpenBag", "CloseBag" }) do
    if type(_G[name]) == "function" then
      hooksecurefunc(name, function()
        HookContainerFrames()
        QueueSync()
      end)
    end
  end
  QueueSync()
end

-- Opens or closes the bags the way the game does, so its windows and ours stay in step.
function ns.Toggle()
  if type(ToggleAllBags) == "function" then
    ToggleAllBags()
  else
    local f = ns.UI.frame
    f:SetShown(not f:IsShown())
  end
end

-- For /fbags status.
function ns.GameBagsStatus()
  local lines = {}
  for _, cf in ipairs(ContainerFrames()) do
    lines[#lines + 1] = string.format("  %s id=%s shown=%s managed=%s hooked=%s concealed=%s left=%s top=%s",
      tostring(cf:GetName()), tostring(cf:GetID()), tostring(cf:IsShown()), tostring(Managed(cf) and true or false),
      tostring(hooked[cf] or false), tostring(concealed[cf] or false),
      tostring(cf.GetLeft and math.floor((cf:GetLeft() or 0) + 0.5)),
      tostring(cf.GetTop and math.floor((cf:GetTop() or 0) + 0.5)))
  end
  return lines
end
