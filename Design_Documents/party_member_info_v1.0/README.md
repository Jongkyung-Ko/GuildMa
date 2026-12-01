# GuildMaster Party Member Info Asset Package v1.0

## 포함 내용
- `references/party_member_info_mockup.png`: 최신 파티원 정보 화면 시안
- `assets/icons/job/`: 직업 아이콘 5종
- `assets/icons/stat/`: HP/ATK/DEF 아이콘 3종
- `assets/icons/skill/`: 스킬 스타일 샘플 6종
- `assets/icons/action/`: 액션 아이콘 9종
- `assets/icons/equipment/`: 장비 아이콘 4종
- `assets/icons/stats/`: 마법력/속도 아이콘 2종
- `assets/sprites/characters/party_detail/`: 아렌/가렌/리사/세이라/카이 초상화 5종(512×512)
- `assets/frames/`: 프레임 참고 자산
- `docs/GuildMaster_Guild_Party_Formation_UI_Spec_v1.0.pdf`: 기준 사양서
- `docs/Cursor_Prompt_PartyMember_Info_v1.0.txt`: Cursor 구현 프롬프트
- `ASSET_MANIFEST.csv`: PNG 크기/형식 목록

## 저장소 적용 위치
패키지의 `assets/` 하위 경로를 저장소 루트의 `assets/`에 병합한다. `references/`와 `docs/`는 디자인/개발 참고 자료로 저장소 루트의 `Design_Documents/party_member_info_v1.0/` 아래에 둔다. 기존 초상화 파일을 덮어쓰지 말 것.

사양서의 기준 해상도는 1536×864이며 직업/스탯/스킬/액션 아이콘 경로는 `assets/icons/...`로 명시되어 있다. 기존 초상화/전투 스프라이트 재사용이 원칙이므로 이번 초상화 5종은 별도 `party_detail/` 폴더에 분리했다.
