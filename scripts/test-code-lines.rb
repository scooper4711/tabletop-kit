#!/usr/bin/env ruby
# frozen_string_literal: true

# Checks code-lines.rb against docs/specs/package-size.

require 'fileutils'
require 'minitest/autorun'
require 'open3'
require 'tmpdir'
require_relative 'code-lines'

class CodeLineCounterTest < Minitest::Test
  def count(source)
    CodeLineCounter.new(source).count
  end

  def test_skips_blank_lines_and_comments
    assert_equal 2, count("// A\n\nlet a = 1 // one\n   \n/* b\n\n c */\nlet b = 2\n")
  end

  def test_nested_comments_end_with_the_outer_one
    assert_equal 1, count("/* a /* b */\nlet hidden = 1\n*/ let seen = 1\n")
  end

  def test_comment_marks_in_strings_are_text
    assert_equal 3, count(%(let a = "image/*"\nlet b = "https://x"\nlet c = "a \\" /*"\n))
  end

  def test_every_line_of_a_multi_line_string_counts
    assert_equal 5, count(%(let a = """\n  // text\n\n  /* text\n  """\n// comment\n))
  end

  def test_raw_strings_end_at_their_own_mark
    assert_equal 3, count(%(let a = #"a " /* \\"#\nlet b = #"""\n """ /* """#\n))
  end

  def test_a_quote_as_a_kotlin_character_opens_no_string
    assert_equal 1, count("val quote = '\"' /* a\n b */\n")
  end

  def test_a_stray_quote_ends_with_its_line
    assert_equal 2, count("let a = /\"/\nlet b = 1\n// comment\n")
  end

  def test_code_on_a_comments_last_line_counts
    assert_equal 1, count("/* a\n*/ let a = 1")
  end

  def test_says_where_an_endless_comment_or_string_opened
    error = assert_raises(CodeLineCounter::Unterminated) { count("let a = 1\n/* a\n") }
    assert_includes error.message, 'line 2'
    assert_raises(CodeLineCounter::Unterminated) { count(%(let a = """\n)) }
  end
end

class CodeLinesTest < Minitest::Test
  SCRIPT = File.expand_path('code-lines.rb', __dir__)

  def setup
    @root = Dir.mktmpdir
  end

  def teardown
    FileUtils.remove_entry(@root)
  end

  def write(path, lines)
    file = File.join(@root, path)
    FileUtils.mkdir_p(File.dirname(file))
    File.write(file, "let a = 1\n" * lines)
  end

  def ceilings(*rows)
    File.write(File.join(@root, 'code-lines.tsv'), rows.map { |row| "#{row.join("\t")}\n" }.join)
  end

  # The checks run with a limit of 1,000, to keep the made-up modules small.
  def check(*arguments, limit: '1000')
    Open3.capture3({ 'PACKAGE_SIZE_LIMIT' => limit }, RbConfig.ruby, SCRIPT, '--root', @root, *arguments)
  end

  def assert_passes(*arguments, **options)
    output, errors, status = check(*arguments, **options)
    assert status.success?, errors
    assert_empty errors
    output
  end

  def assert_fails(message, *arguments)
    _, errors, status = check(*arguments)
    assert_equal 1, status.exitstatus
    assert_includes errors, message
  end

  def test_a_module_at_the_limit_passes_and_one_line_more_fails
    write('Sources/Dice/Dice.swift', 1000)
    assert_match(/^Dice +1000 of 1000$/, assert_passes)
    write('Sources/Dice/More.swift', 1)
    assert_fails('Dice has 1001 lines of code, 1 over its 1000')
  end

  def test_the_limit_is_5000_when_nothing_sets_it
    write('Sources/Dice/Dice.swift', 5000)
    assert_passes(limit: nil)
    write('Sources/Dice/More.swift', 1)
    refute check(limit: nil).last.success?
  end

  def test_a_ceiling_holds_a_large_module_at_its_size
    write('Sources/Dice/Dice.swift', 1200)
    ceilings(['# Modules over the limit'], ['Dice', 1200, 'Before the limit'])
    assert_match(/^Dice +1200 of 1200$/, assert_passes)
    write('Sources/Dice/More.swift', 1)
    assert_fails('1 over its 1200')
  end

  def test_a_ceiling_follows_a_module_that_shrank_by_more_than_the_slack
    write('Sources/Dice/Dice.swift', 1200)
    ceilings(['Dice', 1300, 'Before the limit'])
    assert_passes
    ceilings(['Dice', 1301, 'Before the limit'])
    assert_fails("Dice\t1200\tBefore the limit")
  end

  def test_a_module_that_shrank_below_the_limit_loses_its_row
    write('Sources/Dice/Dice.swift', 900)
    ceilings(['Dice', 1200, 'Before the limit'])
    assert_fails('within the limit: delete its row')
  end

  def test_refuses_rows_that_say_nothing
    write('Sources/Dice/Dice.swift', 10)
    ceilings(['Dice', 1000, 'Why not'])
    assert_fails('within the limit of 1000: delete its row')
    ceilings(['Dice', 1200])
    assert_fails('Dice needs a reason')
    ceilings(['Dice', 'many', 'Why not'])
    assert_fails('needs a whole number')
    ceilings(['Cards', 1200, 'Moved'])
    assert_fails('there is no module Cards')
  end

  def test_refuses_two_rows_for_one_module
    write('Sources/Dice/Dice.swift', 1200)
    ceilings(['Dice', 1200, 'One'], ['Dice', 1250, 'Two'])
    assert_fails('Dice has two rows')
  end

  def test_counts_named_folders_and_extensions_as_one_module
    write('record/src/main/Record.kt', 600)
    write('record/src/debug/Debug.kt', 500)
    write('record/src/main/Notes.swift', 500)
    folders = 'record=record/src/main,record/src/debug'
    assert_fails('record has 1100 lines', '--ext', 'kt', '--module', folders)
    assert_match(/^record +600 of/, assert_passes('--ext', 'kt', '--module', 'record=record/src/main'))
  end

  def test_refuses_a_module_without_files_to_count
    write('Sources/Dice/Dice.kt', 1)
    assert_fails('Dice: no swift or h or m file in Sources/Dice')
    assert_fails('Cards: no kt file in Cards', '--ext', 'kt', '--module', 'Cards=Cards')
  end

  def test_refuses_arguments_it_does_not_know
    write('Sources/Dice/Dice.swift', 1)
    assert_fails('invalid argument: --module Cards', '--module', 'Cards')
    assert_fails('invalid argument: Sources', 'Sources')
    assert_fails('named twice', '--module', 'Dice=Sources', '--module', 'Dice=Sources')
  end
end
