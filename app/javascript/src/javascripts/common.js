import Cookie from "./cookie";
import Utility from "./utility";
import LStorage from "./utility/storage";

function initSearch () {
  const $searchForm = $("#searchform");
  const $searchShow = $("#search-form-show-link");
  const $searchHide = $("#search-form-hide-link");
  if ($searchForm.length) {
    $searchShow.on("click", e => {
      e.preventDefault();
      $searchForm.fadeIn("fast");
      $searchShow.hide();
      $searchHide.show();
    });
    $searchHide.on("click", e => {
      e.preventDefault();
      $searchForm.fadeOut("fast");
      $searchShow.show();
      $searchHide.hide();
    });
  }
}

function initMarkAllAsRead () {
  $("#subnav-mark-all-as-read-link").on("click.fennec", (event) => {
    const link = $(event.currentTarget);
    return confirm(`Are you sure that you want to mark all ${link.attr("data-item")} as read?`);
  });
}

function initReplaceHistoryState () {
  const content = Utility.meta("replace-history-state");
  if (content) {
    history.replaceState({}, "", content);
  }
}

function initThemeSwitcher () {
  $("#theme-switcher").change(function () {
    let theme = $(this).val();
    LStorage.put("theme", theme);
    $("body").attr("data-th-main", theme);
  });

  let theme = LStorage.get("theme") || "none";
  $("body").attr("data-th-main", theme);
  $("#theme-switcher").val(theme);
}

function initNotices () {
  // Account notices
  $("#hide-private-message-notice").on("click.fennec", function (e) {
    e.preventDefault();
    const $notice = $("#private-message-notice");
    $notice.hide();
    const id = $notice.data("id");
    Cookie.put("hide_private_message_notice", id);
  });

  $("#hide-notification-notice").on("click.fennec", function (e) {
    e.preventDefault();
    const $notice = $("#notification-notice");
    $notice.hide();
    const id = $notice.data("id");
    Cookie.put("hide_notification_notice", id);
  });

  $("#close-notice-link").on("click.fennec", function (e) {
    $("#notice").fadeOut("fast");
    e.preventDefault();
  });
}

function initRevert () {
  $(".revert-item-link").on("click", e => {
    e.preventDefault();
    const target = $(e.target);
    const noun = target.data("noun");
    if (!confirm(`Are you sure you want to revert ${noun} to this version?`))
      return;
    const path = target.attr("href");
    $.ajax({
      method: "PUT",
      url: path,
      dataType: "json",
    }).done(() => {
      location.reload();
    }).fail(() => {
      Utility.error("Failed to revert to specified version.");
    });
  });
}

$(function () {
  initMarkAllAsRead();
  initSearch();
  initReplaceHistoryState();
  initThemeSwitcher();
  initNotices();
  initRevert();
});
