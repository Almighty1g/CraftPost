# Changelog

## 1.4.2
- Fix: Fishing is no longer saved as a profession. On WoW Forever the Fishing window shows your Cooking recipes, so lists showed a duplicate "Fishing (1)" section. Old Fishing lists are removed on first login.

## 1.4.1
- Fix: customer finder no longer pings you for an item you can't make. "LF tailor w/ runecloth bags" used to match on the word "tailor" alone. Now, when a request names or links an item, you only get pinged if you know a matching recipe.
- Fix: a profession below skill 75 no longer matches a bare "LF tailor" / "LF enchanter". Requests for a recipe you know still ping you at any skill.

## 1.4.0
- New: raid prep. `/craftpost raid` lists, for every class, the flasks, elixirs, potions, food, enchants, weapon oils/stones and engineering items your characters can make, with who makes each. `/craftpost raid warrior` shows one class; add `discord` for Discord pages. Lists follow the WoW Forever raid prep guide (Natural flasks, Elixir of Greater Strength, Elixir of Brute Force, Elixir of the Sages, Mageblood Elixir, Flask of Chromatic Resistance). Only recipes in your saved scans appear.

## 1.3.1
- Fix: customer finder no longer ignores buyers who say "will tip". Seller lines ("tips welcome", "for tips", "your mats") are still ignored.
- Fix: customer finder keeps the rank and slot. "Need minor agi boots" no longer offers Greater Agility, and a gloves request no longer offers a weapon enchant. When more than one of your recipes fits, the reply asks which one.
- Fix: a guild, linked or NPC profession window could be saved as yours on some clients. Fixed, and a full scan from the modern profession API now replaces the saved list, which clears anything saved by mistake.
- Fix: characters are saved by their unique character ID, so two WoW Forever characters with the same first name no longer share a list. Old lists move over on first login.
- Fix: a two-part ad no longer sends part 2 to a different channel after `ad channel` or `ad msg`. A part that fails to send is kept for the next click. `trade` no longer matches "Trade (Services)". No message goes over 255 characters.
- Fix: `/craftpost reply` drops leads older than 10 minutes, or after `snipe off` or `reset`, and rechecks your recipes first.
- Discord output: the copy box shows one message at a time with Prev / Next, so each Ctrl+C is one Discord message. Long lines no longer split an emoji in half.
- Tooltip says "no match in your saved scans" instead of "not learned", and adds the realm when two characters share a name.
- `/craftpost scan` says whether it saved, skipped someone else's window, or found nothing.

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
