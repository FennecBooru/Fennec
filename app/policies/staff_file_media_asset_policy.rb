# frozen_string_literal: true

class StaffFileMediaAssetPolicy < MediaAssetPolicy
  undef_method(:append?)
  undef_method(:finalize?)
  undef_method(:cancel?)

  def index?
    user.is_staff?
  end
end
