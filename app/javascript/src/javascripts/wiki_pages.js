import Utility from "./utility";

// not all browsers open the sections a linked header is in
function openLinkedSections () {
  let id = window.location.hash.slice(1);
  try {
    id = decodeURIComponent(id);
  } catch { /* not encoded */ }

  const target = id && document.getElementById(id);
  if (!target) return;

  const closed = $(target).parents("details:not([open])");
  if (closed.length === 0) return;
  closed.prop("open", true);
  target.scrollIntoView();
}

$(() => {
  $("#copy-wiki-title").on("click.fennec", (event) => {
    Utility.copyToClipboard($(event.currentTarget).attr("data-title"));
  });

  if ($("#c-wiki-pages #wiki-page-body").length === 0) return;
  openLinkedSections();
  $(window).on("hashchange.fennec", openLinkedSections);
});
