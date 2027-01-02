# First Cloud Agent smoke test

Infrastructure check for the GPT-to-Cursor Cloud Agent bridge. This report records what the agent could read and run on 2026-11-29. It does not change game code, UI, or project settings, and it does not claim visual PASS.

Issue: [Jongkyung-Ko/GuildMa#57](https://github.com/Jongkyung-Ko/GuildMa/issues/57)

## Repository access

**Confirmed.**

| Check | Result |
|---|---|
| Clone | `/agent/repos/GuildMa` |
| Remote | `https://github.com/Jongkyung-Ko/GuildMa` |
| Branch at audit | `cursor/bc-e5099b95-7b92-4657-bac5-d134bccec36f-ab9f` |
| `HEAD` | `527ec77` (`Merge pull request #19`, same commit as `origin/main`) |
| GitHub issue #57 | Readable (open) |

Files read successfully:

- `AGENTS.md`
- `.cursor/rules/autonomous-visual-review.mdc`
- `.cursor/rules/guild-hall-landscape.mdc`
- `README.md`
- `docs/autonomous-visual-review.md`
- `docs/PHASE1.md`
- `01_Documents/프로젝트_안내.md`
- `project.godot`
- `scenes/main/main.tscn`
- `.github/workflows/web-preview.yml`

## Godot version and entry point

Discoverable from the project. The engine binary is not installed on this Cloud Agent VM.

| Item | Value | Source |
|---|---|---|
| Engine line | Godot 4.3 (`config_version=5`) | `project.godot` header |
| Feature flags | `4.3`, `GL Compatibility` | `config/features` |
| Project name | GuildMaster | `config/name` |
| Main scene | `res://scenes/main/main.tscn` | `run/main_scene` |
| Main node | `Main` (`Node`) with `res://scripts/core/main.gd` | `scenes/main/main.tscn` |
| Viewport | 1280×720, stretch `canvas_items` / `expand` | `[display]` |
| Renderer | `gl_compatibility` | `[rendering]` |
| README requirement | Godot 4.3+ | `README.md` |
| CI pin | Godot **4.3.0** stable, export templates, binary name `godot` | `.github/workflows/web-preview.yml` |
| Web export | preset `Web` → `web/index.html` | `export_presets.cfg` |

`command -v godot`, `command -v godot4`, and lookups under `/usr/bin`, `/usr/local/bin`, `/opt`, and `/tmp` found no Godot binary. `xvfb-run` is installed (`/usr/bin/xvfb-run`).

## Validation and screenshot scripts

Documented agent commands (`AGENTS.md`, `docs/autonomous-visual-review.md`):

```bash
# Full-screen hall audit (844×390 and 1366×768, distinct selection states)
DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_guild_hall_audit.gd

# Autonomous-review cycle (REVIEW_PHASE=before|after)
REVIEW_PHASE=before DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_autonomous_review.gd

# Landscape regression (town / facilities / hall)
DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_pr16_regression.gd

# Functional hall validate (not visual PASS)
DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/validate_guild_hall.gd
```

`validate_guild_hall.gd` also documents a headless form: `godot4 --headless --path . -s res://scripts/core/validate_guild_hall.gd`.

Phase 1 functional smoke test (`docs/PHASE1.md`, `scripts/core/smoke_test.gd`):

```bash
godot4 --headless --path . -s res://scripts/core/smoke_test.gd
```

Other `scripts/core` runners present in the tree (not executed this run):

**Validate:** `validate_attack_anim.gd`, `validate_audio.gd`, `validate_combat_ai.gd`, `validate_combat_feel.gd`, `validate_combat_spacing.gd`, `validate_direction_travel.gd`, `validate_dungeon.gd`, `validate_guild_hall.gd`, `validate_hunt_maze.gd`, `validate_hunt_mp3_spawn.gd`, `validate_hunt_reentry.gd`, `validate_korean_font.gd`, `validate_pause.gd`, `validate_phase2_1.gd`, `validate_shop_blacksmith.gd`, `validate_sprite_align.gd`.

**Capture:** `capture_attack_phases.gd`, `capture_audio_pr11.gd`, `capture_autonomous_review.gd`, `capture_combat_feel.gd`, `capture_direction_pad.gd`, `capture_dungeon_visual.gd`, `capture_guild_hall.gd`, `capture_guild_hall_audit.gd`, `capture_guild_hall_responsive.gd`, `capture_hunt_minimap.gd`, `capture_mage_cast.gd`, `capture_pr16_regression.gd`, `capture_release_path.gd`, `capture_shop_blacksmith.gd`, `capture_sprite_align.gd`.

Guild Hall eye-check sizes remain **844×390** and **1366×768** only. Automated validate output is evidence for a later reviewer. It is not visual PASS. Cursor cannot start a second QA agent from Godot or from a capture script.

## Runtime limits in this Cloud Agent environment

Probed on this VM. No capture PNGs were produced.

1. **No Godot binary.** Every documented `godot` / `godot4` command fails before the project loads. Headless smoke tests and X11 screenshot scripts are both blocked.
2. **Display auth is not in the default shell.** `DISPLAY=:1` is set, and `/tmp/.X11-unix/X1` is present (X.Org 21.1.11, 1920×1200). `xdpyinfo` fails with `XAUTHORITY` unset and succeeds with `XAUTHORITY=/home/ubuntu/.Xauthority`. A future capture command needs that variable as well as a Godot binary.
3. **Headless frames are not visual QA.** Project rules require a real display and an independent reader of the full-screen PNGs. `--headless` null images, script exit codes, and this document do not clear a visual check.
4. **No second agent from inside the game.** Independent visual QA has to be a separate session that reads the PNGs. This smoke test has nothing for that session to judge.

## Recommended next integration step

Install **Godot 4.3.0 stable** on the Cloud Agent image the same way CI does (`chickensoft-games/setup-godot` in `.github/workflows/web-preview.yml`), and expose it as both `godot` and `godot4`.

Then run only the headless functional check:

```bash
godot4 --headless --path . -s res://scripts/core/smoke_test.gd
```

After that passes, run `validate_guild_hall.gd` headless. Screenshot capture is a later step: set `XAUTHORITY=/home/ubuntu/.Xauthority` and `DISPLAY=:1`, write PNGs with `capture_guild_hall_audit.gd`, and hand those files to a separate QA session. Leave game source, UI, and `project.godot` unchanged until a feature task asks for them.
