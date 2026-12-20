# Independent visual QA — occupying guilds

**Agent:** bc-29f0fc9b-73c0-5621-b6c7-6655098619bb  
**Sizes:** 844×390 + 1366×768

## Verdict: PASS

## Defects

None.

## Notes

Judged only from the full-screen PNGs listed below. No game run, no code edits, and no automated script treated as visual PASS.

Opened every listed capture under `docs/reviews/occupying-guilds/captures/`:

- `world_map_main_844x390.png`
- `world_map_main_1366x768.png`
- `castle_menu_eldria_844x390.png`
- `castle_menu_eldria_1366x768.png`
- `castle_menu_icecrown_844x390.png`
- `castle_menu_icecrown_1366x768.png`
- `castle_menu_abysscal_844x390.png`
- `castle_menu_abysscal_1366x768.png`
- `guild_info_eldria_844x390.png`
- `guild_info_eldria_1366x768.png`
- `guild_info_icecrown_844x390.png`
- `guild_info_icecrown_1366x768.png`
- `guild_info_abysscal_844x390.png`
- `guild_info_abysscal_1366x768.png`
- `guild_info_closed_eldria_844x390.png`
- `guild_info_closed_eldria_1366x768.png`
- `guild_info_closed_icecrown_844x390.png`
- `guild_info_closed_icecrown_1366x768.png`
- `guild_info_closed_abysscal_844x390.png`
- `guild_info_closed_abysscal_1366x768.png`

All files are landscape at the required sizes (844×390 and 1366×768).

World map main shows the continent, village/castle markers, and the right selection panel, with Elderwood selected by default.

Castle menus stay on the world map and show the occupying guild and lord: Eldria 아이언월 / 카론, Icecrown 프로스트월 / 에이라, Abysscal 어비스가드 / 네르갈. Eldria offers 공성전 입장 and 길드 정보; Icecrown and Abysscal offer 공성전 (소속 성만) with 길드 정보 still available. Return is present. Panel text and buttons are readable.

Guild info is members-only. Titles identify the guild members. Cards show name, job, and level. 카론, 에이라, and 네르갈 do not appear in the member lists. Detail is view-only. 닫기 is fully visible. Visible cards are whole; a scroll cue is present on the 844 lists.

Closed captures show the world map again with the same castle selected and the castle menu available.

On 844 panels, some hint lines wrap the last syllable onto the next line; the full string remains visible. 1366 world-map screens leave a dark band between the header and the map; markers, labels, and the selection panel remain intact. Those observations are not blocking defects for this review.
