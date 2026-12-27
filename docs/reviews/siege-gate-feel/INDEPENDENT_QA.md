# Independent visual QA — siege bolt size, melee at door, defender fire

**Verdict: PENDING independent eye QA**

Captures: `docs/reviews/siege-gate-feel/captures/` and `/opt/cursor/artifacts/siege-gate-feel/` (1648×928, 서문).

Automated `validate_siege_gate_feel.gd` is evidence only. Independent eye QA owns PASS/FAIL.

Cursor cannot auto-spawn a second cloud agent from Godot or a capture script. A separate agent/session must Read the PNGs.

## Criteria

1. **Structure arrows/magic match character-shot size.** `gate_02_character_sized_bolts.png`: bolts at the west door should not dwarf the fighters (previous structure shots were 4.4×).

2. **Melee hits the painted door while it holds.** `gate_01_melee_at_door.png`: tanks/DPS stand on the west door face, not back in the outside camp.

3. **Defenders shoot people over the wall.** `gate_03_defenders_shoot_attackers.png`: archers/mages fire at attackers on the door, not only at siege engines, and mages are not idle.

## Files

- `gate_01_melee_at_door.png`
- `gate_02_character_sized_bolts.png`
- `gate_03_defenders_shoot_attackers.png`
