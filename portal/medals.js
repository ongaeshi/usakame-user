/* Usakame Games Portal Medal Extension (usakame-user)
 * Reads each game's localStorage save JSON via `data-save-key` and renders:
 *   - Per-card medal badges (Bronze / Silver / Gold / Crown) and Played indicator
 *   - Portal header medal summary counts
 *   - Filter controls (ALL / MEDAL / UNEARNED / UNPLAYED)
 */
(function () {
  "use strict";

  var MEDAL_META = {
    1: { icon: "\uD83E\uDD49", label: "BRONZE", cls: "uk-medal-bronze" },
    2: { icon: "\uD83E\uDD48", label: "SILVER", cls: "uk-medal-silver" },
    3: { icon: "\uD83E\uDD47", label: "GOLD", cls: "uk-medal-gold" },
    4: { icon: "\uD83D\uDC51", label: "CROWN", cls: "uk-medal-crown" }
  };

  var currentFilter = "all";

  function parseMedalRank(rawVal) {
    if (typeof rawVal === "number" && isFinite(rawVal)) {
      var n = Math.floor(rawVal);
      if (n >= 4) return 4;
      if (n >= 1) return n;
      return 0;
    }
    if (typeof rawVal === "string") {
      var s = rawVal.trim().toLowerCase();
      if (s === "4" || s === "crown" || s === "platinum" || s === "cherry") return 4;
      if (s === "3" || s === "gold") return 3;
      if (s === "2" || s === "silver") return 2;
      if (s === "1" || s === "bronze") return 1;
    }
    return 0;
  }

  function readSaveState(saveKey) {
    var result = { rank: 0, crown: false, played: false };
    if (!saveKey) return result;
    try {
      var raw = window.localStorage.getItem(saveKey);
      if (!raw) return result;
      var data = JSON.parse(raw);
      if (!data || typeof data !== "object" || Array.isArray(data)) return result;
      var keys = Object.keys(data);
      if (keys.length === 0) return result;
      result.played = true;

      var rawMedal = data.best_medal !== undefined ? data.best_medal : data.medal;
      var rank = parseMedalRank(rawMedal);
      var hasCrown = data.crown === true || data.cherry === true || rank === 4;
      if (hasCrown && rank < 4) {
        rank = 4;
      }
      result.rank = rank;
      result.crown = hasCrown;
    } catch (_err) {
      // Ignore malformed localStorage entries or restricted storage contexts
    }
    return result;
  }

  function ensurePortalBar() {
    var existing = document.getElementById("uk-portal-bar");
    if (existing) return existing;

    var header = document.querySelector("header");
    if (!header || !header.parentNode) return null;

    var bar = document.createElement("section");
    bar.id = "uk-portal-bar";
    bar.className = "uk-portal-bar";
    bar.setAttribute("aria-label", "Medal summary and filters");

    var summary = document.createElement("div");
    summary.id = "uk-medal-summary";
    summary.className = "uk-medal-summary";

    var filters = document.createElement("div");
    filters.className = "uk-filter-group";
    filters.setAttribute("role", "group");
    filters.setAttribute("aria-label", "Filter games");

    var defs = [
      { id: "all", label: "ALL" },
      { id: "medal", label: "MEDAL" },
      { id: "unearned", label: "UNEARNED" },
      { id: "unplayed", label: "UNPLAYED" }
    ];

    defs.forEach(function (def) {
      var btn = document.createElement("button");
      btn.type = "button";
      btn.className = "uk-filter-btn" + (def.id === currentFilter ? " is-active" : "");
      btn.setAttribute("data-filter", def.id);
      btn.textContent = def.label;
      btn.addEventListener("click", function () {
        currentFilter = def.id;
        updateFilterButtons(filters);
        applyFilter();
      });
      filters.appendChild(btn);
    });

    bar.appendChild(summary);
    bar.appendChild(filters);
    header.parentNode.insertBefore(bar, header.nextSibling);
    return bar;
  }

  function updateFilterButtons(container) {
    var buttons = container.querySelectorAll(".uk-filter-btn");
    for (var i = 0; i < buttons.length; i++) {
      var b = buttons[i];
      var active = b.getAttribute("data-filter") === currentFilter;
      if (active) {
        b.classList.add("is-active");
      } else {
        b.classList.remove("is-active");
      }
      b.setAttribute("aria-pressed", active ? "true" : "false");
    }
  }

  function ensureCardBadge(card) {
    var existing = card.querySelector(".uk-medal-badge");
    if (existing) return existing;

    var badge = document.createElement("span");
    badge.className = "uk-medal-badge";

    var thumbWrap = card.querySelector(".thumb-wrap");
    if (thumbWrap) {
      thumbWrap.appendChild(badge);
    } else {
      badge.classList.add("uk-medal-inline");
      var meta = card.querySelector(".card-meta");
      var playBadge = meta ? meta.querySelector(".play-badge") : null;
      if (meta && playBadge) {
        meta.insertBefore(badge, playBadge);
      } else if (meta) {
        meta.appendChild(badge);
      } else {
        card.appendChild(badge);
      }
    }
    return badge;
  }

  function applyFilter() {
    var cards = document.querySelectorAll(".grid .card");
    var visibleCount = 0;
    for (var i = 0; i < cards.length; i++) {
      var card = cards[i];
      var rank = parseInt(card.getAttribute("data-medal-rank") || "0", 10);
      var played = card.getAttribute("data-played") === "1";
      var show = true;
      if (currentFilter === "medal") {
        show = rank > 0;
      } else if (currentFilter === "unearned") {
        show = played && rank === 0;
      } else if (currentFilter === "unplayed") {
        show = !played && rank === 0;
      }
      if (show) {
        card.classList.remove("uk-card-hidden");
        visibleCount++;
      } else {
        card.classList.add("uk-card-hidden");
      }
    }

    var emptyMsg = document.getElementById("uk-empty-filter-msg");
    var grid = document.querySelector(".grid");
    if (visibleCount === 0 && grid) {
      if (!emptyMsg) {
        emptyMsg = document.createElement("div");
        emptyMsg.id = "uk-empty-filter-msg";
        emptyMsg.className = "uk-empty-filter-msg";
        grid.parentNode.insertBefore(emptyMsg, grid.nextSibling);
      }
      emptyMsg.textContent = "No games match the selected filter.";
      emptyMsg.style.display = "block";
    } else if (emptyMsg) {
      emptyMsg.style.display = "none";
    }
  }

  function renderSummary(counts) {
    var summary = document.getElementById("uk-medal-summary");
    if (!summary) return;

    var parts = [];
    if (counts.crown > 0) {
      parts.push('<span class="uk-sum-pill uk-medal-crown">\uD83D\uDC51 ' + counts.crown + "</span>");
    }
    parts.push('<span class="uk-sum-pill uk-medal-gold">\uD83E\uDD47 ' + counts.gold + "</span>");
    parts.push('<span class="uk-sum-pill uk-medal-silver">\uD83E\uDD48 ' + counts.silver + "</span>");
    parts.push('<span class="uk-sum-pill uk-medal-bronze">\uD83E\uDD49 ' + counts.bronze + "</span>");
    parts.push(
      '<span class="uk-sum-total">MEDALS ' +
        counts.earned +
        " / " +
        counts.total +
        "</span>"
    );
    summary.innerHTML = parts.join("");
  }

  function refreshMedals() {
    ensurePortalBar();
    var cards = document.querySelectorAll(".grid .card");
    var counts = { total: cards.length, earned: 0, bronze: 0, silver: 0, gold: 0, crown: 0 };

    for (var i = 0; i < cards.length; i++) {
      var card = cards[i];
      var saveKey = card.getAttribute("data-save-key");
      var state = readSaveState(saveKey);

      card.setAttribute("data-medal-rank", String(state.rank));
      card.setAttribute("data-played", state.played ? "1" : "0");
      card.classList.remove("uk-card-gold", "uk-card-crown", "uk-card-medal");

      var badge = ensureCardBadge(card);
      badge.className = "uk-medal-badge" + (card.querySelector(".thumb-wrap") ? "" : " uk-medal-inline");

      if (state.rank > 0) {
        var meta = MEDAL_META[state.rank] || MEDAL_META[1];
        badge.textContent = meta.icon;
        badge.classList.add(meta.cls, "is-visible");
        badge.setAttribute("title", "Earned " + meta.label + " medal");
        badge.setAttribute("aria-label", meta.label + " medal");
        card.classList.add("uk-card-medal");
        if (state.rank === 3) card.classList.add("uk-card-gold");
        if (state.rank === 4) card.classList.add("uk-card-crown");

        counts.earned++;
        if (state.rank === 1) counts.bronze++;
        else if (state.rank === 2) counts.silver++;
        else if (state.rank === 3) counts.gold++;
        else if (state.rank === 4) counts.crown++;
      } else if (state.played) {
        badge.textContent = "PLAYED";
        badge.classList.add("uk-medal-played", "is-visible");
        badge.setAttribute("title", "Played (save data found)");
      } else {
        badge.textContent = "";
        badge.removeAttribute("title");
      }
    }

    renderSummary(counts);
    applyFilter();
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", refreshMedals);
  } else {
    refreshMedals();
  }

  window.addEventListener("pageshow", refreshMedals);
  window.addEventListener("storage", refreshMedals);
  document.addEventListener("visibilitychange", function () {
    if (document.visibilityState === "visible") {
      refreshMedals();
    }
  });
})();
