# Reading text from pictures: design

`PictureText` depends only on Core Graphics, Foundation and Vision. `TextReader.lines(in:)` takes a `CGImage` and
gives `TextLine`s, in the order Vision reports them. `PictureTextTestSupport` holds the probe, `canReadPictures()`.

## Never on a shared thread
Vision's older call, `VNImageRequestHandler.perform` with a `VNRecognizeTextRequest`, blocks its thread and waits for
work that itself needs one of the threads all Swift concurrency shares. Called on as many of those threads at once as
there are, it never returns: on a Mac with 11 cores, 10 reads at once took 0.6 seconds and 11 never ended (macOS 27).

`TextReader` uses the async `RecognizeTextRequest` (macOS 15, iOS 18), which holds no thread while it reads, and needs
no queue of the kit's own.

- **It reads as the older request does** with `minimumTextHeightFraction` set to 0, that one's default. Left at its own
  default, 1/32 of the picture's height, it read 5 of 18 lines on drawn pages differently.
- **If it still reads real pages differently** from the older request, the fallback is the older request on a serial
  dispatch queue, resumed through a continuation. It keeps the older engine, also works with one shared thread, and
  leaves `TextReader`'s interface as it is.
- `ArtExtraction` keeps the older call to read the names on decks sold as pictures. That call sits under a synchronous
  import, and an app imports one deck at a time. A report of a hang, or imports that run side by side, would change
  that.
- Reading QR codes with the older API doesn't hang (measured the same way).

## Tests
- More reads at once than the machine has cores must all finish. A hang would block every thread a test's own time
  limit needs, and a timer on a global dispatch queue gets none either, so a thread of its own ends the process.
- To find other calls that hold a shared thread, run the tests with one:
  `LIBDISPATCH_COOPERATIVE_POOL_STRICT=1 swift test`. The suites that read picture decks (`ImageDeckTests`,
  `ImageDeckKeyTests`, `LookalikeRereadTests`, `UnreadableDeckTests`) hang there and have to be skipped.
- The probe asks Vision itself, not `TextReader`, so a broken reader fails its tests instead of skipping them.
