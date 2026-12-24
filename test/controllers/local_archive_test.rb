# frozen_string_literal: true

require("test_helper")

class LocalArchiveTest < ActionDispatch::IntegrationTest
  # a token signed like Cloudflare Access signs them
  def token(key: @key, kid: "current", **claims)
    JWT.encode({ aud: ["archive-aud"], iss: "https://team.cloudflareaccess.com", exp: 1.hour.from_now.to_i, email: "owner@example.com" }.merge(claims), key, "RS256", { kid: kid })
  end

  def get_through_cloudflare(jwt)
    get(posts_path, headers: { "Cf-Connecting-Ip" => "203.0.113.5", "Cf-Access-Jwt-Assertion" => jwt }.compact)
  end

  context("A local archive") do
    setup do
      User.where(level: User::Levels::OWNER).update_all(level: User::Levels::ADMIN)
      @owner = create(:owner_user)
    end

    should("not open the good_job dashboard unless it's turned on") do
      get("/good_job/jobs")

      assert_response(:not_found)
    end

    should("not sign anyone in unless it's turned on") do
      get(posts_path)

      assert_select("#nav-user-info-link", text: /Sign In/)
    end

    context("that's turned on") do
      setup do
        stub_env_config(:local_archive, true)
        stub_env_config(:local_archive_hosts, %w[www.example.com])
      end

      should("open the good_job dashboard without confirming a password") do
        get("/good_job/jobs")

        assert_response(:success)
      end

      should("not open the good_job dashboard for other networks") do
        stub_env_config(:local_archive_networks, %w[10.0.0.0/8])
        get("/good_job/jobs")

        assert_response(:not_found)
      end

      should("show whether posts are voted on and favorited instead of their numbers") do
        post = create(:post)
        post.update_columns(score: 1, up_score: 1, fav_count: 1)
        get(post_path(post))

        assert_select("#post-information .post-score", text: "Upvoted")
        assert_select("#favcount-for-post-#{post.id}", text: "Yes") if Feature.enabled?(:favorites)

        assert_select("#image-vote-buttons .post-score", count: 0)
        stats = Nokogiri::HTML5.fragment(ApplicationController.helpers.post_stats_section(post))

        assert(stats.at_css(".post-score-score-#{post.id}")["hidden"])
      end

      should("sign in requests from its networks as the owner") do
        get(posts_path)

        assert_select("#nav-user-info-link", text: /#{@owner.pretty_name}/)
      end

      should("not sign in requests from other networks") do
        stub_env_config(:local_archive_networks, %w[10.0.0.0/8])
        get(posts_path)

        assert_select("#nav-user-info-link", text: /Sign In/)
      end

      should("not sign in requests made by other sites") do
        [
          { "Origin" => "https://example.com" },
          { "Origin" => "null" },
          { "Sec-Fetch-Site" => "cross-site", "Sec-Fetch-Mode" => "cors", "Sec-Fetch-Dest" => "empty" },
          { "Sec-Fetch-Site" => "same-site", "Sec-Fetch-Mode" => "cors", "Sec-Fetch-Dest" => "empty" },
          { "Sec-Fetch-Site" => "cross-site", "Sec-Fetch-Mode" => "navigate", "Sec-Fetch-Dest" => "iframe" },
        ].each do |headers|
          get(posts_path, headers: headers)

          assert_select("#nav-user-info-link", { text: /Sign In/ }, headers.inspect)
        end
      end

      should("not open the good_job dashboard for other sites") do
        get("/good_job/jobs", headers: { "Origin" => "https://example.com" })

        assert_response(:not_found)
      end

      should("sign in requests for IP addresses, localhost, the domain and the configured hosts") do
        stub_env_config(:domain, "archive.example:4000")
        stub_env_config(:local_archive_hosts, %w[nas.local])
        %w[192.168.1.5 192.168.1.5:4000 [::1] [::1]:4000 localhost:4000 archive.example archive.example:4000 NAS.local:4000].each do |host|
          [{ "Host" => host }, { "Host" => "archive.example:4000", "X-Forwarded-Host" => host }].each do |headers|
            get(posts_path, headers: headers)

            assert_select("#nav-user-info-link", { text: /#{@owner.pretty_name}/ }, headers.inspect)
          end
        end
      end

      should("sign in forms submitted when it's opened by its IP address") do
        post = create(:post)
        headers = { "Host" => "localhost:4000", "X-Forwarded-Host" => "192.168.1.5:4000", "Origin" => "http://192.168.1.5:4000" }
        put(post_path(post), params: { post: { tag_string: "from_a_form" } }, headers: headers)

        assert_equal("from_a_form", post.reload.tag_string)
        assert_equal(@owner.id, post.versions.last.updater_id)
      end

      should("not sign in requests for other hosts") do
        [
          { "Host" => "rebind.example" },
          { "Host" => "rebind.example:4000" },
          { "Host" => "192.168.1.5.rebind.example" },
          { "Host" => "rebind.example", "X-Forwarded-Host" => "localhost" },
          { "Host" => "localhost", "X-Forwarded-Host" => "rebind.example" },
          { "Host" => "localhost", "X-Forwarded-Host" => "rebind.example, localhost" },
        ].each do |headers|
          get(posts_path, headers: headers)

          assert_select("#nav-user-info-link", { text: /Sign In/ }, headers.inspect)
        end
      end

      should("not open the good_job dashboard for other hosts") do
        get("/good_job/jobs", headers: { "Host" => "rebind.example" })

        assert_response(:not_found)
      end

      should("sign in requests from its own pages and links from other sites") do
        [
          { "Origin" => "http://www.example.com" },
          { "Sec-Fetch-Site" => "same-origin", "Sec-Fetch-Mode" => "cors", "Sec-Fetch-Dest" => "empty" },
          { "Sec-Fetch-Site" => "none", "Sec-Fetch-Mode" => "navigate", "Sec-Fetch-Dest" => "document" },
          { "Sec-Fetch-Site" => "cross-site", "Sec-Fetch-Mode" => "navigate", "Sec-Fetch-Dest" => "document" },
        ].each do |headers|
          get(posts_path, headers: headers)

          assert_select("#nav-user-info-link", { text: /#{@owner.pretty_name}/ }, headers.inspect)
        end
      end

      should("leave users that signed in as themselves") do
        user = create(:user)
        get_auth(posts_path, user)

        assert_select("#nav-user-info-link", text: /#{user.pretty_name}/)
      end

      should("not ask for the password") do
        get(edit_user_mfa_path)

        assert_response(:success)
      end

      context("through Cloudflare") do
        setup do
          Rails.cache.clear
          stub_env_config(:local_archive_access_team_domain, "team.cloudflareaccess.com")
          stub_env_config(:local_archive_access_audience, "archive-aud")
          # the host doesn't matter with a token
          stub_env_config(:local_archive_hosts, [])
          @key = OpenSSL::PKey::RSA.generate(2048)
          @jwk = JWT::JWK.new(@key, kid: "current")
          LocalArchive.stubs(:fetch_access_jwks).returns({ "keys" => [@jwk.export] })
        end

        should("sign in requests that passed Access as the owner") do
          get_through_cloudflare(token)

          assert_select("#nav-user-info-link", text: /#{@owner.pretty_name}/)
        end

        should("not sign in requests without a token, even from the tunnel's local address") do
          get_through_cloudflare(nil)

          assert_select("#nav-user-info-link", text: /Sign In/)
        end

        should("not sign in tokens for another application, from another team, or that expired") do
          [token(aud: ["other"]), token(iss: "https://other.cloudflareaccess.com"), token(exp: 1.minute.ago.to_i), token(key: OpenSSL::PKey::RSA.generate(2048))].each do |jwt|
            get_through_cloudflare(jwt)

            assert_select("#nav-user-info-link", text: /Sign In/)
          end
        end

        should("not sign anyone in through Cloudflare without the Access settings") do
          stub_env_config(:local_archive_access_audience, nil)
          get_through_cloudflare(token)

          assert_select("#nav-user-info-link", text: /Sign In/)
        end

        should("get the keys again when Access starts signing with a new one") do
          get_through_cloudflare(token)
          new_key = OpenSSL::PKey::RSA.generate(2048)
          LocalArchive.stubs(:fetch_access_jwks).returns({ "keys" => [@jwk.export, JWT::JWK.new(new_key, kid: "next").export] })
          get_through_cloudflare(token(key: new_key, kid: "next"))

          assert_select("#nav-user-info-link", text: /#{@owner.pretty_name}/)
        end
      end
    end
  end
end
