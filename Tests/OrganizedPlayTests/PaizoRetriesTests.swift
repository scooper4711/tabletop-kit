import Foundation
import OrganizedPlay
import Testing

/// Records each wait instead of sleeping, and each try.
private actor Tries {
    private(set) var count = 0
    private(set) var waits: [Duration] = []
    private(set) var heard: [Int] = []

    func tried() { count += 1 }
    func waited(_ wait: Duration) { waits.append(wait) }
    func heard(_ retry: Int) { heard.append(retry) }
}

private enum SiteError: Error { case outage, passwordRefused }

/// An app's classifier, as Chronicle Keeper's: connection failures and outages pass, a refused password never does.
private func isPassing(_ error: any Error) -> Bool {
    if case SiteError.outage = error { return true }
    return PaizoRetries.isPassingConnectionError(error)
}

struct PaizoRetriesTests {
    private let tries = Tries()

    private func policy(_ base: PaizoRetries = .standard) -> PaizoRetries {
        let tries = tries
        return PaizoRetries(retries: base.retries, step: base.step) { await tries.waited($0) }
    }

    private func failing(with error: any Error, using policy: PaizoRetries) async {
        let tries = tries
        let alwaysFails: () async throws -> Void = {
            await tries.tried()
            throw error
        }
        try? await policy.run(retrying: isPassing, onRetry: { retry, _, _ in await tries.heard(retry) }, alwaysFails)
    }

    @Test func aStumbleIsTriedFiveTimesMoreAfterOneToFiveSeconds() async {
        await failing(with: SiteError.outage, using: policy())
        #expect(await tries.count == 6)
        #expect(await tries.waits == [.seconds(1), .seconds(2), .seconds(3), .seconds(4), .seconds(5)])
        #expect(await tries.heard == [1, 2, 3, 4, 5])
    }

    @Test func aSecondTryThatWorksEndsIt() async throws {
        let tries = tries
        let firstTimesOut: () async throws -> String = {
            await tries.tried()
            if await tries.count == 1 { throw URLError(.timedOut) }
            return "page"
        }
        let answer = try await policy().run(retrying: isPassing, onRetry: { _, _, _ in }, firstTimesOut)
        #expect(answer == "page")
        #expect(await tries.count == 2)
    }

    @Test func aRefusedPasswordIsNeverTriedAgain() async {
        await failing(with: SiteError.passwordRefused, using: policy())
        #expect(await tries.count == 1)
        #expect(await tries.waits.isEmpty)
    }

    @Test func aStepThatMayHaveSavedRunsOnceEvenWhenTheConnectionDrops() async {
        await failing(with: URLError(.networkConnectionLost), using: policy(.none))
        #expect(await tries.count == 1)
    }

    @Test func aJustTypedPasswordIsSentOnce() async {
        await failing(with: URLError(.timedOut), using: policy().limited(to: 0))
        #expect(await tries.count == 1)
        #expect(PaizoRetries.standard.limited(to: 2).retries == 2)
        #expect(PaizoRetries.standard.limited(to: 9).retries == 5)
    }

    @Test func onlyConnectionFailuresPassOnTheirOwn() {
        #expect(PaizoRetries.isPassingConnectionError(URLError(.cannotConnectToHost)))
        #expect(!PaizoRetries.isPassingConnectionError(URLError(.notConnectedToInternet)))
        #expect(!PaizoRetries.isPassingConnectionError(URLError(.userAuthenticationRequired)))
        #expect(!PaizoRetries.isPassingConnectionError(SiteError.outage))
    }

    @Test func theMessagesSayOneSecondAndThreeSeconds() {
        #expect(PaizoRetries.message(retry: 1, of: 5, after: .seconds(1))
                == "paizo.com stumbled. Trying again in 1 second (1 of 5)…")
        #expect(PaizoRetries.message(retry: 3, of: 5, after: .seconds(3))
                == "paizo.com stumbled. Trying again in 3 seconds (3 of 5)…")
        #expect(PaizoRetries.message(retry: 2, of: 5) == "paizo.com stumbled. Trying again (2 of 5)…")
        #expect(PaizoRetries.slowMessage == "Waiting for paizo.com, which is slow to answer…")
    }
}
