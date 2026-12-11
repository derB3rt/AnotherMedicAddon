# Another Medic Addon (AMA)
**Be the reason someone doesn't have to walk back.**

v0.1.2 — technical prototype for World of Warcraft Forever (1.60.1 / Interface 16001). AI-assisted development. No dependencies, automated gameplay actions, CVar changes, addon communications or persisted player identities.

## Installation
Download the ZIP from a successful GitHub Actions build, extract the `AnotherMedicAddon` folder into your WoW Forever `Interface/AddOns` directory and restart WoW. Enable friendly nameplates manually (usually Shift+V). The prototype checks normal public nameplates twice per second (nameplate1–40 and additional tokens from the normal add event). It never requests forbidden plates. Manual target and mouseover probes are diagnostic only. Nameplate range is not resurrection range.

## Commands
- `/ama` help; `/ama on` / `/ama off` scanner; `/ama scan` immediate scan.
- `/ama target` / `/ama mouseover` diagnostic snapshots.
- `/ama log` opens anonymous session log (Ctrl+A, Ctrl+C); `/ama clear` clears log entries, not counters.
- `/ama sound` toggle sound; `/ama ui` toggle provisional dashboard.
- Logs and counters reset on reload; sound and dashboard position are saved account-wide. No lifetime statistics yet. Alerts can repeat after 60 seconds out of view, or with restricted GUIDs and changing tokens. Counters are not resurrection counts.

## First live test
Outdoor world, normal realm, friendly nameplates on. Ideally disable other nameplate addons for the test. Use a same-faction volunteer not in party/raid, without AMA. Do not select or mouseover the body until the automatic test is finished.
1. Approach an alive player; verify player plate count increases and no death alert.
2. Have the volunteer die while visible, before releasing spirit. Note whether an alert fires. If safe, wait a few seconds. Check whether plate is removed while last state is alive.
3. Walk out of nameplate range, return to a player who is already dead. This is the critical test. Repeat with the volunteer releasing spirit if a resurrectable corpse remains.
4. If no alert: select corpse manually, `/ama target`; hover it, `/ama mouseover`. Record which snapshot works. Do not confuse these with automatic detection.
5. Resurrect manually, then check whether the dashboard clears. Test alive player, hostile target, NPC, hunter feign death and a group member as controls.
6. `/ama log` and copy text, including build and event counts. Each row lists API availability and group status; GUIDs/names are not included in the log. `?secret`, `?error`, `?missing`, `?nil` are distinct reasons for unknown values. `assist=false` is not treated as proof a corpse cannot be resurrected.

## v0.1.1 diagnostics and dashboard
- Shared AFA Panel, Pill, Status and Gear textures, copied into AMA (no AFA dependency), with the approved text-free cross/arc/pulse icon adapted to a small transparent TGA.
- 370×230 dashboard with real live plate/downed/alert counts; settings and diagnostics buttons. No invented resurrection statistics.
- Health events recheck normal visible nameplates. Recent GUID death matches are diagnostic only. A matching current plate is rechecked only if its GUID is still the same. Alerts still require all original readable corpse predicates.
- Separate 120-entry death log and 180-entry general log. Relevant death matches, unmatched player deaths, manual probes and confirmed plate transitions survive general log churn. Dropped death entries are counted. NPC deaths are counted separately, not logged individually. Raw GUIDs and names are not exported. Cache clears on zone change or pause; session logs remain until reload or clear.
- Friendly nameplate CVar now reports failure reasons and tries legacy GetCVar as fallback. No automatic CVar changes.

## v0.1.2 experimental observations
- Cache lifetime is 60 seconds; ghost observations and readable player death events are correlated by the same GUID in either order. These are diagnostic only. Ghost observations are not unique player counts; a ghost is not a corpse location.
- Read the actual world cursor tooltip with the public C_TooltipInfo.GetWorldCursor API. A Corpse-type tooltip is recorded once per hover transition; no mouse movement, automated targeting or tooltip text/name export. Cursor corpse observations do not establish faction or resurrection eligibility. Unsupported or restricted fields are ignored.
- /ama tooltip and /ama mouseover provide manual tooltip diagnostics. Hover a corpse without clicking; then /ama log. Automatic nameplate alarm rules are unchanged.
- Target/focus buttons remain deferred until a valid corpse unit token and secure-action support are verified.
- Reference: https://warcraft.wiki.gg/wiki/API_C_TooltipInfo.GetWorldCursor and https://wowaddons.gg/forever-api/C_TooltipInfo (Forever signatures, not proof of live corpse data).
 
## Known limitations
- Exported API docs establish signatures, not whether dead outsiders are exposed as normal nameplate units. This must be tested on a live client. The design does not attempt to bypass restrictions or enumerate hidden world objects. `UNIT_DIED` is classified when readable, with a 60-second friendly-player GUID cache (maximum 512 entries), never used alone as proof of corpse availability.
- Nameplate lifecycle races may still miss a death between polls. Tokens can be reused. Bootstrap only covers 1–40; normal event tokens beyond 40 are tracked when received.
- Secret or unavailable predicates are never interpreted as positive evidence. If GUID/name are restricted, an otherwise readable corpse may generate an anonymous or token-deduplicated alert.
- No spell/range checks, persistent statistics, communications or CurseForge publication in this version. No license selected pending owner decision.
- Offline mock tests do not emulate the real WoW restricted Lua runtime or UI. Live client verification remains required.

## References
- https://github.com/Gethe/wow-ui-source/tree/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated (UnitDocumentation.lua, NamePlateDocumentation.lua, NamePlateManagerDocumentation.lua)
- https://wowforeverguides.com/addons/api-cheatsheet (reported early nameplate event / token timing)
- https://www.curseforge.com/wow/addons/azeriteui-junnez-edition-wow12/files/9221136/additional-files (report of nameplate removal on death; not proof for friendly corpses)

## Development
Run `lua5.1 tests/mock.lua` from repository root (mock API, not a live test). The GitHub Actions workflow validates Lua syntax and runs mock tests before producing an installable ZIP. CurseForge automation is deferred until the primary mechanism is proven.

Related project: [Another Fishing Addon (AFA)](https://github.com/derB3rt/AnotherFishingAddon).
