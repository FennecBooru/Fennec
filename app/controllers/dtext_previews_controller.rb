# frozen_string_literal: true

class DtextPreviewsController < ApplicationController
  # only a tripwire, the output has already been built by the time this is checked
  MAX_OUTPUT_BYTES = 2.megabytes
  # previews can be for any of these, so the largest one is the limit
  SIZE_SETTINGS = %i[
    comment_max_size private_message_max_size forum_post_max_size note_max_size pool_description_max_size
    post_description_max_size ticket_max_size user_about_max_size wiki_page_max_size
    user_feedback_max_size news_update_max_size post_flag_note_max_size
  ].freeze

  # logged in posts all count against the api limit, which is what throttles this
  before_action(:logged_in_only)

  openapi("Preview DText", tag: "DText") do
    body do
      field(:body, :string, required: true)
      field(:inline, :boolean)
      field(:disable_mentions, :boolean)
      field(:allow_color, :boolean)
      field(:qtags, :boolean)
      field(:max_thumbs, :integer)
    end
    returns(spec.ref(:schemas, :DTextResponse))
    errors(403, 413)
  end
  def create
    body = params[:body]
    body = "" unless body.is_a?(String)
    return render_expected_error(413, "Preview input is too long (max #{max_size} characters)") if body.length > max_size

    dtext = format_preview(body)
    return render_expected_error(413, "Preview output is too large") if dtext.to_s.bytesize > MAX_OUTPUT_BYTES

    render(json: { html: dtext, posts: deferred_posts })
  end

  private

  # the wiki form asks for includes to be expanded, like on the page
  def format_preview(body)
    return helpers.format_wiki_text(body) if params[:wiki_includes].to_s.truthy? && Feature.available?(:wiki, CurrentUser.user)
    helpers.format_text(body, **options)
  end

  def max_size
    @max_size ||= SIZE_SETTINGS.map { |setting| AdminConfig.instance.public_send(setting).to_i }.max
  end

  def options
    opts = {}
    opts[:inline] = params[:inline].to_s.truthy? if params[:inline].present?
    opts[:disable_mentions] = params[:disable_mentions].to_s.truthy? if params[:disable_mentions].present?
    opts[:allow_color] = params[:allow_color].to_s.truthy? if params[:allow_color].present?
    opts[:qtags] = params[:qtags].to_s.truthy? if params[:qtags].present?
    opts[:max_thumbs] = params[:max_thumbs].to_s.to_i if params[:max_thumbs].present?
    opts
  end
end
