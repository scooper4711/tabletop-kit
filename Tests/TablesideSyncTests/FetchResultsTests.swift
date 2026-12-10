import Foundation
import Testing
@testable import TablesideSync

@Suite("Refetching a zone: a page's results")
struct FetchResultsTests {
    private struct Failed: Error {}

    @Test("The records that came are kept, and a failed one is reported so the refetch isn't finished")
    func splitsFailures() {
        let results: [Result<Int, any Error>] = [.success(1), .failure(Failed()), .success(3), .failure(Failed())]
        let split = FetchResults.split(results)
        #expect(split.values == [1, 3])
        #expect(split.failure is Failed)
    }

    @Test("A page with every record has no failure")
    func cleanPage() {
        let split = FetchResults.split([Result<Int, any Error>.success(1), .success(2)])
        #expect(split.values == [1, 2] && split.failure == nil)
    }

    @Test("The error names the zone, so a log line says which refetch stopped")
    func errorNamesZone() {
        let error = ZoneRefetchError.recordFailed(zone: "Turnkeeper", underlying: Failed())
        #expect(error.description.contains("Turnkeeper"))
    }
}
