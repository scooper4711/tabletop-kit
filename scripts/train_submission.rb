# frozen_string_literal: true

# What `release-train.rb submit` does with a tagged build. Specified in docs/specs/release-train (R5).

require 'net/http'
require 'openssl'
require_relative 'train_repository'
require_relative 'train_store'

# Has Apple take both platforms' versions into submissions that aren't sent yet, cuts the release branch only then,
# and sends them last. Whatever stops it, the message says what is left behind, and a second run goes on from there.
class TrainSubmission
  FAILURES = [AppStoreConnectError, TrainError, SystemCallError, SocketError, IOError, Timeout::Error,
              OpenSSL::SSL::SSLError].freeze
  SEND_BY_HAND = 'in App Store Connect: the app > App Review > the draft submission > Submit for Review'
  APP_PRIVACY = "App Privacy can only be seen and set on the website, not through Apple's API: App Store Connect > " \
                'the app > App Privacy. It counts once it is published.'

  def initialize(repository:, store:, log:)
    @repository = repository
    @store = store
    @log = log
  end

  def submit(version, build, commit)
    @branch = "release/#{version}"
    @again = "run submit #{build} again"
    in_review = @repository.release_branches
    refuse_another_review(in_review, commit)
    @frozen = in_review.any?
    submissions = add_to_review(@store.submission_plans(version, build))
    cut_branch(commit) unless @frozen
    send_to_review(submissions)
    @log.call("#{version} build #{build} is with App Review on both platforms; #{@branch} is frozen")
  end

  private

  # One version is with App Review at a time, and a resubmitted build comes from its branch.
  def refuse_another_review(in_review, commit)
    return if in_review.empty?
    raise TrainError, "#{in_review.first} is still in review" unless in_review == [@branch]
    return if @repository.ancestor?(commit, "origin/#{@branch}")

    raise TrainError, "that build isn't on #{@branch}, which is in review"
  end

  # Apple looks at a version when it is added, so its refusal comes while nothing is frozen or sent. Gives the
  # submissions' ids by platform.
  def add_to_review(plans)
    submissions = {}
    stopping(-> { refused_note(submissions.keys) }) do
      plans.each { |plan| @store.attach(plan) }
      plans.each { |plan| submissions[plan.fetch(:platform)] = @store.add_to_review(plan) }
      plans.each { |plan| @store.wait_until_ready(plan) }
    end
    submissions
  end

  def cut_branch(commit)
    note = -> { "Nothing was sent to App Review. Both versions wait at Apple, unsent. To go on, #{@again}." }
    stopping(note) { @repository.create_branch(@branch, commit) }
  end

  def send_to_review(submissions)
    sent = []
    stopping(-> { unsent_note(sent, submissions.keys - sent) }) do
      submissions.each do |platform, submission_id|
        @store.send_to_review(submission_id)
        sent << platform
      end
    end
  end

  def stopping(note)
    yield
  rescue *FAILURES => e
    privacy = e.message.include?('APP_DATA_USAGES') ? [APP_PRIVACY] : []
    raise TrainError, [e.message, *privacy, note.call].join("\n")
  end

  def refused_note(added)
    branch = @frozen ? "#{@branch} was there before and stays" : 'No release branch was cut, so main can still upload'
    waiting = added.empty? ? 'No version was added to a submission' : "#{added.join(' and ')} waits at Apple, unsent"
    "Nothing was sent to App Review. #{branch}. #{waiting}. Once the cause is fixed, #{@again}."
  end

  def unsent_note(sent, unsent)
    if sent.empty?
      return "#{@branch} is frozen, and no platform is known to be with App Review. Once the cause is fixed, " \
             "#{@again}. If it then says that a platform is in review, send the other #{SEND_BY_HAND}."
    end

    "#{sent.join(' and ')} is with App Review, but #{unsent.join(' and ')} isn't, as far as we know, and #{@branch} " \
      "is frozen. Don't run submit again: look, and send #{unsent.join(' and ')} #{SEND_BY_HAND}."
  end
end
