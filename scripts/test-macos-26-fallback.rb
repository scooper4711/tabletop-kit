#!/usr/bin/env ruby
# frozen_string_literal: true

# Tests macos-26-fallback.rb on what GitHub answered for real runs, cut to the fields it reads. The one that hung is a
# CI job stopped by its time limit, since no macOS 26 run has hung yet.
require "minitest/autorun"
require "tmpdir"
require_relative "macos-26-fallback"

module Answers
  NAME = "nightly / Unit tests on macOS 26"
  LOOKUP = { "name" => "nightly / Has this commit passed already?", "status" => "completed",
             "conclusion" => "success", "steps" => [{ "name" => "Set up job" }], "runner_id" => 1 }.freeze
  NO_MAC = { "name" => NAME, "status" => "completed", "conclusion" => "cancelled", "steps" => [], "runner_id" => 0,
             "created_at" => "2026-12-24T05:55:36Z", "completed_at" => "2026-12-24T06:10:37Z" }.freeze
  CALLED_OFF = NO_MAC.merge("created_at" => "2026-12-23T21:23:18Z", "completed_at" => "2026-12-23T21:30:44Z").freeze
  FAILED = NO_MAC.merge("conclusion" => "failure", "steps" => [{ "name" => "Set up job" }, { "name" => "Test" }],
                        "runner_id" => 1_000_009_179, "created_at" => "2026-12-23T21:18:51Z",
                        "completed_at" => "2026-12-23T21:20:40Z").freeze
  HUNG = FAILED.merge("conclusion" => "cancelled", "created_at" => "2026-12-24T08:00:00Z",
                      "completed_at" => "2026-12-24T09:15:30Z").freeze
  PASSED = FAILED.merge("conclusion" => "success").freeze

  def answer(*jobs) = JSON.generate("total_count" => jobs.size, "jobs" => jobs)
end

class UsualMacJobTest < Minitest::Test
  include Answers

  def outcome(*jobs) = UsualMacJob.new(answer(LOOKUP, *jobs)).outcome

  def test_tells_the_real_cases_apart
    assert_equal :no_mac, outcome(NO_MAC)
    assert_equal :called_off, outcome(CALLED_OFF)
    assert_equal :failure, outcome(FAILED)
    assert_equal :stopped, outcome(HUNG)
    assert_equal :success, outcome(PASSED)
  end

  def test_a_job_that_got_a_mac_never_lacked_one
    assert_equal :stopped, outcome(NO_MAC.merge("runner_id" => 7))
    assert_equal :stopped, outcome(NO_MAC.merge("steps" => [{ "name" => "Set up job" }]))
  end

  def test_anything_unclear_is_unknown
    assert_equal :unknown, outcome
    assert_equal :unknown, outcome(NO_MAC, NO_MAC)
    assert_equal :unknown, outcome(NO_MAC.merge("status" => "queued", "conclusion" => nil))
    assert_equal :unknown, outcome(NO_MAC.merge("conclusion" => "skipped"))
    assert_equal :unknown, outcome(NO_MAC.except("steps"))
    assert_equal :called_off, outcome(NO_MAC.merge("completed_at" => nil))
    ["", "no JSON", "[]", "{}", '{"jobs":null}', '{"jobs":[{}]}'].each do |text|
      assert_equal :unknown, UsualMacJob.new(text).outcome, text
    end
  end

  def test_the_intel_job_is_not_the_usual_one
    assert_equal :unknown, outcome(NO_MAC.merge("name" => "#{NAME} (Intel)"))
    assert_equal :no_mac, outcome(NO_MAC, PASSED.merge("name" => "#{NAME} (Intel)"))
    assert_equal :no_mac, outcome(NO_MAC.merge("name" => "Unit tests on macOS 26"))
  end
end

class IntelDecisionTest < Minitest::Test
  include Answers

  def decision(job, asked_for: false) = IntelDecision.new(UsualMacJob.new(answer(job)), asked_for:)

  def test_only_a_missing_mac_leads_to_intel
    assert decision(NO_MAC).intel?
    [CALLED_OFF, FAILED, HUNG, PASSED, LOOKUP].each { |job| refute decision(job).intel?, job.inspect }
  end

  def test_asked_for_runs_it_whatever_happened
    [NO_MAC, FAILED, HUNG, PASSED, LOOKUP].each { |job| assert decision(job, asked_for: true).intel? }
  end

  def test_the_reason_explains_a_red_run
    assert_equal "GitHub had no usual (Apple silicon) Mac free. The Intel job runs instead, so this run stays red " \
                 "even if that passes.", decision(NO_MAC).reason
    assert_equal "The tests failed on the usual Mac. The Intel job doesn't run.", decision(FAILED).reason
    assert_match(/time limit\. The Intel job doesn't run\.\z/, decision(HUNG).reason)
    assert_match(/failed on the usual Mac\. .*asked for/, decision(FAILED, asked_for: true).reason)
  end
end

class RunJobsTest < Minitest::Test
  include Answers

  def job(*answers, pauses: [], paths: [])
    ask = lambda do |path|
      paths << path
      answers.size > 1 ? answers.shift : answers.first
    end
    RunJobs.new("a/b", "12", "3", ask:, sleep: ->(seconds) { pauses << seconds }).usual_mac_job
  end

  def test_asks_for_the_attempt_at_hand
    paths = []
    job(answer(NO_MAC), paths:)
    assert_equal ["repos/a/b/actions/runs/12/attempts/3/jobs?per_page=100"], paths
  end

  def test_asks_again_while_the_list_lags_behind
    pauses = []
    running = NO_MAC.merge("status" => "queued", "conclusion" => nil)
    assert job(answer(running), "", answer(NO_MAC), pauses:).lacked_a_mac?
    assert_equal [10, 10], pauses
  end

  def test_gives_up_with_no
    pauses = []
    refute job("", pauses:).lacked_a_mac?
    assert_equal 3, pauses.size
  end
end

# The script as the workflow calls it, with a stand-in for gh.
class FallbackScriptTest < Minitest::Test
  include Answers

  def run_script(job, environment = {})
    Dir.mktmpdir do |folder|
      File.write("#{folder}/answer.json", answer(job))
      File.write("#{folder}/gh", "#!/bin/sh\ncat '#{folder}/answer.json'\n")
      File.chmod(0o755, "#{folder}/gh")
      files = { "GITHUB_OUTPUT" => "#{folder}/output", "GITHUB_STEP_SUMMARY" => "#{folder}/summary" }
      environment = files.merge("PATH" => "#{folder}:#{ENV.fetch('PATH')}", "ASKED_FOR" => "").merge(environment)
      script = File.expand_path("macos-26-fallback.rb", __dir__)
      _, status = Open3.capture2e(environment, RbConfig.ruby, script, "a/b", "1", "1")
      assert status.success?
      files.values.map { |file| File.read(file) }
    end
  end

  def test_writes_the_answer_and_the_reason
    output, summary = run_script(NO_MAC)
    assert_equal "intel=true\n", output
    assert_match(/no usual/, summary)
    assert_equal "intel=false\n", run_script(FAILED).first
    assert_equal "intel=true\n", run_script(FAILED, "ASKED_FOR" => "true").first
    assert_equal "intel=false\n", run_script(FAILED, "ASKED_FOR" => "false").first
  end
end
