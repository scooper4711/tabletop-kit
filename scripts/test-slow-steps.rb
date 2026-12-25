#!/usr/bin/env ruby
# frozen_string_literal: true

# Checks slow-steps.rb against docs/specs/ui-tests, R7, with made-up JSON and a stand-in for xcrun.

require 'fileutils'
require 'minitest/autorun'
require 'stringio'
require 'tmpdir'
require_relative 'slow-steps'

INTERNAL = 'com.apple.dt.xctest.activity-type.internal'

def step(start, title, *children, type: INTERNAL, failed: false)
  { 'activityType' => type, 'startTime' => 1000.0 + start, 'title' => title, 'isAssociatedWithFailure' => failed,
    'childActivities' => children }.compact
end

def activities(*steps)
  { 'testRuns' => [{ 'activities' => steps }] }
end

def test_case(id, seconds)
  { 'nodeType' => 'Test Case', 'nodeIdentifier' => id, 'durationInSeconds' => seconds }
end

def tests(*cases)
  suite = { 'nodeType' => 'Test Suite', 'children' => cases }
  { 'testNodes' => [{ 'nodeType' => 'Test Plan', 'children' => [suite] }] }
end

class SlowStepsTest < Minitest::Test
  def slow(json, seconds: 100)
    test = SlowSteps::Test.new('A/testOne()', seconds)
    SlowSteps.slow_steps(json, test, 20).map { |step| [step.title, step.seconds] }
  end

  def test_only_tests_as_long_as_a_slow_step_are_read_the_longest_first
    json = tests(test_case('A/short()', 19.9), test_case('A/long()', 20), test_case('A/longer()', 90),
                 { 'nodeType' => 'Test Case', 'nodeIdentifier' => 'A/skipped()' })
    assert_equal ['A/longer()', 'A/long()'], SlowSteps.long_tests(json, 20).map(&:id)
  end

  def test_a_step_lasts_until_the_next_one_starts
    assert_equal [['Tap', 60]], slow(activities(step(0, 'Launch'), step(5, 'Tap'), step(65, 'Type')), seconds: 70)
  end

  def test_the_last_step_lasts_until_the_test_ends
    assert_equal [['Tear Down', 70]], slow(activities(step(0, 'Launch'), step(10, 'Tear Down')), seconds: 80)
  end

  def test_only_the_innermost_step_counts_not_those_around_it
    json = activities(step(0, 'Open', step(0, 'Launch', step(1, 'Wait to idle'))), step(61, 'Tap'))
    assert_equal [['Wait to idle', 60]], slow(json, seconds: 62)
  end

  def test_a_repeated_tests_last_run_counts
    json = { 'testRuns' => [{ 'activities' => [step(0, 'First run')] }, { 'activities' => [step(0, 'Second run')] }] }
    assert_equal [['Second run', 100]], slow(json)
  end

  def test_attachments_neither_show_nor_end_a_step
    json = activities(step(0, 'Launch'), step(0, 'kXCTAttachmentScreenRecording', type: nil),
                      step(30, "Added attachment named 'Map'", type: SlowSteps::ATTACHMENT))
    assert_equal [['Launch', 100]], slow(json)
  end

  def test_a_failures_text_does_not_show
    failure = step(0, 'XCTAssertTrue failed - x', type: nil, failed: true)
    assert_equal [['(a failed check)', 100]], slow(activities(failure))
  end

  def test_paths_do_not_show
    { 'Open /Users/someone/Library/a.pdf now' => 'Open (path) now', 'Open file:///tmp/x' => 'Open (path)',
      'Type "https://example.com/a?b=1"' => 'Type "(path)"',
      'Read ~/Library/x' => 'Read (path)', 'Tap "Victory Points 1/6" Button' => 'Tap "Victory Points 1/6" Button',
      'Tap "Save / Close" Button' => 'Tap "Save / Close" Button' }.each do |title, shown|
      assert_equal [[shown, 100]], slow(activities(step(0, title)))
    end
  end

  def test_a_long_title_is_cut_and_stays_on_one_line
    title = slow(activities(step(0, "Type\n#{'a' * 200}"))).first.first
    assert_equal SlowSteps::TITLE_LENGTH, title.length
    assert title.start_with?('Type a') && title.end_with?('…')
  end

  def test_a_test_without_steps_has_no_slow_ones
    assert_empty slow(activities)
  end
end

