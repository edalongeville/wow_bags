local ns = {}
assert(loadfile("ForeverBags/Money.lua"))("ForeverBags", ns)
local Money = ns.Money

local G, S, C = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t", "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t",
  "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t"

describe("Money.Format", function()
  it("shows each unit with its coin icon", function()
    assert.equal("14" .. G .. " 43" .. S .. " 85" .. C, Money.Format(144385))
  end)

  it("keeps lower zero units once a higher one is shown", function()
    assert.equal("2" .. G .. " 0" .. S .. " 5" .. C, Money.Format(20005))
    assert.equal("3" .. S .. " 0" .. C, Money.Format(300))
  end)

  it("shows copper alone below one silver, and 0 copper for nothing", function()
    assert.equal("42" .. C, Money.Format(42))
    assert.equal("0" .. C, Money.Format(0))
    assert.equal("0" .. C, Money.Format(nil))
  end)

  it("takes an icon size", function()
    assert.matches("UI%-CopperIcon:12:12:2:0", Money.Format(1, 12))
  end)
end)
