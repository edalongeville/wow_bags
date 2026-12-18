# ForeverBags: specification

A World of Warcraft: Forever addon (Interface 16001) that replaces the default bag windows with a single window. The window shows the bag contents sorted into titled, collapsible categories. It is distributed through the MyForeverJourney companion, not CurseForge.

Status markers: *(v0.1.0)* is implemented, *(later)* is agreed but not built yet.

## Window

- One window replaces the backpack, bags 1-4 *(v0.1.0)* and, on clients that have one, the reagent bag slot (`Enum.BagIndex.ReagentBag`, *Sac de composants*) *(v0.1.2)*. It opens and closes on every path the game uses for its own bags: the B key, the bag buttons, and automatic opening at a vendor, mailbox, bank or auction house. The game's bag windows still open and close as usual, but they are invisible and moved off screen. Our window is open exactly while one of them is open, so the two never get out of step. Both the classic per-bag windows (`ContainerFrame1..N`) and the retail-style combined bags window (`ContainerFrameCombinedBags`) are handled *(v0.1.1)*.
- Bank bags and the keyring keep the game's own windows *(v0.1.0)*. Managing the bank is *(later)*.
- The window can be moved by dragging any empty area, and resized from the bottom-right grip. Position and size are saved account-wide. Escape and the close button close it, together with the game's bags *(v0.1.0)*.
- A footer shows the character's money and the bags' free/total slots *(v0.1.0)*.
- Slot size *(v0.1.0)*: the player sets a preferred slot size (`/fbags size <24-64>`, default 37 px). The window uses as many columns of that size as fit its width, then stretches the slots so the columns fill the width exactly, with no empty space on the right.
- A vertical scroll bar appears only when the content is taller than the window. Its width is then taken out of the width before the grid is computed *(v0.1.0)*.

## Categories

Each category is titled `Title (<number of slots>)` and holds exactly the slots of the items it contains. It has a +/- toggle: clicking the title collapses or expands it. The collapsed state is saved **per character** *(v0.1.0)*. A horizontal line separates categories. A category is shown only when at least one slot belongs to it.

Display order:

1. **Quest items** (*Objets de quête*): the Quest item class, or any item the game marks as a quest item or as one that starts a quest
2. **Bound gear** (*Équipement lié*): weapons and armour that are soulbound
3. **Tradable gear** (*Équipement échangeable*): weapons and armour that are not soulbound, unbound BoE included
4. **Consumables** (*Consommables*): the Consumable and Reagent classes (potions, food, scrolls, spell reagents)
5. **Materials** (*Matériaux*): the game's "Trade Goods" item class (*Artisanat*), i.e. crafting materials such as ore, bars, herbs, cloth and leather
6. **Ammunition** (*Munitions*): the Projectile class, when it sits in a normal bag
7. **Other** (*Divers*): the catch-all, so every item always has a category (recipes, keys, containers, hearthstone, miscellaneous, and items not in the client cache yet)
8. **One category per special bag**, in bag order, named after the bag
9. **Trash** (*Camelote*): every grey (Poor quality) item, grey gear included. The title line also shows the total vendor sell price of its contents, with stacks counted
10. **Empty slots** (*Emplacements libres*): every empty slot of the normal bags, always last

When an item matches several rules, the first match wins: Quest > Trash > Ammunition > Gear > Materials > Consumables > Other.

### Special bags

A bag whose item family is not 0 (quiver, ammo pouch, herb bag, enchanting bag, soul bag…) gets its own category, named after the bag. It holds everything stored in that bag, followed by **its empty slots**: those slots can only take that kind of item, so they are shown with the bag rather than in *Empty slots*. Two special bags with the same name share one category *(v0.1.0)*. The reagent bag is always a special bag, even when the client reports family 0 for it, because its slots only take reagents *(v0.1.2)*.

### Order inside a category

Quality (best first), then item class and subclass, then item level (highest first), then name, then stack size (biggest first). Bag and slot break ties, so the order is stable *(v0.1.0)*.

## Stable layout

Re-sorting the grid while the player is clicking would move items under the cursor. For example, right-clicking trash at a vendor would sell a different item on each click. So the layout is **frozen** *(v0.1.0)* while any of these is true:

- the mouse is over the window
- an item is held on the cursor
- a vendor, bank, trade, mail or auction window is open

While the layout is frozen, every slot keeps its place and only its contents update: a sold item leaves an empty slot where it was, and a new item appears in the slot it landed in. The window re-sorts within about 0.2 s once nothing holds it frozen. Collapsing a category, resizing the window and reopening the window always lay it out again.

## Commands

`/fbags` (open or close), `/fbags size <24-64>`, `/fbags reset` (position and size), `/fbags status` (the bag windows the addon found, whether they are hooked and shown, and the number of bag slots; for diagnosing in game), `/fbags debug`.

## Implementation notes

- `Categories.lua` and `Layout.lua` are pure Lua with no game API, and are unit-tested in `spec/`. `Core.lua` reads the bags through `C_Container` / `C_Item`, with a fallback to the older globals. `UI.lua` draws the window.
- Item buttons are the game's own `ContainerFrameItemButtonTemplate`, one per real (bag, slot), so clicking, dragging, tooltips, selling, linking and splitting stacks behave as in the default bags. Other slot sizes come from scaling the button. If the template cannot be created, a plain item button with the same click handling is used instead.
- Every game API call goes through `ns.Try`, because Forever blocks some APIs (MyForeverJourney found the combat log blocked). A failing call only leaves a value out.

## To check in game

- Using and equipping items from our buttons, in and out of combat (taint, protected actions).
- That the game's hidden bag windows never show or catch clicks, and that bank bags still open where they should.
- Whether `isBound` is filled in by `C_Container.GetContainerItemInfo` on Forever (else `C_Item.IsBound` is used).

## Later

Bank, keyring, a search box, a "sell all trash" button at vendors, highlighting new items, a bag-swap bar, and reordering, renaming or user-defined categories.
