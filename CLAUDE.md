# ForeverBags: notes for agents

- Issues, pull requests, commit messages and comments are in English. In-game strings have English and French versions (`ForeverBags/Locales.lua`).
- `SPEC.md` is the source of truth for behaviour: update it in the same PR as the change.
- Keep logic without the game API in `Categories.lua` / `Layout.lua`, with busted tests in `spec/`. Call game APIs through `ns.Try` (Forever blocks some of them).
- Run `tools/check.sh` before pushing. Bump `## Version` in `ForeverBags/ForeverBags.toc` with every change to `ForeverBags/` (the CI checks it).
- Pull requests are squash-merged.
