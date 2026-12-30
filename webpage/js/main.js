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

(() => {
  const list = document.querySelector(".music");
  if (!list) return;
  const audio = document.createElement("audio");
  audio.preload = "none";
  audio.crossOrigin = "anonymous";
  audio.hidden = true;
  document.body.appendChild(audio);
  const rows = Array.from(list.querySelectorAll("li[data-audio]"));
  let current = null;

  function render() {
    rows.forEach(row => {
      const playing = row === current && !audio.paused && !audio.ended;
      const button = row.querySelector(".track-play");
      const title = row.querySelector(".track-title").textContent;
      button.setAttribute("aria-label", window.GuildI18n ? window.GuildI18n.musicLabel(title, playing) : title + (playing ? " 일시정지" : " 재생"));
      button.setAttribute("aria-pressed", String(playing));
      button.firstElementChild.textContent = playing ? "Ⅱ" : "▶";
      row.classList.toggle("is-playing", playing);
      row.classList.toggle("is-current", row === current);
    });
  }

  function fail(row) {
    if (!row || row !== current) return;
    const src = audio.getAttribute("src");
    const next = window.GuildMediaFallback && window.GuildMediaFallback(src);
    if (next) {
      audio.src = next;
      const promise = audio.play();
      if (promise) promise.catch(err => {
        if (err && err.name === "AbortError") return;
        if (audio.getAttribute("src") !== next) return;
        fail(row);
      });
      render();
      return;
    }
    // Ignore a second notification from the original CDN request while the fallback loads.
    if (src && src === (window.GuildMediaFallback && window.GuildMediaFallback(row.dataset.audio)) && !audio.error && !audio.paused) return;
    const note = row.querySelector(".track-error");
    note.textContent = window.GuildI18n ? window.GuildI18n.translate("이 브라우저에서는 재생할 수 없어요") : "이 브라우저에서는 재생할 수 없어요";
    note.hidden = false;
    audio.pause();
    current = null;
    render();
  }

  rows.forEach(row => {
    const button = row.querySelector(".track-play");
    button.addEventListener("click", () => {
      if (current === row && !audio.paused && !audio.ended) {
        audio.pause();
        render();
        return;
      }
      const note = row.querySelector(".track-error");
      note.hidden = true;
      note.textContent = "";
      if (current !== row || audio.error) {
        audio.pause();
        current = row;
        audio.src = row.dataset.audio;
      }
      const requested = row;
      const requestedSrc = audio.getAttribute("src");
      try {
        const promise = audio.play();
        render();
        if (promise) {
          promise.catch(err => {
            if (current !== requested) return;
            if (audio.getAttribute("src") !== requestedSrc) return;
            if (err && err.name === "AbortError") {
              render();
              return;
            }
            fail(requested);
          });
        }
      } catch (err) {
        fail(requested);
      }
    });
  });

  ["play", "playing", "pause"].forEach(ev => audio.addEventListener(ev, render));
  audio.addEventListener("ended", () => {
    current = null;
    render();
  });
  audio.addEventListener("error", () => fail(current));
  document.addEventListener("guild:languagechange", render);
  render();
})();
