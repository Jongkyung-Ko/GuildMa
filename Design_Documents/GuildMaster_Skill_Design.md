# GuildMaster — 직업 핵심 스킬 설계서

**Version 1.0 | 2026-12-05**  
**범위:** 군주, 탱커, DPS, 힐러, 마법사. 직업마다 핵심 스킬 3개.

이 문서는 `GuildMaster_Member_Monster_Stats_v1.2.md` 9장이 비워 둔 길드원 스킬 목록의 1차 등록이다. ID 형식은 그 문서의 `SK_LRD` / `SK_TNK` / `SK_DPS` / `SK_HLR` / `SK_MAG` 규칙을 따른다. 보스 스킬(`SK_BOS_*`)과 GDD의 희귀 스킬·군주 스킬 트리는 여기서 다루지 않는다.

아래 수치는 초기 제안값이다. 전투에 넣은 뒤 조정한다.

---

## 1. 설계 원칙

- 한 직업의 핵심 스킬은 정확히 3개다.
- 그 직업으로 시작하거나 영입하면 3개를 모두 보유한다. 레벨로 하나씩 열지 않는다.
- 같은 직업은 같은 3개를 쓴다. 사람마다 다른 조합은 이후 희귀 스킬 설계에서 다룬다.
- 전투에서는 기본 공격과 함께 쿨다운이 돌아온 핵심 스킬을 자동으로 사용한다. 군주는 예외로 플레이어가 직접 쓴다.
- 이미 게임에 표시 이름으로 있는 기술은 그 이름을 유지한다. 빈자리는 같은 길이의 이름으로 채운다.
- 피해는 시전자 ATK 또는 MATK에 계수를 곱한 뒤, 기존 방어 공식을 적용한다. 회복과 보호막은 대상의 방어로 줄지 않는다.
- 둔화처럼 지속이 있는 효과는 보스에게 일반 몬스터의 20~40%만 적용한다. 능력치 설계서의 보스 제어 규칙을 그대로 쓴다.
- `004` 이후 ID는 성장 스킬과 희귀 스킬용으로 비워 둔다. 이 문서에서 부여하지 않는다.

## 2. 공통 필드

| 필드 | 의미 |
|---|---|
| 기준 능력치 | 계수를 곱하는 능력치. `ATK` 또는 `MATK` |
| 계수 | 기준 능력치에 곱하는 값 |
| MP | 사용 시 소모. 부족하면 그 스킬은 건너뛰고 기본 공격을 한다 |
| 쿨다운 | 사용한 뒤 다시 쓰기까지 초 |
| 유형 | `타격`, `돌진`, `광역`, `회복`, `보호`, `도발`, `강화` |

아이콘·모션·이펙트 파일명은 능력치 설계서 9.2의 접미사를 쓴다. 예: `SK_TNK_001_ICON.png`. 추가된 12명이 쓰는 탱커·DPS·힐러·마법사 아이콘 초안은 `assets/icons/skill/core/`에 있고, 같은 12개 스킬의 액션 초안은 `assets/sprites/skills/actions/SK_*_ACT.png`에 있다. 시전 모션과 타격 이펙트는 아직 없다. 군주 3종 아이콘과 액션도 아직 없다.

---

## 3. 군주

역할은 직접 싸움과 파티 지휘다. 세 기술은 공격, 수비, 지원으로 나뉜다.

| ID | 이름 | 유형 | 효과 | MP | 쿨다운 |
|---|---|---|---|---:|---:|
| `SK_LRD_001` | 지휘 | 강화 | 아군 전체 ATK·MATK +15%, 6초. 피해 없음 | 20 | 16초 |
| `SK_LRD_002` | 수비 | 강화 | 아군 전체 DEF·MDEF +15%, 6초. 피해 없음 | 20 | 16초 |
| `SK_LRD_003` | 돌격 | 돌진 | 적 1체. ATK×1.4 + MATK×0.6 | 15 | 8초 |

군주는 물리와 마법을 함께 쓰므로 돌격만 두 능력치를 더한다. 지휘와 수비는 서로 다른 버프이며 동시에 걸릴 수 있다.

군주는 스킬을 자동으로 쓰지 않는다. 플레이어가 군주 스킬 바로 직접 쓴다. 전투 수치와 스킬 트리는 `GuildMaster_Lord_Skill_Design.md`를 따르고, 위 표는 처음 설계다.

## 4. 탱커

