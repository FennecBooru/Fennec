import Page from "./utility/page";
import LStorage from "./utility/storage";

// Lets users click timestamps to switch between relative and absolute times
const TimeSwitch = {
  fullTimestamp: false,
};

TimeSwitch.initialize_all = function () {
  if (!LStorage.Site.TimeSwitch) return;
  TimeSwitch.load(document);

  // catch timestamps in content loaded later, such as comments and turbo frames
  new MutationObserver((mutations) => {
    for (const mutation of mutations) {
      for (const node of mutation.addedNodes) {
        if (node instanceof Element) TimeSwitch.load(node);
      }
    }
  }).observe(document.body, { childList: true, subtree: true });
};

TimeSwitch.load = function (root) {
  const elements = root.matches?.("time.time-waiting") ? [root] : root.querySelectorAll("time.time-waiting");
  for (const element of elements) TimeSwitch.initialize_element(element);
};

TimeSwitch.initialize_element = function (element) {
  element.classList.remove("time-waiting");
  element.classList.add("time-switchable");
  if (TimeSwitch.fullTimestamp) TimeSwitch.swap(element);

  const link = element.closest("a");
  if (link) {
    // clicking the time would follow the link, so add an icon next to it
    const icon = document.createElement("span");
    icon.classList.add("time-switchable-icon");
    icon.textContent = "ⓘ";
    icon.title = "Toggle the time display";
    icon.addEventListener("click", TimeSwitch.toggle);
    link.insertAdjacentElement("afterend", icon);
  } else {
    element.classList.add("not-link");
    element.addEventListener("click", TimeSwitch.toggle);
  }
};

TimeSwitch.swap = function (element) {
  const text = element.textContent;
  element.textContent = element.title;
  element.title = text;
};

TimeSwitch.toggle = function () {
  TimeSwitch.fullTimestamp = !TimeSwitch.fullTimestamp;
  for (const element of document.querySelectorAll("time.time-switchable")) TimeSwitch.swap(element);
};

TimeSwitch.initialize_selector = function () {
  $("#site_timeswitch")
    .val(LStorage.Site.TimeSwitch + "")
    .on("change", (event) => {
      LStorage.Site.TimeSwitch = event.target.value === "true";
    });
};

$(() => {
  TimeSwitch.initialize_all();
  if (Page.matches("static", "theme"))
    TimeSwitch.initialize_selector();
});

export default TimeSwitch;
