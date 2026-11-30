# CraftPost

Keep a copy-ready list of every recipe your professions know, for guild posts, Discord and trade ads. Post your clickable profession links to Trade chat in one click.

## How it works
1. Open any profession window once (Enchanting, Alchemy, Blacksmithing, Tailoring...). CraftPost saves its recipes.
2. The list refreshes every time you open that window, so new recipes are added automatically.
3. Type `/craftpost` and a box opens with the list already selected. Press Ctrl+C and paste it anywhere.

## Commands
- `/craftpost`: every saved profession for this character
- `/craftpost ench`: one profession (any part of the name works: `alch`, `black`, `tail`)
- `/craftpost alch plain`: no emojis
- `/craftpost reset`: clear this character's saved lists
- `/cpost`: short alias

## Trade chat ad
CraftPost can post your clickable profession links (the same [Enchanting] link the profession window makes) to Trade chat.

- A **Post Ad** button appears on screen. Left-click posts, right-drag moves it. Hover it to see the message.
- Blizzard only lets addons post in Trade from a click or key press, so it's one click per post. Nothing posts on its own. The button turns green and reminds you when it's time to post again (every 10 minutes by default).
- Open each profession window once so CraftPost can save its link.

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

Long messages are split so each one fits the 255-character chat limit. There is a 30-second minimum between posts so you don't get muted for spam.

## Notes
- Enchanting is grouped by item slot (Chest, Bracer, Cloak...). Other professions use the categories shown in the profession window.
- Lists are saved per character.
- Viewing someone else's profession link doesn't overwrite your lists.
- Emojis may show as empty squares inside WoW but paste correctly into Discord.
