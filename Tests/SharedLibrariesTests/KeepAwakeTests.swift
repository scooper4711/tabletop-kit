import Foundation
import Testing
@testable import SharedLibraries

@Suite("Keeping the app running while the database is used")
struct KeepAwakeTests {
    /// Counts the activities it starts; the semaphores are signaled when each ends.
    final class Starts: @unchecked Sendable {
        var released: [DispatchSemaphore] = []
    }

    @Test("One activity covers nested and repeated work, and ends with the last")
    func nesting() {
        let starts = Starts()
        let awake = KeepAwake(begin: { release, _ in starts.released.append(release) }, linger: .milliseconds(50))
        awake.during { awake.during { #expect(awake.users == 2) } }
        awake.during {}
        #expect(starts.released.count == 1 && awake.users == 0 && awake.isHeld)
        #expect(starts.released[0].wait(timeout: .now() + 2) == .success)
        #expect(!awake.isHeld)
        awake.during {}
        #expect(starts.released.count == 2)
    }

    @Test("A failing body still lets the app sleep")
    func failure() {
        let awake = KeepAwake(begin: { _, _ in }, linger: .milliseconds(0))
        #expect(throws: SharedLibraryError.self) {
            try awake.during { throw SharedLibraryError(operation: "Testing", detail: "on purpose") }
        }
        #expect(awake.users == 0)
    }

    @Test("A database statement and a transaction run kept awake")
    func database() throws {
        let path = FileManager.default.temporaryDirectory.appendingPathComponent("awake-\(UUID()).sqlite").path
        defer { try? FileManager.default.removeItem(atPath: path) }
        let database = try SQLiteDatabase(path: path)
        try database.transaction {
            #expect(KeepAwake.shared.users >= 1)
            try database.run("CREATE TABLE t (x INTEGER)")
        }
        #expect(try database.rows("SELECT * FROM t").isEmpty)
    }

    @Test("Closing a database keeps the app running while it checkpoints")
    func closing() throws {
        let starts = Starts()
        let awake = KeepAwake(begin: { release, _ in starts.released.append(release) }, linger: .milliseconds(10))
        let path = FileManager.default.temporaryDirectory.appendingPathComponent("close-\(UUID()).sqlite").path
        defer { try? FileManager.default.removeItem(atPath: path) }
        var database: SQLiteDatabase? = try SQLiteDatabase(path: path, awake: awake)
        try database?.run("CREATE TABLE t (x INTEGER)")
        #expect(starts.released.last?.wait(timeout: .now() + 2) == .success)
        let before = starts.released.count
        database = nil
        #expect(starts.released.count == before + 1)
    }

    @Test("After the system ends an activity, the next use asks for a new one at once")
    func expiry() {
        let starts = Starts()
        var expire: (@Sendable () -> Void)?
        let awake = KeepAwake(begin: { release, expired in
            starts.released.append(release)
            expire = expired
        }, linger: .seconds(60))
        awake.during {}
        expire?()
        #expect(starts.released[0].wait(timeout: .now() + 2) == .success)
        awake.during {}
        #expect(starts.released.count == 2)
    }

    @Test("The real activity starts and ends")
    func real() {
        let awake = KeepAwake()
        awake.during { #expect(awake.users == 1) }
        #expect(awake.users == 0)
    }
}
