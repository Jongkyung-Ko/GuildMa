# Independent visual QA — siege central tower

Independent QA agent read every full-screen PNG. Automated validators are not visual truth.

Captures: `docs/reviews/siege-tower/captures/`  
Sizes: 1648×928, 1366×768, 844×390  
States: `deploy_plaza`, `deploy_tower`, `breach_tower`

## Verdict: PASS

All 9 captures were read at full size. PNG headers match the filenames. States are distinct. No outcome dialog covers the field. Colored lane boxes match existing siege chrome and do not newly hide the keep garrison or HP plate.

### Observations per capture

- `deploy_plaza_1648x928.png` — Zoomed-out castle interior: about 10 defenders stand on the ring around the statue (not inside the plinth), keep plate `탑 5550 / 5550` sits above the statue, and the side panel shows a fourth `탑 5550/5550` row clear of the command buttons.
- `deploy_tower_1648x928.png` — Zoomed keep: 10 named defenders around the statue, `탑 5550 / 5550` readable and clear of the statue/actors, nameplates separated, HUD/zoom/toast/command bar unclipped.
- `breach_tower_1648x928.png` — After 중문 is down: attackers and support are inside toward the keep, tower HP is visibly reduced (`탑 4551 / 5550` on plate and panel), labels stay mostly readable with only local combat overlap.
- `deploy_plaza_1366x768.png` — Same plaza deploy as native, scaled to 1366×768: garrison ring, keep plate, and fourth `탑` HP row remain visible; chrome is intact.
- `deploy_tower_1366x768.png` — Keep zoom at 1366×768: 10 defenders on the plaza ring, readable plate and nameplates, `성문·탑 HP` fourth row does not collide with buttons below.
- `breach_tower_1366x768.png` — Breach at 1366×768: attackers around the keep, plate and panel show `4551/5550`, side HP block and bottom bar remain separated.
- `deploy_plaza_844x390.png` — Compact landscape overview: plaza garrison and `탑 5550 / 5550` plate still readable enough, fourth `탑` row present, top HUD / zoom / toast / bottom bar not clipped.
- `deploy_tower_844x390.png` — Compact keep zoom: plate `탑 5550 / 5550` readable, defenders around the statue, nameplates small but distinguishable, HP panel clear of command buttons.
- `breach_tower_844x390.png` — Compact breach: plate and panel show damaged `탑 4551 / 5550`, attackers toward the keep, 844 tower HP row and keep plate remain playable, no clipped chrome.

### Numbered defects

(empty)
