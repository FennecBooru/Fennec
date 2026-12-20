# frozen_string_literal: true

module Admin
  class UsersController < ApplicationController
    openapi_skip(:password_reset)

    respond_to(:html, :json)

    openapi("List Possible Alts", "You must be Admin+. Users with the same IP address as someone else, 250 at a time.", login: true, tag: "Admin Users") do
      param(:page, :integer)
      returns([[:any]], "Pairs of a user ID and the IDs of their possible alts")
      errors(403)
    end
    def alt_list
      authorize(%i[admin user])
      offset = params[:page].to_i
      offset -= 1
      offset = offset.clamp(0, 9999)
      offset *= 250
      @alts = User.connection.select_all(<<~SQL.squish)
        SELECT u1.id as u1id, u2.id as u2id
        FROM (SELECT * FROM users ORDER BY id DESC LIMIT 250 OFFSET #{offset}) u1
        INNER JOIN users u2 ON u1.last_ip_addr = u2.last_ip_addr AND u1.id != u2.id AND u2.last_logged_in_at > now() - interval '3 months'
        ORDER BY u1.id DESC, u2.last_logged_in_at DESC;
      SQL
      @alts = @alts.group_by { |i| i["u1id"] }.transform_values { |v| v.pluck("u2id") }
      user_ids = @alts.flatten(2).uniq
      @users = User.where(id: user_ids).index_by(&:id)
      @alts = Fennec::Paginator::PaginatedArray.new(@alts.to_a, { pagination_mode: :numbered, records_per_page: 250, total_count: 9_999_999_999, current_page: params[:page].to_i, max_numbered_pages: 9999 })
      respond_with(@alts)
    end

    def edit
      authorize([:admin, User.find(params[:id])])
      @user = User.find(params[:id])
    end

    openapi("Edit User", "You must be Admin+.", tag: "Admin Users") do
      body(key: :user) do
        field(:name, :string)
        field(:profile_about, :string)
        field(:profile_artinfo, :string)
        field(:base_upload_limit, :integer)
        field(:email, :string, "Owner+ only.")
        field(:title, :string, "Owner+ only.")
        field(:level, :integer, "Only Owner+ can change the level of admins.")
        UserPreference.all.select(&:editable_by).each { |preference| field(preference.name, :boolean, preference.description) }
      end
      returns(204)
      errors(403, 404, 422)
    end
    def update
      @user = authorize([:admin, User.find(params[:id])])
      raise(User::PrivilegeError) unless @user.can_admin_edit?(CurrentUser.user)
      edit = @user.admin_edit(CurrentUser.user, CurrentUser.ip_addr, permitted_attributes([:admin, @user]))
      edit.apply
      notice(@user.errors.any? ? "Update failed" : "User updated")
      respond_with(@user)
    end

    def edit_blacklist
      @user = authorize([:admin, User.find(params[:id])])
    end

    openapi("Edit User Blacklist", "You must be Admin+.", tag: "Admin Users") do
      body(key: :user) { field(:blacklisted_tags, :string, required: true) }
      returns(spec.ref(:schemas, :User))
      errors(403, 404, 422)
    end
    def update_blacklist
      @user = authorize([:admin, User.find(params[:id])])
      @user.is_admin_edit = true
      @user.updater = CurrentUser.user
      @user.update(params.expect(user: [:blacklisted_tags]))
      notice("Blacklist updated")
      respond_with(@user, status: 200)
    end

    def request_password_reset
      @user = authorize([:admin, User.find(params[:id])])
    end

    def password_reset
      @user = authorize([:admin, User.find(params[:id])])

      unless User.authenticate(CurrentUser.user.name, params[:admin][:password])
        return redirect_to(request_password_reset_admin_user_path(@user), notice: "Password wrong")
      end

      if params[:admin][:invalidate_old_password]&.truthy?
        @user.update_columns(password_hash: "", bcrypt_password_hash: "*AC*")
        UserSession.revoke_all!(@user, reason: "staff")
        @user.api_keys.destroy_all
        @user.revoke_oauth_credentials!
      end

      @user.invalidate_password_reset_nonces
      @reset_key = UserPasswordResetNonce.create(user_id: @user.id)
    end
  end
end
