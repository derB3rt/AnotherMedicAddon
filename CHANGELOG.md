# Changelog

## 0.1.2 — Ghost and corpse diagnostics
- Extend the transient friendly GUID cache to 60 seconds.
- Correlate friendly ghost observations and readable death events by GUID in both arrival orders.
- Diagnose actual cursor corpse tooltips automatically while hovering; add /ama tooltip and extend /ama mouseover.
- Preserve conservative alerts and AFA dashboard; add regression tests for expiry, restricted fields, privacy and no false alarms.


## 0.1.1 — AFA-style diagnostics build
- Reuse AFA panel, status, pill and gear assets; add AMA cross/arc/pulse icon.
- 370×230 HUD with working settings and diagnostics; save position and sound.
- Bounded recent friendly GUID cache and independent death-event log.
- Classify matched, unmatched player, other and unreadable death events; diagnostic only.
- Recheck visible nameplates on UNIT_HEALTH; preserve conservative alert predicates.
- Improve CVar diagnostics and expand mock regression coverage.

## 0.1.0 — Technical prototype
- Public nameplate scanner and event tracking, including startup scan.
- Conservative friendly dead-player classification; excludes ghosts, feign death, NPCs and self.
- Chat and optional audio alerts; transient duplicate suppression.
- Minimal movable diagnostic dashboard and copyable anonymous session log.
- Separate manual target/mouseover probes, mocked regression tests and live test plan.
