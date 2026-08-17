(function () {
  var CACHE_TTL_MS = 24 * 60 * 60 * 1000;
  var CACHE_PREFIX = "fitflow-splash-brand:";

  function hasCtContext(hostname) {
    var parts = hostname.split(".");
    var isLocalhost = hostname.endsWith("localhost");
    var isMainDomain = hostname.endsWith("fightflowtm.com.br");
    var isVercel = hostname.endsWith(".vercel.app");
    var subdomain = "";
    var isCustom = false;

    if (isLocalhost) {
      if (parts.length > 1) subdomain = parts[0];
    } else if (isMainDomain) {
      if (parts.length >= 3) subdomain = parts[0];
    } else if (isVercel) {
      if (parts.length > 3) subdomain = parts[0];
    } else {
      subdomain = hostname;
      isCustom = true;
    }

    if (subdomain === "www" || subdomain === "admin" || subdomain === "app") {
      subdomain = "";
    }

    return Boolean(subdomain) || isCustom;
  }

  function readCache(hostname) {
    try {
      var raw = localStorage.getItem(CACHE_PREFIX + hostname);
      if (!raw) return null;
      var data = JSON.parse(raw);
      if (!data || !data.logoUrl || !data.ts) return null;
      if (Date.now() - data.ts > CACHE_TTL_MS) {
        localStorage.removeItem(CACHE_PREFIX + hostname);
        return null;
      }
      return data;
    } catch {
      return null;
    }
  }

  function writeCache(hostname, logoUrl, name) {
    try {
      localStorage.setItem(
        CACHE_PREFIX + hostname,
        JSON.stringify({ logoUrl: logoUrl, name: name, ts: Date.now() }),
      );
    } catch {
      /* ignore quota errors */
    }
  }

  function applyBrand(img, logoUrl, name) {
    img.src = logoUrl;
    img.alt = name || "Academia";
    img.classList.add("unidade-brand");
  }

  var hostname = window.location.hostname;
  if (!hasCtContext(hostname)) return;

  var img = document.getElementById("loading-splash-logo");
  if (!img) return;

  var cached = readCache(hostname);
  if (cached) {
    applyBrand(img, cached.logoUrl, cached.name);
    return;
  }

  fetch("/api/unidade-splash", { credentials: "same-origin" })
    .then(function (res) {
      if (!res.ok) return null;
      return res.json();
    })
    .then(function (data) {
      if (!data || !data.found || !data.logoUrl) return;
      applyBrand(img, data.logoUrl, data.name);
      writeCache(hostname, data.logoUrl, data.name);
    })
    .catch(function () {
      /* keep FitFlow fallback */
    });
})();
