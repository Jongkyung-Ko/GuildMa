(() => {
  const track = document.getElementById("story-track");
  const prev = document.getElementById("story-prev");
  const next = document.getElementById("story-next");
  const status = document.getElementById("story-status");
  if (!track || !prev || !next || !status) return;
  const cards = Array.from(track.children);
  const step = () => cards.length > 1 ? cards[1].offsetLeft - cards[0].offsetLeft : track.clientWidth;
  const current = () => Math.max(0, Math.min(cards.length - 1, Math.round(track.scrollLeft / step())));
  function update() {
    const atEnd = track.scrollLeft >= track.scrollWidth - track.clientWidth - 2;
    const i = atEnd ? cards.length - 1 : current();
    status.textContent = String(i + 1).padStart(2, "0") + " / " + String(cards.length).padStart(2, "0");
    prev.disabled = track.scrollLeft <= 2;
    next.disabled = atEnd;
  }
  function move(dir) {
    const reduced = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    track.scrollBy({ left: dir * step(), behavior: reduced ? "auto" : "smooth" });
  }
  prev.addEventListener("click", () => move(-1));
  next.addEventListener("click", () => move(1));
  track.addEventListener("scroll", update, { passive: true });
  window.addEventListener("resize", update);
  update();
})();

(() => {
  const tabs = Array.from(document.querySelectorAll('#item-catalog [role="tab"]'));
  if (!tabs.length) return;
  function select(tab) {
    tabs.forEach(t => {
      const active = t === tab;
      t.setAttribute("aria-selected", String(active));
      t.tabIndex = active ? 0 : -1;
      document.getElementById(t.getAttribute("aria-controls")).hidden = !active;
    });
  }
  tabs.forEach((tab, i) => {
    tab.addEventListener("click", () => select(tab));
    tab.addEventListener("keydown", ev => {
      let n = null;
      if (ev.key === "ArrowRight") n = (i + 1) % tabs.length;
      if (ev.key === "ArrowLeft") n = (i - 1 + tabs.length) % tabs.length;
      if (ev.key === "Home") n = 0;
      if (ev.key === "End") n = tabs.length - 1;
      if (n !== null) {
        ev.preventDefault();
        select(tabs[n]);
        tabs[n].focus();
      }
    });
  });
  select(tabs[0]);
})();
