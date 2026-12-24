# R1k

**Death-roll dice duels for WoW Forever. Roll down from 1,000, and whoever rolls a 1 loses.**

R1k turns the classic tavern death roll into a full game with friends. Challenge a groupmate, a guildie or a friend on your list. Set the starting number, the stakes and how many rounds to play. Then take turns rolling. Each roll becomes the new ceiling for the next one, so the numbers shrink fast and the tension climbs every turn. Whoever rolls a 1 loses the round.

R1k tracks everything for you: the score, the points, who owes whom, and every game you have played.

---

## How a game works

1. **Pick an opponent.** Target a player in your group, or type a name in the challenge box. Friends and guild members are suggested as you type.
2. **Set the match.**
   - **Start at:** the first roll's range. 1,000 is the default, and any number works.
   - **Stakes:** play for **points**, or a **friendly** match with nothing on the line.
   - **Wager:** how many points the loser pays.
   - **Best of:** a single round, or a best-of match up to best of 99. A best of 5, for example, is first to 3 round wins.
   - **Turn timer:** 10 minutes, 1 hour, 24 hours or 7 days. Miss your turn and you lose.
3. **Send the challenge.** Your opponent gets a popup card where they can **accept**, **decline** or **counter** with a different wager.
4. **Roll.** Press ROLL on your turn. The first roll is 1 to the start number. Every roll after that goes from 1 up to the last number rolled.
5. **Someone rolls a 1.** That player loses the round. Points only move when the whole match is over.

---

## Features

### The game screen
- A rolling dial counts down to each result as the die tumbles.
- A **bust chance** meter shows your exact odds of rolling a 1 this turn.
- A **roll summary** shows every roll in the round, each labelled **YOU** or **THEM**. Your rolls are green and your opponent's are grey. The final 1 is red if you rolled it, and gold if your opponent did.
- Big moments are called out: close calls, busts, and round and match wins.
- Player cards show the round score, your record against this opponent, and the net points between you.
- The result screen (**VICTORY** or **YOU LOSE**) shows the losing roll and the odds it had, for example "You rolled a 1 out of 4, a 25% chance."

### Play with or without a group
- **Grouped (recommended):** rolls use WoW's own `/roll`, and R1k checks every result against the server's roll message. Neither player can fake a roll.
- **Remote:** challenge someone without grouping up, for example a friend in another zone. The two addons make the rolls together, and both players lock in their share of the random number before either sees the result. Remote games are clearly marked, because only grouped rolls are checked by the server.

### Points, ledger and settling up
- Every wagered game moves **points** between the two players. Points are a scorekeeping number only. No gold or items ever change hands, and the addon never trades or mails anything.
- The **Ledger** tab shows your standing with every player: who owes you, and who you owe.
- Settle up with a player while you are grouped. Both of you confirm, and both ledgers record the same settlement.

### Leagues
- Start a league for your friend group or guild. Every game between members counts toward one shared leaderboard of wins, losses and points.
- League data syncs between members on its own whenever they group up.
- A **settle plan** works out a short list of who should pay whom to square everyone up.

### History and records
- The **History** tab lists your past games, or the whole league's games.
- The **Your Record** panel tracks wins, losses, win rate, net points, biggest win, best streak and games played.

### Practice mode
- Play a full game against a **Training Dummy** to learn the flow, or just to enjoy the dice. Practice games are never recorded.

### Compact mode
- A small window for raids, dungeons and fights: the roll dial, both players, whose turn it is, the bust chance and the roll button.
- Press **-** at the top right to shrink, and the square in the compact window to go back to full.
- In **Settings** (the gear), R1k can switch to compact by itself in dungeons, in raids or in combat, and back when you leave.

### Themes
- Seven built-in themes, or make your own on the **Settings** page: every colour, the title and text fonts, background opacity, texture and corner ornaments. Save as many as you like by name.
- Set the size of the full window and the compact window separately.

### Built-in help
- Press the **?** button for a complete how-to-play guide inside the addon.

---

## Commands

