# frozen_string_literal: true

require("test_helper")

class ExternalCommandTest < ActiveSupport::TestCase
  should("not let commands read the environment of the rails process") do
    _stdout, stderr, status = ExternalCommand.run("cat", "/proc/#{Process.pid}/environ", timeout: 5)

    assert_not_predicate(status, :success?)
    assert_includes(stderr, "Permission denied")
  end

  should("return the output and status") do
    stdout, stderr, status = ExternalCommand.run("sh", "-c", "echo out; echo err >&2; exit 3", timeout: 5)

    assert_equal("out\n", stdout)
    assert_equal("err\n", stderr)
    assert_equal(3, status.exitstatus)
  end

  should("kill commands that run past the timeout") do
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    error = assert_raises(ExternalCommand::TimeoutError) { ExternalCommand.run("sleep", "30", timeout: 0.5) }

    assert_match(/sleep timed out/, error.message)
    assert_operator(Process.clock_gettime(Process::CLOCK_MONOTONIC) - started, :<, 5)
  end

  should("kill children of the command too") do
    pid_file = Tempfile.new("external-command-child")
    assert_raises(ExternalCommand::TimeoutError) do
      ExternalCommand.run("sh", "-c", "sleep 30 & echo $! > #{pid_file.path}; wait", timeout: 0.5)
    end
    pid = File.read(pid_file.path).to_i
    # nothing may reap the orphan, so a zombie counts as dead
    dead = 20.times.any? do
      state = File.read("/proc/#{pid}/stat").split(") ", 2).last[0]
      state == "Z" || (sleep(0.05) && false)
    rescue Errno::ENOENT
      true
    end

    assert(dead, "the child is still running")
  ensure
    pid_file&.close!
  end

  should("stop commands at the cpu limit") do
    error = assert_raises(ExternalCommand::TimeoutError) { ExternalCommand.run("sh", "-c", "while :; do :; done", timeout: 30, cpu: 1) }

    assert_match(/cpu time limit/, error.message)
  end

  should("only pass the allowed environment variables") do
    ENV["EXTERNAL_COMMAND_TEST_SECRET"] = "secret"
    stdout, = ExternalCommand.run("env", timeout: 5, env: { "EXTRA" => "1" })
    names = stdout.lines.map { |line| line.split("=", 2).first }

    assert_includes(names, "PATH")
    assert_includes(names, "EXTRA")
    assert_empty(names - ExternalCommand::ENVIRONMENT - %w[EXTRA])
  ensure
    ENV.delete("EXTERNAL_COMMAND_TEST_SECRET")
  end

  should("keep only the end of long output, starting at a whole line") do
    stdout, = ExternalCommand.run("sh", "-c", "i=0; while [ $i -lt 200000 ]; do echo 1234567890; i=$((i+1)); done; echo last", timeout: 30)

    assert_operator(stdout.bytesize, :<=, ExternalCommand::OUTPUT_LIMIT)
    assert(stdout.start_with?("1234567890\n"))
    assert(stdout.end_with?("last\n"))
  end
end
