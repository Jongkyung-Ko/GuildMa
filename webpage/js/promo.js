(() => {
  "use strict";
  const videos = Array.from(document.querySelectorAll("video.promo-hero-video[data-src]"));
  const load = (video) => {
    if (video.dataset.loaded === "1") return;
    video.src = video.dataset.src;
    video.dataset.loaded = "1";
    video.load();
    const play = video.play();
    if (play && play.catch) play.catch(() => {});
  };
  if ("IntersectionObserver" in window) {
    const io = new IntersectionObserver((entries) => {
      entries.forEach((entry) => {
        if (entry.isIntersecting) {
          load(entry.target);
          io.unobserve(entry.target);
        }
      });
    }, { rootMargin: "240px 0px" });
    videos.forEach((video) => io.observe(video));
  } else {
    videos.forEach(load);
  }

  const hero = document.querySelector(".promo-hero-video");
  const sound = document.getElementById("trailer-sound");
  if (hero && sound) {
    sound.addEventListener("click", () => {
      load(hero);
      const on = hero.muted;
      hero.muted = !on;
      sound.setAttribute("aria-pressed", on ? "true" : "false");
      sound.textContent = on ? "소리 끄기" : "소리와 함께 보기";
      const play = hero.play();
      if (play && play.catch) play.catch(() => {});
    });
    const label = () => {
      const on = sound.getAttribute("aria-pressed") === "true";
      const key = on ? "소리 끄기" : "소리와 함께 보기";
      sound.textContent = window.GuildI18n ? window.GuildI18n.translate(key) : key;
    };
    sound.addEventListener("click", label);
    document.addEventListener("guild:languagechange", label);
    label();
  }

  const steam = document.getElementById("steam-wishlist");
  if (steam) {
    const url = (steam.dataset.steamUrl || "").trim();
    if (url) {
      steam.hidden = false;
      steam.disabled = false;
      steam.addEventListener("click", () => { window.open(url, "_blank", "noopener"); });
    }
  }
})();
