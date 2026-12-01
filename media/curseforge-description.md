# CraftPost

**Stop typing out your recipe list by hand.** CraftPost remembers every recipe your professions know, across all your characters, and turns them into copy-ready lists for Discord, guild posts and trade ads. It also posts your clickable profession links to Trade, finds customers asking for what you can craft, and builds a raid prep menu for your guild.

## Features at a glance

- **Recipe lists**: every profession, every character, one command. Copy with Ctrl+C, paste anywhere.
- **Discord mode**: bold headers, split into messages under Discord's 2,000-character limit, one message at a time.
- **All your alts**: one list for every character, plus a search for who knows a recipe.
- **Tooltips**: hover a recipe or crafted item to see which of your characters can make it.
- **Raid prep menu**: flasks, elixirs, potions, food, enchants and more your characters can make, by class.
- **Trade chat ad**: post your clickable [Enchanting] style links with one click or key press.
- **Customer finder**: get pinged when someone in Trade asks for something you can craft, with a reply ready to send.

## How it works

1. Open any profession window once (Enchanting, Alchemy, Blacksmithing, Tailoring, Engineering, Cooking...). CraftPost saves the recipes.
2. The list refreshes every time you open that window. A filtered window ("Have Materials", a search, collapsed categories) never shrinks your list.
3. Type `/craftpost`. A box opens with your list already selected. Press **Ctrl+C** and paste it anywhere.

Do this once on each character and every feature below works across all of them.

## Recipe lists

| Command | What it does |
| --- | --- |
| `/craftpost` | All saved professions for this character |
| `/craftpost ench` | One profession (any part of the name works: `alch`, `black`, `tail`) |
| `/craftpost plain` | No emojis |
| `/craftpost discord` | Discord formatting. Long lists are split into messages; copy one, click **Next >** |
| `/craftpost all` | Every character you've logged in (this realm first). Works with a profession and `discord` too |
| `/craftpost find crusader` | Which of your characters knows a recipe |
| `/craftpost reset` | Clear this character's saved lists |
| `/cpost` | Short alias for `/craftpost` |

### Example output

```
🔮 Enchanting (62 recipes)
⚔️ 2H Weapon: Strength, Impact, Lesser Impact
👕 Chest: Major Stamina, Superior Stamina, Lesser Stats
💪 Bracer: Superior Spirit, Deflection, Strength
🧥 Cloak: Greater Defense, Fire Resistance
💎 Crafts: Runed Arcanite Rod, Smoking Heart of the Mountain
```

Enchanting is grouped by item slot. Other professions use the profession window's own categories.

## Tooltips

Hover a recipe item ("Formula: Enchant Weapon - Crusader") or a crafted item and CraftPost adds a line:

- **Known by: Shandra, Altmage** for a recipe your characters already know
- **Can craft: Altmage** for an item one of your characters makes
- **No match in your saved scans** when none of your scanned characters has it

## Raid prep menu

A ready-made menu for your guild: what your characters can make for each class before a raid.

| Command | What it does |
| --- | --- |
| `/craftpost raid` | Every class |
| `/craftpost raid warrior` | One class (`war`, `pri`, `sha` work too) |
| `/craftpost raid mage discord` | Discord formatting, one message at a time |

Each line says who makes it, for example `Elixirs: Elixir of the Mongoose (Altmage)`. Covers:

- **Flasks**: the new Natural flasks (Accuracy, Aggression, Precision, Swiftness), Titans, Distilled Wisdom, Supreme Power, Chromatic Resistance
- **Elixirs**: Mongoose, Greater Strength, Brute Force, Greater Defense, Greater Arcane, Sages, Mageblood and more
- **Potions**: healing, mana, Stoneshield, Rage, Free Action, Limited Invulnerability and every resistance potion
- **Food, enchants, weapon oils, sharpening stones, poisons and engineering items** (scopes, grenades, sappers)

Tanks, physical DPS, casters and healers each get the right picks for their class. Only recipes your characters actually know are shown.

## Trade chat ad

Post your clickable profession links (the same [Enchanting] link the profession window makes) to Trade chat.

- A **Post Ad** button sits on screen (hidden in combat). Left-click posts, right-drag moves it, hover to see the message.
- Bind a key: Options > Key Bindings > AddOns > CraftPost > **Post trade ad**.
- The button turns green and reminds you when it's time to post again (every 10 minutes by default).
- Blizzard only lets addons post to Trade from a click or key press, one message per click. A long ad that needs two messages takes two clicks (the button shows **Post 2/2**). Nothing ever posts on its own.
- Every message fits the 255-character chat limit, with a 30-second minimum between ads so you don't get muted.

| Command | What it does |
| --- | --- |
| `/craftpost ad` | Post now (works in a macro too) |
| `/craftpost ad list` | Which professions are on, the channel and the message |
| `/craftpost ad ench` | Turn a profession on or off (Cooking and First Aid start off) |
| `/craftpost ad msg WTS {links} - your mats, tips welcome!` | Set your message. `{links}` is where the links go |
| `/craftpost ad msg default` | Back to the default message |
| `/craftpost ad channel general` | Post somewhere else: `trade`, `general`, `guild`, `say` or a channel number |
| `/craftpost ad every 15` | Reminder interval in minutes (`0` turns it off) |
| `/craftpost ad preview` | Show the message only to you |
| `/craftpost button` | Show or hide the button |

## Customer finder

CraftPost watches Trade, General and LookingForGroup for people asking for something you can craft: "LF enchanter", "need +7 agi boots", "anyone crusader?", "WTB Woolen Bag".

- When it finds one it plays a sound, prints the request with a clickable name, and gets a whisper ready with your profession link.
- `/craftpost reply` (or the **Reply to last customer** key binding) opens the whisper. You press Enter to send it.
- It skips other crafters' ads (WTS, LFW, "tips welcome"), keeps the rank and slot people ask for ("minor agi boots" won't offer Greater Agility), and asks which one when more than one of your recipes fits.
- Leads older than 10 minutes are dropped.

| Command | What it does |
| --- | --- |
| `/craftpost snipe` | Status |
| `/craftpost snipe off` / `on` | Turn it off or on |
| `/craftpost snipe sound` | Sound on or off |
| `/craftpost snipe test need agi boots` | See what a message would match |
| `/craftpost reply` | Whisper the last customer |

## Key bindings

Options > Key Bindings > AddOns > CraftPost:

- **Post trade ad**
- **Reply to last customer**

## Good to know

- Lists are saved per character (by character ID, so characters with the same name stay separate). `all`, `find`, tooltips and raid prep read every character.
- Viewing someone else's profession link, a guild view or an NPC crafter never touches your lists.
- Enchant slot grouping, the customer finder and tooltip matching use English names.
- Emojis may show as empty squares inside WoW but paste correctly into Discord.
- `/craftpost help` lists every command in game. `/craftpost version` shows your version.

Source and issue tracker: https://github.com/Almighty1g/CraftPost
