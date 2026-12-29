# Boss art status

Every boss lives in `assets/sprites/monsters/bosses/<id>/` as 512×512 RGBA PNGs: `idle.png` plus
4-frame `attack/`, `hit/` and `death/`. `bone_golem` and `demon_king` also have `walk/`;
`demon_king` has `skill/`. Bosses without `walk/` reuse the idle frame while moving.
Timing: `data/combat/boss_animation_manifests.json`. Idle source pack: `GuildMaster_Boss_Assets_PR24.zip`.
Concept reference: `assets/art_reference/bosses_pr24/3020_original_concept_sheet.jpg`.

## Elf and orc versions

The nine field bosses have a stronger version per world, with the same file names as the human art:

| Folder | Look |
|---|---|
| `bosses/<id>/elf/` | Emerald and silver, glowing runes, soft green aura |
| `bosses/<id>/orc/` | Crimson and ash, horns and spikes, embers and smoke |

| `<id>` | Human boss (village) | Elf boss (village) | Orc boss (village) |
|---|---|---|---|
| `fenrir` | 펜리르 (엘더우드) | 달빛송곳니 펜리르 (실바렌) | 피의송곳니 펜리르 (피의깃발) |
| `malkav` | 말카브 (문섀도우) | 은빛날개 바르가스 (이슬가) | 잿불날개 바르가스 (뼈문) |
| `malachi` | 말라키 (미스트폴) | 별빛 대현자 모르그 (반딧불골) | 해골 대현자 모르그 (북소리골) |
| `gorgon` | 고르곤 (프로스트하임) | 세계수 키클로트 (서리잎) | 전쟁목 키클로트 (잿가루) |
| `lilith` | 릴리스 (스톤가드) | 달의 세라피나 (별무리) | 피의 세라피나 (쇠사슬) |
| `bone_golem` | 본 골렘 (그레이브홀) | 수정 거신 바르둠 (안개샘) | 뼈 거신 바르둠 (늑대이빨) |
| `behemoth` | 베히모스 (데몬폴) | 은엄니 그라모크 (이끼문) | 철엄니 그라모크 (용암목) |
| `vorak` | 보락 (데드크라운) | 황혼군주 아자르 (덩굴다리) | 잿불군주 아자르 (해골능) |
| `morgana` | 모르가나 (어비스게이트) | 영원의 빙령 니벨 (황혼잎) | 용암 빙령 니벨 (검은굴) |

`demon_king` and `volcano_warden` have one version only.

Rebuild (never touches the human art; needs Pillow and numpy):

```bash
python3 tools/build_boss_world_variants.py                       # all 242 frames
python3 tools/build_boss_world_variants.py --boss vorak --world orc
```

- `tools/boss_world_variant_anchors.py` holds the hand-marked eye, head, shoulder and chest points per frame.
  If a human frame changes, update its anchors first, then rebuild.
- `SpriteFactory.boss_world_art_dir()` picks the folder from the `elf_` / `orc_` boss id and falls back to the human art.
- The body is drawn at 0.94 on the canvas and shown at ×1.064 in combat, so it ends up the same size as the human boss.

Still missing: dedicated skill frames (all but `demon_king`) and skill VFX art.
