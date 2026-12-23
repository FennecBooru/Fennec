import Cookie from "./cookie";
import Utility from "./utility";
import LStorage from "./utility/storage";

// Matching is done on the server, thumbnails list the indexes of the filters they match
// in data-blacklist. This handles the toggles, and asks the server again when the blacklist changes.
let Blacklist = {};

Blacklist.isAnonymous = false;

/** @type {{text: string, key: string, enabled: boolean, matchIDs: Set<number>}[]} */
Blacklist.filters = [];

/** @type {Object<number, JQuery<HTMLElement>[]>} All blacklistable posts on the page */
Blacklist.elements = {};
Blacklist.hiddenPosts = new Set();

Blacklist.ui = [];

const DISABLED_COOKIE = "blacklist_disabled";

/** Set up the modal dialogue with the blacklist editor */
Blacklist.init_blacklist_editor = function () {
  let windowWidth = $(window).width(),
    windowHeight = $(window).height();
  $("#blacklist-edit-dialog").dialog({
    autoOpen: false,
    width: windowWidth > 400 ? 400 : windowWidth,
    height: windowHeight > 400 ? 400 : windowHeight,
  });

  $("#blacklist-cancel").on("click", function () {
    $("#blacklist-edit-dialog").dialog("close");
  });

  $("#blacklist-save").on("click", async function () {
    if (await Blacklist.save($("#blacklist-edit").val())) {
      Utility.notice("Blacklist updated");
      $("#blacklist-edit-dialog").dialog("close");
    }
  });

  $("#blacklist-edit-link").on("click", function (event) {
    event.preventDefault();
    let entries = JSON.parse(Utility.meta("blacklisted-tags") || "[]");
    $("#blacklist-edit").val(entries.join("\n"));
    $("#blacklist-edit-dialog").dialog("open");
  });
};

/** Reveals the blacklisted post without disabling any filters */
Blacklist.init_reveal_on_click = function () {
  if (!$("#c-posts #a-show").length) return;
  $("#image-container").on("click", (event) => {
    $(event.currentTarget).removeClass("blacklisted");
  });
};

/** Load the filters from the meta tag, and their state from the cookie */
Blacklist.load_filters = function () {
  let entries;
  try {
    entries = JSON.parse(Utility.meta("blacklist-filters") || "[]");
  } catch (error) {
    console.error(error);
    entries = [];
  }

  // either the disabled keys, or with a leading ! the only enabled ones
  const state = Cookie.get(DISABLED_COOKIE);
  const inverted = state.startsWith("!");
  const keys = new Set(state.replace(/^!/, "").split(".").filter((key) => key));

  Blacklist.filters = entries.map(({text, key}) => ({
    text: text,
    key: key,
    enabled: keys.has(key) === inverted,
    matchIDs: new Set(),
  }));
};

/**
 * Save a new blacklist, and update the posts on the page with what they match now
 * @param {string} text Blacklist contents
 * @returns {Promise<boolean>} Whether it was saved
 */
Blacklist.save = async function (text) {
  let data;
  try {
    data = await $.ajax("/users/blacklist.json", {
      method: "PUT",
      data: {
        blacklisted_tags: text,
        post_ids: Object.keys(Blacklist.elements).join(","),
      },
    });
  } catch (xhr) {
    Utility.error(Utility.escapeHTML(xhr.responseJSON?.message || "Failed to update blacklist"));
    return false;
  }

  Blacklist.apply(data);
  return true;
};

/**
 * Replace the filters and matches with the ones from the server
 * @param {{blacklisted_tags: string, filters: {text: string, key: string}[], matches: Object<number, number[]>}} data
 */
