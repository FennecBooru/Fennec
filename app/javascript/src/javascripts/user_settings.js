import Theme from "./themes";
import Page from "./utility/page";
import LStorage from "./utility/storage";

// Section switching and search on the settings page, and the settings saved in the browser.
// The server renders the section from ?tab=, so this only takes over once the page has loaded.
const UserSettings = {
  sections: [],
  links: [],
  active: "",
};

UserSettings.initialize = function () {
  const nav = document.querySelector(".settings-nav");
  UserSettings.sections = Array.from(document.querySelectorAll(".settings-section[data-section]"));
  if (!nav || UserSettings.sections.length === 0) return;

  UserSettings.links = Array.from(nav.querySelectorAll(".settings-nav-list a[data-section]"));
  UserSettings.select = nav.querySelector(".settings-nav-select select");
  UserSettings.search = nav.querySelector("input[name='find']");
  UserSettings.noResults = document.querySelector(".settings-no-results");
  UserSettings.active = (UserSettings.sections.find((section) => !section.hidden) || UserSettings.sections[0]).dataset.section;

  for (const link of UserSettings.links) {
    link.addEventListener("click", (event) => {
      event.preventDefault();
      UserSettings.navigate(link.dataset.section);
    });
  }

  UserSettings.select?.addEventListener("change", () => UserSettings.navigate(UserSettings.select.value));

  UserSettings.search?.addEventListener("input", () => {
    const query = UserSettings.search.value.trim();
    UserSettings.filter(query);

    const url = new URL(window.location.href);
    if (query) {
      url.searchParams.set("find", query);
      url.searchParams.delete("tab");
    } else {
      url.searchParams.delete("find");
      UserSettings.setTabParam(url, UserSettings.active);
    }
    window.history.replaceState({}, "", url);
  });

  window.addEventListener("popstate", () => UserSettings.restoreFromURL());

  if (UserSettings.search?.value.trim()) UserSettings.filter(UserSettings.search.value.trim());
};

// shows a single section and clears the search, false for an unknown one
UserSettings.show = function (key) {
  if (!UserSettings.sections.some((section) => section.dataset.section === key)) return false;

  UserSettings.active = key;
  if (UserSettings.search) UserSettings.search.value = "";
  UserSettings.resetFilter();

  for (const section of UserSettings.sections)
    section.hidden = section.dataset.section !== key;
  for (const link of UserSettings.links) {
    if (link.dataset.section === key) link.setAttribute("aria-current", "true");
    else link.removeAttribute("aria-current");
  }
  if (UserSettings.select) UserSettings.select.value = key;

  return true;
};

// shows the entries matching every word of the query, across all sections
UserSettings.filter = function (query) {
  const terms = query.toLowerCase().split(" ").filter(Boolean);
  if (terms.length === 0) {
    UserSettings.show(UserSettings.active);
    return;
  }

  for (const link of UserSettings.links) link.removeAttribute("aria-current");

  let matches = 0;
  for (const section of UserSettings.sections) {
    const groups = new Set();
    let sectionMatches = 0;
    for (const entry of section.querySelectorAll("settings-entry")) {
      const words = entry.getAttribute("search") || "";
      const match = terms.every((term) => words.includes(term));
      entry.hidden = !match;
      if (!match) continue;

      sectionMatches++;
      groups.add(entry.getAttribute("group"));
    }

    for (const group of section.querySelectorAll("settings-group"))
      group.hidden = !groups.has(group.getAttribute("name"));

    section.hidden = sectionMatches === 0;
    matches += sectionMatches;
  }

  if (UserSettings.noResults) UserSettings.noResults.hidden = matches > 0;
};

UserSettings.navigate = function (key) {
  if (!UserSettings.show(key)) return;

  const url = new URL(window.location.href);
  url.searchParams.delete("find");
  UserSettings.setTabParam(url, key);
  window.history.pushState({}, "", url);
};

UserSettings.restoreFromURL = function () {
  const params = new URLSearchParams(window.location.search);
  const find = params.get("find")?.trim();
  if (find) {
    if (UserSettings.search) UserSettings.search.value = find;
    UserSettings.filter(find);
    return;
  }

  const tab = params.get("tab");
  if (!tab || !UserSettings.show(tab)) UserSettings.show(UserSettings.sections[0].dataset.section);
};

// the first section is the default, so it isn't put in the url
UserSettings.setTabParam = function (url, key) {
  if (key === UserSettings.sections[0].dataset.section) url.searchParams.delete("tab");
  else url.searchParams.set("tab", key);
};

UserSettings.resetFilter = function () {
  for (const element of document.querySelectorAll(".settings-section settings-entry, .settings-section settings-group"))
    element.hidden = false;
  if (UserSettings.noResults) UserSettings.noResults.hidden = true;
};

// controls are rendered disabled, and turned on once their saved value is loaded
UserSettings.initialize_device_settings = function () {
  const controls = document.querySelectorAll("[data-local-setting]");
  if (controls.length === 0) return;

  if (!LStorage.isAvailable()) {
    for (const warning of document.querySelectorAll(".device-storage-unavailable")) warning.hidden = false;
    return;
  }

  for (const control of controls) {
    const [group, key] = control.dataset.localSetting.split(".");
    // Theme also updates the page, so the change shows right away
    const store = group === "Theme" ? Theme : LStorage[group];
    const isToggle = control.type === "checkbox";

    if (isToggle) control.checked = store[key] === true || store[key] === "true";
    else control.value = String(store[key]);

    control.addEventListener("change", () => {
      store[key] = isToggle ? control.checked : control.value;
      UserSettings.flash(control.closest("settings-entry"));
    });
    control.disabled = false;
  }
};

UserSettings.flash = function (entry) {
  if (!entry) return;
  clearTimeout(entry._statusTimer);
  entry.setAttribute("data-status", "Saved");
  entry._statusTimer = setTimeout(() => entry.removeAttribute("data-status"), 2000);
};

$(() => {
  if (!Page.matches("users", "edit") && !Page.matches("users", "settings")) return;
  UserSettings.initialize();
  UserSettings.initialize_device_settings();
});

export default UserSettings;
