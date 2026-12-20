# frozen_string_literal: true

module TestHelpers
  module Common
    extend(ActiveSupport::Concern)

    def disable_image_size_checks!
      %i[image_width image_height mascot_width mascot_height].each do |option|
        stub_admin_config(option, { "max" => Float::INFINITY, "min" => 0 }.with_open_access)
      end
    end

    # a png whose header claims more pixels than the limits allow, without the data behind it
    def oversized_png(width: 50_000, height: 50_000)
      chunk = ->(type, data) { [data.bytesize].pack("N") + type + data + [Zlib.crc32(type + data)].pack("N") }
      file = Tempfile.new(%w[oversized .png], binmode: true)
      file.write("\x89PNG\r\n\x1a\n".b + chunk.call("IHDR", [width, height, 8, 6, 0, 0, 0].pack("NNCCCCC")) + chunk.call("IDAT", Zlib::Deflate.deflate("\0" * 16)) + chunk.call("IEND", ""))
      file.flush
      file
    end

    # with a block, it's only stubbed while the block runs
    def stub_env_config(name, value)
      Fennec::Config.any_instance.stubs(name).returns(value)
      return unless block_given?

      begin
        yield
      ensure
        unstub_env_config(name)
      end
    end

    def unstub_env_config(name)
      Fennec::Config.any_instance.unstub(name)
    end

    def stub_admin_config(option, value, user: nil)
      if user.present?
        original = AdminConfig.method(:get_user)
        AdminConfig.define_singleton_method(:get_user) do |actual_option, actual_user, *args, **kwargs|
          if actual_option == option && actual_user == user
            value
          else
            original.call(actual_option, actual_user, *args, **kwargs)
          end
        end

        teardown do
          AdminConfig.define_singleton_method(:get_user, original)
        end
        return
      end
      AdminConfig.any_instance.stubs(option).returns(value)
    end
  end
end
