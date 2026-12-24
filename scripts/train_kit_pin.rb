# frozen_string_literal: true

# Refuses to start an app's workflow that pins older tabletop-kit scripts than the kit its code is built with
# (docs/specs/release-train, R2.5). A bump moves Package.resolved, and can forget the commit in the workflows.

require 'json'
require_relative 'train_repository'

# The kit commits one app names: in Package.resolved for its code, and in a workflow for its scripts.
class TrainKitPin
  # Set to 1 to go on with an older pin, for an urgent build.
  OVERRIDE = 'TRAIN_OLD_KIT_PIN'
  KIT = 'tabletop-kit'
  # The checkout step's `repository:` line, and the `ref:` among the lines right after it.
  PIN = %r{^\s*repository:\s*scooper4711/#{KIT}\s*\n(?:.*\n){0,3}?\s*ref:\s*(\h{40})\b}

  # kit: a shell in a tabletop-kit checkout that has both commits, as the one these scripts are in.
  def initialize(repository, kit: Shell.new(__dir__), allow_older: false, log: ->(line) { puts line })
    @repository = repository
    @kit = kit
    @allow_older = allow_older
    @log = log
  end

  # Stops unless the workflow's pin at `commit` holds everything the app's own kit does. A newer pin is fine: an app
  # may take a fix of the scripts before it takes the code.
  def check(commit, workflow)
    built = resolved_revision(commit)
    pinned = @repository.file(commit, ".github/workflows/#{workflow}")[PIN, 1]
    raise TrainError, "#{workflow} pins no commit of #{KIT}" unless pinned
    return if pinned == built || @kit.ok?('git', 'merge-base', '--is-ancestor', built, pinned)

    refuse("#{workflow} runs the scripts of #{name(pinned)}, but the app is built with #{name(built)}", built)
  end

  private

  def refuse(problem, built)
    raise TrainError, "#{problem}. Set its ref to #{built}, or #{OVERRIDE}=1 to go on as it is" unless @allow_older

    @log.call("#{problem}. Going on, as #{OVERRIDE} says")
  end

  def resolved_revision(commit)
    pins = JSON.parse(@repository.file(commit, 'Package.resolved')).fetch('pins')
    pin = pins.find { |candidate| candidate['identity'] == KIT }
    pin&.dig('state', 'revision') || raise(TrainError, "Package.resolved names no revision of #{KIT}")
  end

  # The kit version a commit is, for people: its tag, or the start of its hash.
  def name(commit)
    @kit.run('git', 'describe', '--tags', '--exact-match', '--match', 'v*', commit)
  rescue TrainError
    "#{KIT} #{commit[0, 7]}"
  end
end
