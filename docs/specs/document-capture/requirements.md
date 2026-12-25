# Document Capture: requirements

Chronicle Keeper keeps paper chronicle sheets and boons with its sessions, and Turnkeeper keeps the paper Event
Reporting Form with a session (turnkeeper#245). This library holds the one copy of how a paper document gets into
an app, moved from Chronicle Keeper (tabletop-kit#180). Chronicle Keeper switches to it in its own PR.

## R1 The captured document
- R1.1 Whatever the source, the result is one PDF with one or more pages, and its page count.
- R1.2 A picture becomes a page the right way up, whatever orientation its EXIF data gives it.
- R1.3 A picture's longer side is at most 3300 pixels (300 dpi on letter paper): smaller pictures keep every
  pixel, and larger ones are scaled down.
- R1.4 A page from a picture is letter height: its longer side is 792 points (11 inches), and it keeps the
  picture's shape. The scanner's JPEGs go into the PDF without being encoded again.
- R1.5 Several files become one document, their pages in the order the files were given. A PDF keeps its own
  pages.
- R1.6 Pages can be added to a document the app already keeps, after its own pages (a GM scans the back of a form
  later).
- R1.7 A file that is neither a PDF nor a picture, or that can't be read, adds nothing; a capture with no page
  that could be read gives no document.

## R2 Capturing
- R2.1 The app chooses the sources it offers: the camera scanner, the photo library, PDF files and picture files.
- R2.2 The camera scanner (iPhone and iPad) finds the paper's edges, straightens it, and lets the user check,
  crop or rescan each page before handing them over. It is offered only where the device can scan, and never on
  the Mac.
- R2.3 The photo library and the file picker let the user choose several items at once.
- R2.4 The menu items that start a capture can be given the app's own titles.
- R2.5 PDFs and pictures can be dropped on a view: from Finder on the Mac, from Files beside the app on an iPad.
  A drop of nothing the app accepts is refused.
- R2.6 Canceling a capture gives no document and changes nothing.
- R2.7 When some of the chosen photos or files can't be read, the user is asked, once the picker has gone, whether to
  keep the pages that could be; when none can, the user is told. The app gets a document only when it is complete or
  the user keeps it (#185). A drop can't ask: it gives what could be read.

## R3 Showing a document
- R3.1 A document is shown in a view that fits the page to its width and can be zoomed by pinching or scrolling,
  on iPad and Mac.
