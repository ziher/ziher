/*
 * ZiHeR Static Seasonal Theme Controller
 * - Zero animation / zero canvas overhead
 * - Injects the miniature winter scene into #navbar between menu and login dropdown
 * - Persistent on/off toggle in localStorage
 * - ES5-compatible for Sprockets / Uglifier
 */
(function () {
  "use strict";

  var STORAGE_KEY = "ziher_christmas_theme";
  var BODY_CLASS = "christmas-theme";
  var TOGGLE_ID = "christmas-theme-toggle";
  var SCENE_CLASS = "christmas-navbar-scene";
  var SLEIGH_CLASS = "christmas-footer-sleigh";

  function getSavedPreference() {
    try {
      return window.localStorage.getItem(STORAGE_KEY);
    } catch (e) {
      return null;
    }
  }

  function savePreference(value) {
    try {
      window.localStorage.setItem(STORAGE_KEY, value);
    } catch (e) {
      // Ignore storage errors in private browsing modes
    }
  }

  function isThemeEnabled() {
    return getSavedPreference() !== "off";
  }

  function ensureNavbarScene() {
    var navbar = document.getElementById("navbar");
    if (!navbar || navbar.querySelector("." + SCENE_CLASS)) {
      return;
    }
    var scene = document.createElement("div");
    scene.className = SCENE_CLASS;
    scene.setAttribute("aria-hidden", "true");
    navbar.appendChild(scene);
  }

  function updateToggleButton(btn, enabled) {
    btn.setAttribute("aria-pressed", enabled ? "true" : "false");
    btn.title = enabled
      ? "Wyłącz akcenty świąteczne"
      : "Włącz akcenty świąteczne";
    btn.innerHTML =
      '<span class="christmas-toggle-icon" aria-hidden="true">&#10052;</span>' +
      "<span>" +
      (enabled ? "Święta" : "Święta (wył.)") +
      "</span>";
  }

  function ensureFooterSleigh() {
    var footer = document.querySelector(".well.well-small");
    if (!footer || footer.querySelector("." + SLEIGH_CLASS)) {
      return;
    }
    var track = document.createElement("div");
    track.className = SLEIGH_CLASS;
    track.setAttribute("aria-hidden", "true");

    var rider = document.createElement("div");
    rider.className = "christmas-sleigh-rider";
    track.appendChild(rider);

    footer.appendChild(track);
  }

  function applyTheme(enabled) {
    if (!document.body) {
      return;
    }
    if (enabled) {
      document.body.classList.add(BODY_CLASS);
      ensureNavbarScene();
      ensureFooterSleigh();
    } else {
      document.body.classList.remove(BODY_CLASS);
    }
    var btn = document.getElementById(TOGGLE_ID);
    if (btn) {
      updateToggleButton(btn, enabled);
    }
  }

  function initChristmasTheme() {
    if (!document.getElementById(TOGGLE_ID)) {
      var btn = document.createElement("button");
      btn.type = "button";
      btn.id = TOGGLE_ID;
      btn.addEventListener("click", function () {
        var nextEnabled = !document.body.classList.contains(BODY_CLASS);
        savePreference(nextEnabled ? "on" : "off");
        applyTheme(nextEnabled);
      });
      document.body.appendChild(btn);
    }
    applyTheme(isThemeEnabled());
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", initChristmasTheme);
  } else {
    initChristmasTheme();
  }
})();