Blacklist.apply = function (data) {
  $("meta[name=blacklisted-tags]").attr("content", JSON.stringify(data.blacklisted_tags.split(/(?:\r|\n)+/)));
  $("meta[name=blacklist-filters]").attr("content", JSON.stringify(data.filters));

  // keep the state of filters that are still there, new ones start enabled
  const previous = new Map(Blacklist.filters.map((filter) => [filter.key, filter.enabled]));
  Blacklist.filters = data.filters.map(({text, key}) => ({
    text: text,
    key: key,
    enabled: previous.get(key) ?? true,
    matchIDs: new Set(),
  }));
  Blacklist.save_state();

  for (const [id, $elements] of Object.entries(Blacklist.elements)) {
    const indexes = (data.matches[id] || []).join(" ");
    for (const $element of $elements) $element[0].dataset.blacklist = indexes;
  }
  Blacklist.update_matches();
  Blacklist.update_visibility();
};

/** Save the filter state to the cookie, so the server renders the posts the same way */
Blacklist.save_state = function () {
  const enabled = [], disabled = [];
  for (const filter of Blacklist.filters)
    (filter.enabled ? enabled : disabled).push(filter.key);

  if (!disabled.length) Cookie.remove(DISABLED_COOKIE);
  else if (enabled.length < disabled.length) Cookie.put(DISABLED_COOKIE, "!" + enabled.join("."));
  else Cookie.put(DISABLED_COOKIE, disabled.join("."));
};

/**
 * @param {number} index Filter index
 * @param {boolean} value New state
 */
Blacklist.set_enabled = function (index, value) {
  Blacklist.filters[index].enabled = value;
  Blacklist.save_state();
  Blacklist.update_visibility();
};

/**
 * @param {string} indexes Space separated filter indexes, from data-blacklist
 * @returns {boolean} Whether any of the filters are enabled
 */
Blacklist.is_hidden = function (indexes) {
  return (indexes || "").split(" ").some((index) => index && Blacklist.filters[index]?.enabled);
};

/** Build the sidebar and inline blacklist toggles */
Blacklist.init_blacklist_toggles = function () {
  if (Blacklist.ui.length) return;

  $(".blacklist-ui").each((index, element) => {
    Blacklist.ui.push(new BlacklistUI($(element)));
  });
};

/**
 * Register posts, along with the filters they matched on the server
 * @param {JQuery<HTMLElement> | JQuery<HTMLElement>[]} $posts Posts to register
 */
Blacklist.add_posts = function ($posts) {
  for (let $post of $posts) {
    $post = $($post);
    const id = parseInt($post[0].dataset.id);
    if (!id) continue;
    if (!Blacklist.elements[id]) Blacklist.elements[id] = [];
    Blacklist.elements[id].push($post);
  }
  Blacklist.update_matches();
};

/** Rebuild the filters' matches from the posts' data-blacklist */
Blacklist.update_matches = function () {
  for (const filter of Blacklist.filters) filter.matchIDs.clear();

  for (const [id, $elements] of Object.entries(Blacklist.elements)) {
    for (const $element of $elements) {
      const indexes = ($element[0].dataset.blacklist || "").split(" ").filter((index) => index);
      $element.toggleClass("filter-matches", indexes.length > 0);
      for (const index of indexes)
        Blacklist.filters[index]?.matchIDs.add(parseInt(id));
    }
  }
};

/** Recalculate hidden posts based on the current filters, and update the thumbnails to match */
Blacklist.update_visibility = function () {
  Blacklist.hiddenPosts = new Set();
  for (const filter of Blacklist.filters) {
    if (!filter.enabled) continue;
    for (const id of filter.matchIDs) Blacklist.hiddenPosts.add(id);
  }

  for (const ui of Blacklist.ui) ui.rebuildFilters();

  for (const [id, $elements] of Object.entries(Blacklist.elements)) {
    const hidden = Blacklist.hiddenPosts.has(parseInt(id));
    for (const $element of $elements) {
      if ($element.hasClass("blacklisted") === hidden) continue;
      if (hidden) {
        $element.addClass("blacklisted").trigger("blk:hide");
      } else {
        load_images($element);
        $element.removeClass("blacklisted").trigger("blk:show");
      }
    }
  }
};

/**
 * Blacklisted thumbnails are rendered without their image urls
 * @param {JQuery<HTMLElement>} $element Thumbnail
 */
