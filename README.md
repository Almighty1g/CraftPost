# CraftPost

Keep a copy-ready list of every recipe your professions know, for guild posts, Discord and trade ads.
Post your clickable profession links to Trade chat in one click, and get pinged when someone in Trade is
looking for something you can craft.

## How it works
1. Open any profession window once (Enchanting, Alchemy, Blacksmithing, Tailoring...). CraftPost saves its recipes.
2. The list refreshes every time you open that window. A filtered window ("Have Materials", a search,
   collapsed categories) never shrinks the list. On clients with the modern profession window the full
   list is read every time, so it always matches what you know.
3. Type `/craftpost` and a box opens with the list already selected. Press Ctrl+C and paste it anywhere.

## Lists
- `/craftpost`: every saved profession for this character
- `/craftpost ench`: one profession (any part of the name works: `alch`, `black`, `tail`)
- `/craftpost discord`: Discord formatting (bold headers), split into messages under Discord's 2,000-character limit.
  The box shows one message at a time; copy it, then click Next >
- `/craftpost plain`: no emojis
- `/craftpost all`: every character you've logged in (this realm first). Works with a profession and `discord` too
- `/craftpost find crusader`: which of your characters knows a recipe
- `/craftpost reset`: clear this character's saved lists
- `/cpost`: short alias

Tooltips: hover a recipe item ("Formula: Enchant Weapon - Crusader") or a crafted item and CraftPost says
which of your characters know it, or that none of your saved scans have it.

## Raid prep
A menu for your guild: what your characters can make for each class before a raid.

- `/craftpost raid`: every class
- `/craftpost raid warrior`: one class (`war`, `pri`, `sha` work too)
- `/craftpost raid mage discord`: Discord formatting, one message at a time

Each line says who makes it: `Elixirs: Elixir of the Mongoose (Altmage)`. Flasks, elixirs, potions
(including resistance potions), food, enchants, weapon oils/stones/poisons and engineering items.
Only recipes in your saved scans show up, so open each character's profession windows once.

## Trade chat ad
CraftPost can post your clickable profession links (the same [Enchanting] link the profession window makes) to Trade chat.

- A **Post Ad** button appears on screen (hidden in combat). Left-click posts, right-drag moves it. Hover it to see the message.
- Blizzard only lets addons post in Trade from a click or key press, and one click sends one message. A long
  ad that needs two messages takes two clicks (the button shows "Post 2/2"). Nothing posts on its own.
- You can bind a key: Options > Key Bindings > AddOns > CraftPost > "Post trade ad".
- The button turns green and reminds you when it's time to post again (every 10 minutes by default).

Commands:
- `/craftpost ad`: post now (works in a macro too)
- `/craftpost ad list`: which professions are on, the channel and the message
- `/craftpost ad ench`: turn a profession on or off (Cooking and First Aid start off)
- `/craftpost ad msg WTS {links} - your mats, tips welcome!`: set the message. `{links}` is where the links go
- `/craftpost ad msg default`: back to the default message
- `/craftpost ad channel general`: post somewhere other than Trade (`trade`, `general`, `guild`, `say` or a channel number)
- `/craftpost ad every 15`: reminder interval in minutes (`0` turns it off)
- `/craftpost ad preview`: show the message only to you
- `/craftpost button`: show or hide the button

Each message fits the 255-character chat limit (a link that's too long on its own is posted as plain text).
There is a 30-second minimum between ads so you don't get muted for spam.

## Customer finder
CraftPost watches Trade, General and LookingForGroup for people asking for something you can craft:
"LF enchanter", "need +7 agi boots", "anyone crusader?", "WTB Woolen Bag". It ignores other crafters'
ads (WTS, LFW, "tips welcome"...). If more than one of your recipes fits, the reply asks which one. When it finds one it plays a sound, prints the request with a clickable name, and
`/craftpost reply` (or the "Reply to last customer" key binding) opens a whisper with your link ready. You press Enter to send it.

- `/craftpost snipe`: status
- `/craftpost snipe off` / `on`: turn it off or on
- `/craftpost snipe sound`: sound on/off
- `/craftpost snipe test need agi boots`: see what a message would match

## Notes
- Enchant slot grouping, the customer finder's word lists and the tooltip prefixes are English.
- Lists are saved per character (by character ID, so same-name characters stay separate); `all`, `find` and tooltips read every character.
- Viewing someone else's profession link, a guild view or an NPC crafter doesn't touch your lists.
- Emojis may show as empty squares inside WoW but paste correctly into Discord.

## Development
- `luajit tests/run.lua` runs the offline tests (WoW stubbed out). GitHub runs them on every push.
- Releases: push a tag like `v1.3.0`. The release workflow builds the zip and makes a GitHub release; it also
  uploads to CurseForge once `## X-Curse-Project-ID` is in the .toc and the `CF_API_KEY` secret is set.