역할은 적을 붙잡고 파티가 맞는 피해를 줄이는 것이다. 게임 데이터에 있던 세 이름을 그대로 쓴다.

| ID | 이름 | 유형 | 효과 | MP | 쿨다운 |
|---|---|---|---|---:|---:|
| `SK_TNK_001` | 방패 막기 | 보호 | 자신. 받는 피해 −40%, 4초 | 12 | 10초 |
| `SK_TNK_002` | 도발 | 도발 | 주변 160 안의 적. 5초 동안 이 탱커를 공격. 함께 ATK×0.4 | 15 | 12초 |
| `SK_TNK_003` | 견고함 | 보호 | 자신. DEF +30% 8초, 최대 HP 15% 보호막 | 18 | 14초 |

도발은 이미 다른 대상을 보고 있는 적도 탱커로 돌린다. 보스는 도발 시간을 일반 몬스터의 20~40%만 적용한다.

## 5. DPS

역할은 한 대상을 따라가 물리 피해를 넣는 것이다. `연속 베기`와 `급습`은 기존 이름이다.

| ID | 이름 | 유형 | 효과 | MP | 쿨다운 |
|---|---|---|---|---:|---:|
| `SK_DPS_001` | 연속 베기 | 타격 | 적 1체. ATK×0.55를 3회. 합계 ATK×1.65 | 10 | 6초 |
| `SK_DPS_002` | 급습 | 돌진 | 적 1체까지 접근한 뒤 ATK×1.4. 이 타격만 치명타 확률 +15%p | 12 | 8초 |
| `SK_DPS_003` | 일섬 | 타격 | 적 1체. ATK×2.0. 대상 HP가 40% 미만이면 ATK×2.6 | 18 | 12초 |

연속 베기는 자주 쓰는 기본 연계, 급습은 접근, 일섬은 마무리 한 방이다.

## 6. 힐러

역할은 아군 HP를 유지하는 것이다. `치유`는 기존 이름이다.

| ID | 이름 | 유형 | 효과 | MP | 쿨다운 |
|---|---|---|---|---:|---:|
| `SK_HLR_001` | 치유 | 회복 | HP 비율이 가장 낮은 아군 1명. MATK×2.2 회복 | 18 | 5초 |
| `SK_HLR_002` | 축복 | 회복 | 아군 전체. MATK×1.0 회복 | 30 | 14초 |
| `SK_HLR_003` | 보호막 | 보호 | HP 비율이 가장 낮은 아군 1명. MATK×1.6 만큼의 보호막, 6초 | 22 | 12초 |

치유와 축복은 HP가 최대인 대상에게는 쓰지 않는다. 보호막은 남은 보호막이 새 값보다 작을 때만 갱신한다.

## 7. 마법사

역할은 먼 거리에서 마법 피해를 넣는 것이다. `마력탄`과 `화염구`는 기존 이름이다.

| ID | 이름 | 유형 | 효과 | MP | 쿨다운 |
|---|---|---|---|---:|---:|
| `SK_MAG_001` | 마력탄 | 타격 | 적 1체. MATK×1.3 | 8 | 4초 |
| `SK_MAG_002` | 화염구 | 광역 | 대상 주변 120. MATK×1.6 | 20 | 9초 |
| `SK_MAG_003` | 냉기탄 | 타격 | 적 1체. MATK×0.9. 이동 속도 −40%, 3초 | 16 | 10초 |

화염구는 아군을 맞히지 않는다. 냉기탄의 둔화는 보스에게 20~40% 길이만 적용한다.

---

## 8. 직업별 한 줄

| 직업 | 1 | 2 | 3 |
|---|---|---|---|
| 군주 | 지휘 | 수비 | 돌격 |
| 탱커 | 방패 막기 | 도발 | 견고함 |
| DPS | 연속 베기 | 급습 | 일섬 |
| 힐러 | 치유 | 축복 | 보호막 |
| 마법사 | 마력탄 | 화염구 | 냉기탄 |

## 9. 에셋 레지스트리

아이콘과 액션이 있는 12종은 저장소 경로를 적는다. 군주 3종과 이펙트는 아직 예약 경로다.

