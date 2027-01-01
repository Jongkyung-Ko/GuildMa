/* Lord skill tree design draft: lineage lines (계보) laid out left to right, columns are minimum lord levels. */
(() => {
  "use strict";

  const MAX_LEVEL = 100;
  const SPEC_MAX = 5;
  const RESET_STONES = 10; // draft placeholder cost
  const COLS = [20, 50, 70, 100]; // minimum lord level of each column

  // parent: previous node in the same lineage ("spec-<key>" for a specialization). min: minimum lord level.
  const SKILLS = {
    banner:  { max: 3, icon: "flag", name: "용기의 깃발", desc: "파티 공격력을 올리는 공격 오라", min: 20 },
    bond:    { max: 3, icon: "bond", name: "결속", desc: "파티가 받는 피해를 줄이는 방어 오라", min: 20 },
    veteran: { max: 3, icon: "star", name: "노련한 지휘", desc: "레벨이 낮은 길드원의 능력치를 보정", min: 20 },
    iron:    { max: 3, icon: "shield", name: "철벽 오라", desc: "파티 방어력을 올리는 방어 오라", min: 50, parent: "bond" },
    shout:   { max: 3, icon: "horn", name: "승리의 함성", desc: "잠깐 무적이 되고 공격력이 오름", min: 70, parent: "spec-attack" },
    command: { max: 3, icon: "hourglass", name: "전장 장악", desc: "커맨드 재사용 대기 시간을 줄임", min: 70, parent: "spec-balanced" },
    majesty: { max: 3, icon: "crown", name: "왕의 위엄", desc: "적의 공격력을 낮춤", min: 100, parent: "spec-defense" },
    song:    { max: 3, icon: "harp", name: "격려의 노래", desc: "아군 전원의 HP를 회복", min: 50 },
    thunder: { max: 5, icon: "lightning", name: "멸망의 낙뢰", desc: "칼을 휘두른 방향의 범위에 낙뢰가 떨어져, 군주 공격력의 60%에 해당하는 범위 피해를 줍니다(단계마다 +20%, 커맨드 사용 중 2배).", min: 100, parent: "shout" },
    last:    { max: 1, icon: "seal", name: "최후의 명령", desc: "군주가 쓰러지면 한 번 반드시 부활하고, 주변의 쓰러진 동료도 함께 부활", min: 100, parent: "command" },
    hero:    { max: 4, icon: "phoenix", name: "용사의 귀환", desc: "전쟁 중 쓰러진 길드원을 부활", min: 100, parent: "song" }
  };
  const SPECS = {
    attack:   { name: "공격 특화", atk: 70, def: 30, icon: "swords", min: 50, parent: "banner" },
    balanced: { name: "균형 오라", atk: 50, def: 50, icon: "scales", min: 50, parent: "veteran" },
    defense:  { name: "방어 특화", atk: 30, def: 70, icon: "tower", min: 70, parent: "iron" }
  };
  const THUNDER_DEBUFF = "디버프: 맞은 적과 주변 적에게 적용 · 종류 미정 (임시: 둔화, 3단계부터 감전)";
  // Rows = lineages, columns = minimum-level tiers (null = empty cell).
  const LINES = [
    { name: "공격 계보", cells: ["banner", "spec-attack", "shout", "thunder"] },
    { name: "방어 계보", cells: ["bond", "iron", "spec-defense", "majesty"] },
    { name: "지휘 계보", cells: ["veteran", "spec-balanced", "command", "last"] },
    { name: "회복 계보", cells: [null, "song", null, "hero"] }
  ];
  const IDS = Object.keys(SKILLS);
  const auraIds = ["banner", "bond", "veteran", "iron", "majesty", "command"];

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
  const isSpec = key => key.startsWith("spec-");
  const info = key => (isSpec(key) ? SPECS[key.slice(5)] : SKILLS[key]);
  const rankOf = key => (isSpec(key) ? (st.spec === key.slice(5) ? st.specRank : 0) : st.ranks[key]);
  const nameOf = key => t(info(key).name);
  const auraRanks = () => auraIds.reduce((n, id) => n + st.ranks[id], 0);
  const auraLevel = () => auraRanks() + st.specRank;
  const spent = () => IDS.reduce((n, id) => n + st.ranks[id], 0) + st.specRank;
  const total = () => st.level - 1; // one point per level-up
  const left = () => total() - spent();
  const lvText = n => t("Lv{n}").replace("{n}", n);

  // Unmet requirements: minimum lord level, previous skill in the lineage, exclusive specialization.
  function lockReasons(key) {
    const s = info(key), out = [];
    if (st.level < s.min) out.push(t("군주 레벨 {lv} 필요").replace("{lv}", s.min));
    if (s.parent && rankOf(s.parent) < 1) out.push(t("선행 스킬 {skill} 1단계 필요").replace("{skill}", nameOf(s.parent)));
    if (isSpec(key) && st.spec && st.spec !== key.slice(5) && st.specRank > 0)
      out.push(t("특화는 하나만 선택할 수 있습니다. 바꾸려면 먼저 {skill} 단계를 모두 되돌리세요.").replace("{skill}", t(SPECS[st.spec].name)));
    return out;
  }
  const lockReason = key => lockReasons(key).join(" · ");

  function invest(id) {
    const lock = lockReason(id);
    if (lock) return msg(lock);
    if (st.ranks[id] >= SKILLS[id].max) return msg(t("이미 최대 단계입니다."));
    if (left() < 1) return msg(t("남은 스킬 포인트가 없습니다. 군주 레벨을 올려 보세요."));
    st.ranks[id]++;
    msg("");
    render();
  }

  const children = key => [...IDS, ...Object.keys(SPECS).map(k => "spec-" + k)].filter(d => info(d).parent === key);

  function refundBlock(key) {
    if (rankOf(key) < 1) return t("되돌릴 단계가 없습니다.");
    if (rankOf(key) === 1) {
      for (const d of children(key)) {
        if (rankOf(d) > 0) return t("{skill}의 선행 스킬이라 먼저 되돌려야 합니다.").replace("{skill}", nameOf(d));
      }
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

  function chooseSpec(key) {
    const why = lockReason("spec-" + key);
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
    const why = refundBlock("spec-" + key);
    if (why) return msg(why);
    st.specRank--;
    if (st.specRank === 0) st.spec = null;
    msg("");
    render();
  }

  function setLevel(lv) {
    lv = Math.max(1, Math.min(MAX_LEVEL, lv));
    if (lv - 1 < spent()) return msg(t("레벨을 내리려면 먼저 스킬 단계를 되돌리세요."));
    const all = [...IDS, ...Object.keys(SPECS).map(k => "spec-" + k)];
    const blocked = all.find(k => rankOf(k) > 0 && info(k).min > lv);
    if (blocked) return msg(t("레벨을 내리려면 먼저 {skill} 단계를 되돌리세요.").replace("{skill}", nameOf(blocked)));
    st.level = lv;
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
        return t("범위 피해 군주 공격력의 {v}%").replace("{v}", dmg) + (st.cmd ? " · " + t("커맨드 2배") : "");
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

  function nodeEl(key) {
    const spec = isSpec(key);
    const s = info(key);
    const r = rankOf(key);
    const max = spec ? SPEC_MAX : s.max;
    const lock = lockReason(key);
    const n = document.createElement("div");
    n.className = "sk" + (spec ? " spec" : "") + (lock ? " locked" : "") + (r ? " active" : "") + (r >= max ? " maxed" : "") + (panelKey === key ? " selected" : "");
    n.dataset.node = key;
    if (spec) n.dataset.spec = key.slice(5); else n.dataset.id = key;
    n.innerHTML =
      '<div class="sk-orb"><span class="sk-emblem">' + emblem(s.icon) + "</span></div>" +
      '<span class="sk-badge">' + r + "/" + max + "</span>" +
      '<div class="sk-name"></div>';
    n.querySelector(".sk-name").textContent = t(s.name);
    n.setAttribute("aria-disabled", lock ? "true" : "false");
    n.setAttribute("aria-label", t(s.name) + " " + r + "/" + max);
    bindActivate(n, key, spec ? () => refundSpec(key.slice(5)) : () => refund(key));
    return n;
  }

  // ---- overlay panel beside the clicked node ----
  let panelKey = null;
  const panel = document.createElement("div");
  panel.className = "sk-panel";
  panel.setAttribute("role", "dialog");
  panel.hidden = true;
  document.body.appendChild(panel);

  function openPanel(key) { panelKey = key; render(); }
  function closePanel() {
    if (!panelKey) return;
    panelKey = null;
    panel.hidden = true;
    document.querySelectorAll(".sk.selected").forEach(n => n.classList.remove("selected"));
  }

  function panelContent() {
    const spec = isSpec(panelKey);
    const s = info(panelKey);
    let name, icon, desc, rank, max, lines, plus, minus, ratio = "";
    if (spec) {
      const key = panelKey.slice(5);
      name = t(s.name); icon = s.icon;
      ratio = t("공격 {a} : 방어 {d}").replace("{a}", s.atk).replace("{d}", s.def);
      desc = t("특화를 고른 뒤 단계를 올리면 그 비율의 최대치에 가까워집니다.");
      rank = rankOf(panelKey); max = SPEC_MAX;
      lines = specLines(key);
      plus = () => chooseSpec(key); minus = () => refundSpec(key);
    } else {
      const id = panelKey;
      name = t(s.name); icon = s.icon; desc = t(s.desc);
      rank = st.ranks[id]; max = s.max;
      lines = sideLines(id);
      plus = () => invest(id); minus = () => refund(id);
    }
    const locks = lockReasons(panelKey);
    // Requirements are always listed: minimum lord level and the previous skill in the lineage.
    const reqs = ['<span class="sk-req' + (st.level < s.min ? " unmet" : "") + '"><b>' + t("필요 레벨") + "</b> " + lvText(s.min) + "</span>"];
    if (s.parent) reqs.push('<span class="sk-req' + (rankOf(s.parent) < 1 ? " unmet" : "") + '"><b>' + t("선행 스킬") + "</b> " + nameOf(s.parent) + " · " + t("1단계") + "</span>");
    panel.innerHTML =
      '<button type="button" class="sk-panel-close" aria-label="' + t("닫기") + '">✕</button>' +
      '<div class="sk-panel-head"><span class="sk-panel-icon">' + emblem(icon) + '</span><div><div class="sk-panel-name"></div>' +
      (ratio ? '<div class="sk-panel-ratio"></div>' : "") + '<div class="sk-panel-rank">' + t("단계") + " " + rank + "/" + max + "</div></div></div>" +
      '<p class="sk-panel-desc"></p>' +
      (panelKey === "thunder" ? '<p class="sk-panel-debuff"></p>' : "") +
      '<div class="sk-panel-values">' + lines.map(l => '<span class="sk-line' + (l.next ? " next" : "") + (l.max ? " max" : "") + '">' + (l.label ? "<b>" + l.label + "</b> " : "") + "<span></span></span>").join("") + "</div>" +
      '<div class="sk-panel-reqs">' + reqs.join("") + "</div>" +
      (locks.length ? '<p class="sk-panel-lock"></p>' : "") +
      '<div class="sk-panel-actions"><button type="button" class="sk-panel-minus" aria-label="' + t("한 단계 되돌리기") + '">−</button><button type="button" class="sk-panel-plus" aria-label="' + t("한 단계 투자") + '">+</button></div>' +
      '<p class="sk-panel-msg" role="status"></p>';
    panel.querySelector(".sk-panel-name").textContent = name;
    if (ratio) panel.querySelector(".sk-panel-ratio").textContent = ratio;
    panel.querySelector(".sk-panel-desc").textContent = desc;
    if (panelKey === "thunder") panel.querySelector(".sk-panel-debuff").textContent = t(THUNDER_DEBUFF);
    panel.querySelectorAll(".sk-line > span").forEach((el, i) => { el.textContent = lines[i].text; });
    if (locks.length) panel.querySelector(".sk-panel-lock").textContent = locks.join(" · ");
    panel.querySelector(".sk-panel-close").addEventListener("click", closePanel);
    panel.querySelector(".sk-panel-plus").addEventListener("click", () => { msg(""); plus(); panelMsg(); });
    panel.querySelector(".sk-panel-minus").addEventListener("click", () => { msg(""); minus(); panelMsg(); });
    panel.querySelector(".sk-panel-plus").disabled = locks.length > 0 || rank >= max || left() < 1;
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
    // Prefer the side away from the lineage so the panel covers fewer nodes of the same row.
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

  const boards = [];
  function renderTree() {
    tree.innerHTML = "";
    boards.length = 0;
    const b = document.createElement("section");
    b.className = "lord-branch lord-lineage";
    b.innerHTML = '<div class="lord-branch-head"><p class="eyebrow">01</p><h2></h2><p></p></div><div class="sk-board sk-grid"></div>';
    b.querySelector("h2").textContent = t("계보별 스킬");
    b.querySelector(".lord-branch-head p:last-child").textContent = t("같은 계보의 앞 스킬을 배우고 필요한 군주 레벨에 도달하면 다음 스킬이 열립니다.");
    const board = b.querySelector(".sk-board");
    const svg = document.createElementNS(SVGNS, "svg");
    svg.setAttribute("class", "sk-links");
    svg.setAttribute("aria-hidden", "true");
    board.appendChild(svg);
    const links = [];

    const corner = document.createElement("div");
    corner.className = "sk-corner";
    corner.style.gridColumn = "1"; corner.style.gridRow = "1";
    board.appendChild(corner);
    COLS.forEach((lv, c) => {
      const h = document.createElement("div");
      h.className = "sk-col" + (st.level >= lv ? " reached" : "");
      h.style.gridColumn = String(c + 2); h.style.gridRow = "1";
      h.textContent = lvText(lv);
      board.appendChild(h);
    });
    LINES.forEach((line, row) => {
      const lab = document.createElement("div");
      lab.className = "sk-lineage";
      lab.style.gridColumn = "1"; lab.style.gridRow = String(row + 2);
      lab.textContent = t(line.name);
      board.appendChild(lab);
      let prev = null;
      line.cells.forEach((key, c) => {
        const cell = document.createElement("div");
        cell.className = "sk-cell";
        cell.style.gridColumn = String(c + 2); cell.style.gridRow = String(row + 2);
        if (key) cell.appendChild(nodeEl(key));
        board.appendChild(cell);
        if (key && prev) links.push({ from: prev, to: key, on: rankOf(prev) > 0 });
        if (key) prev = key;
      });
    });
    tree.appendChild(b);
    boards.push({ b, board, svg, links });
    boards.forEach(drawLinks);
  }

  // Horizontal connectors from the right edge of the parent orb to the left edge of the child orb.
  function drawLinks(br) {
    const svg = br.svg;
    const bb = br.board.getBoundingClientRect();
    svg.setAttribute("viewBox", "0 0 " + bb.width + " " + bb.height);
    svg.innerHTML = '<defs><filter id="sk-glow" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="3" result="b"/><feMerge><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge></filter></defs>';
    const center = name => {
      const orb = br.board.querySelector('[data-node="' + name + '"] .sk-orb');
      const r = orb.getBoundingClientRect();
      return { x: r.left + r.width / 2 - bb.left, y: r.top + r.height / 2 - bb.top, rad: r.width / 2 };
    };
    br.links.forEach(l => {
      const a = center(l.from), c = center(l.to);
      const path = document.createElementNS(SVGNS, "path");
      path.setAttribute("d", "M" + (a.x + a.rad + 3) + " " + a.y + " L" + (c.x - c.rad - 3) + " " + c.y);
      path.setAttribute("class", "sk-link" + (l.on ? " on" : ""));
      path.dataset.from = l.from; path.dataset.to = l.to;
      svg.appendChild(path);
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
      if (id === "thunder") html += '<p class="lord-none sk-debuff">' + t(THUNDER_DEBUFF) + "</p>";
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
