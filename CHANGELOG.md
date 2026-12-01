# Changelog

## 1.3.0
- Fix: a filtered profession window (Have Materials, search, collapsed categories) no longer shrinks the saved list. Scans are merged; recipes are never dropped (`/craftpost reset` clears).
- Fix: scans wait half a second after the burst of update events instead of rescanning on every event (no stutter while crafting).
- Fix: long ads post one message per click ("Post 2/2"), since Blizzard allows one channel message per click.
- Fix: a profession link too long for the 255-character limit is posted as plain text instead of being rejected.
- New: customer finder for Trade / General / LookingForGroup, with sound, clickable name and `/craftpost reply`.
- New: `/craftpost all` (every character), `/craftpost find <recipe>`, and tooltip lines saying who knows a recipe.
- New: `/craftpost discord` output, split under Discord's 2,000-character limit.
- New: key bindings for "Post trade ad" and "Reply to last customer". The ad button hides in combat.
- Code split into files; offline tests; GitHub Actions for tests and tagged releases (CurseForge-ready).

## 1.2.0
- Trade chat ad with clickable profession links and the Post Ad button.

## 1.0.0
- Recipe lists per profession, copy box, Enchanting grouped by slot.
