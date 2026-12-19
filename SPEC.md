# ForeverBags: specification

A World of Warcraft: Forever addon (Interface 16001) that replaces the default bag windows with a single window. The window shows the bag contents sorted into titled, collapsible categories. It is distributed through the MyForeverJourney companion, not CurseForge.

Status markers: *(v0.1.0)* is implemented, *(later)* is agreed but not built yet.

## Window

- One window replaces the backpack, bags 1-4 *(v0.1.0)* and, on clients that have one, the reagent bag slot (`Enum.BagIndex.ReagentBag`, *Sac de composants*) *(v0.1.2)*. It opens and closes on every path the game uses for its own bags: the B key, the bag buttons, and automatic opening at a vendor, mailbox, bank or auction house. The game's bag windows still open and close as usual, but they are invisible, moved off screen and ignore the mouse; if the game anchors one back on screen it is sent off screen again *(v0.15.6; before, an invisible game window back on screen caught clicks and drags over ours and picked items up)*. Our window is open exactly while one of them is open, so the two never get out of step. Both the classic per-bag windows (`ContainerFrame1..N`) and the retail-style combined bags window (`ContainerFrameCombinedBags`) are handled *(v0.1.1)*.
- Bank bags keep the game's own windows *(v0.1.0)*; so does the keyring's own window (its key binding), the keyring being also shown in a tab *(v0.13.0)*. Managing the bank is *(later)*.
- **Look** *(v0.6.0)*: like the default bags. The window is the game's portrait frame (`PortraitFrameTemplate`, else `ButtonFrameTemplate`, else a plain dark frame): a portrait at the top left with the game's own backpack icon (`ui-hud-actionbar-bag`, the one ContainerFrame.lua gives the backpack *(v0.13.1; before: `Button-Backpack-Up`)*), a title bar with the tabs and the close button. The default bag window's outline (its `NineSlice` layout) and background (`Bg`) are copied onto it at load, so it matches whatever Forever draws the default bags with. The background is slightly transparent. `/fbags dump` lists the default bag window's parts and what was copied, to fix the look if needed.
- **Search row** *(v0.6.0)*, under the title bar, right of the portrait: the lock button, the search field, the +/- button *(v0.7.0)*, then the sort button (as in the default bags). The search uses the game's bag search (`C_Container.SetItemSearch`: the game marks the items that do not match); without it, the item name is matched. While the field holds text, the window shows **only the matching items**, in one category "Results (n)" (*Résultats*), in the usual category and item order: no other category, no empty slot, not collapsible. Clearing the field brings the categories back *(v0.6.1)*.
- **Money bar** *(v0.6.0)*: at the bottom, in its own inset, across the window's full width (the scroll bar stops above it *(v0.12.0)*): the free/total slots on the left, then the zoom buttons, then the money on the right. Money is shown like the default bags: each unit followed by its gold, silver or copper coin icon, from the highest non-zero unit down to copper (`14 [g] 0 [s] 5 [c]`; copper alone below one silver) *(v0.2.0)*. The trash value uses the same format.
- The window can be moved by dragging any empty area, and resized from the bottom-right grip. Position and size are saved account-wide. While the corner is dragged, the slots follow at most every 0.15 s and are laid out once more when it is released *(v0.15.3)*. While the window is resized, only the slots and category titles move: the items, the totals and the money bar are not refreshed again, since nothing in them changed *(v0.15.2; before, every frame of the drag refreshed every item and the frame rate fell from about 120 to about 60)*. The window is moved only by dragging its title bar (around the tabs) or its portrait *(v0.15.5; before, also by its background)*; the addon moves it itself (the cursor keeps its place on the window, the window stays on the screen, its top left corner is saved) instead of the game's StartMoving, which after a zoom made the window jump away from the cursor *(v0.15.4)*. The resize grip (bottom right corner) starts resizing when dragged, not on the press: a plain click does nothing *(v0.15.1; before, the press alone snapped the corner to the cursor and resized the window)*. The window cannot be made narrower than 260 px *(v0.14.0)*, so the tabs, the search row and the close button always fit (a saved narrower size is raised to it). Escape and the close button close it, together with the game's bags *(v0.1.0)*.
- Slot size *(v0.1.0)*: the player sets a preferred slot size (`/fbags size <24-64>`, default 37 px). The window uses as many columns of that size as fit its width, then stretches the slots so the columns fill the width exactly, with no empty space on the right.
- **Zoom buttons** *(v0.12.0)*: in the money bar, left of the money: a − and a + button using the game's square minus / plus button textures, which stay clearly visible at this size *(v0.12.3; 0.12.2 added a magnifier icon in front of them, which was dropped as useless, 0.12.1 drew a tiny gold mark on two magnifiers, 0.12.0 used the 3D model viewer's zoom atlases)*. "Smaller slots" / "Bigger slots": each click removes or adds one column, and the slots are stretched to fill the width exactly (`Layout.StepSize`), so every click changes the grid. The new size becomes the preferred slot size (saved account-wide), so resizing the window keeps about that size. Nothing happens past the 24-64 px limits.
- A vertical scroll bar appears only when the content is taller than the window. Its width is then taken out of the width before the grid is computed *(v0.1.0)*.