| Command | What it does |
|---|---|
| `/r1k` | Open or close the window |
| `/r1k help` | How to play |
| `/r1k challenge [start] [points] [bestof]` | Challenge your target |
| `/r1k invite <name>` | Invite a player to your group and challenge them |
| `/r1k remote <name>` | Challenge a player without a group |
| `/r1k test [start] [points] [bestof]` | Practice against the Training Dummy |
| `/r1k roll` | Roll on your turn |
| `/r1k forfeit` | Give up the current game |
| `/r1k league <name>` | Start a league |
| `/r1k compact` | Compact mode on or off (`/r1k full` goes back to the full window) |
| `/r1k settings` | Compact mode, themes, colours, fonts, opacity and window sizes |
| `/r1k theme [name]` | List the themes, or switch to one |
| `/r1k trust` | Grouped games only: accept rolls the server cannot confirm. Off by default, and it makes cheating easier. |

You can also open R1k from the addon compartment button next to the minimap.

---

## Fair play

- Grouped games are the only way to make sure every roll is genuine. R1k reads WoW's own roll results and rejects anything that doesn't match.
- Remote games use a lock-in system, so neither player can change their part of the roll after seeing the other's. They are still made by the addon rather than the server, and they are labeled that way.
- R1k only sends addon messages to the players you are playing with. It never posts in public chat.

---

## Installation

**From CurseForge (recommended):** install R1k with the CurseForge app, or download the zip and extract the `Rand1000` folder into
`World of Warcraft\_forever_\Interface\AddOns\`.

**From this repository:**
1. Download the repository (**Code → Download ZIP**) or `git clone` it.
2. Put the files in a folder named **`Rand1000`** inside `Interface\AddOns\`, so that the path is `AddOns\Rand1000\Rand1000.toc`. The folder name must match the `.toc`.
3. A copy straight from git shows its version as "dev". CurseForge builds show the release number.

Then **fully restart the game** the first time (WoW only loads new textures and fonts at startup) and type `/r1k`.

---

## Requirements

- **World of Warcraft: Forever**, patch 1.60.1 or later.
- Both players need R1k installed to play.

---

## Repository layout

The repository root is the addon folder.

| Path | Contents |
|---|---|
| `Rand1000.toc` | Addon manifest (Interface 16001, load order, saved variables) |
| `Core.lua` | Shared helpers, player names, roll parsing, addon messaging |
| `Hash.lua` | SHA-256 and the lock-in (commit-reveal) helpers for remote rolls |
| `Ledger.lua` | Game and settlement records, balances, stats, leagues and league sync |
| `Game.lua` | Match engine: challenges, turns, roll checking, timers, best-of scoring |
| `Theme.lua` | Visual style: palette, theme engine and presets, fonts, buttons, tabs, animation helpers |
| `Cards.lua` | Popup cards for challenges, counter-offers, league invites and settle requests |
| `UI.lua` | The main window (Play, League, Ledger, History and Help pages) and slash commands |
| `Compact.lua` | Compact mode window and the Options > AddOns page |
| `Settings.lua` | The Settings page: compact options, themes, colours, fonts, opacity and window sizes |
| `Media/` | Textures (`.tga`) and the Cinzel title font |
| `Media/Screenshots/` | Gallery images for this page and CurseForge. Not included in the addon download. |
| `.pkgmeta` | CurseForge packager settings: package name, changelog, files left out of the zip |
| `CHANGELOG.md` | Release notes, used as the CurseForge changelog |
| `LICENSE` | MIT License. Shipped inside the addon download, as the MIT License requires. |

The addon is written in Lua 5.1 against the WoW Forever addon API (Interface 16001).

## Releases

Releases are built automatically by the CurseForge packager. Pushing a tag such as `v2.1.0` publishes a release; a tag containing `beta` or `alpha` publishes that release type. The packager writes the tag into the `.toc` version and uses `CHANGELOG.md` as the changelog.

---

## Contributing

Bug reports and pull requests are welcome. Please include screenshots for UI issues, and the text of any Lua error (for example from BugSack).

---

## License

R1k is released under the [MIT License](LICENSE). Copyright (c) 2026 TheVisionTM.

The bundled title font, **Cinzel**, is not covered by the MIT License. It is licensed under the SIL Open Font License 1.1; see [`Media/Fonts/LICENSE-OFL.txt`](Media/Fonts/LICENSE-OFL.txt). All other text uses the game's own font.

World of Warcraft is a trademark of Blizzard Entertainment. This project is not affiliated with or endorsed by Blizzard.
