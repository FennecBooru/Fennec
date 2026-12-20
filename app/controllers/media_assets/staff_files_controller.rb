# frozen_string_literal: true

module MediaAssets
  class StaffFilesController < BaseController
    undef_method(:append)
    undef_method(:cancel)

    protected

    def asset_class
      StaffFileMediaAsset
    end
  end
end
