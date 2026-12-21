import Blacklist from "./blacklists";
import Utility from "./utility";
import {DeferredPosts} from "../../packs/application";

const Thumbnails = {};

const PLACEHOLDER_SRC = "data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7";

Thumbnails.initialize = function () {
  const posts = $(".post-thumb.placeholder, .thumb-placeholder-link");
  const replacedPosts = [];

  for (const post of posts) {
    const $post = $(post);

    // Placeholder is valid
    const postID = $post.data("id");
    if (!postID) {
      clearPlaceholder($post);
      continue;
    }

    // Data exists for this post
    const postData = DeferredPosts.get(postID);
    if (!postData) {
      clearPlaceholder($post);
      continue;
    }

    // Building the element
    const thumbnail = $("<div>")
      .addClass("post-thumbnail")
      .toggleClass("dtext", $post.hasClass("thumb-placeholder-link"));

    for (const key in postData)
      thumbnail.attr("data-" + key.replace(/_/g, "-"), postData[key]);

    const link = $("<a>")
      .attr("href", `/posts/${postData.id}`)
      .appendTo(thumbnail);

    // blacklisted images aren't loaded unless they get revealed
    const src = postData["preview_url"] || "/images/deleted-preview.png";
    const hidden = Blacklist.is_hidden(postData.blacklist);
    $("<img>")
      .attr({
        "src": hidden ? PLACEHOLDER_SRC : src,
        "data-src": hidden ? src : null,
        "height": postData["preview_url"] ? postData["preview_height"] : 150,
        "width": postData["preview_url"] ? postData["preview_width"] : 150,
        "title": `${Utility.meta("enable-ratings") === "false" ? "" : `Rating: ${postData.rating}\r\n`}ID: ${postData.id}\r\nStatus: ${postData.flags}\r\nDate: ${postData["created_at"]}\r\n\r\n${postData.tags}`,
        "alt": postData.tags,
        "class": "post-thumbnail-img",
      })
      .appendTo(link);

    $post.replaceWith(thumbnail);
    replacedPosts.push(thumbnail);
  }

  if (replacedPosts.length > 0) {
    Blacklist.add_posts(replacedPosts);
    Blacklist.update_visibility();
  }

  function clearPlaceholder (post) {
    if (post.hasClass("thumb-placeholder-link"))
      post.removeClass("thumb-placeholder-link");
    else post.empty();
  }
};

$(() => {
  Thumbnails.initialize();
  $(window).on("e621:add_deferred_posts", (_, posts) => {
    Object.values(posts).forEach(post => DeferredPosts.add(post));
    Thumbnails.initialize();
  });
  $(document).on("thumbnails:apply", Thumbnails.initialize);
});

export default Thumbnails;
