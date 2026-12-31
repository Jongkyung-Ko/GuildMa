/* Homepage background music: Sovereign of the Keep. Not used on promo.html. */
(() => {
  "use strict";
  const SRC = "https://cdn.jsdelivr.net/gh/Jongkyung-Ko/GuildMa@main/assets/audio/music/sovereign_of_the_keep.mp3";
  const VOL_KEY = "guildma-bgm-volume";
  const ON_KEY = "guildma-bgm-enabled";
  const root = document.querySelector("[data-bgm]");
  if (!root) return;

  const button = root.querySelector("[data-bgm-toggle]");
  const slider = root.querySelector("[data-bgm-volume]");
  const audio = new Audio();
  audio.src = SRC;
  audio.loop = true;
  audio.preload = "auto";
  audio.crossOrigin = "anonymous";

  function readVolume() {
    try {
      const raw = localStorage.getItem(VOL_KEY);
      if (raw === null || raw === "") return 0.2;
      const n = Number(raw);
      if (!Number.isFinite(n)) return 0.2;
      return Math.min(1, Math.max(0, n));
    } catch (_) {
      return 0.2;
    }
  }
  function readEnabled() {
    try {
      const raw = localStorage.getItem(ON_KEY);
      if (raw === null) return true;
      return raw !== "0";
    } catch (_) {
      return true;
    }
  }
  function save(key, value) {
    try { localStorage.setItem(key, value); } catch (_) { /* Storage may be unavailable. */ }
  }

  let volume = readVolume();
  let enabled = readEnabled();
  let userStopped = !enabled;
  let pausedByOther = false;
  let gestureArmed = false;
  audio.volume = volume;
  slider.value = String(Math.round(volume * 100));

  function label() {
    const playing = !audio.paused && !audio.ended;
    const t = window.GuildI18n ? window.GuildI18n.translate.bind(window.GuildI18n) : (s => s);
    button.setAttribute("aria-pressed", String(playing));
    button.setAttribute("aria-label", t(playing ? "배경 음악 정지" : "배경 음악 재생"));
    button.textContent = playing ? "❚❚" : "♪";
    slider.setAttribute("aria-label", t("배경 음악 음량"));
    root.classList.toggle("is-playing", playing);
  }

  function playBgm() {
    if (userStopped || !enabled) return;
    audio.volume = volume;
    const p = audio.play();
    if (p && p.catch) {
      p.catch(err => {
        if (err && err.name === "NotAllowedError") armGesture();
        label();
      });
    }
    label();
  }

  function armGesture() {
    if (gestureArmed || userStopped) return;
    gestureArmed = true;
    const start = (ev) => {
      if (ev.target && ev.target.closest && ev.target.closest("[data-bgm-toggle]")) return;
      gestureArmed = false;
      document.removeEventListener("pointerdown", start, true);
      document.removeEventListener("keydown", start, true);
      document.removeEventListener("touchstart", start, true);
      if (!userStopped && enabled && !pausedByOther) playBgm();
    };
    document.addEventListener("pointerdown", start, true);
    document.addEventListener("keydown", start, true);
    document.addEventListener("touchstart", start, true);
  }

  button.addEventListener("click", (ev) => {
    ev.stopPropagation();
    if (!audio.paused) {
      userStopped = true;
      enabled = false;
      pausedByOther = false;
      save(ON_KEY, "0");
      audio.pause();
    } else {
      userStopped = false;
      enabled = true;
      pausedByOther = false;
      save(ON_KEY, "1");
      playBgm();
    }
    label();
  });

  slider.addEventListener("input", () => {
    volume = Math.min(1, Math.max(0, Number(slider.value) / 100));
    audio.volume = volume;
    save(VOL_KEY, String(volume));
  });

  document.addEventListener("play", (ev) => {
    const el = ev.target;
    if (!(el instanceof HTMLMediaElement) || el === audio) return;
    if (!audio.paused) {
      pausedByOther = true;
      audio.pause();
      label();
    }
  }, true);

  document.addEventListener("click", (ev) => {
    const link = ev.target.closest && ev.target.closest('a[href*="promo.html"]');
    if (!link) return;
    if (!audio.paused) {
      pausedByOther = true;
      audio.pause();
      label();
    }
  }, true);

  audio.addEventListener("error", () => {
    const next = window.GuildMediaFallback && window.GuildMediaFallback(audio.getAttribute("src"));
    if (!next) return;
    audio.src = next;
    const otherPlaying = Array.from(document.querySelectorAll("audio, video"))
      .some(el => el !== audio && !el.paused && !el.ended);
    if (!userStopped && enabled && !otherPlaying) playBgm();
    else label();
  });
  ["play", "pause", "ended"].forEach(ev => audio.addEventListener(ev, label));
  document.addEventListener("guild:languagechange", label);
  label();

  if (!userStopped && enabled) playBgm();
})();
