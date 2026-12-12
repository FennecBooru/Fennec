# frozen_string_literal: true

# Runs commands on untrusted files (ffmpeg, webpmux, exiftool) with time, CPU and memory limits, so a
# malicious file can't make them run forever or use all the memory. Based on upstream's and Danbooru's.
module ExternalCommand
  class TimeoutError < StandardError; end

  MEMORY_LIMIT = 4.gigabytes
  # cpu seconds allowed per second of the timeout, across all threads
  CPU_PER_SECOND = 4
  # SIGXCPU comes at the cpu limit, SIGKILL this much later for commands that catch it
  CPU_KILL_GRACE = 10
  # only the end of each stream is kept, so output for the whole timeout can't fill memory
  OUTPUT_LIMIT = 1.megabyte
  # only these reach the command, so it can't read secrets out of its environment.
  # LD_PRELOAD keeps jemalloc, see the Dockerfile
  ENVIRONMENT = %w[PATH LD_PRELOAD MALLOC_CONF].freeze

  module_function

  # Returns the same as Open3.capture3: [stdout, stderr, Process::Status]. The cpu limit is enforced by
  # the kernel, so it still applies if this process dies and leaves the command behind
  def run(*argv, timeout:, memory: MEMORY_LIMIT, cpu: timeout * CPU_PER_SECOND, env: {})
    program = File.basename(argv.first.to_s)
    cpu = cpu.ceil

    # no core dumps, so a command that crashes at the memory limit can't fill the disk
    Open3.popen3(ENV.slice(*ENVIRONMENT).merge(env), *argv, unsetenv_others: true, rlimit_as: memory.to_i, rlimit_cpu: [cpu, cpu + CPU_KILL_GRACE], rlimit_core: 0, pgroup: true) do |stdin, stdout, stderr, wait_thr|
      stdin.close
      out_reader = Thread.new { read_tail(stdout) }
      err_reader = Thread.new { read_tail(stderr) }

      unless wait_thr.join(timeout)
        kill(wait_thr)
        out_reader.join
        err_reader.join
        raise(TimeoutError, "#{program} timed out after #{timeout.to_i} seconds")
      end

      status = wait_thr.value
      raise(TimeoutError, "#{program} exceeded its cpu time limit of #{cpu} seconds") if status.termsig == Signal.list["XCPU"]

      [out_reader.value, err_reader.value, status]
    ensure
      # something raised into this thread (like a request timeout) would otherwise leave popen3 waiting on the command
      kill(wait_thr) if wait_thr&.alive?
    end
  end

  # the whole process group, in case the command started children
  def kill(wait_thr)
    Process.kill(:KILL, -wait_thr.pid)
  rescue Errno::ESRCH
    nil
  ensure
    wait_thr.join
  end

  def read_tail(io)
    output = +"".b
    truncated = false
    loop do
      output << io.readpartial(64.kilobytes)
      next unless output.bytesize > OUTPUT_LIMIT
      output = output.byteslice(-OUTPUT_LIMIT, OUTPUT_LIMIT)
      truncated = true
    end
  rescue EOFError
    # the cut lands mid line, and a partial line can parse as a different value (905.3231 -> 3231)
    output = output.partition("\n").last if truncated
    output.force_encoding(Encoding.default_external)
  end

  private_class_method(:kill, :read_tail)
end
