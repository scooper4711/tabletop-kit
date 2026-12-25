#!/usr/bin/env ruby
# frozen_string_literal: true

# Lists the steps that took a UI test long, from a result bundle: the test, the step and its seconds
# (docs/specs/ui-tests, R7). run-ipad-uitests.sh calls it after each run:
#
#   ruby scripts/slow-steps.rb ios/build/UITests.xcresult
#
# SLOW_STEP_SECONDS   how long a slow step takes at least (default: 20)
#
# The list goes to a public log, so it holds no attachments, no failure's text, no paths and nothing about the Mac. It
# only informs: whatever goes wrong is one line, and the exit status is 0.

require 'io/wait'
require 'json'

# Reads xcresulttool's JSON.
module SlowSteps
  Test = Struct.new(:id, :seconds)
  Step = Struct.new(:test, :title, :seconds)

  TITLE_LENGTH = 100
  ATTACHMENT = 'com.apple.dt.xctest.activity-type.attachmentContainer'
  # An address, or a path of two parts or more: "Victory Points 1/6" is neither.
  PATH = %r{[^\s`"']*://[^\s`"']*|~?/[^\s/`"']+/[^\s`"']*}.freeze

  module_function

  # The tests that could hold a slow step, from `get test-results tests`, the longest first.
  def long_tests(json, threshold)
    nodes = json.fetch('testNodes').flat_map { |node| with_descendants(node, 'children') }
    tests = nodes.select { |node| node['nodeType'] == 'Test Case' && node.fetch('durationInSeconds', 0) >= threshold }
    tests.map { |node| Test.new(node.fetch('nodeIdentifier'), node['durationInSeconds']) }
         .sort_by { |test| -test.seconds }
  end

  # A test's slow steps, from `get test-results activities`. A step lasts until the next one starts, whichever that is,
  # so the time counts for the innermost step and not again for those around it.
  def slow_steps(json, test, threshold)
    activities = started_activities(json)
    return [] if activities.empty?

    ending = [activities.first['startTime'] + test.seconds, activities.last['startTime']].max
    starts = activities.map { |activity| activity['startTime'] } + [ending]
    steps = activities.each_with_index.map do |activity, index|
      Step.new(test.id, title(activity), starts[index + 1] - starts[index])
    end
    steps.select { |step| step.seconds >= threshold }
  end

  # The last run's, if the test was repeated. A parent comes before the children that start with it.
  def started_activities(json)
    roots = json.fetch('testRuns').last.fetch('activities')
    nodes = roots.flat_map { |node| with_descendants(node, 'childActivities') }
    steps = nodes.select { |node| node['startTime'] && !attachment?(node) }
    steps.each_with_index.sort_by { |node, index| [node['startTime'], index] }.map(&:first)
  end

  def with_descendants(node, key)
    [node] + node.fetch(key, []).flat_map { |child| with_descendants(child, key) }
  end

  # An attachment's file has no type, as a failure has none.
  def attachment?(activity)
    activity['activityType'] == ATTACHMENT || (activity['activityType'].nil? && !activity['isAssociatedWithFailure'])
  end

  def title(activity)
    return '(a failed check)' if activity['activityType'].nil?

    text = activity.fetch('title').gsub(/\s+/, ' ').gsub(PATH, '(path)')
    text.length > TITLE_LENGTH ? "#{text[0, TITLE_LENGTH - 1]}…" : text
  end
end

# Asks xcresulttool about a result bundle, for no longer than the seconds it is given in all.
class ResultBundle
  class Unreadable < StandardError; end
  class OutOfTime < StandardError; end

  def initialize(path, seconds)
    @path = path
    @deadline = now + seconds
  end

  def tests
    read('tests')
  end

  def activities(test)
    read('activities', '--test-id', test.id)
  end

  private

  def read(what, *arguments)
    command = ['xcrun', 'xcresulttool', 'get', 'test-results', what, '--path', @path, '--compact', *arguments]
    output = +''
    IO.popen(command, err: File::NULL, pgroup: true) do |pipe|
      stop(pipe) unless read_all(pipe, output)
    end
    raise Unreadable unless $?.success?

    JSON.parse(output)
  end

  # Whether the output ended in time.
  def read_all(pipe, output)
    while (left = @deadline - now).positive?
      next unless pipe.wait_readable(left)

      chunk = pipe.read_nonblock(65_536, exception: false)
      return true if chunk.nil?

      output << chunk unless chunk == :wait_readable
    end
    false
  end

  def stop(pipe)
    Process.kill('KILL', -pipe.pid)
    raise OutOfTime
  end

  def now
    Process.clock_gettime(Process::CLOCK_MONOTONIC)
  end
end

# Prints the list. Its bundle answers `tests` and `activities(test)` as ResultBundle does.
class SlowStepReport
  LINE_LIMIT = 20
  # Seconds in all. A CI job has a time limit too, and a list isn't worth a good run; 28 tests take 1 to 4 seconds.
  TIME_LIMIT = 30
  DEFAULT_THRESHOLD = 20.0

  def initialize(bundle, threshold: DEFAULT_THRESHOLD, output: $stdout)
    @bundle = bundle
    @threshold = threshold
    @output = output
    @steps = []
  end

  def self.threshold(text)
    seconds = Float(text, exception: false)
    seconds&.positive? && seconds.finite? ? seconds : DEFAULT_THRESHOLD
  end

  def print
    tests = SlowSteps.long_tests(@bundle.tests, @threshold)
    tests.each_with_index do |test, index|
      @read = index
      @steps += SlowSteps.slow_steps(@bundle.activities(test), test, @threshold)
    end
    print_steps
  rescue ResultBundle::OutOfTime
    print_steps if @steps.any?
    @output.puts "The slow steps took too long to read: #{@read || 0} of #{tests&.size || 'the'} long tests were read."
  rescue StandardError => e
    print_steps if @steps.any?
    # The class only: a message can hold a path or a piece of the JSON.
    @output.puts "The slow steps couldn't #{'all ' if @steps.any?}be read (#{e.class})."
  end

  private

  def print_steps
    return @output.puts("No step of a UI test took #{limit} s or longer.") if @steps.empty?

    @output.puts "Steps that took #{limit} s or longer:"
    @steps.sort_by { |step| [-step.seconds.round, step.test] }.first(LINE_LIMIT).each do |step|
      @output.puts format('%<seconds>6.0f s  %<test>s: %<title>s', step.to_h)
    end
    @output.puts "  and #{@steps.size - LINE_LIMIT} more" if @steps.size > LINE_LIMIT
  end

  def limit
    format('%g', @threshold)
  end
end

if $PROGRAM_NAME == __FILE__
  bundle = ResultBundle.new(ARGV.fetch(0) { abort 'Usage: slow-steps.rb <result bundle>' }, SlowStepReport::TIME_LIMIT)
  SlowStepReport.new(bundle, threshold: SlowStepReport.threshold(ENV['SLOW_STEP_SECONDS'])).print
end
