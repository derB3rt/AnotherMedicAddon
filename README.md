# Another Medic Addon (AMA)
**Be the reason someone doesn't have to walk back.**

v0.1.0 — technical prototype for World of Warcraft Forever (1.60.1 / Interface 16001). AI-assisted development. No dependencies, automated gameplay actions, CVar changes, addon communications or persisted player identities.

## Installation
Download the ZIP from a successful GitHub Actions build, extract the `AnotherMedicAddon` folder into your WoW Forever `Interface/AddOns` directory and restart WoW. Enable friendly nameplates manually (usually Shift+V). The prototype checks normal public nameplates twice per second (nameplate1–40 and additional tokens from the normal add event). It never requests forbidden plates. Manual target and mouseover probes are diagnostic only. Nameplate range is not resurrection range.

## Commands
- `/ama` help; `/ama on` / `/ama off` scanner; `/ama scan` immediate scan.
- `/ama target` / `/ama mouseover` diagnostic snapshots.
- `/ama log` opens anonymous session log (Ctrl+A, Ctrl+C); `/ama clear` clears log entries, not counters.
- `/ama sound` toggle sound; `/ama ui` toggle provisional dashboard.
- Log and settings reset on reload. No lifetime statistics yet. Alerts can repeat after 60 seconds out of view, or with restricted GUIDs and changing tokens. Counters are not resurrection counts.

## First live test
Outdoor world, normal realm, friendly nameplates on. Ideally disable other nameplate addons for the test. Use a same-faction volunteer not in party/raid, without AMA. Do not select or mouseover the body until the automatic test is finished.
1. Approach an alive player; verify player plate count increases and no death alert.
2. Have the volunteer die while visible, before releasing spirit. Note whether an alert fires. If safe, wait a few seconds. Check whether plate is removed while last state is alive.
3. Walk out of nameplate range, return to a player who is already dead. This is the critical test. Repeat with the volunteer releasing spirit if a resurrectable corpse remains.
4. If no alert: select corpse manually, `/ama target`; hover it, `/ama mouseover`. Record which snapshot works. Do not confuse these with automatic detection.
5. Resurrect manually, then check whether the dashboard clears. Test alive player, hostile target, NPC, hunter feign death and a group member as controls.
6. `/ama log` and copy text, including build and event counts. Each row lists API availability and group status; GUIDs/names are not included in the log. `?secret`, `?error`, `?missing`, `?nil` are distinct reasons for unknown values. `assist=false` is not treated as proof a corpse cannot be resurrected.

## Known limitations
- Exported API docs establish signatures, not whether dead outsiders are exposed as normal nameplate units. This must be tested on a live client. The design does not attempt to bypass restrictions or enumerate hidden world objects. `UNIT_DIED` is logged only when readable, not used as proof of corpse availability.
- Nameplate lifecycle races may still miss a death between polls. Tokens can be reused. Bootstrap only covers 1–40; normal event tokens beyond 40 are tracked when received.
- Secret or unavailable predicates are never interpreted as positive evidence. If GUID/name are restricted, an otherwise readable corpse may generate an anonymous or token-deduplicated alert.
- No spell/range checks, persistent statistics, AFA-exact styling, communications or CurseForge publication in this version. No license selected pending owner decision.
- Offline mock tests do not emulate the real WoW restricted Lua runtime or UI. Live client verification remains required.

## References
- https://github.com/Gethe/wow-ui-source/tree/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated (UnitDocumentation.lua, NamePlateDocumentation.lua, NamePlateManagerDocumentation.lua)
- https://wowforeverguides.com/addons/api-cheatsheet (reported early nameplate event / token timing)
- https://www.curseforge.com/wow/addons/azeriteui-junnez-edition-wow12/files/9221136/additional-files (report of nameplate removal on death; not proof for friendly corpses)

## Development
Run `lua5.1 tests/mock.lua` from repository root (mock API, not a live test). The GitHub Actions workflow validates Lua syntax and runs mock tests before producing an installable ZIP. CurseForge automation is deferred until the primary mechanism is proven.

Related project: [Another Fishing Addon (AFA)](https://github.com/derB3rt/AnotherFishingAddon).
