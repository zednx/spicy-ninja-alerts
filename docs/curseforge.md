# CurseForge listing

Everything to fill in when creating the project at <https://authors.curseforge.com> (Create Project → World of Warcraft → Addon).

## Project settings

| Field | Value |
|---|---|
| Name | Spicy Ninja Alerts |
| Summary (one line) | Mark loot ninjas, share the list with your guild and friends, and call them out loudly when they show up. Built for WoW Forever. |
| Primary category | Chat & Communication |
| Other categories | Guild, Tooltip, Audio & Video |
| License | GNU General Public License version 2 (GPLv2), the same as Spicy Kill Streaks (`LICENSE` in the repo) |
| Source | GitHub: `https://github.com/zednx/spicy-ninja-alerts` (the repo has to be public for CurseForge to link it) |
| Issues | `https://github.com/zednx/spicy-ninja-alerts/issues` |
| Logo / avatar | `docs/logo.png` (1024×1024), or `docs/logo-400.png` if the uploader wants a smaller file |
| File to upload | `SpicyNinjaAlerts-vX.Y.Z.zip` from the GitHub Release |
| Game version for the file | WoW Forever |
| Release type | Beta for the first upload (it hasn't been tried in game yet), then Release |

Screenshots: `docs/screenshots/` (1920x1080, drawn outside the game with the preview tool; swap for in-game shots later).

## Releasing

From your clone, on Windows:

```powershell
.\scripts\release.ps1 first -DryRun   # checks only
.\scripts\release.ps1 first           # tags v0.1.0 (the version in the .toc) and pushes the tag
.\scripts\release.ps1 patch           # later releases: patch, minor or major
```

The script pulls, checks the .toc and Core.lua agree, that the version is the next one and that CHANGELOG.md has its section, then tags and pushes. The tag starts the `release` workflow, which runs the tests, builds `SpicyNinjaAlerts-vX.Y.Z.zip` with a checksum and a build attestation, publishes the GitHub Release with the changelog section as notes, uploads to CurseForge and posts to Discord. Actions → release → Run workflow does a dry run (zip only, nothing published).

## Automatic uploads

Each `v*` tag uploads the addon zip to CurseForge, set to the WoW Forever game version that matches the .toc's Interface (16001 → 1.60.1), with the changelog section as release notes. To turn it on once the project exists:

1. On CurseForge, create an **API token** (your account settings → API tokens). The SKS one works too.
2. On GitHub, open this repo's **Settings → Secrets and variables → Actions**:
   - **Secrets** tab → New repository secret: name `CF_API_KEY`, value the token.
   - **Variables** tab → New repository variable: name `CF_PROJECT_ID`, value the project id (the number in the project's URL on authors.curseforge.com).
   - **Variables** tab, optional: `CF_RELEASE_TYPE` set to `beta` while it's untested (leave it out, or set `release`, later).
   - **Variables** tab, optional: `CF_GAME_VERSIONS` with the right version id(s), comma-separated, if the upload can't find the game version. The workflow log lists them.
   - **Secrets** tab, optional: `DISCORD_WEBHOOK`, a Discord channel webhook link, to post each release there (nobody gets pinged).

Without these, releases still publish on GitHub and just skip CurseForge and Discord. For the first release, uploading the zip by hand is fine too.

## Description

Paste everything below the line into the description editor (switch it to Markdown).

---

# 🌶️ Spicy Ninja Alerts

**Never group with a loot ninja twice.** Mark the player who rolled Need on everything and ran, share the list with your guild and friends, and get a loud warning the next time they show up: in your group, in your invites, in the Group Finder, or just running past.

From the makers of **Spicy Kill Streaks**, and it wears the same looks.

## Features

### Mark a ninja
* **Right-click any player** (portrait, party frame, chat name) and pick **Mark as ninja**, or target them and type `/sna mark`.
* **The details fill in for you**: the item they took (from the loot you saw drop) and the dungeon you were in, even if you've already left it.
* **The usual crimes are one click**: *Rolled Need on everything*, *Needed, won, then left*, *Looted the chest and ran*, *Master looter kept it all*... or type your own.
* **Recent loot** lists who got what, with a **Ninja!** button on every line.

### Get warned
* **In your group**: the moment a ninja joins (or is already there when you join), you get a big callout on screen, a red flash, an alarm and a card with the reason, the item and who reported them.
* **Invites**: a ninja invites you? The warning comes with a **Decline** button, and the invite itself says *NINJA*.
* **Group Finder**: ninjas who apply to your group, and groups led by one, are marked in red, with the reason on their tooltip.
* **Nearby**: spot them on nameplates, your target, mouseover or your group's targets.
* **Tooltips** say **LOOT NINJA**, why, and who reported them.
* **Chat**: their lines get **[NINJA]** in front, so you know who's recruiting in Trade.

### Call them out
* **Call out** posts the warning to your party or raid in one click (or from a key binding).
* **Kick** them from the card when you lead, and it posts **NINJA DENIED** for you.
* **NINJA DENIED!** When a ninja you were warned about leaves or gets declined, a DENIED stamp slams down over their name and a taunt plays. Post it to the group or your guild.
* **Ninja sense**: someone grabs an item and leaves within a few minutes? A card asks *Did they just ninja?* with the item already filled in.

### Share the list
* **With your guild** (on by default) and **with friends** who run it (off until you switch it on).
* **Every report has a name on it**: everyone shares only their own marks, so you always know who said it.
* **Not a ninja** hides other people's reports of someone you trust.

### Make it yours
* **Dramatic by default.** **Subtle** and **Silent** are one click, or set each alert yourself: card, callout, screen flash, chat line, sound and voice line.
* **Looks**: *Match Spicy Kill Streaks* (the default), *Classic WoW*, or any of SKS's Modern styles: Original, Hot sauce label, Synthwave arcade, War room HUD, Forged in Azeroth and Veil.
* Move the cards anywhere, and pick plain or dramatic wording for the chat lines.

## Commands

| Command | What it does |
| --- | --- |
| `/sna` or `/ninja` | Open the window |
| `/sna mark [name]` | Mark a ninja (your target if no name) |
| `/sna remove <name>` | Take a ninja off your list |
| `/sna check <name>` | Is this player on anyone's list? |
| `/sna loot` | Recent loot, to mark a ninja from |
| `/sna test group` | Try an alert (also `denied`, `invite`, `nearby`, `sense`) |
| `/sna callout` | Post the last ninja callout to your group |
| `/sna sync` | Ask your guild and friends for their lists again |
| `/sna probe` | Check which of the game's features your client offers |
| `/sna debug` | Open the debug log (handy for bug reports) |

## What an addon can't do

* WoW only lets addons post to chat when you click or press a key, so calling out is always one click (or a key binding).
* It can't block an invite or stop someone joining; it warns you and puts Decline and Kick one click away.
* Kicking can be refused in Group Finder groups (they use a vote kick): use their portrait's menu then.
* "Nearby" covers the players your client shows you. Friendly nameplates are off in WoW by default.

## Privacy

Sharing with your guild is on by default; switch it off under **Sharing** and nothing leaves your game. Sharing with friends is off until you switch it on. Lists travel as hidden addon messages, so players without the addon see nothing, and nothing is sent from battlegrounds.

## Credits

By **Spicy Bubbletea**. Fonts under the SIL Open Font License. Licence: GPL v2.
