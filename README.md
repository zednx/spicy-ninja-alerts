# Spicy Ninja Alerts

<img src="docs/logo-400.png" width="160" alt="">

A WoW Forever addon from the Spicy family (with [Spicy Kill Streaks](https://github.com/zednx/spicy-kill-streaks)): it marks loot ninjas, shares the list with your guild and friends, and calls them out loudly when they turn up.

## What it does

- **Mark a ninja** from a player's right-click menu, `/sna mark` on your target, or the Recent loot page. The item they took and the dungeon fill in by themselves from the loot you saw (and the dungeon you just left). The usual crimes are one click: "Rolled Need on everything", "Needed, won, then left", "Looted the chest and ran"...
- **Tooltips** say `LOOT NINJA`, why, the item, where and when, and who reported them.
- **Alerts** when a ninja is in your group (joins, or is there when you join), invites you, applies to your Group Finder listing, whispers you, or is nearby (nameplates, target, mouseover, your group's targets). Each alert can show a card, a big callout over an ink brush stroke, a red flash at the screen's edge, a chat line, a sound and a voice line. Dramatic by default; Subtle and Silent are one click.
- **The card** (like SKS's Kudos cards): a shuriken thunks into it, it shows who reported them, and has **Call out** (posts to party, raid or instance chat), **Kick** (when you lead) or **Decline** (invites and applicants), and **Not a ninja**.
- **NINJA DENIED**: when a ninja you were warned about leaves the group, or you decline them, a DENIED stamp slams down over their name, a voice line plays, and the card can post it to the group or the guild. Kick can post it for you as it kicks.
- **Ninja sense**: someone who leaves within three minutes of taking an item gets a "Did they just ninja?" card with the item filled in.
- **Chat**: a listed player's lines get `[NINJA]` in front.
- **The Group Finder**: ninjas among your applicants, and listings led by one, are marked in red with the reason on their tooltip.
- **Sharing** the way SKS shares its KOS list: with your guild and with friends who run it (both on by default). Everyone shares only their own marks, so every report carries the name of the player who made it. Not a ninja hides other people's reports of someone from you.
- **Looks**: Match Spicy Kill Streaks (the default), Classic WoW, and SKS's six Modern styles.

## Screenshots

Drawn outside the game with the preview tool (in-game ones to come).

| | |
|---|---|
| ![A ninja in your group](docs/screenshots/ninja-in-group.jpg) | ![NINJA DENIED](docs/screenshots/ninja-denied.jpg) |
| ![Ninja sense](docs/screenshots/ninja-sense.jpg) | ![Tooltip and chat](docs/screenshots/tooltip-and-chat.jpg) |
| ![Mark a ninja](docs/screenshots/mark-a-ninja.jpg) | ![The ninja list](docs/screenshots/ninja-list.jpg) |
| ![Home](docs/screenshots/home.jpg) | ![Alerts](docs/screenshots/alerts.jpg) |
| ![Looks](docs/screenshots/looks.jpg) | ![Classic WoW](docs/screenshots/classic-wow.jpg) |

![The Modern styles](docs/screenshots/styles.jpg)

## What the game doesn't let an addon do

- Posting to chat needs a click or key press, hence the Call out button (and a key binding, "Post the last ninja callout").
- It can't block an invite or stop someone joining: it warns you and puts Decline and Kick one click away.
- Kicking can be refused in Group Finder groups (vote kick): use their portrait's menu then.
- "Nearby" only covers who the client shows you: nameplates (friendly nameplates are off in WoW by default), your target, mouseover and your group's targets.
- Sharing pauses in battlegrounds, where WoW locks addon messages. Inside dungeons it's untested on WoW Forever.
- The Group Finder hooks, loot lines and right-click menus come from Blizzard's retail UI; `/sna probe` says which ones this client has.

## Install

Download `SpicyNinjaAlerts-vX.Y.Z.zip` from [Releases](https://github.com/zednx/spicy-ninja-alerts/releases) (or CurseForge, once it's listed), extract it into `World of Warcraft/_forever_/Interface/AddOns/`, then restart the game.

## Commands

`/sna` (or `/ninja`) opens the window. `/sna mark [name]`, `/sna remove <name>`, `/sna check <name>`, `/sna loot`, `/sna test [group|nearby|invite|denied|sense]`, `/sna callout`, `/sna sync`, `/sna probe`, `/sna debug`.

## Development

- `lua5.1 tests/smoke.lua` runs the headless smoke test (a fake WoW API from SKS's test, and the real addon).
- `node tools/preview/shot.js <screen> out.png` draws a screen outside the game (see `tools/preview/scene.lua` for the screens; `@sauce`, `@arcade`... for a look). `tools/preview/all.sh` draws them all.
- `python3 tools/make_logo.py` draws the logo (`docs/logo.png`, `docs/logo-400.png`) and the in-game icon; `python3 tools/art.py` draws the other textures; `python3 tools/sounds.py` synthesises the sounds (numpy and ffmpeg).
- `docs/curseforge.md`: the CurseForge project settings, the listing's description, and how releases and automatic uploads work.
- `.\scripts\release.ps1 first` (then `patch`, `minor` or `major`): checks and tags a release; the `release` workflow builds and publishes it.
- `.\scripts\sync-local.ps1` copies the addon into your AddOns folder (set `WOW_ADDONS_DIR` in `.env`). New files need a game restart.

## Credits

By Spicy Bubbletea. Fonts: SIL Open Font License (see `Media/Fonts/licenses`). Textures and sounds in `Media/Art` and `Media/Sounds` are drawn and synthesised by `tools/`. Voice lines in `Media/Voice` were supplied by the author. Licence: GPL-2.0.
