# Reading text from pictures: requirements

Chronicle Keeper reads scanned chronicle sheets and Turnkeeper reads scanned event forms, both with the system's
text recognition. The kit does the reading; each app draws its own pages and decides what the text means (#242).

- R1 The lines of text in a picture are found on the device, handwriting included as far as the system can. Nothing
  is sent anywhere.
- R2 Each line has its text, the system's confidence in it, and its place in fractions of the picture from the top
  left.
- R3 Text comes back as it was recognized, without language correction, so a number or a code never becomes a word.
- R4 Any number of pictures can be read at once without stopping the app's other work.
- R5 Reading stops when its task is canceled, also in the middle of a picture, and says that it was canceled.
- R6 A test can ask whether text recognition works on the machine it runs on, so that it is skipped only where it
  can't work.
