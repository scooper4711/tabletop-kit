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
        let awake = KeepAwake(begin: { starts.released.append($0) }, linger: .milliseconds(50))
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
        let awake = KeepAwake(begin: { _ in }, linger: .milliseconds(0))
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
        let path = FileManager.default.temporaryDirectory.appendingPathComponent("close-\(UUID()).sqlite").path
        defer { try? FileManager.default.removeItem(atPath: path) }
        var database: SQLiteDatabase? = try SQLiteDatabase(path: path)
        try database?.run("CREATE TABLE t (x INTEGER)")
        database = nil
        #expect(KeepAwake.shared.isHeld)
        let reopened = try SQLiteDatabase(path: path)
        #expect(try reopened.rows("SELECT * FROM t").isEmpty)
    }

    @Test("The real activity starts and ends")
    func real() {
        let awake = KeepAwake()
        awake.during { #expect(awake.users == 1) }
        #expect(awake.users == 0)
    }
}
