/* Lord skill tree design draft: classic RPG icon-node tree with SVG connectors. */
(() => {
  "use strict";

  const MAX_LEVEL = 60;
  const SPEC_LEVEL = 20;
  const SPEC_MAX = 5;
  const RESET_STONES = 10; // draft placeholder cost

  const SKILLS = {
    banner:  { branch: "aura", max: 3, icon: "flag", name: "용기의 깃발", desc: "파티 공격력을 올리는 공격 오라" },
    bond:    { branch: "aura", max: 3, icon: "bond", name: "결속", desc: "파티가 받는 피해를 줄이는 방어 오라" },
    veteran: { branch: "aura", max: 3, icon: "star", name: "노련한 지휘", desc: "레벨이 낮은 길드원의 능력치를 보정", parent: "banner" },
    iron:    { branch: "aura", max: 3, icon: "shield", name: "철벽 오라", desc: "파티 방어력을 올리는 방어 오라", parent: "bond" },
    majesty: { branch: "aura", max: 3, icon: "crown", name: "왕의 위엄", desc: "적의 공격력을 낮춤", needSpec: true },
    command: { branch: "aura", max: 3, icon: "hourglass", name: "전장 장악", desc: "커맨드 재사용 대기 시간을 줄임", needSpec: true },
    shout:   { branch: "burst", max: 3, icon: "horn", name: "승리의 함성", desc: "잠깐 무적이 되고 공격력이 오름", needAura: true },
    song:    { branch: "burst", max: 3, icon: "harp", name: "격려의 노래", desc: "아군 전원의 HP를 회복", needAura: true },
    hero:    { branch: "ult", max: 4, icon: "phoenix", name: "용사의 귀환", desc: "전쟁 중 쓰러진 길드원을 부활", needBurst: true },
    last:    { branch: "ult", max: 1, icon: "seal", name: "최후의 명령", desc: "군주가 쓰러지면 한 번 반드시 부활하고, 주변의 쓰러진 동료도 함께 부활", parent: "hero" },
    thunder: { branch: "attack", max: 5, icon: "lightning", name: "멸망의 낙뢰", desc: "칼을 휘두른 방향으로 낙뢰가 떨어져 범위 피해와 상태 이상을 줌. 군주는 위험 지역에 들어가지 않아도 됨" }
  };
  const SPECS = {
    balanced: { name: "균형 오라", atk: 50, def: 50, icon: "scales" },
    attack:   { name: "공격 특화", atk: 70, def: 30, icon: "swords" },
    defense:  { name: "방어 특화", atk: 30, def: 70, icon: "tower" }
  };
  const IDS = Object.keys(SKILLS);
  const auraIds = IDS.filter(id => SKILLS[id].branch === "aura");

  // Drawn emblems (24x24 viewBox), no emoji.
  const EMBLEMS = {
    flag: '<path d="M6 21V3"/><path d="M6 4h12l-3 4 3 4H6z" fill="currentColor" fill-opacity=".35"/>',
    bond: '<circle cx="9" cy="12" r="5"/><circle cx="15" cy="12" r="5"/>',
    star: '<path d="M12 3l2.6 5.6 6 .7-4.5 4.1 1.2 6L12 16.4 6.7 19.4l1.2-6L3.4 9.3l6-.7z" fill="currentColor" fill-opacity=".3"/>',
    shield: '<path d="M12 3l8 3v6c0 5-3.5 8-8 9-4.5-1-8-4-8-9V6z" fill="currentColor" fill-opacity=".25"/><path d="M12 7v9M8 11h8"/>',
    crown: '<path d="M4 18h16l1-10-5 4-4-7-4 7-5-4z" fill="currentColor" fill-opacity=".3"/><path d="M5 21h14"/>',
    hourglass: '<path d="M6 3h12M6 21h12"/><path d="M7 3c0 5 5 6 5 9s-5 4-5 9M17 3c0 5-5 6-5 9s5 4 5 9"/><path d="M9 18h6l-3-3z" fill="currentColor"/>',
    horn: '<path d="M4 10v4h3l9 5V5l-9 5z" fill="currentColor" fill-opacity=".3"/><path d="M18 9c1.5 1.5 1.5 4.5 0 6"/>',
    harp: '<path d="M5 20V5c6 0 12 3 14 8 1 3-1 7-5 7z" fill="currentColor" fill-opacity=".2"/><path d="M9 8v11M12 9.5V19M15 12v6"/>',
    phoenix: '<path d="M12 21c-3-3-3-6-1-8-2 0-4 1-6 3 0-5 3-8 6-8-1-2 0-4 1-5 1 1 2 3 1 5 3 0 6 3 6 8-2-2-4-3-6-3 2 2 2 5-1 8z" fill="currentColor" fill-opacity=".35"/>',
    seal: '<circle cx="12" cy="12" r="8"/><path d="M12 6v12M8.5 9.5l7 5M15.5 9.5l-7 5"/>',
    lightning: '<path d="M13 2L5 13h6l-1 9 8-12h-6z" fill="currentColor" fill-opacity=".45"/>',
    scales: '<path d="M12 4v16M7 20h10M5 7h14"/><path d="M5 7l-3 6h6zM19 7l-3 6h6z" fill="currentColor" fill-opacity=".3"/>',
    swords: '<path d="M5 4l11 11M19 4L8 15"/><path d="M4 17l3 3M20 17l-3 3M14 17l3-3M10 17l-3-3"/>',
    tower: '<path d="M5 21V8h3V5h2v3h4V5h2v3h3v13z" fill="currentColor" fill-opacity=".25"/><path d="M10 21v-5h4v5"/>'
  };
  const emblem = key => '<svg viewBox="0 0 24 24" aria-hidden="true" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">' + EMBLEMS[key] + "</svg>";

  const fresh = () => ({ level: 1, ranks: Object.fromEntries(IDS.map(id => [id, 0])), spec: null, specRank: 0, cmd: false });
  let st = fresh();

  const t = s => (window.GuildI18n ? window.GuildI18n.translate(s) : s);
  const auraRanks = () => auraIds.reduce((n, id) => n + st.ranks[id], 0);
  const auraLevel = () => auraRanks() + st.specRank;
  const spent = () => IDS.reduce((n, id) => n + st.ranks[id], 0) + st.specRank;
  const total = () => st.level - 1; // one point per level-up
  const left = () => total() - spent();

  function lockReason(id) {
    const s = SKILLS[id];
    if (s.parent && st.ranks[s.parent] < 1) return t("{skill} 1단계 필요").replace("{skill}", t(SKILLS[s.parent].name));
    if (s.needAura && auraRanks() < 1) return t("패시브 오라 1단계 필요");
    if (s.needBurst && st.ranks.shout + st.ranks.song < 1) return t("순간 폭발 액티브 1단계 필요");
    if (s.needSpec && st.specRank < 1) return t("오라 특화 1단계 필요");
    return "";
  }

  function invest(id) {
    const lock = lockReason(id);
    if (lock) return msg(lock);
    if (st.ranks[id] >= SKILLS[id].max) return msg(t("이미 최대 단계입니다."));
    if (left() < 1) return msg(t("남은 스킬 포인트가 없습니다. 군주 레벨을 올려 보세요."));
    st.ranks[id]++;
    msg("");
    render();
  }

  const children = id => IDS.filter(d => SKILLS[d].parent === id);

  function refundBlock(id) {
    if (st.ranks[id] < 1) return t("되돌릴 단계가 없습니다.");
    if (st.ranks[id] === 1) {
      for (const d of children(id)) {
        if (st.ranks[d] > 0) return t("{skill}의 선행 스킬이라 먼저 되돌려야 합니다.").replace("{skill}", t(SKILLS[d].name));
      }
      if (SKILLS[id].branch === "aura" && auraRanks() === 1) {
        if (st.ranks.shout + st.ranks.song > 0) return t("순간 폭발 액티브가 오라를 필요로 해서 먼저 되돌려야 합니다.");
        if (st.specRank > 0) return t("오라 특화가 오라를 필요로 해서 먼저 되돌려야 합니다.");
      }
      if (SKILLS[id].branch === "burst" && st.ranks.shout + st.ranks.song === 1 && st.ranks.hero > 0)
        return t("{skill}의 선행 스킬이라 먼저 되돌려야 합니다.").replace("{skill}", t(SKILLS.hero.name));
    }
    return "";
  }

  function refund(id) {
    const why = refundBlock(id);
    if (why) return msg(why);
    st.ranks[id]--;
    msg("");
    render();
  }

  function specLock() {
    if (st.level < SPEC_LEVEL) return t("군주 레벨 20부터 선택 가능");
    if (auraRanks() < 1) return t("패시브 오라 1단계 필요");
    return "";
  }

  function chooseSpec(key) {
    const why = specLock();
    if (why) return msg(why);
    if (st.spec && st.spec !== key && st.specRank > 0) return msg(t("특화를 바꾸려면 먼저 특화 단계를 모두 되돌리세요."));
    if (st.spec === key) {
      if (st.specRank >= SPEC_MAX) return msg(t("이미 최대 단계입니다."));
      if (left() < 1) return msg(t("남은 스킬 포인트가 없습니다. 군주 레벨을 올려 보세요."));
      st.specRank++;
    } else {
      st.spec = key; // choosing is free; ranks cost points
    }
    msg("");
    render();
  }

  function refundSpec(key) {
    if (st.spec !== key || st.specRank < 1) return msg(t("되돌릴 단계가 없습니다."));
    if (st.specRank === 1 && st.ranks.majesty + st.ranks.command > 0) return msg(t("후반 오라가 특화를 필요로 해서 먼저 되돌려야 합니다."));
    st.specRank--;
    if (st.specRank === 0) st.spec = null;
    msg("");
    render();
  }

  function setLevel(lv) {
    lv = Math.max(1, Math.min(MAX_LEVEL, lv));
    if (lv < SPEC_LEVEL && st.specRank > 0) return msg(t("레벨 20 아래로 내리려면 먼저 오라 특화를 되돌리세요."));
    if (lv - 1 < spent()) return msg(t("레벨을 내리려면 먼저 스킬 단계를 되돌리세요."));
    st.level = lv;
    if (lv < SPEC_LEVEL) st.spec = null;
    msg("");
    render();
  }

  // ---- values (draft placeholders, unchanged) ----
  const pct = n => (Math.round(n * 10) / 10).toString();
  function specShare() {
    if (!st.spec || st.specRank < 1) return { atk: 0, def: 0 };
    const f = st.specRank / SPEC_MAX;
    return { atk: 20 * (SPECS[st.spec].atk / 50) * f, def: 20 * (SPECS[st.spec].def / 50) * f };
  }
  function valueAt(id, n) {
    const al = auraLevel();
    switch (id) {
      case "banner": return t("파티 공격력 +{v}%").replace("{v}", 5 * n);
      case "bond": return t("파티 받는 피해 −{v}%").replace("{v}", 5 * n);
      case "veteran": return t("레벨 낮은 길드원 능력치 +{v}%").replace("{v}", 5 * n);
      case "iron": return t("파티 방어력 +{v}%").replace("{v}", 10 + 5 * (n - 1));
      case "majesty": return t("적 공격력 −{v}%").replace("{v}", 10 + 5 * (n - 1));
      case "command": return t("커맨드 재사용 대기 −{v}%").replace("{v}", 20 + 5 * (n - 1));
      case "shout": {
        const dur = 3 + (n - 1) + Math.floor(al / 4);
        const atk = 20 + 5 * (n - 1);
        const cd = Math.max(20, 60 - 5 * (n - 1) - al);
        return t("무적 {d}초 · 공격력 +{a}% · 재사용 {c}초").replace("{d}", dur).replace("{a}", atk).replace("{c}", cd);
      }
      case "song": {
        const heal = [40, 60, 100][n - 1];
        const cd = Math.max(15, 45 - 5 * (n - 1) - al);
        return t("아군 전원 HP {h}% 회복 · 재사용 {c}초").replace("{h}", heal).replace("{c}", cd);
      }
      case "hero": return t("부활 시 HP·MP {v}%").replace("{v}", [30, 50, 70, 100][n - 1]);
      case "last": return t("군주 HP·MP 50% 부활 · 주변 동료 HP·MP 50% 부활 · 전투당 1회");
      case "thunder": {
        let dmg = 60 + 20 * (n - 1);
        if (st.cmd) dmg *= 2;
        const status = n >= 3 ? t("감전") : t("둔화");
        return t("범위 피해 공격력의 {v}% · {s}").replace("{v}", dmg).replace("{s}", status) + (st.cmd ? " · " + t("커맨드 2배") : "");
      }
    }
    return "";
  }
  function nodeValue(id) {
    const r = st.ranks[id];
    return (r ? "" : t("1단계") + " ") + valueAt(id, Math.max(r, 1));
  }
  // Side text: current value -> next-rank value.
  function sideLines(id) {
    const r = st.ranks[id], max = SKILLS[id].max;
    if (r === 0) return [{ label: t("다음"), text: valueAt(id, 1) }];
    const lines = [{ label: t("현재"), text: valueAt(id, r) }];
    if (r < max && id !== "last") lines.push({ label: t("다음"), text: valueAt(id, r + 1), next: true });
    else if (id !== "last") lines.push({ label: "", text: t("최대 단계"), max: true });
    return lines;
  }
  function specLines(key) {
    const sp = SPECS[key];
    const r = st.spec === key ? st.specRank : 0;
    const val = n => {
      const f = n / SPEC_MAX;
      return t("공격 오라 +{a}% · 방어 오라 +{d}%").replace("{a}", pct(20 * (sp.atk / 50) * f)).replace("{d}", pct(20 * (sp.def / 50) * f));
    };
    const lines = [];
    if (r > 0) lines.push({ label: t("현재"), text: val(r) });
    if (r < SPEC_MAX) lines.push({ label: t("다음"), text: val(r + 1), next: true });
    else lines.push({ label: "", text: t("최대 단계"), max: true });
    return lines;
  }

  // ---- rendering ----
  const tree = document.getElementById("tree");
  const msgEl = document.getElementById("lord-msg");
  function msg(text) { msgEl.textContent = text; }
  const SVGNS = "http://www.w3.org/2000/svg";

  function bindActivate(node, key, onRefund) {
    node.tabIndex = 0;
    node.setAttribute("role", "button");
    node.setAttribute("aria-haspopup", "dialog");
    node.addEventListener("click", ev => { ev.stopPropagation(); openPanel(key); });
    node.addEventListener("keydown", ev => {
      if (ev.key === "Enter" || ev.key === " ") { ev.preventDefault(); openPanel(key); }
      if (ev.key === "-" || ev.key === "Backspace") { ev.preventDefault(); onRefund(); }
    });
    node.addEventListener("contextmenu", ev => { ev.preventDefault(); onRefund(); });
  }

  function sideHtml(lines, side) {
    return '<div class="sk-side ' + side + '">' + lines.map(l =>
      '<span class="sk-line' + (l.next ? " next" : "") + (l.max ? " max" : "") + '">' +
      (l.label ? '<b>' + l.label + "</b> " : "") + "<span></span></span>").join("") + "</div>";
  }
  function fillSide(node, lines) {
    node.querySelectorAll(".sk-line > span").forEach((s, i) => { s.textContent = lines[i].text; });
  }

  function skillNode(id, x, y) {
    const s = SKILLS[id];
    const r = st.ranks[id];
    const lock = lockReason(id);
    const n = document.createElement("div");
    n.className = "sk" + (lock ? " locked" : "") + (r ? " active" : "") + (r >= s.max ? " maxed" : "") + (panelKey === id ? " selected" : "");
    n.style.left = x + "%";
    n.style.top = y + "px";
    n.dataset.id = id;
    n.dataset.node = id;
    n.innerHTML =
      '<div class="sk-orb"><span class="sk-emblem">' + emblem(s.icon) + "</span>" +
      "</div>" +
      '<span class="sk-badge">' + r + "/" + s.max + "</span>" +
      '<div class="sk-name"></div>';
    n.querySelector(".sk-name").textContent = t(s.name);
    n.setAttribute("aria-disabled", lock ? "true" : "false");
    n.setAttribute("aria-label", t(s.name) + " " + r + "/" + s.max);
    bindActivate(n, id, () => refund(id));
    return n;
  }

  function specNode(key, x, y) {
    const sp = SPECS[key];
    const lock = specLock();
    const r = st.spec === key ? st.specRank : 0;
    const n = document.createElement("div");
    n.className = "sk spec" + (lock ? " locked" : "") + (r ? " active" : "") + (r >= SPEC_MAX ? " maxed" : "") + (panelKey === "spec-" + key ? " selected" : "");
    n.style.left = x + "%";
    n.style.top = y + "px";
    n.dataset.spec = key;
    n.dataset.node = "spec-" + key;
    n.innerHTML =
      '<div class="sk-orb"><span class="sk-emblem">' + emblem(sp.icon) + "</span>" +
      "</div>" +
      '<span class="sk-badge">' + r + "/" + SPEC_MAX + "</span>" +
      '<div class="sk-name"></div>';
    n.querySelector(".sk-name").textContent = t(sp.name);
    n.setAttribute("aria-disabled", lock ? "true" : "false");
    n.setAttribute("aria-label", t(sp.name) + " " + r + "/" + SPEC_MAX);
    bindActivate(n, "spec-" + key, () => refundSpec(key));
    return n;
  }

  // ---- overlay panel beside the clicked node ----
  let panelKey = null;
  const panel = document.createElement("div");
  panel.className = "sk-panel";
  panel.setAttribute("role", "dialog");
  panel.hidden = true;
  document.body.appendChild(panel);

  function openPanel(key) {
    panelKey = key;
    render();
  }
  function closePanel() {
    if (!panelKey) return;
    panelKey = null;
    panel.hidden = true;
    document.querySelectorAll(".sk.selected").forEach(n => n.classList.remove("selected"));
  }

  function panelContent() {
    const isSpec = panelKey.startsWith("spec-");
    let name, icon, desc, rank, max, lines, lock, plus, minus, ratio = "";
    if (isSpec) {
      const key = panelKey.slice(5);
      const sp = SPECS[key];
      name = t(sp.name); icon = sp.icon;
      ratio = t("공격 {a} : 방어 {d}").replace("{a}", sp.atk).replace("{d}", sp.def);
      desc = t("특화를 고른 뒤 단계를 올리면 그 비율의 최대치에 가까워집니다.");
      rank = st.spec === key ? st.specRank : 0; max = SPEC_MAX;
      lines = specLines(key); lock = specLock();
      plus = () => chooseSpec(key); minus = () => refundSpec(key);
    } else {
      const id = panelKey, s = SKILLS[id];
      name = t(s.name); icon = s.icon; desc = t(s.desc);
      rank = st.ranks[id]; max = s.max;
      lines = sideLines(id); lock = lockReason(id);
      plus = () => invest(id); minus = () => refund(id);
    }
    panel.innerHTML =
      '<button type="button" class="sk-panel-close" aria-label="' + t("닫기") + '">✕</button>' +
      '<div class="sk-panel-head"><span class="sk-panel-icon">' + emblem(icon) + '</span><div><div class="sk-panel-name"></div>' +
      (ratio ? '<div class="sk-panel-ratio"></div>' : "") + '<div class="sk-panel-rank">' + t("단계") + " " + rank + "/" + max + "</div></div></div>" +
      '<p class="sk-panel-desc"></p>' +
      '<div class="sk-panel-values">' + lines.map(l => '<span class="sk-line' + (l.next ? " next" : "") + (l.max ? " max" : "") + '">' + (l.label ? "<b>" + l.label + "</b> " : "") + "<span></span></span>").join("") + "</div>" +
      (lock ? '<p class="sk-panel-lock"></p>' : "") +
      '<div class="sk-panel-actions"><button type="button" class="sk-panel-minus" aria-label="' + t("한 단계 되돌리기") + '">−</button><button type="button" class="sk-panel-plus" aria-label="' + t("한 단계 투자") + '">+</button></div>' +
      '<p class="sk-panel-msg" role="status"></p>';
    panel.querySelector(".sk-panel-name").textContent = name;
    if (ratio) panel.querySelector(".sk-panel-ratio").textContent = ratio;
    panel.querySelector(".sk-panel-desc").textContent = desc;
    panel.querySelectorAll(".sk-line > span").forEach((el, i) => { el.textContent = lines[i].text; });
    if (lock) panel.querySelector(".sk-panel-lock").textContent = lock;
    panel.querySelector(".sk-panel-close").addEventListener("click", closePanel);
    panel.querySelector(".sk-panel-plus").addEventListener("click", () => { msg(""); plus(); panelMsg(); });
    panel.querySelector(".sk-panel-minus").addEventListener("click", () => { msg(""); minus(); panelMsg(); });
    panel.querySelector(".sk-panel-plus").disabled = !!lock || rank >= max || left() < 1;
    panel.querySelector(".sk-panel-minus").disabled = rank < 1;
  }

  function panelMsg() {
    const m = panel.querySelector(".sk-panel-msg");
    if (m) m.textContent = msgEl.textContent;
  }

  function placePanel() {
    if (!panelKey) { panel.hidden = true; return; }
    const node = document.querySelector('[data-node="' + panelKey + '"] .sk-orb');
    if (!node) { closePanel(); return; }
    panel.hidden = false;
    const r = node.getBoundingClientRect();
    const pw = panel.offsetWidth, ph = panel.offsetHeight;
    // Prefer the outer side of the tree so the panel does not cover sibling nodes.
    const board = node.closest(".sk-board").getBoundingClientRect();
    const outerLeft = r.left + r.width / 2 < board.left + board.width / 2 - 4;
    let left = outerLeft ? r.left - 18 - pw : r.right + 18;
    if (left + pw > window.innerWidth - 12 || left < 12) left = outerLeft ? r.right + 18 : r.left - 18 - pw;
    if (left < 12) left = 12;
    let top = r.top + r.height / 2 - ph / 2;
    top = Math.max(80, Math.min(top, window.innerHeight - ph - 12));
    panel.style.left = left + "px";
    panel.style.top = top + "px";
  }

  document.addEventListener("click", ev => {
    if (!panelKey) return;
    if (ev.target.closest(".sk-panel") || ev.target.closest(".sk")) return;
    closePanel();
  });
  document.addEventListener("keydown", ev => { if (ev.key === "Escape") closePanel(); });

  function branch(no, title, noteText, height) {
    const b = document.createElement("section");
    b.className = "lord-branch";
    b.innerHTML = '<div class="lord-branch-head"><p class="eyebrow"></p><h2></h2><p></p></div><div class="sk-board"></div>';
    b.querySelector(".eyebrow").textContent = no;
    b.querySelector("h2").textContent = t(title);
    b.querySelector(".lord-branch-head p:last-child").textContent = t(noteText);
    const board = b.querySelector(".sk-board");
    board.style.height = height + "px";
    const svg = document.createElementNS(SVGNS, "svg");
    svg.setAttribute("class", "sk-links");
    svg.setAttribute("aria-hidden", "true");
    board.appendChild(svg);
    return { b, board, svg, links: [] };
  }

  // links: { from:[names], to:name, on:boolean } drawn after layout, center orb to center orb
  function drawLinks(br) {
    const svg = br.svg;
    const bb = br.board.getBoundingClientRect();
    svg.setAttribute("viewBox", "0 0 " + bb.width + " " + bb.height);
    svg.innerHTML = '<defs><filter id="sk-glow" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="3" result="b"/><feMerge><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge></filter></defs>';
    const center = name => {
      const orb = br.board.querySelector('[data-node="' + name + '"] .sk-orb');
      const r = orb.getBoundingClientRect();
      const node = orb.parentElement.getBoundingClientRect();
      return { x: r.left + r.width / 2 - bb.left, y: r.top + r.height / 2 - bb.top, rad: r.width / 2, bottom: node.bottom - bb.top + 4 };
    };
    br.links.forEach(l => {
      const tos = l.to.map(center);
      const froms = l.from.map(center);
      const path = document.createElementNS(SVGNS, "path");
      let d = "";
      if (froms.length === 1 && tos.length === 1) {
        const a = froms[0], c = tos[0];
        if (Math.abs(a.x - c.x) < 2) d = "M" + a.x + " " + (a.bottom) + " L" + c.x + " " + (c.y - c.rad);
        else {
          const my = (a.y + a.rad + c.y - c.rad) / 2;
          d = "M" + a.x + " " + (a.bottom) + " L" + a.x + " " + my + " L" + c.x + " " + my + " L" + c.x + " " + (c.y - c.rad);
        }
      } else if (froms.length > 1) {
        // several parents merge into one child
        const c = tos[0];
        const my = (Math.max(...froms.map(f => f.bottom)) + c.y - c.rad) / 2;
        froms.forEach(f => { d += "M" + f.x + " " + (f.bottom) + " L" + f.x + " " + my + " L" + c.x + " " + my + " "; });
        d += "M" + c.x + " " + my + " L" + c.x + " " + (c.y - c.rad);
      } else {
        // one parent splits into several children
        const a = froms[0];
        const my = (a.bottom + Math.min(...tos.map(c => c.y - c.rad))) / 2;
        d = "M" + a.x + " " + (a.bottom) + " L" + a.x + " " + my + " ";
        d += "M" + Math.min(...tos.map(c => c.x)) + " " + my + " L" + Math.max(...tos.map(c => c.x)) + " " + my + " ";
        tos.forEach(c => { d += "M" + c.x + " " + my + " L" + c.x + " " + (c.y - c.rad) + " "; });
      }
      path.setAttribute("d", d);
      path.setAttribute("class", "sk-link" + (l.on ? " on" : ""));
      svg.appendChild(path);
    });
  }

  const boards = [];
  function renderTree() {
    tree.innerHTML = "";
    boards.length = 0;
    const r = st.ranks;

    // 01 Passive auras
    const aura = branch("01", "패시브 오라", "항상 적용되는 효과. 공격 오라와 방어 오라에 자유롭게 함께 투자할 수 있습니다.", 670);
    aura.board.append(
      skillNode("banner", 30, 26),
      skillNode("bond", 70, 26),
      skillNode("veteran", 30, 186),
      skillNode("iron", 70, 186),
      specNode("balanced", 17, 346),
      specNode("attack", 50, 346),
      specNode("defense", 83, 346),
      skillNode("majesty", 30, 520),
      skillNode("command", 70, 520)
    );
    const tier = (text, y) => { const p = document.createElement("p"); p.className = "sk-tier"; p.style.top = y + "px"; p.textContent = t(text); aura.board.appendChild(p); };
    tier("초반", 26); tier("중반", 186); tier("군주 레벨 20 · 특화 선택", 346); tier("후반", 520);
    aura.links = [
      { from: ["banner"], to: ["veteran"], on: r.banner > 0 },
      { from: ["bond"], to: ["iron"], on: r.bond > 0 },
      { from: ["veteran", "iron"], to: ["spec-attack"], on: r.veteran + r.iron > 0 },
      { from: ["spec-attack"], to: ["majesty", "command"], on: st.specRank > 0 }
    ];
    tree.appendChild(aura.b);
    boards.push(aura);

    // 02 Burst actives
    const burst = branch("02", "순간 폭발 액티브", "오라가 있어야 쓸 수 있습니다. 오라 레벨이 높을수록 강해집니다.", 160);
    burst.board.append(skillNode("shout", 30, 26), skillNode("song", 70, 26));
    tree.appendChild(burst.b);
    boards.push(burst);

    // 03 Ultimates
    const ult = branch("03", "궁극기", "전세를 뒤집는 부활 스킬입니다.", 320);
    ult.board.append(skillNode("hero", 50, 26), skillNode("last", 50, 186));
    ult.links = [{ from: ["hero"], to: ["last"], on: r.hero > 0 }];
    tree.appendChild(ult.b);
    boards.push(ult);

    // 04 Attack skill
    const atk = branch("04", "공격기", "평소에는 약하지만 커맨드 사용 중에는 2배가 됩니다.", 160);
    atk.board.append(skillNode("thunder", 50, 26));
    tree.appendChild(atk.b);
    boards.push(atk);

    boards.forEach(drawLinks);
    // horizontal links between the three specialization diamonds
    boards.forEach(br => {
      if (br !== aura) return;
      const bb = br.board.getBoundingClientRect();
      const c = name => { const o = br.board.querySelector('[data-node="' + name + '"] .sk-orb').getBoundingClientRect(); return { x: o.left + o.width / 2 - bb.left, y: o.top + o.height / 2 - bb.top, rad: o.width / 2 }; };
      [["spec-balanced", "spec-attack"], ["spec-attack", "spec-defense"]].forEach(([p, q]) => {
        const a = c(p), b = c(q);
        const path = document.createElementNS(SVGNS, "path");
        path.setAttribute("d", "M" + (a.x + a.rad) + " " + a.y + " L" + (b.x - b.rad) + " " + b.y);
        const lit = st.specRank > 0 && ((st.spec === p.slice(5)) || (st.spec === q.slice(5)));
        path.setAttribute("class", "sk-link" + (lit ? " on" : ""));
        br.svg.appendChild(path);
      });
      // remove the accidental vertical self link added above
      br.svg.querySelectorAll(".sk-link").forEach(pth => { if (/^M([\d.]+) [\d.]+ L\1 /.test(pth.getAttribute("d")) && pth.getAttribute("d").split("L").length === 2) pth.remove(); });
    });
  }

  function renderSummary() {
    const box = document.getElementById("summary");
    const r = st.ranks;
    const sp = specShare();
    const rows = [];
    const add = (label, value, on) => rows.push([label, value, on]);
    const atkAura = 5 * r.banner + sp.atk;
    const dmgDown = 5 * r.bond + sp.def;
    add("파티 공격력", "+" + pct(atkAura) + "%", atkAura > 0);
    add("파티 받는 피해", "−" + pct(dmgDown) + "%", dmgDown > 0);
    add("파티 방어력", "+" + (r.iron ? 10 + 5 * (r.iron - 1) : 0) + "%", r.iron > 0);
    add("레벨 낮은 길드원 능력치", "+" + 5 * r.veteran + "%", r.veteran > 0);
    add("적 공격력", "−" + (r.majesty ? 10 + 5 * (r.majesty - 1) : 0) + "%", r.majesty > 0);
    add("커맨드 재사용 대기", "−" + (r.command ? 20 + 5 * (r.command - 1) : 0) + "%", r.command > 0);

    let html = "<h3>" + t("패시브 오라") + "</h3><dl>";
    rows.forEach(([l, v, on]) => { html += "<dt>" + t(l) + "</dt><dd" + (on ? "" : ' class="off"') + ">" + v + "</dd>"; });
    html += "<dt>" + t("오라 레벨") + "</dt><dd>" + auraLevel() + "</dd></dl>";

    html += "<h3>" + t("사용 가능한 스킬") + "</h3>";
    const act = ["shout", "song", "hero", "last", "thunder"].filter(id => r[id] > 0);
    if (!act.length) html += '<p class="lord-none">' + t("아직 찍은 액티브 스킬이 없습니다.") + "</p>";
    act.forEach(id => {
      html += "<h3>" + t(SKILLS[id].name) + " " + r[id] + "/" + SKILLS[id].max + "</h3><p class=\"lord-none\">" + nodeValue(id) + "</p>";
    });
    box.innerHTML = html;
  }

  function render() {
    document.getElementById("lv-value").textContent = st.level;
    document.getElementById("pts-left").textContent = left();
    document.getElementById("pts-total").textContent = total();
    document.getElementById("lv-minus").disabled = st.level <= 1;
    document.getElementById("lv-plus").disabled = st.level >= MAX_LEVEL;
    document.getElementById("spec-now").textContent = st.spec ? t(SPECS[st.spec].name) + " " + st.specRank + "/" + SPEC_MAX : t("없음");
    renderTree();
    renderSummary();
    if (panelKey) { panelContent(); placePanel(); }
    else panel.hidden = true;
  }

  document.getElementById("lv-minus").addEventListener("click", () => setLevel(st.level - 1));
  document.getElementById("lv-plus").addEventListener("click", () => setLevel(st.level + 1));
  document.getElementById("cmd-toggle").addEventListener("change", ev => { st.cmd = ev.target.checked; render(); });
  document.getElementById("reset").addEventListener("click", () => {
    panelKey = null;
    if (spent() === 0) return msg(t("되돌릴 단계가 없습니다."));
    const cmd = st.cmd, level = st.level;
    st = fresh(); st.cmd = cmd; st.level = level;
    render();
    msg(t("초기화했습니다. 마석 {n}개를 사용합니다.").replace("{n}", RESET_STONES));
  });
  document.addEventListener("guild:languagechange", () => render());
  window.addEventListener("resize", () => { boards.forEach(drawLinks); placePanel(); });
  window.addEventListener("scroll", () => placePanel(), { passive: true });
  window.addEventListener("load", () => boards.forEach(drawLinks));
  if (document.fonts) {
    const redraw = () => { boards.forEach(drawLinks); placePanel(); };
    document.fonts.ready.then(redraw);
    document.fonts.addEventListener("loadingdone", redraw);
  }

  render();
})();