class SlowStepReportTest < Minitest::Test
  Bundle = Struct.new(:tests, :steps) do
    def activities(test)
      found = steps.fetch(test.id)
      found.is_a?(Class) ? raise(found, 'at /Users/someone') : found
    end
  end

  def report(bundle, threshold: 20.0)
    output = StringIO.new
    SlowStepReport.new(bundle, threshold: threshold, output: output).print
    output.string
  end

  def test_names_the_test_the_step_and_its_seconds_the_slowest_first
    bundle = Bundle.new(tests(test_case('A/one()', 25), test_case('A/two()', 60)),
                        { 'A/one()' => activities(step(0, 'Tap')), 'A/two()' => activities(step(0, 'Type')) })
    assert_equal "Steps that took 20 s or longer:\n    60 s  A/two(): Type\n    25 s  A/one(): Tap\n", report(bundle)
  end

  def test_says_when_no_step_was_slow
    assert_equal "No step of a UI test took 20 s or longer.\n", report(Bundle.new(tests(test_case('A/one()', 3)), {}))
  end

  def test_lists_a_limited_number_and_counts_the_rest
    steps = (0..24).map { |index| step(index * 30, "Tap #{index}") }
    lines = report(Bundle.new(tests(test_case('A/one()', 750)), { 'A/one()' => activities(*steps) })).lines
    assert_equal SlowStepReport::LINE_LIMIT + 2, lines.size
    assert_equal "  and 5 more\n", lines.last
  end

  def test_out_of_time_it_prints_what_it_has
    bundle = Bundle.new(tests(test_case('A/one()', 90), test_case('A/two()', 60)),
                        { 'A/one()' => activities(step(0, 'Tap')), 'A/two()' => ResultBundle::OutOfTime })
    assert_equal "Steps that took 20 s or longer:\n    90 s  A/one(): Tap\n" \
                 "The slow steps took too long to read: 1 of 2 long tests were read.\n", report(bundle)
  end

  def test_json_of_another_shape_is_one_line_without_its_text
    [{}, { 'testNodes' => nil }, [], tests({ 'nodeType' => 'Test Case', 'durationInSeconds' => 'long' })].each do |json|
      assert_match(/\AThe slow steps couldn't be read \(\w+\)\.\n\z/, report(Bundle.new(json, {})))
    end
  end

  def test_an_unreadable_test_leaves_what_was_found_before_it
    bundle = Bundle.new(tests(test_case('A/one()', 90), test_case('A/two()', 60)),
                        { 'A/one()' => activities(step(0, 'Tap')), 'A/two()' => ResultBundle::Unreadable })
    assert_equal "Steps that took 20 s or longer:\n    90 s  A/one(): Tap\n" \
                 "The slow steps couldn't all be read (ResultBundle::Unreadable).\n", report(bundle)
  end

  def test_the_threshold_is_a_number_of_seconds_or_the_default
    assert_equal 7.5, SlowStepReport.threshold('7.5')
    [nil, '', 'soon', '0', '-3'].each { |text| assert_equal 20, SlowStepReport.threshold(text) }
  end
end

class ResultBundleTest < Minitest::Test
  # Runs the block with an xcrun that does what the shell script says.
  def with_xcrun(script)
    Dir.mktmpdir do |dir|
      File.write("#{dir}/xcrun", "#!/bin/sh\n#{script}\n")
      FileUtils.chmod(0o755, "#{dir}/xcrun")
      path = ENV['PATH']
      ENV['PATH'] = "#{dir}:#{path}"
      yield
    ensure
      ENV['PATH'] = path
    end
  end

  def test_asks_xcresulttool_for_the_tests_and_a_tests_activities
    with_xcrun(%q(printf '{"asked": "%s"}' "$*")) do
      bundle = ResultBundle.new('a b.xcresult', 10)
      asked = 'xcresulttool get test-results'
      assert_equal "#{asked} tests --path a b.xcresult --compact", bundle.tests['asked']
      assert_equal "#{asked} activities --path a b.xcresult --compact --test-id A/one()",
                   bundle.activities(SlowSteps::Test.new('A/one()', 1))['asked']
    end
  end

  def test_a_failing_tool_is_unreadable
    with_xcrun('echo {}; exit 1') { assert_raises(ResultBundle::Unreadable) { ResultBundle.new('x', 10).tests } }
  end

  def test_a_hanging_tool_is_stopped
    with_xcrun('printf "{"; sleep 30') do
      started = Time.now
      assert_raises(ResultBundle::OutOfTime) { ResultBundle.new('x', 0.5).tests }
      assert_operator Time.now - started, :<, 10
    end
  end
end
