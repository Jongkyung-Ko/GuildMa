/* Use the original GitHub file if jsDelivr cannot serve a homepage asset. */
(() => {
  "use strict";
  const CDN = "https://cdn.jsdelivr.net/gh/Jongkyung-Ko/GuildMa@main/";
  const RAW = "https://raw.githubusercontent.com/Jongkyung-Ko/GuildMa/main/";
  window.GuildMediaFallback = url => typeof url === "string" && url.startsWith(CDN)
    ? RAW + url.slice(CDN.length) : null;
  const failed = new Set();
  window.GuildMediaFallback.preferred = url => failed.has(url) ? window.GuildMediaFallback(url) : url;
  document.addEventListener("error", event => {
    const target = event.target;
    if (!(target instanceof HTMLImageElement)) return;
    const src = target.getAttribute("src");
    const next = window.GuildMediaFallback(src);
    if (next) {
      failed.add(src);
      target.setAttribute("src", next);
    }
  }, true);
})();
