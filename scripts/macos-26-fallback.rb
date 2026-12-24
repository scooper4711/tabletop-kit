#!/usr/bin/env ruby
# frozen_string_literal: true

# Decides whether the macOS 26 tests run on GitHub's Intel Mac, for .github/workflows/macos-26-nightly.yml. They do when
# GitHub had no Apple silicon Mac free: it then cancels the test job after 15 minutes, before its first step. A test
# job that failed, or that ran until its time limit, had a Mac, and an Intel pass must never stand in for it.
#
# Usage: GH_TOKEN=… macos-26-fallback.rb <owner/repo> <run id> <run attempt>
#   ASKED_FOR=true  says yes whatever the test job did: the Intel run was asked for by hand.
#
# Writes intel=true or intel=false to $GITHUB_OUTPUT, and the reason to the run's summary.
require "json"
require "open3"
require "time"

# What became of the run's test job on the usual Mac, from GitHub's list of the run's jobs.
class UsualMacJob
  NAME = "Unit tests on macOS 26"
  # GitHub gives up after 15 minutes. A shorter wait was ended by somebody.
  SHORTEST_WAIT = 10 * 60

  # `answer` is GitHub's JSON, or an empty string when it gave none.
  def initialize(answer)
    jobs = JSON.parse(answer).fetch("jobs")
    # A called workflow's jobs are named "<the caller's job> / <name>".
    @matches = jobs.select { |job| job.fetch("name").split(" / ").last == NAME }
  rescue JSON::ParserError, KeyError, TypeError, NoMethodError
    @matches = []
  end

  def finished? = known? && job["status"] == "completed"

  def lacked_a_mac? = outcome == :no_mac

  def outcome
    return :unknown unless finished?
    return job["conclusion"].to_sym if %w[success failure].include?(job["conclusion"])
    return :unknown unless job["conclusion"] == "cancelled" && job["steps"].is_a?(Array)
    return :stopped if job["steps"].any? || job["runner_id"].to_i != 0

    waited >= SHORTEST_WAIT ? :no_mac : :called_off
  end

  private

  def known? = @matches.size == 1

  def job = @matches.first

  def waited
    Time.parse(job["completed_at"]) - Time.parse(job["created_at"])
  rescue ArgumentError, TypeError
    0
  end
end

# The answer for the workflow, and the line that explains the run to whoever reads it.
class IntelDecision
  WHAT_HAPPENED = {
    no_mac: "GitHub had no usual (Apple silicon) Mac free.",
    success: "The tests passed on the usual Mac.",
    failure: "The tests failed on the usual Mac.",
    stopped: "The tests on the usual Mac were stopped before they ended, as when one hangs until the time limit.",
    called_off: "The wait for a usual Mac was called off early.",
    unknown: "GitHub didn't say clearly what became of the tests on the usual Mac."
  }.freeze

  def initialize(job, asked_for:)
    @job = job
    @asked_for = asked_for
  end

  def intel? = @asked_for || @job.lacked_a_mac?

  def reason = "#{WHAT_HAPPENED.fetch(@job.outcome)} #{consequence}"

  private

  def consequence
    return "The Intel job runs because it was asked for, and says nothing about the usual Mac." if @asked_for
    return "The Intel job runs instead, so this run stays red even if that passes." if intel?

    "The Intel job doesn't run."
  end
end

# Asks GitHub for the jobs of one attempt of a run. Its list can lag behind the job that just ended.
class RunJobs
  TRIES = 4
  PAUSE = 10

  def initialize(repository, run, attempt, ask: method(:github), sleep: Kernel.method(:sleep))
    @path = "repos/#{repository}/actions/runs/#{run}/attempts/#{attempt}/jobs?per_page=100"
    @ask = ask
    @sleep = sleep
  end

  def usual_mac_job
    job = UsualMacJob.new("")
    TRIES.times do |try|
      @sleep.call(PAUSE) if try.positive?
      job = UsualMacJob.new(@ask.call(@path))
      break if job.finished?
    end
    job
  end

  private

  def github(path)
    output, status = Open3.capture2("gh", "api", path)
    status.success? ? output : ""
  end
end

def append(variable, line)
  path = ENV.fetch(variable, "")
  File.write(path, "#{line}\n", mode: "a") unless path.empty?
end

def main(arguments)
  abort "Usage: macos-26-fallback.rb <owner/repo> <run id> <run attempt>" unless arguments.size == 3

  decision = IntelDecision.new(RunJobs.new(*arguments).usual_mac_job, asked_for: ENV["ASKED_FOR"] == "true")
  puts decision.reason
  append("GITHUB_STEP_SUMMARY", decision.reason)
  append("GITHUB_OUTPUT", "intel=#{decision.intel?}")
end

main(ARGV) if $PROGRAM_NAME == __FILE__
