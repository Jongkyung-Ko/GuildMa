# Independent visual QA — siege tower shots, hit dust, destroy smoke

**Verdict: PASS**

Captures: `docs/reviews/siege-tower-fx/captures/` and `/opt/cursor/artifacts/siege-tower-fx/` (1648×928 siege GUI, 중문, zoom 1.35).

Automated `validate_siege_tower_fx.gd` is evidence only (14 pass). Independent eye QA owns this PASS.

## Criteria

1. **운제 arrows visible — PASS.** `tower_02_arrows.png`: dark bolt in flight from the siege tower toward the gate.

2. **Archer / mage attacks visible — PASS.** `tower_03_unit_shots.png`: mage (left) and archer (right) with a flying projectile toward the gate, distinct from the tower's own bolt.

3. **Hit dust — PASS.** `tower_04_hit_dust.png`: gray/brown dust-and-debris cloud on the tower body (not a yellow flash).

4. **Destroy boom + smoke — PASS.** `tower_05_destroy_smoke.png`: gray boom/smoke where the tower stood (same family as gate breach). `tower_06_after_destroy.png`: tower gone, smoke fading.

## Files

- `tower_01_idle.png`
- `tower_02_arrows.png`
- `tower_03_unit_shots.png`
- `tower_04_hit_dust.png`
- `tower_05_destroy_smoke.png`
- `tower_06_after_destroy.png`
