# frozen_string_literal: true

# What release-train.rb asks of GitHub, through the gh command: workflow runs, releases and pull requests.
# Specified in docs/specs/release-train.

require_relative 'train_repository'

# The app's repository on GitHub. gh finds it from the checkout's origin.
class TrainGitHub
  POLL_SECONDS = 5
  POLLS = 24
  # All of the account's gh commands share GitHub's hourly limit, and gh run watch asks every 3 seconds by itself.
  WATCH_SECONDS = 60
  # Questions about a run before giving up: over an hour of them, since GitHub's limit starts anew within one.
  QUESTIONS = 80

  def initialize(shell, sleeper: ->(seconds) { sleep seconds }, log: ->(line) { warn line })
    @shell = shell
    @sleeper = sleeper
    @log = log
  end

  def url
    @shell.run('gh', 'repo', 'view', '--json', 'url', '--jq', '.url')
  end

  # Starts the workflow on the branch and gives the run's number.
  def dispatch(workflow, branch, inputs)
    before = newest_run(workflow)
    fields = inputs.flat_map { |name, value| ['-f', "#{name}=#{value}"] }
    output = @shell.run('gh', 'workflow', 'run', workflow, '--ref', branch, *fields)
    output[%r{/actions/runs/(\d+)}, 1] || wait_for_run(workflow, before)
  end

  # Follows the run on the terminal, and stops the train if the run fails.
  def watch(run)
    while (conclusion = follow(run)).empty?
      @sleeper.call(WATCH_SECONDS)
    end
    return if conclusion == 'success'

    raise TrainError, "run #{run} ended as #{conclusion}; gh run view #{run} --log-failed says why"
  end

  def run_commit(run)
    ask(run, 'headSha')
  end

  def release?(tag)
    @shell.ok?('gh', 'release', 'view', tag)
  end

  # A release with notes and nothing to download: the store has the app.
  def create_release(tag, notes)
    @shell.run('gh', 'release', 'create', tag, '--verify-tag', '--latest', '--title', tag, '--notes', notes)
  end

  # The open pull requests from the branch, as their addresses.
  def pull_requests(branch)
    @shell.run('gh', 'pr', 'list', '--head', branch, '--state', 'open', '--json', 'url', '--jq', '.[].url').split
  end

  def create_pull_request(branch:, title:, body:)
    @shell.run('gh', 'pr', 'create', '--base', 'main', '--head', branch, '--title', title, '--body', body)
  end

  private

  def newest_run(workflow)
    @shell.run('gh', 'run', 'list', '--workflow', workflow, '--event', 'workflow_dispatch', '--limit', '1',
               '--json', 'databaseId', '--jq', '.[0].databaseId // 0').to_i
  end

  # How the run ended, or nothing while it is still going. gh run watch also fails when GitHub refuses to answer, or
  # doesn't show a new run yet, so only the run itself says whether it failed.
  def follow(run)
    @shell.watch('gh', 'run', 'watch', run, '--interval', WATCH_SECONDS.to_s, '--exit-status')
    'success'
  rescue TrainError
    ask(run, 'conclusion')
  end

  # What GitHub says about the run, asked again while it gives no answer.
  def ask(run, field)
    QUESTIONS.times do |count|
      return @shell.run('gh', 'run', 'view', run, '--json', field, '--jq', ".#{field}")
    rescue TrainError => e
      pause = [POLL_SECONDS * 2**count, WATCH_SECONDS].min
      @log.call("no answer about run #{run}, asking again in #{pause} s: #{e.message}")
      @sleeper.call(pause)
    end
    raise TrainError, "GitHub isn't answering about run #{run}. It may still be running, or have worked: don't start " \
                      'it again before looking at it on the website'
  end

  # Older versions of gh don't say which run they started, so this waits for one newer than the last.
  def wait_for_run(workflow, before)
    POLLS.times do
      newest = newest_run(workflow)
      return newest.to_s if newest > before

      @sleeper.call(POLL_SECONDS)
    end
    raise TrainError, "#{workflow} was started, but its run didn't show up"
  end
end
