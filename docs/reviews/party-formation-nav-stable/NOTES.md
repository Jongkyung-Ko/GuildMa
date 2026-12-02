# Party formation — stable left nav width

## Change
Opening 파티 편성 no longer shrinks the left guild menu rail/icons.
Nav width stays `142` (dense 844) / `168` (PC); the formation center panel takes the remaining width.

## Evidence
- Captures under `captures/` (844 / 1280 / 1366)
- Artifacts: `/opt/cursor/artifacts/nav-stable-formation/`
- Functional: `validate_party_formation.gd` PASS
- Width probe: members nav_w == formation nav_w at 844 and 1366

Visual PASS still owned by independent QA.
