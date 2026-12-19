import Foundation

/// How a step on paizo.com's Organized Play pages is tried again when the site stumbles (#189): the suite's rule is
/// at most 5 retries, after 1, 2, 3, 4 and 5 seconds. A step is a request and the reading of its answer.
///
/// There is no default policy and no default classifier, so no caller retries without saying which failures pass.
/// Never retry a refused password (trying again could lock the account), a sign-in paizo.com now handles in a way
/// the app can't follow, or a step that may have saved something on paizo.com, since it might then be done twice:
/// such a step runs with `.none`, and the POST of a password the user just typed with `limited(to: 0)`.
public struct PaizoRetries: Sendable {
    /// At most this many tries after the first.
    public let retries: Int
    /// The wait before the first retry; each one after waits a step longer.
    public let step: Duration
    private let sleep: @Sendable (Duration) async -> Void

    /// The suite's rule for paizo.com: at most 5 retries, after 1, 2, 3, 4 and 5 seconds.
    public static let standard = PaizoRetries(retries: 5, step: .seconds(1))
    /// No retries: for a step that may have saved, and for tests that want a failure at once.
    public static let none = PaizoRetries(retries: 0, step: .zero)

    /// `sleep` waits out the backoff; tests pass one that only records it.
    public init(retries: Int, step: Duration,
                sleep: @escaping @Sendable (Duration) async -> Void = { try? await Task.sleep(for: $0) }) {
        self.retries = retries
        self.step = step
        self.sleep = sleep
    }

    /// The same policy with at most `retries` retries, as for the POST of a password the user just typed.
    public func limited(to retries: Int) -> PaizoRetries {
        PaizoRetries(retries: min(self.retries, retries), step: step, sleep: sleep)
    }

    /// The wait before retry number `retry` (from 1).
    public func wait(before retry: Int) -> Duration {
        step * retry
    }

    /// Runs `body`, and runs it again after a wait for each failure `isPassing` accepts, at most `retries` more
    /// times. `onRetry` hears of each retry before its wait, with its number, the wait and the failure. A task
    /// canceled during a wait stops there.
    public func run<Value>(
        isolation: isolated (any Actor)? = #isolation,
        retrying isPassing: (any Error) -> Bool,
        onRetry: (_ retry: Int, _ wait: Duration, _ failure: any Error) async -> Void,
        _ body: () async throws -> Value
    ) async throws -> Value {
        var retry = 0
        while true {
            do {
                return try await body()
            } catch where retry < retries && isPassing(error) {
                retry += 1
                await onRetry(retry, wait(before: retry), error)
                await sleep(wait(before: retry))
                try Task.checkCancellation()
            }
        }
    }
}

extension PaizoRetries {
    /// True for a dropped, refused or slow connection, which a later try may not meet. For a step that only reads:
    /// on a step that may have saved, the same failure may come after paizo.com saved, so that step runs with
    /// `.none`, and the POST of a password the user just typed with `limited(to: 0)`. Each app adds its own failures
    /// that pass, such as an HTTP 5xx or an outage page.
    public static func isPassingConnectionError(_ error: any Error) -> Bool {
        guard let error = error as? URLError else { return false }
        return [.timedOut, .networkConnectionLost, .cannotConnectToHost, .badServerResponse].contains(error.code)
    }

    /// What a status line says while paizo.com is slow to answer.
    public static let slowMessage = "Waiting for paizo.com, which is slow to answer…"

    /// What a status line says while retry `number` of `retries` waits `wait`: "paizo.com stumbled. Trying again in
    /// 3 seconds (3 of 5)…".
    public static func message(retry number: Int, of retries: Int, after wait: Duration) -> String {
        let seconds = wait.components.seconds
        let after = seconds == 1 ? "1 second" : "\(seconds) seconds"
        return "paizo.com stumbled. Trying again in \(after) (\(number) of \(retries))…"
    }

    /// What a status line says once the wait is over and retry `number` is under way.
    public static func message(retry number: Int, of retries: Int) -> String {
        "paizo.com stumbled. Trying again (\(number) of \(retries))…"
    }
}
