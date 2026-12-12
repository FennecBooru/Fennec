# frozen_string_literal: true

# Marks the process non-dumpable so other processes running as the same user (like an exploited ffmpeg) can't read
# secrets from /proc/<pid>/environ or /proc/<pid>/mem, or attach with ptrace. Also disables core dumps. Forked
# workers inherit it
if RUBY_PLATFORM.include?("linux")
  require("ffi")

  module Prctl
    extend(FFI::Library)

    ffi_lib(FFI::Library::LIBC)

    PR_SET_DUMPABLE = 4

    attach_function(:prctl, %i[int ulong ulong ulong ulong], :int)
  end

  raise(SystemCallError.new("prctl(PR_SET_DUMPABLE, 0) failed", FFI.errno)) if Prctl.prctl(Prctl::PR_SET_DUMPABLE, 0, 0, 0, 0) < 0
end
