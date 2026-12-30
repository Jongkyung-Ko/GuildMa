(() => {
  "use strict";

  const motion = window.matchMedia("(prefers-reduced-motion: reduce)");
    const all = (selector, root = document) => Array.from(root.querySelectorAll(selector));
  const changed = [];
  const onMotion = fn => changed.push(fn);
  const enabled = () => !motion.matches;

  function safe(fn) {
    try { fn(); } catch (err) { console.error(err); }
  }

  /* 1. Hero particles */
  safe(() => {
    const hero = document.querySelector(".hero");
    if (!hero) return;
    let canvas = null, ctx = null;
    let width = 0, height = 0, raf = 0, last = 0;
    let visible = true;
    let particles = [];
    const sprites = [];

    function makeSprite(color) {
      const c = document.createElement("canvas");
      c.width = c.height = 32;
      const g = c.getContext("2d");
      if (!g) return c;
      const gradient = g.createRadialGradient(16, 16, 0, 16, 16, 16);
      gradient.addColorStop(0, "rgba(255,248,220,1)");
      gradient.addColorStop(.18, "rgba(" + color + ",.9)");
      gradient.addColorStop(.45, "rgba(" + color + ",.25)");
      gradient.addColorStop(1, "rgba(" + color + ",0)");
      g.fillStyle = gradient;
      g.fillRect(0, 0, 32, 32);
      return c;
    }

    function particle(initial) {
      return {
        x: Math.random() * width,
        y: initial ? Math.random() * height : height + 12,
        size: 7 + Math.random() * 12,
        speed: 12 + Math.random() * 28,
        drift: 6 + Math.random() * 16,
        phase: Math.random() * Math.PI * 2,
        kind: Math.random() < .75 ? 0 : 1
      };
    }

    function resize() {
      if (!canvas) return;
      const mobile = window.innerWidth <= 800;
      const dpr = Math.min(window.devicePixelRatio || 1, mobile ? 1 : 1.5);
      const oldW = width, oldH = height;
      width = hero.clientWidth;
      height = hero.clientHeight;
      canvas.width = Math.max(1, Math.round(width * dpr));
      canvas.height = Math.max(1, Math.round(height * dpr));
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      const cap = mobile ? 20 : 48;
      if (particles.length && oldW && oldH) {
        particles.forEach(p => { p.x *= width / oldW; p.y *= height / oldH; });
      }
      particles.length = Math.min(particles.length, cap);
      while (particles.length < cap) particles.push(particle(true));
    }

    function draw(now) {
      raf = 0;
      if (!enabled() || !visible || document.hidden || !canvas) return;
      const dt = last ? Math.min((now - last) / 1000, .05) : 0;
      last = now;
      ctx.clearRect(0, 0, width, height);
      particles.forEach(p => {
        p.y -= p.speed * dt;
        p.phase += dt * 1.4;
        if (p.y < -16) Object.assign(p, particle(false));
        const x = p.x + Math.sin(p.phase) * p.drift;
        const fadeTop = Math.max(0, Math.min(1, p.y / Math.max(1, height * .3)));
        ctx.globalAlpha = (.45 + .4 * (Math.sin(p.phase * 1.7) + 1) / 2) * fadeTop;
        ctx.drawImage(sprites[p.kind], x - p.size / 2, p.y - p.size / 2, p.size, p.size);
      });
      ctx.globalAlpha = 1;
      raf = requestAnimationFrame(draw);
    }

    function sync() {
      if (!enabled()) {
        if (raf) cancelAnimationFrame(raf);
        raf = 0;
        last = 0;
        if (canvas) canvas.remove();
        canvas = ctx = null;
        particles = [];
        return;
      }
      if (!canvas) {
        canvas = document.createElement("canvas");
        canvas.className = "hero-particles";
        canvas.setAttribute("aria-hidden", "true");
        ctx = canvas.getContext("2d");
        if (!ctx) { canvas = null; return; }
        if (!sprites.length) sprites.push(makeSprite("255,177,78"), makeSprite("139,190,255"));
        const shade = hero.querySelector(".hero-shade");
        hero.insertBefore(canvas, shade ? shade.nextSibling : hero.firstChild);
        resize();
      }
      const run = visible && !document.hidden;
      if (run && !raf) {
        last = 0;
        raf = requestAnimationFrame(draw);
      } else if (!run && raf) {
        cancelAnimationFrame(raf);
        raf = 0;
        last = 0;
      }
    }

    if ("IntersectionObserver" in window) {
      new IntersectionObserver(entries => {
        visible = entries[0].isIntersecting;
        sync();
      }).observe(hero);
    }
    document.addEventListener("visibilitychange", sync);
    if ("ResizeObserver" in window) new ResizeObserver(resize).observe(hero);
    else window.addEventListener("resize", resize, { passive: true });
    onMotion(sync);
    sync();
  });

  /* 2. Scroll reveal: content stays visible unless JS actively enhances it. */
  safe(() => {
    if (!("IntersectionObserver" in window)) return;
    const cards = all(".features article, .world, .rival, .boss, .boss-final, .item-featured, .item-card, .item-systems article, .catalog-list li, .system, .scene");
    let observer = null;

    function clear(card) {
      card.classList.remove("fx-pending", "fx-reveal");
      card.style.removeProperty("--fx-delay");
    }
    function reveal(card) {
      if (!card.classList.contains("fx-pending")) return;
      if (observer) observer.unobserve(card);
      card.classList.remove("fx-pending");
      card.classList.add("fx-reveal");
    }

    function stop() {
      if (observer) observer.disconnect();
      observer = null;
      cards.forEach(clear);
    }

    function start() {
      stop();
      if (!enabled()) return;
      observer = new IntersectionObserver(entries => {
        entries.forEach(entry => {
          if (entry.isIntersecting) reveal(entry.target);
        });
      }, { threshold: .08, rootMargin: "0px 0px -20px 0px" });
      cards.forEach(card => {
        const r = card.getBoundingClientRect();
        // Leave initially visible content as it is to avoid flashing.
        if (r.height && r.bottom > 0 && r.top < window.innerHeight && r.right > 0 && r.left < window.innerWidth) return;
        const siblings = card.parentElement ? Array.prototype.indexOf.call(card.parentElement.children, card) : 0;
        card.style.setProperty("--fx-delay", (Math.max(0, siblings) % 3) * 70 + "ms");
        card.classList.add("fx-pending");
        observer.observe(card);
      });
    }

    cards.forEach(card => {
      card.addEventListener("animationend", ev => {
        if (ev.target === card && ev.animationName === "fx-rise") clear(card);
      });
      card.addEventListener("focusin", () => {
        if (observer) observer.unobserve(card);
        clear(card);
      });
    });
    onMotion(start);
    start();
  });

  /* 3. Pointer tilt and glow */
  safe(() => {
    const cards = all(".boss, .boss-final, .item-featured, .item-card, .catalog-list li");
    let active = null;

    document.querySelectorAll(".boss-world").forEach((world, i) => {
      all(".boss", world).forEach(card => {
        if (!card.dataset.fxTier) card.dataset.fxTier = ["rare", "epic", "legendary"][Math.min(i, 2)];
      });
    });
    all(".boss-final").forEach(card => { card.dataset.fxTier = "legendary"; });

    function reset(card) {
      if (!card) return;
      card.classList.remove("fx-tilting", "fx-tap");
      card.style.removeProperty("--fx-rx");
      card.style.removeProperty("--fx-ry");
    }

    cards.forEach(card => {
      let tapTimer = 0;
      let frame = 0;
      let point = null;

      card.addEventListener("pointermove", ev => {
        if (!enabled() || ev.pointerType !== "mouse") return;
        point = { x: ev.clientX, y: ev.clientY };
        if (frame) return;
        frame = requestAnimationFrame(() => {
          frame = 0;
          if (!point || !enabled()) return;
          const r = card.getBoundingClientRect();
          if (!r.width || !r.height) return;
          const x = Math.max(0, Math.min(1, (point.x - r.left) / r.width));
          const y = Math.max(0, Math.min(1, (point.y - r.top) / r.height));
          const amount = card.classList.contains("item-featured") || card.classList.contains("boss-final") ? 2 : 4;
          card.style.setProperty("--fx-rx", ((.5 - y) * amount * 2).toFixed(2) + "deg");
          card.style.setProperty("--fx-ry", ((x - .5) * amount * 2).toFixed(2) + "deg");
          if (active !== card) reset(active);
          active = card;
          card.classList.add("fx-tilting");
        });
      }, { passive: true });

      card.addEventListener("pointerleave", () => {
        point = null;
        if (frame) cancelAnimationFrame(frame);
        frame = 0;
        card.classList.remove("fx-tilting");
        card.style.removeProperty("--fx-rx");
        card.style.removeProperty("--fx-ry");
        if (active === card) active = null;
      });

      card.addEventListener("pointerdown", ev => {
        if (!enabled() || ev.pointerType === "mouse") return;
        clearTimeout(tapTimer);
        card.classList.add("fx-tap");
        tapTimer = setTimeout(() => card.classList.remove("fx-tap"), 350);
      }, { passive: true });
    });

    onMotion(() => {
      if (!enabled()) cards.forEach(reset);
    });
  });

  /* 4. World section tint */
  safe(() => {
    const section = document.getElementById("worlds");
    if (!section) return;
    const worlds = all(".world", section);
    const tint = document.createElement("div");
    tint.className = "world-tints";
    tint.setAttribute("aria-hidden", "true");
    ["human", "elf", "orc"].forEach(name => {
      const layer = document.createElement("div");
      layer.className = "world-tint world-tint-" + name;
      tint.appendChild(layer);
    });
    section.prepend(tint);

    const names = ["human", "elf", "orc"];
    let hovered = -1, focused = -1;
    function update() {
      const i = hovered >= 0 ? hovered : focused;
      if (!enabled() || i < 0) section.removeAttribute("data-world-tint");
      else section.setAttribute("data-world-tint", names[i]);
    }
    worlds.forEach((world, i) => {
      if (!world.hasAttribute("tabindex")) world.setAttribute("tabindex", "0");
      world.addEventListener("pointerenter", ev => {
        if (!enabled()) return;
        hovered = i;
        update();
      });
      world.addEventListener("pointerleave", ev => {
        if (ev.pointerType !== "mouse") return;
        hovered = -1;
        update();
      });
      world.addEventListener("pointerdown", ev => {
        if (ev.pointerType !== "mouse" && enabled()) { hovered = i; update(); }
      }, { passive: true });
      world.addEventListener("pointercancel", () => { hovered = -1; update(); });
      world.addEventListener("pointerup", ev => {
        if (ev.pointerType !== "mouse") {
          setTimeout(() => { if (hovered === i) { hovered = -1; update(); } }, 1200);
        }
      });
      world.addEventListener("focusin", () => { focused = i; update(); });
      world.addEventListener("focusout", () => { focused = -1; update(); });
    });
    onMotion(update);
  });

  /* 5. Boss attack animation */
  safe(() => {
    const known = new Set(["behemoth", "bone_golem", "demon_king", "fenrir", "gorgon", "lilith", "malachi", "malkav", "morgana", "volcano_warden", "vorak"]);
    const cache = new Map();
    const stops = [];

    function load(base) {
      if (!cache.has(base)) {
        const frames = [0, 1, 2, 3].map(n => new Promise((resolve, reject) => {
          const frame = new Image();
          frame.crossOrigin = "anonymous";
          const url = base + "/attack/attack_" + String(n).padStart(2, "0") + ".png";
          frame.onload = () => resolve(currentUrl);
          let currentUrl = url;
          frame.onerror = () => {
            const next = window.GuildMediaFallback && window.GuildMediaFallback(currentUrl);
            if (next) {
              currentUrl = next;
              frame.src = next;
            } else reject(new Error("Boss frame unavailable"));
          };
          frame.src = url;
        }));
        const promise = Promise.all(frames).catch(() => {
          cache.delete(base);
          return null;
        });
        cache.set(base, promise);
      }
      return cache.get(base);
    }

    all("#bosses .boss, #bosses .boss-final").forEach(card => {
      const img = card.querySelector("img");
      if (!img) return;
      const initial = img.getAttribute("src") || "";
      const original = initial.startsWith("https://raw.githubusercontent.com/Jongkyung-Ko/GuildMa/main/")
        ? "https://cdn.jsdelivr.net/gh/Jongkyung-Ko/GuildMa@main/" + initial.slice("https://raw.githubusercontent.com/Jongkyung-Ko/GuildMa/main/".length)
        : initial;
      const match = original.match(/^(https:\/\/cdn\.jsdelivr\.net\/gh\/Jongkyung-Ko\/GuildMa@main\/assets\/sprites\/monsters\/bosses\/([a-z0-9_]+)(?:\/(?:elf|orc))?)\/idle\.png$/);
      if (!match || !known.has(match[2])) return;

      let busy = false, timer = 0, token = 0;
      function restore() {
        token++;
        clearTimeout(timer);
        timer = 0;
        const desired = initial !== original ? initial
          : window.GuildMediaFallback ? window.GuildMediaFallback.preferred(original) : original;
        if (img.getAttribute("src") !== desired) img.setAttribute("src", desired);
        card.classList.remove("fx-attacking");
        busy = false;
      }
      stops.push(restore);

      async function play() {
        if (!enabled() || busy) return;
        busy = true;
        const mine = ++token;
        const frames = await load(match[1]);
        if (mine !== token) return;
        if (!frames || !enabled() || document.hidden) { restore(); return; }
        card.classList.add("fx-attacking");
        let index = 0;
        function next() {
          if (mine !== token) return;
          if (index >= frames.length || !enabled()) { restore(); return; }
          img.setAttribute("src", frames[index++]);
          timer = setTimeout(next, 180);
        }
        next();
      }

      card.classList.add("fx-boss-animated");
      if (!card.hasAttribute("tabindex")) card.setAttribute("tabindex", "0");
      card.addEventListener("click", ev => {
        if (ev.target.closest("a, button")) return;
        play();
      });
      card.addEventListener("keydown", ev => {
        if (ev.target !== card || (ev.key !== "Enter" && ev.key !== " ")) return;
        if (!enabled()) return;
        ev.preventDefault();
        if (!ev.repeat) play();
      });
    });

    document.addEventListener("visibilitychange", () => {
      if (document.hidden) stops.forEach(fn => fn());
    });
    onMotion(() => { if (!enabled()) stops.forEach(fn => fn()); });
  });

  /* 6. Music visualizer */
  safe(() => {
    const list = document.querySelector(".music");
    const audio = document.querySelector("body > audio");
    if (!list || !audio) return;
    audio.crossOrigin = "anonymous";
    const rows = all("li[data-audio]", list);
    let context = null, analyser = null, data = null;
    let failed = false;
    let raf = 0, current = null, heardAt = 0, startedAt = 0;

    rows.forEach(row => {
      const eq = document.createElement("span");
      eq.className = "track-eq";
      eq.setAttribute("aria-hidden", "true");
      for (let i = 0; i < 4; i++) eq.appendChild(document.createElement("i"));
      const error = row.querySelector(".track-error");
      row.insertBefore(eq, error || null);
    });

    function ensureAudio() {
      if (failed || !enabled()) return;
      try {
        if (!context) {
          const AC = window.AudioContext || window.webkitAudioContext;
          if (!AC) { failed = true; return; }
          const ctx = new AC();
          let source = null;
          try {
            const node = ctx.createAnalyser();
            node.fftSize = 128;
            node.smoothingTimeConstant = .75;
            node.connect(ctx.destination);
            source = ctx.createMediaElementSource(audio);
            source.connect(node);
            context = ctx;
            analyser = node;
            data = new Uint8Array(node.frequencyBinCount);
          } catch (err) {
            // If the media element was captured, keep it audible.
            if (source) {
              try { source.connect(ctx.destination); } catch (_) {}
              context = ctx;
            } else {
              try { ctx.close(); } catch (_) {}
            }
            failed = true;
          }
        }
        if (context && context.state !== "running") {
          const p = context.resume();
          if (p && p.catch) p.catch(() => {});
        }
      } catch (_) {
        failed = true;
      }
    }

    function stopLoop() {
      if (raf) cancelAnimationFrame(raf);
      raf = 0;
    }

    function tick(now) {
      raf = 0;
      if (!current || !enabled() || document.hidden) return;
      const eq = current.querySelector(".track-eq");
      let readable = false;
      if (!failed && analyser && context && context.state === "running") {
        try {
          analyser.getByteFrequencyData(data);
          readable = data.some(v => v > 0);
        } catch (_) {
          failed = true;
        }
      }
      if (readable) {
        heardAt = now;
        eq.classList.remove("is-fallback");
        const bars = eq.children;
        const ranges = [[1, 3], [4, 7], [8, 14], [15, 26]];
        for (let i = 0; i < bars.length; i++) {
          let sum = 0;
          for (let j = ranges[i][0]; j <= ranges[i][1]; j++) sum += data[j];
          const value = sum / (ranges[i][1] - ranges[i][0] + 1) / 255;
          bars[i].style.transform = "scaleY(" + (.18 + value * .82).toFixed(3) + ")";
        }
      } else if (failed || !context || context.state !== "running" || now - Math.max(startedAt, heardAt) > 800) {
        eq.classList.add("is-fallback");
        Array.from(eq.children).forEach(b => b.style.removeProperty("transform"));
      }
      raf = requestAnimationFrame(tick);
    }

    function sync() {
      const row = enabled() && !audio.paused && !audio.ended ? rows.find(r => r.classList.contains("is-current")) : null;
      rows.forEach(r => {
        const eq = r.querySelector(".track-eq");
        eq.classList.toggle("is-active", r === row);
      });
      if (row !== current) {
        if (current) {
          const old = current.querySelector(".track-eq");
          old.classList.remove("is-fallback");
          Array.from(old.children).forEach(b => b.style.removeProperty("transform"));
        }
        current = row || null;
        startedAt = performance.now();
        heardAt = 0;
      }
      if (row) ensureAudio();
      if (current && !document.hidden) {
        if (!raf) raf = requestAnimationFrame(tick);
      } else {
        stopLoop();
      }
    }
    // Create/resume Web Audio inside the user's click gesture.
    list.addEventListener("click", ev => {
      if (ev.target.closest(".track-play") && enabled()) ensureAudio();
    }, true);

    ["play", "playing", "pause", "ended", "error"].forEach(type => audio.addEventListener(type, sync));
    document.addEventListener("visibilitychange", sync);
    onMotion(sync);
  });

  function preferenceChanged() {
    changed.forEach(fn => safe(fn));
  }
  if (motion.addEventListener) motion.addEventListener("change", preferenceChanged);
  else if (motion.addListener) motion.addListener(preferenceChanged);
})();
