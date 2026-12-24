#!/usr/bin/env ruby
# frozen_string_literal: true

# Compares the kit commit a workflow pins with the one in Package.resolved, in scratch repositories for the app and
# the kit (docs/specs/release-train, R2.5).

require 'minitest/autorun'
require_relative 'train_kit_pin'
require_relative 'train_test_support'

class TrainKitPinTest < Minitest::Test
  def setup
    @app = ScratchApp.new
    @kit = ScratchApp.new
    @old, @new = %w[1.54.0 1.61.0].map do |version|
      commit = @kit.write('file' => version)
      @kit.git('tag', "v#{version}")
      commit
    end
    @lines = []
  end

  def teardown
    [@app, @kit].each(&:remove)
  end

  # Checks an app built with one kit commit whose workflow pins another.
  def check(built:, pinned:, allow_older: false)
    commit = @app.write('Package.resolved' => resolved(built), '.github/workflows/appstore.yml' => workflow(pinned))
    TrainKitPin.new(TrainRepository.new(@app.shell), kit: @kit.shell, allow_older: allow_older,
                                                     log: ->(line) { @lines << line }).check(commit, 'appstore.yml')
  end

  def resolved(revision, identity = 'tabletop-kit')
    JSON.generate(pins: [{ identity: 'other', state: { revision: 'f' * 40 } },
                         { identity: identity, state: { revision: revision } }], version: 3)
  end

  def workflow(pinned)
    <<~YAML
      steps:
        - uses: actions/checkout@#{'a' * 40} # v7.0.1
        - uses: actions/checkout@#{'a' * 40} # v7.0.1
          with:
            repository: scooper4711/tabletop-kit
            ref: #{pinned} # a comment that may be wrong
            path: .store-tools
    YAML
  end

  def refusal(&)
    assert_raises(TrainError, &).message
  end

  def test_the_same_commit_and_a_newer_pin_pass
    check(built: @new, pinned: @new)
    check(built: @old, pinned: @new)
    assert_empty @lines
  end

  def test_an_older_pin_is_refused_with_both_versions_and_the_commit_to_pin
    message = refusal { check(built: @new, pinned: @old) }
    assert_match(/appstore\.yml runs the scripts of v1\.54\.0, but the app is built with v1\.61\.0/, message)
    assert_includes message, @new
    assert_includes message, 'TRAIN_OLD_KIT_PIN=1'
  end

  def test_an_older_pin_can_go_on_when_told_and_says_so
    check(built: @new, pinned: @old, allow_older: true)
    assert_match(/v1\.54\.0.*Going on, as TRAIN_OLD_KIT_PIN says/, @lines.join)
  end

  def test_a_pin_beside_the_kits_line_of_versions_is_refused
    @kit.git('checkout', '--quiet', '-b', 'side', @old)
    side = @kit.write('other' => 'change')
    assert_match(/scripts of tabletop-kit #{side[0, 7]}/, refusal { check(built: @new, pinned: side) })
  end

  def test_an_app_without_a_pin_or_without_the_kit_is_refused
    commit = @app.write('Package.resolved' => resolved(@new), '.github/workflows/appstore.yml' => "steps: []\n")
    pin = TrainKitPin.new(TrainRepository.new(@app.shell), kit: @kit.shell)
    assert_match(/pins no commit/, refusal { pin.check(commit, 'appstore.yml') })
    commit = @app.write('Package.resolved' => resolved(@new, 'something-else'))
    assert_match(/names no revision/, refusal { pin.check(commit, 'appstore.yml') })
  end
end
