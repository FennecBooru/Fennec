# frozen_string_literal: true

class ApiDocumentationController < ApplicationController
  def show
    build_page
    send_file(OpenApi::Page.html_path, type: "text/html", disposition: "inline")
  end

  def spec
    build_page
    send_file(OpenApi::Page.spec_path, type: "application/json", disposition: "inline")
  end

  private

  # tests build it every time, as they can change what's in it
  def build_page
    OpenApi::Page.build! if Rails.env.test? || OpenApi::Page.stale?
  end
end
