# Changelog

## v0.1.1

- Fixed stutters in dungeons: nameplates, targets and mouseover are only looked at again every 20 seconds for the same player, and non-players are skipped straight away.
- Fixed a stutter when Battle.net friends change status: the friends list is read once per burst, not once per event.
- The callout and the look's fonts load a few seconds after login, not the first time a ninja shows up.
- `/sna perf` lists what took longest this session, and anything slow is noted in `/sna debug`.

## v0.1.0

- First version: the ninja list (mark from right-click menus, `/sna mark` or Recent loot, with the item and dungeon filled in), tooltips, alerts for ninjas in your group, inviting you, applying to your listing, whispering you or nearby, the alert card with Call out / Kick / Decline / Not a ninja, callouts, NINJA DENIED with voice lines, ninja sense, `[NINJA]` chat tags, Group Finder marks, guild and friends sharing, Dramatic / Subtle / Silent presets, per-alert sounds and voices, and the Spicy Kill Streaks looks.
