# Spicy Ninja Alerts: working notes for Claude

A WoW Forever addon (interface 16001) in the Spicy suite: marks loot ninjas, shares the list with guild and friends, alerts and calls them out. Sibling of Spicy Kill Streaks (zednx/spicy-kill-streaks); **read SKS's `docs/wowf-notes.md`** for what's known about WoW Forever (retail client, secret values, addon-message limits, family names, protected actions).

## Layout

| Path | What |
|---|---|
| `SpicyNinjaAlerts/Core.lua` | `ns.U` helpers (secret-safe checks, names: `nameKey` = whole name lower case without spaces, `firstKey`), settings (`ns.DEFAULTS`, presets), events (`ns.on`), `ns.onLoad`, sounds (`ns.SOUNDS`) and voice lines (`ns.VOICE`, `ns.playVoice`), `ns.post` (chat, from clicks only), slash commands, key bindings. |
| `Look.lua` | The looks: SKS's style palettes, `look.key()` (Match reads `SpicyKillStreaksDB`), `look.paint`, `look.button`, fonts. |
| `List.lua` | `db.mine` (ours, by GUID or `name:<key>` until seen), `db.heard` (per sender GUID), `db.cleared`, the index and `list.lookup(guid, name, unit, opts)` (opts.shared for display-only callers, opts.all, opts.mineOnly), `list.seen` links typed names to GUIDs. |
| `Sync.lua` | Prefix `SpicyNinja`, message `N` (sub-kinds `+ - S L D ? !`, see the file's header), send queue, per-sender budget, guild and friends (whispers only to friends who answered `?`). |
| `Loot.lua` | Loot lines (`CHAT_MSG_LOOT` patterns from the game's strings, `ENCOUNTER_LOOT_RECEIVED`), `loot.likelyPlace()`, ninja sense (`loot.memberLeft`). |
| `Cards.lua` | Alert cards (stack, animations in OnUpdate), the callout, the flash, DENIED, kick/decline, chat lines, `cards.demo(kind)`. `cards.alert(kind, info, ctx)` is the one place that decides what plays. |
| `Report.lua` | The Mark a ninja dialog. |
| `Detect.lua` | Roster (joins, DENIED on leaving), nearby, invites, tooltips, Group Finder hooks, chat filter, whisper alerts, right-click menus (`Menu.ModifyMenu`), `/sna probe`. |
| `UI.lua` | The window (pages built once, `p.update()`), minimap button, debug log, Options > AddOns page. |
| `tests/fakewow.lua`, `tests/smoke.lua` | Fake WoW API (from SKS) and the smoke test: `lua5.1 tests/smoke.lua`. |
| `tools/preview/` | SKS's preview renderer, adapted: `scene.lua` (sample ninjas, screens), `shot.js`, `all.sh`. Playwright, or puppeteer-core + @sparticuz/chromium. |
| `tools/art.py`, `tools/sounds.py` | The textures and sounds. |

## Rules

- No sends while a sharing switch is off; guild and friends sharing on by default; nothing sent in battlegrounds.
- Everything received goes through `U.safe` / range checks; whispers only from friends; reports stored per sender GUID; nobody relays others' reports.
- Chat posts only from clicks or key presses.
- Never mention arenas (WoW Forever has none).
- No personal details in code or commits (the author credit Spicy Bubbletea is the one exception).
- Bump `## Version` in the `.toc` and `ns.VERSION` in Core.lua together, add a CHANGELOG section. The user tags and releases.
