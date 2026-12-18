# ForeverBags

A World of Warcraft addon (Interface 16001, WoW: Forever client) that replaces the default bags with a single window, where items are sorted into titled, collapsible categories. Standalone: no dependency, nothing uploaded. Distributed through the [MyForeverJourney](https://github.com/edalongeville/myforeverjourney) companion (latest GitHub release), not CurseForge.

The addon is still being tested.

## Features

- One resizable, movable window in place of the backpack and bags 1-4. It opens and closes exactly like the game's bags (B key, bag buttons, vendor, mailbox…)
- Categories, each titled `Title (slots)` and collapsible with +/- (saved per character): quest items, bound gear, tradable gear, consumables, materials, ammunition, other, trash (with its total sell price), one per special bag (herb bag, quiver…: its free slots, titled with its total size), empty slots
- Slots fill the window's width exactly, and a scroll bar appears only when needed; the zoom buttons in the bottom bar make them bigger or smaller, one column at a time
- Items never move under the mouse: the grid re-sorts only once the mouse has left the window, no item is held, and no vendor, bank, trade, mail or auction window is open
- Item locking: click the lock in the title bar, then click items to lock or unlock them. Locked items get their own category and a lock badge, and they can't be sold, traded, mailed or auctioned until unlocked
- Three tabs: Bags, Quests (quest items), Materials (materials and the special bags' free slots); the search covers them all
- The default bags' look (portrait, title bar, outline, background, money bar) and their search field
- A sort button: the game's own bag cleanup (merges stacks, fills special bags)
- Money with coin icons, like the default bags, and free slots in the footer

See [SPEC.md](SPEC.md) for the exact rules.

## Commands

| Command | |
| --- | --- |
| `/fbags` | open or close the bags |
| `/fbags size <24-64>` | preferred slot size in pixels (default 37) |
| `/fbags reset` | reset the window's position and size |
| `/fbags sort` | sort the bags and merge partial stacks |
| `/fbags status` | diagnostics: the bag windows found and hooked |
| `/fbags dump` | diagnostics: the default bag window's parts, to match its look |
| `/fbags debug` | toggle debug messages |

## Development

Lua 5.1. `tools/check.sh` runs the same checks as the CI (luacheck, busted). Every change to `ForeverBags/` must bump `## Version` in `ForeverBags/ForeverBags.toc`, which the CI checks on pull requests.

Releasing: Actions → Release → Run workflow (from `main`). It tags `v<version>` from the `.toc` and publishes a GitHub release with `ForeverBags-v<version>.zip`, which the companion installs.