## Categories

**Tabs** *(v0.10.0)*: three fixed tabs (a fourth, the keyring, when the client has one *(v0.13.0)*) sit in the title bar, at the left, just right of the bag portrait *(v0.10.1; they first hung under the window and looked out of place)*. They are text tabs: the open one in gold, on a faint gold background, underlined in gold; the others in grey. Each is labelled with its number of items. Order: Bags, Materials, Quests *(v0.10.3)*. The window has no centred title any more, since the tabs say what is shown:

- **Bags** (*Sacs*): every category not listed below: Locked, gear, Consumables, Ammunition, Other, Trash, Empty slots.
- **Materials** (*Matériaux*): Locked, Materials, and the special bags' free slots (those bags only take materials).
- **Narrow window** *(v0.14.0)*: the tabs show their labels ("Bags (26)") only when they fit between the portrait and the close button; otherwise every tab becomes an icon, with its name and count in a tooltip: the backpack (`ui-hud-actionbar-bag`), linen cloth (`INV_Fabric_Linen_01`), the yellow quest "!" (`AvailableQuestIcon`) and the keyring. The keyring tab is always an icon. Checked at each layout, so it follows the resizing live; 260 px is enough for four icon tabs.
- **Keyring** *(v0.13.0)*: a fourth tab, last, shown only when the client has a keyring (`C_ActionBar.ShouldShowKeyring`, bag `-2` = `KEYRING_CONTAINER`, size from `GetContainerNumSlots` or `GetKeyRingSize`). The tab is the game's keyring icon (`ui-hud-actionbar-keyring`) without a label, dimmed when not open; its tooltip says "Keyring (n)". It holds one category, *Keyring* (*Trousseau*), with the keyring's items only: its free slots are not shown *(v0.13.2)*. The keyring is not one of the bags the addon sorts: it is left out of the Free count, of the sort button and of "drop anywhere"; its items are never classified or locked into other categories. Search still finds them. Without a keyring the tab is hidden, and a saved "keyring" tab opens on Bags.
- **Quests** (*Quêtes*): Locked, Usable quest items, Quest starters, Quest items.

A locked item goes to the tab of the category it would have if it were not locked, in that tab's own **Locked** category, shown first there *(v0.11.0; before, every locked item was in the Bags tab)*.

