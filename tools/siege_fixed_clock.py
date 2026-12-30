#!/usr/bin/env python3
"""Make a COPY of the project repeatable, so two builds can be compared.

usage: python3 tools/siege_fixed_clock.py <copy of the project>
Swaps the wall clock for game time and object ids for spawn order in the siege scripts.
Never run it on the working tree: it edits files in place.
"""
import pathlib
import re
import sys

root = pathlib.Path(sys.argv[1])
if (root / ".git").exists():
    sys.exit("refusing to edit a git checkout; pass a copy")
field = root / "scripts/ui/siege_field.gd"
text = field.read_text()
text = text.replace("Time.get_ticks_msec()", "(Engine.get_physics_frames() * 1000 / 60)")
text = text.replace("Time.get_ticks_usec()", "(Engine.get_physics_frames() * 1000000 / 60)")
text = re.sub(r"\b([ab])\.get_instance_id\(\)", r"\1._spawn_order", text)
field.write_text(text)

fighter = root / "scripts/ui/siege_fighter.gd"
text = fighter.read_text()
text = re.sub(r"(?<![\w.])get_instance_id\(\)", "_spawn_order", text)
text = text.replace(
    'var gate_id: String = ""\n',
    'static var _spawn_count := 0\nvar _spawn_order := _next_order()\n\n\n'
    "static func _next_order() -> int:\n\t_spawn_count += 1\n\treturn _spawn_count\n\n\n"
    'var gate_id: String = ""\n',
    1,
)
fighter.write_text(text)

base = root / "scripts/combat/character_base.gd"
text = base.read_text()
base.write_text(text.replace("Time.get_ticks_msec() / 1000.0", "Engine.get_physics_frames() / 60.0"))

## Sound cooldowns use the wall clock, and each voice pick draws from the shared random sequence.
audio = root / "scripts/core/audio_manager.gd"
text = audio.read_text()
audio.write_text(text.replace("Time.get_ticks_msec()", "(Engine.get_physics_frames() * 1000 / 60)"))