| Skill ID | 스킬명 | 아이콘 경로 | 모션 경로 | 이펙트 경로 | 상태 |
|---|---|---|---|---|---|
| `SK_LRD_001` | 지휘 | `Assets/Skills/Icons/Lord/SK_LRD_001_ICON.png` | `Assets/Skills/Animations/Lord/SK_LRD_001_ACT.png` | `Assets/Skills/Effects/SK_LRD_001_FX.png` | 설계 |
| `SK_LRD_002` | 수비 | `Assets/Skills/Icons/Lord/SK_LRD_002_ICON.png` | `Assets/Skills/Animations/Lord/SK_LRD_002_ACT.png` | `Assets/Skills/Effects/SK_LRD_002_FX.png` | 설계 |
| `SK_LRD_003` | 돌격 | `Assets/Skills/Icons/Lord/SK_LRD_003_ICON.png` | `Assets/Skills/Animations/Lord/SK_LRD_003_ACT.png` | `Assets/Skills/Effects/SK_LRD_003_FX.png` | 설계 |
| `SK_TNK_001` | 방패 막기 | `assets/icons/skill/core/SK_TNK_001_ICON.png` | `assets/sprites/skills/actions/SK_TNK_001_ACT.png` | `Assets/Skills/Effects/SK_TNK_001_FX.png` | 아이콘·액션 초안 |
| `SK_TNK_002` | 도발 | `assets/icons/skill/core/SK_TNK_002_ICON.png` | `assets/sprites/skills/actions/SK_TNK_002_ACT.png` | `Assets/Skills/Effects/SK_TNK_002_FX.png` | 아이콘·액션 초안 |
| `SK_TNK_003` | 견고함 | `assets/icons/skill/core/SK_TNK_003_ICON.png` | `assets/sprites/skills/actions/SK_TNK_003_ACT.png` | `Assets/Skills/Effects/SK_TNK_003_FX.png` | 아이콘·액션 초안 |
| `SK_DPS_001` | 연속 베기 | `assets/icons/skill/core/SK_DPS_001_ICON.png` | `assets/sprites/skills/actions/SK_DPS_001_ACT.png` | `Assets/Skills/Effects/SK_DPS_001_FX.png` | 아이콘·액션 초안 |
| `SK_DPS_002` | 급습 | `assets/icons/skill/core/SK_DPS_002_ICON.png` | `assets/sprites/skills/actions/SK_DPS_002_ACT.png` | `Assets/Skills/Effects/SK_DPS_002_FX.png` | 아이콘·액션 초안 |
| `SK_DPS_003` | 일섬 | `assets/icons/skill/core/SK_DPS_003_ICON.png` | `assets/sprites/skills/actions/SK_DPS_003_ACT.png` | `Assets/Skills/Effects/SK_DPS_003_FX.png` | 아이콘·액션 초안 |
| `SK_HLR_001` | 치유 | `assets/icons/skill/core/SK_HLR_001_ICON.png` | `assets/sprites/skills/actions/SK_HLR_001_ACT.png` | `Assets/Skills/Effects/SK_HLR_001_FX.png` | 아이콘·액션 초안 |
| `SK_HLR_002` | 축복 | `assets/icons/skill/core/SK_HLR_002_ICON.png` | `assets/sprites/skills/actions/SK_HLR_002_ACT.png` | `Assets/Skills/Effects/SK_HLR_002_FX.png` | 아이콘·액션 초안 |
| `SK_HLR_003` | 보호막 | `assets/icons/skill/core/SK_HLR_003_ICON.png` | `assets/sprites/skills/actions/SK_HLR_003_ACT.png` | `Assets/Skills/Effects/SK_HLR_003_FX.png` | 아이콘·액션 초안 |
| `SK_MAG_001` | 마력탄 | `assets/icons/skill/core/SK_MAG_001_ICON.png` | `assets/sprites/skills/actions/SK_MAG_001_ACT.png` | `Assets/Skills/Effects/SK_MAG_001_FX.png` | 아이콘·액션 초안 |
| `SK_MAG_002` | 화염구 | `assets/icons/skill/core/SK_MAG_002_ICON.png` | `assets/sprites/skills/actions/SK_MAG_002_ACT.png` | `Assets/Skills/Effects/SK_MAG_002_FX.png` | 아이콘·액션 초안 |
| `SK_MAG_003` | 냉기탄 | `assets/icons/skill/core/SK_MAG_003_ICON.png` | `assets/sprites/skills/actions/SK_MAG_003_ACT.png` | `Assets/Skills/Effects/SK_MAG_003_FX.png` | 아이콘·액션 초안 |

## 10. 구현 상태