function load_images ($element) {
  $element.find("source[data-srcset]").each((_index, source) => {
    source.srcset = source.dataset.srcset;
    delete source.dataset.srcset;
  });
  $element.find("img[data-src]").each((_index, img) => {
    img.src = img.dataset.src;
    delete img.dataset.src;
  });
}

$(() => {
  Blacklist.isAnonymous = !!$("body").data("user-is-anonymous");
  Blacklist.init_blacklist_editor();
  Blacklist.init_reveal_on_click();

  Blacklist.load_filters();
  Blacklist.add_posts($("[data-blacklist]"));
  Blacklist.init_blacklist_toggles();
  Blacklist.update_visibility();

  // Pause videos when blacklisting
  // This seems extraordinarily uncommon, so it's here
  // just for feature parity with the old blacklist.
  if ($("#c-posts #a-show").length > 0) return;
  let container = $("#image-container[data-file-ext='webm'], #image-container[data-file-ext='mp4']").on("blk:hide", () => {
    const video = container.find("video");
    if (!video.length) return;
    video[0].pause();
  });
});

/**
 * Represents the list of toggles for the blacklist filters.
 * Could be either in a sidebar or inline formats.
 */
class BlacklistUI {
  /**
   * Constructor.
   * Should only be run on `.blacklist-ui` elements.
   * @param {JQuery<HTMLDivElement>} $element
   */
  constructor ($element) {
    this.$element = $element;
    this.$counter = $element.find(".blacklisted-count");

    this.post = parseInt($element.attr("post"));
    this.hasPost = !Number.isNaN(this.post);

    // Collapsable header
    $element
      .attr("collapsed", LStorage.Blacklist.Collapsed)
      .find(".blacklist-header")
      .on("click", () => {
        const newState = this.$element.attr("collapsed") !== "true";
        this.$element.attr("collapsed", newState);
        LStorage.Blacklist.Collapsed = newState;
      });

    // Toggle All switch
    this.$toggle = $element
      .find(".blacklist-toggle-all")
      .text("Disable All Filters")
      .on("click", () => {
        const enabling = this.$toggle.attr("is-enabling") == "true";
        for (const filter of Blacklist.filters) filter.enabled = enabling;
        Blacklist.save_state();
        Blacklist.update_visibility();
      });

    // Filters
    this.$container = $($element.find(".blacklist-filters"));
    this.rebuildFilters();
  }

  /**
   * Deletes and re-creates the filter list.
   * Done automatically every time a filter gets turned on or off,
   * so all instances are in sync no matter what.
   */
  rebuildFilters () {
    this.$container.html("");

    let activeFilters = 0,
      inactiveFilters = 0;
    Blacklist.filters.forEach((filter, index) => {
      if (filter.matchIDs.size === 0) return;

      // Special case for the posts/show page sidebar
      if (this.hasPost && !filter.matchIDs.has(this.post)) return;

      activeFilters++;
      if (!filter.enabled) inactiveFilters++;

      const entry = $("<li>")
        .attr("enabled", filter.enabled)
        .on("click", () => {
          Blacklist.set_enabled(index, !filter.enabled);
        })
        .appendTo(this.$container);

      const link = $("<a>")
        .attr("href", "/posts?tags=" + encodeURIComponent(filter.text))
        .html($("<div>").text(filter.text).html()
          .replace(/_/g, "&#8203;_") // Allow tags to linebreak on underscores
          .replace(/ -/, " &#8209;"), // Prevent linebreaking on negated tags
        )
        .on("click", (event) => {
          event.preventDefault();
          // Link is disabled, but could still be right-clicked
        })
        .appendTo(entry);

      $("<span>").text(filter.matchIDs.size).appendTo(link);
    });

    // Update the total blacklist size
    this.$element.attr("filters", activeFilters);
    this.$counter.text("(" + Blacklist.hiddenPosts.size + ")");

    // Change the toggle state accordingly
    this.$toggle
      .text(inactiveFilters ? "Enable All Filters" : "Disable All Filters")
      .attr("is-enabling", inactiveFilters > 0);
  }
}

export default Blacklist;
