# frozen_string_literal: true

require("test_helper")

class StaticControllerTest < ActionDispatch::IntegrationTest
  context("The static controller") do
    context("the robots action") do
      should("render") do
        assert_nothing_raised { get(robots_path) }
      end
    end

    context("the security action") do
      should("list the contact email") do
        stub_admin_config(:contact_email, "security@example.com")
        get("/.well-known/security.txt")

        assert_response(:success)
        assert_equal("text/plain", response.media_type)
        assert_includes(response.body, "Contact: mailto:security@example.com\n")
        assert_match(/^Expires: \d{4}-\d{2}-\d{2}T/, response.body)
      end
    end

    context("the site map action") do
      should("render for anonymous users") do
        get(site_map_path)

        assert_response(:success)
        assert_select("#a-site-map section h1", text: "Posts")
      end

      should("render for staff") do
        get_auth(site_map_path, create(:owner_user))

        assert_response(:success)
        assert_select("#a-site-map section h1", text: "Admin")
      end
    end

    context("the browserconfig action") do
      should("use the site icons") do
        get("/browserconfig.xml")

        assert_response(:success)
        tile = Nokogiri::XML(response.body).at("msapplication tile")

        assert_equal(SiteAsset.file_url("ms-icon-150x150.png"), tile.at("square150x150logo")["src"])
        assert_equal("#222222", tile.at("TileColor").text)
      end
    end

    context("the manifest action") do
      should("use the configured app name") do
        stub_admin_config(:app_name, "Test Site")
        get("/manifest.json")

        assert_response(:success)
        assert_equal("Test Site", response.parsed_body["name"])
        assert_equal(6, response.parsed_body["icons"].length)
      end
    end

    context("the plausible script") do
      should("not be on the page unless it's configured") do
        get(root_path)

        assert_select("script[data-domain]", count: 0)
      end

      should("be on the page when it's configured") do
        stub_env_config(:plausible_script_url, "https://plausible.test/js/script.js")
        stub_env_config(:plausible_domain, "example.com")
        get(root_path)

        assert_select("script[defer][data-domain='example.com'][src='https://plausible.test/js/script.js']", count: 1)
      end
    end

    context("the discord action") do
      setup do
        @user = create(:user, created_at: 2.weeks.ago)
      end

      should("render") do
        get_auth(discord_get_path, @user)

        assert_response(:success)
        assert_select("#nav a[href='#{discord_get_path}']")
      end

      should("redirect with the name escaped and a valid signature") do
        stub_env_config(:discord_site, "https://discord.test/join")
        stub_env_config(:discord_secret, "secret")
        login_as(@user)
        # older names can have characters that aren't allowed anymore
        @user.update_column(:name, "a&time=1#é")
        post(discord_post_path(format: :json))
        uri = URI.parse(response.location)
        query = Rack::Utils.parse_query(uri.query)

        assert_equal("https://discord.test/join", uri.to_s.split("?").first)
        assert_nil(uri.fragment)
        assert_equal(%w[hash time user_id user_name], query.keys.sort)
        assert_equal("a&time=1#é", query["user_name"])
        assert_equal(Digest::SHA256.hexdigest("#{@user.id};a&time=1#é;#{query['time']};secret;index"), query["hash"])
      end

      context("when discord is disabled") do
        setup do
          stub_admin_config(:enable_discord, false)
        end

        should("not be available") do
          get_auth(discord_get_path, @user)

          assert_response(:not_found)
          get_auth(discord_get_path, create(:moderator_user))

          assert_response(:not_implemented)
        end

        should("hide the links") do
          get_auth(site_map_path, @user)

          assert_select("a[href='#{discord_get_path}']", count: 0)
        end
      end
    end
  end
end
