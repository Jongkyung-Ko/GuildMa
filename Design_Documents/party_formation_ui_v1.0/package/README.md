# GuildMaster 길드 파티 구성 UI 자산 패키지 v1.0

설계용 패키지입니다. **`assets/ui/party/`에 설치하지 않습니다.**

## 폴더

| 경로 | 개수 | 용도 |
|---|---|---|
| `assets/icons/job/` | 5 | 직업 아이콘 |
| `assets/icons/stat/` | 3 | HP/ATK/DEF |
| `assets/icons/skill/` | 6 | 스킬 스타일 샘플 |
| `assets/icons/action/` | 9 | 취소/삭제/확인/재생 계열 |
| `assets/frames/` | 1 | 캐릭터 카드 프레임 소스 |
| `references/` | 1 | 레이아웃 참조 webp |

합계 이미지 **24** + 참조 **1** = manifest **25**행 (`ASSET_MANIFEST.csv` / `.json`).

## 사양서 PDF (단일 원본)

패키지 안 `docs/` 사본은 제거했습니다. 원본만 사용하세요:

`Design_Documents/party_formation_ui_v1.0/GuildMaster_Guild_Party_Formation_UI_Spec_v1.0.pdf`

## 표시 크기 권장

직업 32–48px · 능력치 20–28px · 스킬 48–64px · 액션 24–40px (소스 아이콘은 대체로 256×256).

## 주의

- 캐릭터 초상화·전투 스프라이트는 포함되지 않음 → 기존 `assets/sprites/characters/` 사용.
- `ornate_character_card_frame_source.png`는 RGB이며 체크무늬가 픽셀에 베이크되어 있음(알파 아님).
