#!/usr/bin/env python3
"""Turn measure_siege_phases.gd profiler output (stdin or files) into ms per frame by category.

Several files print as columns, e.g. before.log after.log.
"""
import re
import sys

## The first matching row wins. Times are self times, so nothing is counted twice.
CATEGORIES = [
    ("전투원 틱(이동·공격·스킬)", r"siege_fighter\.gd|character_base\.gd|siege_battle\.gd|socket_effects|skill_catalog|sprite_factory|_(aura_for|lord_supports|def_lord_supports|attack_mul|taken_mul)$|::(apply_lane_multipliers|attack_mul_for|taken_mul_for|set_context|is_breached|any_gate_breached|threat_for|report_hit|update_offscreen_visuals|damage_gate|get_combat_speed|is_combat_active|command_of)$"),
    ("_draw 다시 그리기", r"::(FloatingText\.|RainbowOverlay\.|CombatCharacter\.)?_draw(_soft|_disc)?$"),
    ("길찾기·충돌·표적 탐색", r"siege_zones\.gd|::(separate_fighters|_separate_pair|_cap_separation|_spawned_before|combat_peers|fighters_on|_rebuild_gate_cache|breach_mask|is_gate_under_attack|_compute_gate_under_attack)$"),
    ("말풍선", r"siege_speech\.gd"),
    ("이펙트·투사체", r"siege_effects|floating_text|projectile\.gd|combat_fx|siege_gate_breach_fx|siege_engine|::(spawn_structure_\w+|place_damage_number)$"),
    ("이름표 배치", r"siege_zone_overlay|i18n\.gd|::(layout_nameplates|_guard_nameplates|_nameplate\w*|_overhead_\w+|_name_\w+|_body_rect|_gate_chrome_rect|_at_keep_for_plates|_update_sync_nameplates|<anonymous lambda>)"),
    ("UI·명단 갱신", r"siege_screen|siege_side_panels|siege_field\.gd|ui_style|siege_deploy"),
    ("기타", r""),
]


def read(text):
    phases = {}
    for m in re.finditer(r"^PROFILE_BEGIN (\w+)\n(.*?)^PROFILE_END \w+ frames=(\d+)", text, re.S | re.M):
        block = m[2][m[2].rindex("ACCUMULATED"):]
        frames = int(m[3])
        out = dict.fromkeys([c[0] for c in CATEGORIES], 0.0)
        for name, own in re.findall(r"^\d+:(.*)\n\s+total: \S+ .*?self: ([\d.e-]+)/", block, re.M):
            if "measure_siege_phases" in name:
                continue
            for label, pattern in CATEGORIES:
                if re.search(pattern, name):
                    out[label] += float(own) * 1000.0 / frames
                    break
        phases[m[1]] = out
    return phases


runs = [read(open(p, errors="replace").read()) for p in sys.argv[1:]] or [read(sys.stdin.read())]
names = list(runs[0])
print("| 항목 (ms/프레임) | " + " | ".join(names) + " |")
print("|---|" + "---:|" * len(names))
for label in [c[0] for c in CATEGORIES] + ["합계"]:
    cells = []
    for phase in names:
        cells.append(" → ".join("%.2f" % (sum(r[phase].values()) if label == "합계" else r[phase][label]) for r in runs))
    print("| %s | %s |" % (label, " | ".join(cells)))
