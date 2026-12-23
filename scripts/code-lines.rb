#!/usr/bin/env ruby
# frozen_string_literal: true

# Fails when a module holds more lines of code than a person can read in half a day: 5,000, with comments and blank
# lines not counted (docs/specs/package-size). A module that was over the limit when the check arrived has a ceiling
# of its own in code-lines.tsv at the repository's root, one row each, separated by tabs:
#
#   module<TAB>ceiling<TAB>why
#
# A module may not grow past its ceiling, and the ceiling follows the module down. Raising one is a change to that
# file, with the reason in its last column. Blank lines and lines that start with # are skipped.
#
# Run it from the repository's root, or name that with --root. An app calls the kit's copy after resolving packages:
#
#   swift package resolve
#   ruby .build/checkouts/tabletop-kit/scripts/code-lines.rb
#
#   --root DIR            the repository's root (default: the current folder)
#   --module NAME=A,B     count the folders A and B as the module NAME; repeat it for each module
#                         (default: each folder in Sources/ is a module)
#   --ext EXT[,EXT]       the file extensions to count (default: swift,h,m)
#
# PACKAGE_SIZE_LIMIT in the environment tries out another limit. CI must not set it.

require 'optparse'
require 'set'
require 'strscan'

# Counts the lines that hold code in Swift, Objective-C or Kotlin source. A line inside a multi-line string counts,
# blank or not. A string inside another string's interpolation is read as ending and reopening the outer one, which
# only miscounts if the inner string holds a comment mark.
class CodeLineCounter
  class Unterminated < StandardError; end

  def initialize(source)
    @scanner = StringScanner.new(source)
    @line = 0
    @code_lines = Set.new
  end

  def count
    read_next until @scanner.eos?
    @code_lines.size
  end

  private

  def read_next
    if @scanner.skip(%r{\s+|//[^\n]*}) then skip_lines(@scanner.matched)
    elsif @scanner.skip(%r{/\*}) then skip_comment
    elsif @scanner.scan(/(#*)"""/) then read_string(/.*?"""#{@scanner[1]}/m, 'multi-line string')
    elsif @scanner.scan(/(#*)"/) then read_string(string_end(@scanner[1]), 'string')
    else mark(@scanner.scan(/'\\?"'|./))
    end
  end

  # A string on one line ends at its quote, or at the line's end when the quote isn't a string's (a regex, say).
  def string_end(hashes)
    /(?:\\#{hashes}[^\n]|(?!"#{hashes})[^\n])*(?:"#{hashes})?/
  end

  def read_string(ending, kind)
    opening = @scanner.matched
    rest = @scanner.scan(ending) || raise(Unterminated, "a #{kind} opened on line #{@line + 1} never ends")
    mark(opening + rest)
  end

  # Comments nest in Swift and Kotlin.
  def skip_comment
    opened = @line + 1
    depth = 1
    while depth.positive?
      text = @scanner.scan_until(%r{/\*|\*/}) || raise(Unterminated, "a comment opened on line #{opened} never ends")
      skip_lines(text)
      depth += @scanner.matched == '/*' ? 1 : -1
    end
  end

  def mark(text)
    first = @line
    skip_lines(text)
    @code_lines.merge(first..@line)
  end

  def skip_lines(text)
    @line += text.count("\n")
  end
end

# The rows of code-lines.tsv, and what is wrong with them.
class Ceilings
  FILE_NAME = 'code-lines.tsv'
  Row = Struct.new(:module_name, :ceiling, :why)

  attr_reader :problems

  def initialize(text, limit)
    @limit = limit
    @rows = {}
    @problems = []
    text.each_line(chomp: true) { |line| add(line) unless line.strip.empty? || line.start_with?('#') }
  end

  def names
    @rows.keys
  end

  def ceiling(module_name)
    @rows.key?(module_name) ? @rows[module_name].ceiling : @limit
  end

  def why(module_name)
    @rows.fetch(module_name).why
  end

  private

  def add(line)
    name, ceiling, why = line.split("\t", 3).map(&:strip)
    problem = row_problem(name, ceiling.to_s, why.to_s)
    return @problems << "#{FILE_NAME}: #{problem}" if problem

    @rows[name] = Row.new(name, ceiling.to_i, why)
  end

  def row_problem(name, ceiling, why)
    if !ceiling.match?(/\A\d+\z/) then "\"#{name}\" needs a whole number as its ceiling, after a tab"
    elsif why.empty? then "#{name} needs a reason in its third column"
    elsif @rows.key?(name) then "#{name} has two rows"
    elsif ceiling.to_i <= @limit
      "#{name}'s ceiling of #{ceiling} is within the limit of #{@limit}: delete its row"
    end
  end
end

# Compares each module's size with its ceiling.
class SizeCheck
  # How far a module may shrink before its ceiling has to follow, so that not every small deletion touches the file.
  SLACK = 100

  def initialize(sizes, ceilings, limit)
    @sizes = sizes
    @ceilings = ceilings
    @limit = limit
  end

  def report
    width = @sizes.keys.map(&:length).max
    @sizes.sort_by { |name, size| [-size, name] }
          .map { |name, size| format("%-#{width}s %6d of %d", name, size, @ceilings.ceiling(name)) }
  end

  def problems
    unknown = @ceilings.names - @sizes.keys
    @ceilings.problems +
      unknown.map { |name| "#{Ceilings::FILE_NAME}: there is no module #{name}: delete or rename its row" } +
      @sizes.map { |name, size| size_problem(name, size) }.compact
  end

  private

  def size_problem(name, size)
    ceiling = @ceilings.ceiling(name)
    if size > ceiling then too_large(name, size, ceiling)
    elsif @ceilings.names.include?(name) && ceiling - size > SLACK then too_loose(name, size)
    end
  end

  def too_large(name, size, ceiling)
    "#{name} has #{size} lines of code, #{size - ceiling} over its #{ceiling}. Put new code in a module with room, " \
      "or in a new one. If it has to be here, give #{name} a higher ceiling in #{Ceilings::FILE_NAME} and say why."
  end

  def too_loose(name, size)
    return "#{name} is down to #{size}, within the limit: delete its row in #{Ceilings::FILE_NAME}" if size <= @limit

    "#{name} is down to #{size}: lower its row in #{Ceilings::FILE_NAME} to\n#{name}\t#{size}\t#{@ceilings.why(name)}"
  end
end

# The command: reads the options, counts, prints, and exits with 1 when something is over.
class CodeLines
  DEFAULT_LIMIT = 5_000

  def initialize(arguments, environment)
    @root = '.'
    @folders = {}
    @extensions = %w[swift h m]
    @limit = Integer(environment.fetch('PACKAGE_SIZE_LIMIT', DEFAULT_LIMIT))
    extra = options.parse(arguments)
    raise OptionParser::InvalidArgument, extra.join(' ') unless extra.empty?
  end

  def run
    check = SizeCheck.new(sizes, ceilings, @limit)
    puts check.report
    problems = check.problems
    problems.each { |problem| warn "error: #{problem}" }
    problems.empty?
  end

  private

  def options
    OptionParser.new do |parser|
      parser.on('--root DIR') { |folder| @root = folder }
      parser.on('--ext EXTENSIONS', Array) { |extensions| @extensions = extensions }
      parser.on('--module NAME=FOLDERS') { |argument| add_module(argument) }
    end
  end

  def add_module(argument)
    name, folders = argument.split('=', 2)
    raise OptionParser::InvalidArgument, argument if name.empty? || folders.to_s.empty?
    raise OptionParser::InvalidArgument, "#{name} is named twice" if @folders.key?(name)

    @folders[name] = folders.split(',')
  end

  def sizes
    modules = @folders.empty? ? folders_in_sources : @folders
    abort "error: no module found in #{File.join(@root, 'Sources')}" if modules.empty?
    modules.map { |name, folders| [name, size(name, folders)] }.to_h
  end

  def folders_in_sources
    names = Dir.glob(File.join(@root, 'Sources', '*/')).map { |path| File.basename(path) }
    names.sort.map { |name| [name, ["Sources/#{name}"]] }.to_h
  end

  # A folder without a file to count is a mistake in the options or a moved folder, never a module of size 0.
  def size(name, folders)
    folders.sum do |folder|
      files = Dir.glob(File.join(@root, folder, '**', "*.{#{@extensions.join(',')}}"))
      abort "error: #{name}: no #{@extensions.join(' or ')} file in #{folder}" if files.empty?
      files.sum { |file| count(file) }
    end
  end

  def count(file)
    CodeLineCounter.new(File.read(file, encoding: 'UTF-8')).count
  rescue CodeLineCounter::Unterminated => error
    abort "error: can't count #{file}: #{error.message}"
  end

  def ceilings
    file = File.join(@root, Ceilings::FILE_NAME)
    Ceilings.new(File.exist?(file) ? File.read(file, encoding: 'UTF-8') : '', @limit)
  end
end

if $PROGRAM_NAME == __FILE__
  begin
    exit CodeLines.new(ARGV, ENV).run
  rescue OptionParser::ParseError => error
    abort "error: #{error.message}"
  end
end
