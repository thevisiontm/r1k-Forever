# R1k changelog

## v2.3.0

- Compact mode for raids, dungeons and fights: a small window with only the roll dial, who is playing, whose turn it is, the bust chance, the pot and the roll button. The new **-** button at the top right of the window shrinks it; the square in the compact window brings the full window back. The compact window can be dragged anywhere, and Escape does not close it.
- New SETTINGS card (the gear at the top right): compact mode, switch to compact by itself in dungeons, in raids or in combat (and back to full when you leave), and win/loss music. The same compact options are under Options > AddOns > R1k.
- Themes: change how R1k looks on the new SETTINGS page. Seven built-in themes (Gaslight Gold, Glass, Frost, Blood Moon, Fel Fire, Arcane, Silver), or make your own: every colour (colour picker or hex code), title and text fonts, background opacity, texture strength and corner ornaments. Save your themes by name; they appear next to the built-in ones. Changes show at once, in both windows and the popups.
- SETTINGS also sizes the full window and the compact window separately.
- New commands: `/r1k compact`, `/r1k full`, `/r1k settings`, `/r1k theme [name]`.

## v2.2.2

- Players who leave a league stay on its leaderboard (marked as left) with the games they played as members. Those games keep counting for everyone.
- A player who leaves and rejoins keeps the games from their first time in the league. Members' earlier stints sync between clients.
- You can be in as many leagues as you like. The League tab now shows which one you are looking at ("2 OF 3"); NEW starts another and < > switch between them.

## v2.2.1

- League stats now count only games between league members that were played while both players were in the league. Games against players outside the league, games from before someone joined, and games after someone left no longer show up in the league's leaderboard, totals, settle plan or history. Your own ledger still counts every game.
- League members' join dates sync between members, so everyone's leaderboard agrees.

## v2.2.0

- New TABLE tab. Watch matches between other players in your group live. Viewers check every roll against the server's roll message, just like the players.
- The table: a winner-stays queue for the whole group. One player starts it with their PLAY-tab terms, others JOIN the line, the first two play, the winner stays on and the loser goes to the back. Table matches start and accept by themselves. `/r1k table`, `/r1k join`, `/r1k leave`.
- Win and loss music on the result screen (`/r1k sound` turns it off).
- A finished match is no longer brought back as a stuck game after a restart or /reload.
- History rows no longer run into the points column.
- Header now reads "A WoW Forever Death Roll Dice Game".

## v2.1.1

- The roll number in the dial uses the game font at a fixed size, so it stays centred and inside the ring (it could blow up past the ring after a rematch).
- Roll summary: each roll is labelled YOU or THEM. Your rolls are green, your opponent's grey, and the final 1 red if you rolled it or gold if they did.
- Text no longer stretches when it pops in, so it stays sharp.
- The best-of line under CHALLENGE and long league names shrink to fit instead of running out of their space.
- Removed unused fonts and textures, so the download is smaller.

## v2.1.0

First public release of R1k, a death-roll dice game for WoW Forever.

- Challenge a groupmate, or a friend or guildie by name, with a starting number, points wager, best-of length and turn timer.
- Grouped games use WoW's own `/roll`, and every result is checked against the server.
- Remote games work without a group, using a lock-in system so neither player can steer the roll.
- Points ledger with settle-ups, leagues with a shared leaderboard and settle plan, game history and personal records.
- Practice mode against a Training Dummy.
- New look: R1k logo, Death Dice art, animated dial and roll effects, and readable Friz Quadrata text throughout.
- The result screen shows the odds of the losing roll.
