# UI tests: requirements

Shared by the Tableside apps' iPad and iPhone UI-test runs, on a developer's Mac and on the CI Macs (tabletop-kit#86).

- R1 One kit script, `scripts/run-ipad-uitests.sh`, runs any app's UI tests; the app names its project, scheme and
  UI-test target, and may add its own `xcodebuild` arguments.
- R2 A run picks its simulator:
  - R2.1 By default, a device of `SIMULATOR_FAMILY` (iPad, the default, or iPhone) on the newest installed iOS.
    `DEVICE_KIND` is read as the same setting. Of the iPads on that iOS, the iPad (A16) if it is there; an iPad mini
    only where no other iPad is installed on any iOS. Of the iPhones on that iOS, the iPhone 18 Pro if it is there. A
    simulator somebody gave a name of its own, so one not named
    after its device type, only where nothing else of the family is installed: it may be signed in to an account.
    The run says so when it takes one.
  - R2.2 `IPAD_SIMULATOR` names the simulator, of either family.
  - R2.3 With none installed, the run stops, naming the simulator or family it looked for.
  - R2.4 The run prints the chosen simulator's name and iOS version.
- R3 A run never shares a simulator with another run or keeps what an earlier one saved:
  - R3.1 Where the CI slot hook is installed, the run borrows its slot's simulator, which the hook resets, and gives it
    back when the run ends, however it ends.
  - R3.2 Otherwise it runs on a fresh copy of the chosen simulator, erased first, then shut down and deleted.
  - R3.3 `CI_SIMULATOR` names the hook; a caller's value overrides the default.
  - R3.4 `SIMULATOR_COPY=1` runs on a copy of one's own (R3.2) even where the hook is installed, as a nightly job on a
    CI Mac does outside the CI slots.
- R4 `ONLY` names the tests to run, space-separated, within the app's UI-test target; by default all run.
- R5 The run keeps a result bundle (screen recordings, screenshots) at `RESULT_BUNDLE`, by default
  `ios/build/UITests.xcresult`, replacing the last one, and names it.
- R6 The run prints each test's result and each error's whole message; when it fails, it also prints xcodebuild's
  reasons, and exits with xcodebuild's status.
  - R6.1 When xcodebuild lists no failing tests, as after a failed build, the reasons are its errors, failed commands
    and canceled testing, each with the five lines before it and the two after, or else the log's last 30 lines:
    never nothing. The log's text is printed as it is, backslashes included.
  - R6.2 A skipped test is printed with its reason, and one line counts the passed, skipped and failed tests. A skip
    never fails the run: some tests are for the iPhone or the iPad only.
- R7 After every run that left a result bundle, passed or not, the run lists the steps that took a test
  `SLOW_STEP_SECONDS` or longer (20 by default), the slowest first: test, step, seconds.
  - R7.1 A step lasts until the next one starts, so only the innermost of nested steps is listed. At most 20 are; a line
    counts the rest. When none was slow, a line says so.
  - R7.2 The log is public: no attachments, no failure's text, no paths and nothing about the Mac. A step's title is cut
    to 100 characters. It can hold what a test types, so tests type made-up text only.
  - R7.3 The list never changes the run's status. A bundle or JSON it can't read is one line, and so is running out of
    its own 30 seconds, after the steps found until then.