The tab left open is the one shown when the bags reopen (per character). The search looks in every tab: while searching, the results show whatever the open tab. Dropping a held item (see [Drop anywhere](#drop-anywhere)) works from every tab and always uses the first free slot. The +/- button collapses or expands the categories of the open tab only. The tabs are fixed; choosing which category goes in which tab is not planned.

A **+/-** button in the search row collapses every category of the open tab when at least one is open (it shows −), else expands them all (it shows +); it does nothing while searching *(v0.7.0)*.

Each category is titled `Title (<number of slots>)` (for a special bag: its total number of slots) and holds exactly the slots of the items it contains. It has a +/- toggle: clicking the title collapses or expands it. The collapsed state is saved **per character** *(v0.1.0)*. A horizontal line separates categories. A category is shown only when at least one slot belongs to it.

Inside a category, items are sorted by quality (best first), type, item level, name, then stack size. The categories of the Materials tab (Materials, its Locked) are sorted by name instead, case ignored, then stack size *(v0.15.7)*.

Display order:

1. **Locked** (*Verrouillés*): the locked items of the tab (see [Locked items](#locked-items) and the tabs above)
2. **Usable quest items** (*Objets de quête utilisables*) *(v0.9.0)*: quest items (Quest item class, or marked as a quest item by the game) that have a "Use:" effect (`GetItemSpell` gives a spell)
3. **Quest starters** (*Débutent une quête*) *(v0.3.0)*: items that start a quest the character has not accepted yet (`GetContainerItemQuestInfo` gives a quest ID that is not active; the "!" on the icon). Once the quest is accepted, an item that is kept moves to Quest items
4. **Quest items** (*Objets de quête*): the Quest item class, or any item the game marks as a quest item or as one that starts a quest
5. **Bound gear** (*Équipement lié*): weapons and armour that are soulbound
6. **Tradable gear** (*Équipement échangeable*): weapons and armour that are not soulbound, unbound BoE included
7. **Consumables** (*Consommables*): the Consumable and Reagent classes (potions, food, scrolls, spell reagents)
8. **Materials** (*Matériaux*): the game's "Trade Goods" item class (*Artisanat*), i.e. crafting materials such as ore, bars, herbs, cloth and leather Also every item whose tooltip says "Crafting Reagent" (*Composant d'artisanat*, the `isCraftingReagent` return of `GetItemInfo`), even when its class is another one, e.g. the Light Feather (class Reagent) *(v0.12.3)*.
9. **Ammunition** (*Munitions*): the Projectile class, wherever it sits, followed by the free slots of the quivers and ammo pouches, so a hunter sees at a glance how many slots to refill; its title counts the ammo and those free slots *(v0.15.7)*
10. **Other** (*Divers*): the catch-all, so every item always has a category (recipes, keys, containers, hearthstone, miscellaneous, and items not in the client cache yet)
11. **Trash** (*Camelote*): every grey (Poor quality) item, grey gear included. The title line also shows the total vendor sell price of its contents, with stacks counted *(v0.15.0: every category that can be sold shows it, see below)*

**Sell values** *(v0.15.0)*: the title line of gear (bound and tradable), consumables, materials, ammunition, other and trash shows the total vendor sell price of its contents, stacks counted, on the right, in coins; nothing when it is 0. Not shown for locked items (kept on purpose), quest items, the keyring, the special bags' free slots, the empty slots or the search results. It is the vendor price: auction value is another matter.
12. **One category per special bag**, in bag order, named after the bag: its free slots only (see below) *(v0.4.0)*
13. **Empty slots** (*Emplacements libres*): every empty slot of the normal bags, always last

When an item matches several rules, the first match wins: Locked > Usable quest item > Quest starter > Quest > Trash > Ammunition > Gear > Materials > Consumables > Other.

### Special bags

A bag whose item family is not 0 (quiver, ammo pouch, herb bag, enchanting bag, soul bag…) gets its own category, named after the bag, near the end: after Trash, just before *Empty slots* *(v0.4.0)*.

- The items stored in a special bag go to their own category, like any other item (a herb in a herb bag is in Materials). This avoids having materials split between Materials and the bag's category.
- The bag's category holds **only its free slots**: those slots can only take that kind of item, so they are shown with the bag rather than in *Empty slots*.
- Its title shows the bag's **total number of slots**, free or not: `Sac de composants en étoffe runique (14)`.
- It is not shown when the bag is full (no free slot) *(v0.5.0)*.
- Exception: a quiver or ammo pouch (item family with the arrows bit 1 or the bullets bit 2) gets no category of its own: its free slots go to *Ammunition* *(v0.15.7)*.
- Two special bags with the same name share one category, and their sizes add up *(v0.1.0)*. The reagent bag is always a special bag, even when the client reports family 0 for it, because its slots only take reagents *(v0.1.2)*.

### Order inside a category

Quality (best first), then item class and subclass, then item level (highest first), then name, then stack size (biggest first). Bag and slot break ties, so the order is stable *(v0.1.0)*.

## Locked items

*(v0.2.0)*

- A lock button, left of the search field, turns **lock mode** on and off. In lock mode the window's outline turns red (and back to its own colour afterwards *(v0.11.1)*), locked items get a red outline and the other items are greyed out (desaturated and darkened) so the locked ones stand out *(v0.4.1)*, and the bottom bar says, in red, "Lock mode: click items to lock or unlock them." (*Mode verrouillage : cliquez sur des objets…*) in place of the free slots; a message too long for the bar ends with "…" *(v0.10.1)*. Clicking an item locks it, and clicking a locked item unlocks it. Empty slots are not affected. Lock mode ends when the lock button is clicked again or the window closes. Items keep their place during lock mode, and the window re-sorts as soon as it ends, even with the mouse over it *(v0.6.2)* (see [Stable layout](#stable-layout)).
- A lock applies to the **item ID**: every copy of that item is locked, in any slot. Locks are saved **per character** (`ForeverBagsCharDB.locked`).
- Locked items go to a **Locked** category, shown first in the tab of their own category (a locked material in the Materials tab, a locked quest item in the Quests tab, anything else in the Bags tab), whatever bag they are in *(v0.11.0)*. Every locked item shows a small lock badge in its top-right corner.
- **Protection:** while a vendor, trade, mail or auction window is open, a click on a locked item in our window is caught and does nothing except show "<item> is locked: unlock it to sell or trade it." in the error area. Picking up a locked item by any other path while such a window is open is undone at once (post-hook on `PickupContainerItem`), and a locked item already on the cursor when such a window opens is put back. Outside those windows, locked items can be used, equipped and moved as usual.
- **The game's "sell all junk" button** *(v0.2.1)*: the vendor window's button (`MerchantSellAllJunkButton`) sells every grey item from the server, locked or not. While the bags hold a locked grey item, a cover of ours sits over that button: darkened, with a lock badge, a tooltip, and a click that only shows "You carry a locked grey item (<item>): selling all junk would sell it too. Unlock it, or sell the other grey items one by one." The cover follows locks, bag changes and vendor page changes (`MerchantFrame_Update`). The game's button itself is never disabled or changed, to avoid tainting it. `/fbags status` says whether the button was found and the cover is shown.
- **Limits:** the protection covers this window, picked-up items and the game's sell-all-junk button. Another addon's automatic selling (it calls `UseContainerItem` or `C_MerchantFrame.SellAllJunkItems` directly) cannot be stopped. Deleting an item is not blocked.

## Drop anywhere

*(v0.8.0)* With an item on the cursor (a split stack, an item from the bank, the mailbox or a trade, or an item picked up in the bags), a click or a drag release on a category title or any empty part of the window puts it in the **first free slot**: the normal bags first (backpack, then bags 1-4), then the special bags (the game refuses an item that does not fit there). Clicking a title with an item on the cursor only drops it, the category is not collapsed. While an item is on the cursor, the bottom bar says "Click to put it in a free slot" in place of the free slots. With no free slot left, "No free slot." is shown in the error area. The dropped item then joins its category at once (see [Stable layout](#stable-layout)).

**In combat** *(v0.14.1)*: the game's item moves are protected there, so "drop anywhere" and the sort button (and `/fbags sort`) do nothing but show "Not possible in combat." (*Impossible en combat.*), and the item stays on the cursor. A call would only open the game's "action blocked" popup. Dropping an item on a slot itself still works, that being the game's own handling.

**Buttons made before combat** *(v0.14.2)*: every slot's item button is created at login, at each bag change and when a combat ends (`UI.PreloadButtons`), never in combat, so a button is never made during a fight: one made then is not initialised properly by the game, and its right-click use (`UseContainerItem`, to equip or use an item) is refused as "action blocked" (reported twice, with the taint log naming `ContainerFrameItemButton_OnClick`). This is the fix other bag addons use; it was not proven to be the only cause. A slot first needed during a fight (logging in mid-combat) still gets its button then, because showing the item matters more.

## Sort button

*(v0.5.0)* The button right of the search field (also `/fbags sort`) runs the game's own bag cleanup, `C_Container.SortBags`, the function behind the default bags' cleanup button: it merges partial stacks, puts items in their special bags and tidies the bags. Where items sit in the bags does not matter to this window, which sorts by itself. Nothing is ever sorted or merged without a click. When the client has no `C_Container.SortBags`, there is no sort button *(v0.6.0: the addon's own stack-merging fallback was removed)*.

- A sort is asked for, so the window re-sorts as the items move, even with the mouse over it: for 3 seconds after the click, extended by 1.5 s at each bag change. Holding an item or lock mode still freeze the layout *(v0.5.1)*.

## Stable layout

Re-sorting the grid while the player is clicking would move items under the cursor. For example, right-clicking trash at a vendor would sell a different item on each click. So the layout is **frozen** *(v0.1.0)* while any of these is true:

- the mouse is over the window (not right after a click on the sort button, see [Sort button](#sort-button), and not for 1 second after an item leaves the cursor, a split stack or a moved item dropped in the bags: the player moved it on purpose, so it joins its category at once *(v0.6.2)*)
- an item is held on the cursor (an item only: a spell or anything else on the cursor does not freeze it *(v0.11.1)*)
- lock mode is on

A vendor, bank, trade, mail or auction window no longer freezes the layout *(v0.9.1, owner decision: it made the window feel stuck)*. The mouse rule is enough: right-click selling happens with the mouse over the window, so nothing moves under the cursor, and the window re-sorts once the mouse leaves it.

While the layout is frozen, every slot keeps its place and only its contents update: a sold item leaves an empty slot where it was, and a new item appears in the slot it landed in. The window re-sorts within about 0.2 s once nothing holds it frozen. Collapsing a category, resizing the window and reopening the window always lay it out again.

## Commands

`/fbags` (open or close), `/fbags size <24-64>`, `/fbags reset` (position and size), `/fbags sort` (sort and merge stacks), `/fbags status` (the bag windows the addon found, whether they are hooked and shown, the number of bag slots; for diagnosing in game), `/fbags dump` (the default bag window's parts and what our window copied), `/fbags debug`.

## Implementation notes

- Files, in load order *(v0.11.1)*:
  - `Locales.lua`: in-game strings.
  - `Util.lua`: shared helpers (`ns.Try`, API lookup, error message, tooltip) and the window's sizes, colours and textures.
  - `Money.lua`, `Categories.lua`, `Layout.lua`: pure Lua, no game API, unit-tested.
  - `Bags.lua`: reading the bags through `C_Container` / `C_Item` (older globals as fallback), free slots, drop anywhere.
  - `Locks.lua`: locked items and their protection, including the sell-all-junk cover.
  - `GameBags.lua`: hiding the game's bag windows and following them.
  - `Buttons.lua`: item buttons.
  - `Window.lua`: the frame and its widgets.
  - `View.lua`: what the window shows and when: tabs, search, layout, lock mode, the stable-layout rules.
  - `Core.lua`: saved settings, events, `/fbags`.
- Item buttons are the game's own `ContainerFrameItemButtonTemplate`, one per real (bag, slot), each parented to a holder frame whose ID is its bag. The addon never writes the button's `bagID` field: the game's `GetBagID()` returns it first, and a value written by an addon taints the protected `C_Container.UseContainerItem` called on right-click, which the game then refuses (`ADDON_ACTION_FORBIDDEN`, found in game on 0.11.1). Without it, the game takes the bag from the holder's ID *(v0.11.2)*. Using the game's button means clicking, dragging, tooltips, selling, linking and splitting stacks behave as in the default bags. Other slot sizes come from scaling the button. If the template cannot be created, a plain item button with the same click handling is used instead.
- The game's button glows on items the client marks "new" (retail-style clients mark every item new at login). The window does not highlight new items yet: the glow (`NewItemTexture`, `BattlepayItemTexture`) and its animations are kept hidden, and closing the window clears the new-item marks (`C_NewItems.ClearAll`), as the default bags do *(v0.3.2)*. `/fbags status` reports how many glows are still shown.
- Every game API call goes through `ns.Try`, because Forever blocks some APIs (MyForeverJourney found the combat log blocked). A failing call only leaves a value out.

## To check in game

- Using and equipping items from our buttons, in and out of combat (taint, protected actions).
- That the game's hidden bag windows never show or catch clicks, and that bank bags still open where they should.
- Whether `isBound` is filled in by `C_Container.GetContainerItemInfo` on Forever (else `C_Item.IsBound` is used).

## Later

Bank, a "sell all trash" button at vendors, highlighting new items, a bag-swap bar, and reordering, renaming or user-defined categories.
