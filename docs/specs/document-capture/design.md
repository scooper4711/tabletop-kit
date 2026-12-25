# Document Capture: design

A library target, `DocumentCapture`, depending only on Apple frameworks: Core Graphics and ImageIO for pages,
PDFKit for merging and showing, PhotosUI for the photo library, VisionKit on iOS for the scanner. It has no kit
dependencies. The scanner and the PDF maker were moved from Chronicle Keeper (`DocumentScanner.swift`,
`ChroniclePDF.swift`, the capture half of `ChronicleAttachment.swift`).

- **`CapturedDocument`.** The result (R1.1): `pdf: Data` and `pageCount`. Only the library makes one, so a
  document always has at least one page.
- **`DocumentPDF`.** `data(jpegPages:)` is Chronicle Keeper's `ChroniclePDF` (R1.4): each JPEG becomes a
  `CGImage` backed by its own data, which Quartz writes into the PDF without decoding it. `document(from:)` takes
  file URLs (R1.5, R1.7): a PDF's pages are copied with PDFKit, a picture goes through `UprightPicture` first.
  `appending(_:to:)` puts a document's pages after an existing PDF's (R1.6).
- **`UprightPicture`.** Any picture ImageIO reads, as a JPEG whose pixels are upright and whose longer side is at
  most 3300 pixels (R1.2, R1.3): `CGImageSourceCreateThumbnailAtIndex` with
  `kCGImageSourceCreateThumbnailWithTransform` applies the orientation and the cap in one step, and never scales
  up. The scanner's `UIImage` pages are drawn upright instead (Chronicle Keeper's `uprightJPEG`), at a scale that
  keeps them under the same cap, and go straight into `data(jpegPages:)`.
- **`DocumentCaptureSources`.** An option set: `camera`, `photos`, `pdfFiles`, `pictureFiles`; `files` is both
  file kinds and `all` everything (R2.1). `fileTypes` gives the content types for the file picker and drops.
- **`DocumentCaptureRequest`.** Which capture the user started: `camera`, `photos` or `files`. The app keeps an
  optional one in `@State`.
- **`DocumentCaptureItems`.** Buttons for the app's own `Menu`, one per source the app offers and the device has
  (R2.2), each setting the request. `DocumentCaptureTitles` holds their titles, with defaults (R2.4).
- **`.documentCapture(request:sources:onCapture:)`.** The modifier that presents what the request names: the
  scanner as a full-screen cover, `PhotosPicker` with no selection limit, or `fileImporter` with several files
  allowed (R2.3). Canceling clears the request and calls nothing (R2.6). Turning the chosen items into a document
  happens off the main thread.
- A capture is read into a `CaptureReading`, which counts what adds no page. With a count above zero the modifier's own
  alert asks first (`IncompleteCapture`, R2.7), so no app has to. Both the alert and the document wait until the picker
  has gone, and the document the user keeps waits until the alert has gone: an app may present its own alert next, and
  one presented over another that is still closing is dropped (#186).
- **`DocumentScanner`** (iOS only). `VNDocumentCameraViewController` wrapped for SwiftUI, as in Chronicle Keeper.
  `isAvailable` is false on the Simulator and devices without a camera.
- **`.documentDropTarget(sources:isTargeted:onDrop:)`.** `dropDestination(for: URL.self)`: refuses the drop when
  no URL has one of the sources' file types, else makes one document of the files it accepts (R2.5).
- **`DocumentPageView`.** `PDFView` wrapped for UIKit and AppKit, with `autoScales` and continuous pages (R3.1).
  It loads the data again only when it changes.

## Testing

`DocumentPDF` and `UprightPicture` are tested with pictures made in the test (sizes, EXIF orientations, too-large
pictures, bad data) and PDFs read back with PDFKit. The views are thin: they set state and call those functions,
and their availability rules (`DocumentCaptureItems`' list of sources) are a function tested on its own.
