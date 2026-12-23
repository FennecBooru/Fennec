# frozen_string_literal: true

# jobs retry through retry_on, this would retry failed jobs instantly and forever once those run out
GoodJob.retry_on_unhandled_error = false
GoodJob.on_thread_error = ->(exception) { Fennec::Logger.log(exception, source: "GoodJob") }