새 게임, 저장 불러오기, 영입 시 그 직업의 핵심 스킬 3개가 스킬 ID로 멤버에게 들어간다. 멤버 정보 화면은 아이콘 3개와, 고른 스킬의 액션 장면을 보여 준다. 군주 3종은 이름만 있고 전용 아이콘·액션은 아직 없다.

아군 전투는 쿨다운이 돌아온 핵심 스킬을 기본 공격과 함께 자동으로 쓴다. MP가 부족하면 그 스킬은 건너뛰고 기본 공격을 한다. 물리 피해는 DEF, 마법 피해는 MDEF로 `피해 − 저항 × 완화`를 적용한다. 회복과 보호막은 방어로 줄지 않는다. 보스에게 거는 도발·둔화는 일반 지속의 30%(설계 범위 20~40%의 중간)만 적용한다.

사냥터·던전·미션 전투에서 스킬 피해는 시전 그림의 타격 프레임에 들어간다 (2027-01-01 결정).

- 타격 프레임은 `data/skills/skill_frames.json`의 `impact_frame`이다. 연속 베기는 `hit_frames` 3개에 한 번씩 나눠 들어간다. 시전 그림이 없는 캐릭터는 기본 공격 동작의 타격 프레임부터 한 프레임에 한 번씩 들어간다.
- 피해와 일섬의 HP 40% 조건은 맞는 순간의 능력치와 HP로 계산한다. 돌진 이동과 도발 효과는 시전할 때 바로 시작한다. 회복·보호·강화도 시전할 때 바로 적용한다.
- 맞기 전에 시전자가 쓰러지면 남은 타격은 취소된다. 대상이 먼저 쓰러지면 시전자 사거리 안의 가장 가까운 적이 맞고, 없으면 빗나간다.
- 공성전과 길드전은 시전할 때 피해가 들어가는 기존 방식을 유지한다.

모든 전투(사냥터·던전·미션·특수 조우·공성 보스전·공성 전장·길드전)에서 다른 캐릭터나 몬스터에게 쓰는 스킬은 걸린 대상에게 표시와 효과음을 낸다 (2027-01-01 결정). 종류는 `core_skills.json`의 `target_fx`다. 자신에게만 쓰는 방패 막기와 견고함은 없다. 공성 전장과 길드전에도 넣는다 (2027-01-02 변경). 두 전투는 인원이 많아 효과음을 줄이고 간격을 둔다. 공성 전장은 화면에 보이는 대상만 표시하고, 성능 모드에서는 오라를 단순한 빛으로 바꾼다.

| `target_fx` | 스킬 | 대상에게 보이는 것 | 지속 |
|---|---|---|---|
| `heal` | 치유, 축복, 힐러 기본 회복 | 푸른 오라와 떠오르는 십자 | 약 1초 |
| `shield` | 보호막 | 하늘색 방울 | 보호막이 남아 있는 동안 |
| `attack_up` | 지휘 | 주황 오라와 위쪽 화살표 | 약 1초 |
| `defense_up` | 수비 | 금색 오라와 방패 | 약 1초 |
| `taunt` | 도발 | 머리 위를 도는 별 3개 | 도발이 풀릴 때까지 |
| `strike` | 돌격, 연속 베기, 급습, 일섬, 도발의 타격 | 번쩍이는 타격 | 맞는 순간 |
| `arcane` | 마력탄 | 보라색 마력 폭발 | 맞는 순간 |
| `fire` | 화염구 | 범위 안 모든 적에게 불길 | 맞는 순간 |
| `ice` | 냉기탄 | 얼음 결정과 푸른 서리 | 둔화가 풀릴 때까지 |
| `curse` | 보스의 둔화 스킬 | 보라색 오라와 아래쪽 화살표 | 둔화가 풀릴 때까지 |

보스 스킬은 `target_fx`가 있으면 그것을(서리 송곳니는 `ice`), 없으면 둔화는 `curse`, 원거리는 `arcane`, 나머지는 `strike`를 쓴다. 보스가 부하를 회복시키면 `heal`이다. 그림과 소리는 `tools/build_skill_target_fx.py`로 만들고, 검증은 `validate_skill_target_fx.gd`다.

MP는 전투 중에 자연 회복하지 않는다. 군주 스킬 `마나의 샘`만 예외다. 전투가 끝나면 최대 MP의 15%(`승전의 여운`을 배우면 최대 30%)가 차고, 그 값이 다음 전투의 시작 MP가 된다. 전투력은 보유 스킬 수를 더한다.
