# GuildMaster audio

## Layout

- `sfx/` — WAV one-shots / loops from SFX Pack v1
- `sfx/06_blacksmith_hammer.wav` — recorded anvil strike for blacksmith enhance and socket (OpenGameArt “Blacksmith's Hammer” by VishwaJai, CC0)
- `sfx/07_gate_breach.wav` — short boom played when a siege gate collapses
- `sfx/hit/` — hunt hit sounds by what struck (slash, blunt, claw, arrow, magic), bow shot, critical and kill accents, body fall. Synthesized by `tools/build_hit_sfx.py`; original work, no samples
- `sfx/skill/` — skill-cast voices and short magic effects
  - `f1_` `f2_` `f3_` — Cici Fyre, RPG Voice Starter Pack, CC0. Female guild members.
  - `m_` — John Carroll, Warrior Voice Pack, CC0. Male guild members.
  - `fx_` — Zeno Studio, Fantasy Magic SFX (https://zenostudio.itch.io/fantasy-magic-sfx-spell-casting-charging). Free for personal and commercial projects, credit optional, no redistribution as a sound pack. Spell whoosh and release.
  - Skill voices play quieter than the base hit and magic one-shots.
- `music/` — primary player-facing BGM (MP3)
- `bgm/` — legacy MIDI/OGG pack (elite/mid + playlist still use OGG)

## Active BGM map (`AudioManager`)

| Key | File | When |
|-----|------|------|
| `title` | `music/sovereign_of_the_keep.mp3` | Game start / title screen |
| `town` | `music/morning_dew_on_stone.mp3` | Town + facilities |
| `world_map` | `music/world_map_bgm.mp3` | World map screen |
| `hunt` | `music/hunting_ground_bgm.mp3` | Hunt exploration and hunt-goal boss bed |
| `combat` | `music/tobitate_aoi_sora.mp3` | Non-boss fight BGM (restored from pre-#76) |
| `mission` | `music/victory_s_sharp_edge.mp3` | 미션 수행 — normal mission tiles |
| `mission_boss` | `music/gloria_nell_arena.mp3` | 미션 수행 — boss tile |
| `boss` / `combat_boss` | `music/boss_battle_bgm.mp3` | Final boss intensity (unchanged) |
| `credits` | `music/ending_credits_bgm.mp3` | Credits screen (title menu) |
| `combat_epic` … `combat_hunting` | `bgm/03`…`02` OGG | Normal combat shuffle playlist |
| `combat_metal` / `combat_heroic` | OGG | Elite / mid-boss intensity loops |

Fade between tracks uses `FADE_SEC` (1.5s) on the single `BgmPlayer`. Town, world-map, hunt-exploration, and boss BGM are unchanged by the battle restore. `tobitate_aoi_sora.mp3` is the active non-boss battle track again (same file as main `05ea413`). `06_combat_boss_intensity.ogg` stays on disk and is not the active boss key.

Normal combat still shuffles Epic → Heroic → Metal → Hunting (end-of-track fade, no consecutive repeat). Web browsers require a first click/key before audio starts; desktop builds start right away.

## Legacy MIDI / OGG pack

Godot 4.3 HTML5 has **no GM synth**, so older authored `.mid` files were rendered to `.ogg` under `bgm/`. Those remain for combat intensity / playlist and as source archives.

Re-render (dev machine):

```bash
SF=/usr/share/sounds/sf2/FluidR3_GM.sf2
fluidsynth -ni "$SF" 01_town_theme.mid -F /tmp/01_town_theme.wav -r 44100
ffmpeg -y -i /tmp/01_town_theme.wav -c:a libvorbis -q:a 5 01_town_theme.ogg
```
