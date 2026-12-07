# Item icon replacement progress

Target: low-quality procedural/style-matched production icons referenced by `data/items.json`.
Weapon-sheet icons remain out of this pass.

**Replaced:** 23 / 23

| # | Item id | Icon file | Category | Status |
|---:|---|---|---|---|
| 1 | `staff_oak` | `magic_staff.png` | weapon | done (1/23) |
| 2 | `armor_leather` | `leather_armor.png` | armor | done (2/23) |
| 3 | `armor_chain` | `chain_armor.png` | armor | done (3/23) |
| 4 | `plate_guardian` | `plate_armor.png` | armor | done (4/23) |
| 5 | `shield_wood` | `wooden_shield.png` | armor | done (5/23) |
| 6 | `helm_iron` | `iron_helmet.png` | armor | done (6/23) |
| 7 | `boots_leather` | `leather_boots.png` | armor | done (7/23) |
| 8 | `ring_copper` | `copper_ring.png` | accessory | done (8/23) |
| 9 | `ring_silver` | `silver_ring.png` | accessory | done (9/23) |
| 10 | `amulet_ward` | `ward_amulet.png` | accessory | done (10/23) |
| 11 | `belt_power` | `power_belt.png` | accessory | done (11/23) |
| 12 | `potion_hp_s` | `health_potion.png` | consumable | done (12/23) |
| 13 | `potion_hp_m` | `health_potion_mid.png` | consumable | done (13/23) |
| 14 | `potion_mp_s` | `mana_potion.png` | consumable | done (14/23) |
| 15 | `potion_mp_m` | `mana_potion_mid.png` | consumable | done (15/23) |
| 16 | `potion_hp_party` | `party_health_potion.png` | consumable | done (16/23) |
| 17 | `potion_mp_party` | `party_mana_potion.png` | consumable | done (17/23) |
| 18 | `elixir_str` | `strength_elixir.png` | consumable | done (18/23) |
| 19 | `ore_iron` | `iron_ore.png` | material | done (19/23) |
| 20 | `ore_mithril` | `mithril_ore.png` | material | done (20/23) |
| 21 | `crystal_fire` | `fire_crystal.png` | material | done (21/23) |
| 22 | `leather_scrap` | `leather_scrap.png` | material | done (22/23) |
| 23 | `enhance_stone` | `enhance_stone.png` | material | done (23/23) |

## Notes

- Source generations: `tools/item_icon_replacements/*_src.jpg`.
- Finalize: `tools/finalize_item_icon.py` → 256×256 RGBA `assets/items/`.
- Also synced unused `magic_crystal.png` to new enhance stone.
- Still-low unused assets (not in catalog): `bow`, `crest_shield`, `leather_helmet`, `gold_pouch`.
- Sheet weapons (5 used) unchanged this pass.
