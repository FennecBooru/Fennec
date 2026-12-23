import LStorage from "./utility/storage";
import Utility from "./utility";
import {page} from "./utility/page";
class Mascots {
  static current = 0;

  static get active () {
    return JSON.parse(Utility.meta("active-mascots") || "{}");
  }

  static show (mascot) {
    $("#home-mascot").addClass("has-mascot").css("background-image", `url(${mascot.background_url})`)
      .css("background-color", mascot.background_color);
    $("#home-boxes").css("margin-top", Number.isInteger(mascot.search_offset) ? `${mascot.search_offset}px` : "");

    const artistLink = $("<span>").text("Mascot by ").append($("<a>").text(mascot.artist_name).attr("href", mascot.artist_url));
    $("#mascot_artist").empty().append(artistLink);
  }

  static change () {
    const availableMascotIds = Object.keys(this.active);
    const currentMascotIndex = availableMascotIds.indexOf(this.current + "");

    this.current = availableMascotIds[(currentMascotIndex + 1) % availableMascotIds.length];
    this.show(this.active[Mascots.current]);

    LStorage.Site.Mascot = Mascots.current;
  }

  // the home page opened as a preview from the mascot form, shows whatever the form sends
  static initPreview () {
    $("#change-mascot").remove();
    window.addEventListener("message", (event) => {
      if (event.origin !== window.location.origin || event.data?.type !== "mascot-preview") return;
      this.show(event.data.mascot);
    });
    window.opener.postMessage({ type: "mascot-preview-ready" }, window.location.origin);
  }

  static initForm () {
    const link = $("#mascot-preview-link");
    const form = link.closest("form");
    let fileUrl = link.data("file-url") || "";
    let popup = null;

    const send = () => {
      if (!popup || popup.closed) return;
      const offset = form.find("#mascot_search_offset").val();
      popup.postMessage({
        type: "mascot-preview",
        mascot: {
          background_url: fileUrl,
          background_color: form.find("#mascot_background_color").val(),
          artist_name: form.find("#mascot_artist_name").val(),
          artist_url: form.find("#mascot_artist_url").val(),
          search_offset: offset === "" ? null : parseInt(offset, 10),
        },
      }, window.location.origin);
    };

    form.find("#mascot_file").on("change", (event) => {
      const file = event.target.files[0];
      if (!file) return;
      if (fileUrl.startsWith("blob:")) URL.revokeObjectURL(fileUrl);
      fileUrl = URL.createObjectURL(file);
      send();
    });
    form.on("input change", send);

    window.addEventListener("message", (event) => {
      if (event.origin !== window.location.origin || event.source !== popup || event.data?.type !== "mascot-preview-ready") return;
      send();
    });

    link.on("click", (event) => {
      event.preventDefault();
      popup = window.open(link.attr("href"), "mascot-preview", "width=1000,height=900");
    });
  }

  static init () {
    const changeMascotButton = $("#change-mascot");
    if (Object.keys(this.active).length === 0) {
      console.log("No mascots to display");
      changeMascotButton.remove();
      return;
    }

    changeMascotButton.on("click", () => this.change());
    this.current = LStorage.Site.Mascot;
    if (!this.active[Mascots.current]) {
      const availableMascotIds = Object.keys(this.active);
      const mascotIndex = Math.floor(Math.random() * availableMascotIds.length);
      Mascots.current = availableMascotIds[mascotIndex];
    }
    this.show(this.active[this.current]);
  }
}

export default Mascots;

$(function () {
  if (page("static", "home")) {
    if (window.opener && new URLSearchParams(window.location.search).has("mascot_preview")) {
      Mascots.initPreview();
    } else {
      Mascots.init();
    }
  }
  if ($("#mascot-preview-link").length) {
    Mascots.initForm();
  }
});
