/* Lord skill tree design draft: top-to-bottom unfolding tiles, free point investment, Lv20 aura specialization. */
(() => {
  "use strict";

  const MAX_LEVEL = 60;
  const SPEC_LEVEL = 20;
  const SPEC_MAX = 5;
  const RESET_STONES = 10; // draft placeholder cost

  const SKILLS = {
    banner:  { branch: "aura", max: 3, icon: "⚑", name: "용기의 깃발", desc: "파티 공격력을 올리는 공격 오라" },
    bond:    { branch: "aura", max: 3, icon: "❖", name: "결속", desc: "파티가 받는 피해를 줄이는 방어 오라" },
    veteran: { branch: "aura", max: 3, icon: "✦", name: "노련한 지휘", desc: "레벨이 낮은 길드원의 능력치를 보정", parent: "banner" },
    iron:    { branch: "aura", max: 3, icon: "⛨", name: "철벽 오라", desc: "파티 방어력을 올리는 방어 오라", parent: "bond" },
    majesty: { branch: "aura", max: 3, icon: "♛", name: "왕의 위엄", desc: "적의 공격력을 낮춤", needSpec: true },
    command: { branch: "aura", max: 3, icon: "⌛", name: "전장 장악", desc: "커맨드 재사용 대기 시간을 줄임", needSpec: true },
    shout:   { branch: "burst", max: 3, icon: "♪", name: "승리의 함성", desc: "잠깐 무적이 되고 공격력이 오름", needAura: true },
    song:    { branch: "burst", max: 3, icon: "♫", name: "격려의 노래", desc: "아군 전원의 HP를 회복", needAura: true },
    hero:    { branch: "ult", max: 4, icon: "✚", name: "용사의 귀환", desc: "전쟁 중 쓰러진 길드원을 부활", needBurst: true },
    last:    { branch: "ult", max: 1, icon: "✧", name: "최후의 명령", desc: "군주가 쓰러지면 한 번 반드시 부활하고, 주변의 쓰러진 동료도 함께 부활", parent: "hero" },
    thunder: { branch: "attack", max: 5, icon: "⚡", name: "멸망의 낙뢰", desc: "칼을 휘두른 방향으로 낙뢰가 떨어져 범위 피해와 상태 이상을 줌. 군주는 위험 지역에 들어가지 않아도 됨" }
  };
  const SPECS = {
    balanced: { name: "균형 오라", atk: 50, def: 50 },
    attack:   { name: "공격 특화", atk: 70, def: 30 },
    defense:  { name: "방어 특화", atk: 30, def: 70 }
  };
  const IDS = Object.keys(SKILLS);
  const auraIds = IDS.filter(id => SKILLS[id].branch === "aura");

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
    const s = SKILLS[id];
    const lock = lockReason(id);
    if (lock) return msg(lock);
    if (st.ranks[id] >= s.max) return msg(t("이미 최대 단계입니다."));
    if (left() < 1) return msg(t("남은 스킬 포인트가 없습니다. 군주 레벨을 올려 보세요."));
    st.ranks[id]++;
    msg("");
    render();
  }

  function children(id) {
    return IDS.filter(d => SKILLS[d].parent === id);
  }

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

  // ---- values (draft placeholders) ----
  const pct = n => (Math.round(n * 10) / 10).toString();
  function specShare() {
    if (!st.spec || st.specRank < 1) return { atk: 0, def: 0 };
    const f = st.specRank / SPEC_MAX;
    return { atk: 20 * (SPECS[st.spec].atk / 50) * f, def: 20 * (SPECS[st.spec].def / 50) * f };
  }
  function nodeValue(id) {
    const r = st.ranks[id];
    const n = Math.max(r, 1);
    const pre = r ? "" : t("1단계") + " ";
    const al = auraLevel();
    switch (id) {
      case "banner": return pre + t("파티 공격력 +{v}%").replace("{v}", 5 * n);
      case "bond": return pre + t("파티 받는 피해 −{v}%").replace("{v}", 5 * n);
      case "veteran": return pre + t("레벨 낮은 길드원 능력치 +{v}%").replace("{v}", 5 * n);
      case "iron": return pre + t("파티 방어력 +{v}%").replace("{v}", 10 + 5 * (n - 1));
      case "majesty": return pre + t("적 공격력 −{v}%").replace("{v}", 10 + 5 * (n - 1));
      case "command": return pre + t("커맨드 재사용 대기 −{v}%").replace("{v}", 20 + 5 * (n - 1));
      case "shout": {
        const dur = 3 + (n - 1) + Math.floor(al / 4);
        const atk = 20 + 5 * (n - 1);
        const cd = Math.max(20, 60 - 5 * (n - 1) - al);
        return pre + t("무적 {d}초 · 공격력 +{a}% · 재사용 {c}초").replace("{d}", dur).replace("{a}", atk).replace("{c}", cd);
      }
      case "song": {
        const heal = [40, 60, 100][n - 1];
        const cd = Math.max(15, 45 - 5 * (n - 1) - al);
        return pre + t("아군 전원 HP {h}% 회복 · 재사용 {c}초").replace("{h}", heal).replace("{c}", cd);
      }
      case "hero": return pre + t("부활 시 HP·MP {v}%").replace("{v}", [30, 50, 70, 100][n - 1]);
      case "last": return t("군주 HP·MP 50% 부활 · 주변 동료 HP·MP 50% 부활 · 전투당 1회");
      case "thunder": {
        let dmg = 60 + 20 * (n - 1);
        if (st.cmd) dmg *= 2;
        const status = n >= 3 ? t("감전") : t("둔화");
        return pre + t("범위 피해 공격력의 {v}% · {s}").replace("{v}", dmg).replace("{s}", status) + (st.cmd ? " · " + t("커맨드 2배") : "");
      }
    }
    return "";
  }

  // ---- rendering ----
  const tree = document.getElementById("tree");
  const msgEl = document.getElementById("lord-msg");
  function msg(text) { msgEl.textContent = text; }
  const el = (tag, cls) => { const e = document.createElement(tag); if (cls) e.className = cls; return e; };

  function bindActivate(node, onClick, onRefund) {
    node.tabIndex = 0;
    node.setAttribute("role", "button");
    node.addEventListener("click", ev => { if (ev.target.closest(".lord-minus")) return; onClick(); });
    node.addEventListener("keydown", ev => {
      if (ev.key === "Enter" || ev.key === " ") { ev.preventDefault(); onClick(); }
      if (ev.key === "-" || ev.key === "Backspace") { ev.preventDefault(); onRefund(); }
    });
    node.addEventListener("contextmenu", ev => { ev.preventDefault(); onRefund(); });
    const minus = node.querySelector(".lord-minus");
    if (minus) minus.addEventListener("click", ev => { ev.stopPropagation(); onRefund(); });
  }

  function tile(id) {
    const s = SKILLS[id];
    const r = st.ranks[id];
    const lock = lockReason(id);
    const n = el("div", "lord-tile" + (lock ? " locked" : "") + (r ? " active" : "") + (r >= s.max ? " maxed" : ""));
    n.dataset.id = id;
    n.setAttribute("aria-disabled", lock ? "true" : "false");
    n.setAttribute("aria-label", t(s.name) + " " + r + "/" + s.max);
    n.innerHTML =
      '<span class="lord-tile-top"><span class="lord-icon" aria-hidden="true"></span><span class="lord-name"></span><span class="lord-rank"></span></span>' +
      '<span class="lord-desc"></span><span class="lord-value"></span>' +
      (lock ? '<span class="lord-lock"></span>' : "") +
      (r ? '<button type="button" class="lord-minus" aria-label="' + t("한 단계 되돌리기") + '">−</button>' : "");
    n.querySelector(".lord-icon").textContent = s.icon;
    n.querySelector(".lord-name").textContent = t(s.name);
    n.querySelector(".lord-rank").textContent = r + "/" + s.max;
    n.querySelector(".lord-desc").textContent = t(s.desc);
    n.querySelector(".lord-value").textContent = nodeValue(id);
    if (lock) n.querySelector(".lord-lock").textContent = lock;
    bindActivate(n, () => invest(id), () => refund(id));
    return n;
  }

  function specTile(key) {
    const sp = SPECS[key];
    const lock = specLock();
    const chosen = st.spec === key;
    const r = chosen ? st.specRank : 0;
    const n = el("div", "lord-tile lord-spec" + (lock ? " locked" : "") + (r ? " active" : "") + (chosen ? " chosen" : "") + (r >= SPEC_MAX ? " maxed" : ""));
    n.dataset.spec = key;
    n.innerHTML =
      '<span class="lord-tile-top"><span class="lord-name"></span><span class="lord-rank"></span></span>' +
      '<span class="lord-desc"></span><span class="lord-value"></span>' +
      (lock ? '<span class="lord-lock"></span>' : "") +
      (r ? '<button type="button" class="lord-minus" aria-label="' + t("한 단계 되돌리기") + '">−</button>' : "");
    n.querySelector(".lord-name").textContent = t(sp.name);
    n.querySelector(".lord-rank").textContent = chosen ? r + "/" + SPEC_MAX : t("선택");
    n.querySelector(".lord-desc").textContent = t("공격 {a} : 방어 {d}").replace("{a}", sp.atk).replace("{d}", sp.def);
    const f = (r || SPEC_MAX) / SPEC_MAX;
    const a = 20 * (sp.atk / 50) * f, d = 20 * (sp.def / 50) * f;
    n.querySelector(".lord-value").textContent = (r ? "" : t("최대") + " ") + t("공격 오라 +{a}% · 방어 오라 +{d}%").replace("{a}", pct(a)).replace("{d}", pct(d));
    if (lock) n.querySelector(".lord-lock").textContent = lock;
    bindActivate(n, () => chooseSpec(key), () => refundSpec(key));
    return n;
  }

  // A cell: optional tier label, the tile, and optionally children unfolding below.
  function cell(tileNode, kids, opts = {}) {
    const c = el("div", "lt-cell" + (opts.on ? " on" : ""));
    if (opts.tier) { const p = el("p", "lt-tier"); p.textContent = t(opts.tier); c.appendChild(p); }
    c.appendChild(tileNode);
    if (kids) c.appendChild(kids);
    return c;
  }
  function kids(cells, on) {
    const k = el("div", "lt-kids" + (cells.length === 1 ? " single" : "") + (on ? " on" : ""));
    cells.forEach(c => k.appendChild(c));
    return k;
  }
  function row(cells) { const r = el("div", "lt-row"); cells.forEach(c => r.appendChild(c)); return r; }

  function branch(no, title, noteText) {
    const b = el("section", "lord-branch");
    b.innerHTML = '<div class="lord-branch-head"><p class="eyebrow"></p><h2></h2><p></p></div>';
    b.querySelector(".eyebrow").textContent = no;
    b.querySelector("h2").textContent = t(title);
    b.querySelector(".lord-branch-head p:last-child").textContent = t(noteText);
    const body = el("div", "lt");
    b.appendChild(body);
    return { b, body };
  }

  function renderTree() {
    tree.innerHTML = "";
    const r = st.ranks;

    // 01 Passive auras
    const aura = branch("01", "패시브 오라", "항상 적용되는 효과. 공격 오라와 방어 오라에 자유롭게 함께 투자할 수 있습니다.");
    const midUnlocked = r.banner > 0 || r.bond > 0;
    const specShown = r.veteran > 0 || r.iron > 0 || st.specRank > 0;
    const lateShown = st.specRank > 0;
    const lateKids = lateShown ? kids([
      cell(tile("majesty"), null, { tier: "후반", on: r.majesty > 0 }),
      cell(tile("command"), null, { tier: "후반", on: r.command > 0 })
    ], r.majesty + r.command > 0) : null;
    const specKids = specShown ? kids([
      cell((() => { const w = el("div", "lt-row"); ["balanced", "attack", "defense"].forEach(k => { const c = el("div", "lt-cell"); c.appendChild(specTile(k)); w.appendChild(c); }); return w; })(), lateKids, { tier: "군주 레벨 20 · 특화 선택", on: st.specRank > 0 })
    ], st.specRank > 0) : null;
    const leftMid = r.banner > 0 ? kids([cell(tile("veteran"), null, { tier: "중반", on: r.veteran > 0 })], r.veteran > 0) : null;
    const rightMid = r.bond > 0 ? kids([cell(tile("iron"), null, { tier: "중반", on: r.iron > 0 })], r.iron > 0) : null;
    aura.body.appendChild(row([
      cell(tile("banner"), leftMid, { tier: "초반", on: r.banner > 0 }),
      cell(tile("bond"), rightMid, { tier: "초반", on: r.bond > 0 })
    ]));
    if (specKids) {
      const join = el("div", "lt-vline" + (st.specRank > 0 ? " on" : ""));
      aura.body.appendChild(join);
      aura.body.appendChild(specKids.firstChild);
    }
    tree.appendChild(aura.b);

    // 02 Burst actives
    const burst = branch("02", "순간 폭발 액티브", "오라가 있어야 쓸 수 있습니다. 오라 레벨이 높을수록 강해집니다.");
    burst.body.appendChild(row([
      cell(tile("shout"), null, { on: r.shout > 0 }),
      cell(tile("song"), null, { on: r.song > 0 })
    ]));
    tree.appendChild(burst.b);

    // 03 Ultimates
    const ult = branch("03", "궁극기", "전세를 뒤집는 부활 스킬입니다.");
    const lastKids = r.hero > 0 ? kids([cell(tile("last"), null, { on: r.last > 0 })], r.last > 0) : null;
    ult.body.appendChild(cell(tile("hero"), lastKids, { on: r.hero > 0 }));
    tree.appendChild(ult.b);

    // 04 Attack skill
    const atk = branch("04", "공격기", "평소에는 약하지만 커맨드 사용 중에는 2배가 됩니다.");
    atk.body.appendChild(cell(tile("thunder"), null, { on: r.thunder > 0 }));
    tree.appendChild(atk.b);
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
  }

  document.getElementById("lv-minus").addEventListener("click", () => setLevel(st.level - 1));
  document.getElementById("lv-plus").addEventListener("click", () => setLevel(st.level + 1));
  document.getElementById("cmd-toggle").addEventListener("change", ev => { st.cmd = ev.target.checked; render(); });
  document.getElementById("reset").addEventListener("click", () => {
    if (spent() === 0) return msg(t("되돌릴 단계가 없습니다."));
    const cmd = st.cmd, level = st.level;
    st = fresh(); st.cmd = cmd; st.level = level;
    render();
    msg(t("초기화했습니다. 마석 {n}개를 사용합니다.").replace("{n}", RESET_STONES));
  });
  document.addEventListener("guild:languagechange", () => render());

  render();
})();
