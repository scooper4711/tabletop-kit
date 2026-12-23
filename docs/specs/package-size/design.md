# Package size: design

`scripts/code-lines.rb` counts, compares and reports; its header documents the options. `scripts/test-code-lines.rb` checks it on made-up modules. The kit's CI runs both.

## Counting

`CodeLineCounter` reads a file's text once with `StringScanner`. A line counts when it holds anything besides white space and comments. Comments nest. Comment marks inside strings are text, in plain, raw (`#"…"#`) and multi-line strings, and every line of a multi-line string counts, blank or not. A comment or multi-line string that never ends stops the check, since it means the file was misread.

It isn't a parser: a string inside another's interpolation reads as the outer one ending and reopening. The count is wrong only when that inner string holds a comment mark.

A module is each folder in `Sources/`, test support included, or the folders `--module` names (a Gradle module has several). Objective-C counts with Swift by default.

## Ceilings

`code-lines.tsv` at the repository's root has a row for each module over the limit: name, ceiling and reason, separated by tabs. A repository with none needs no file; the kit has none.

A ceiling may be up to 100 lines above its module's size. Beyond that the check fails and prints the row to put there. The band spares a pull request that deletes a few lines from touching the file.

## Imports

SwiftPM only warns when a target imports a package target it doesn't list. The kit's CI passes `--explicit-target-dependency-import-check error` to `swift test`, which makes it an error. A target can still use what its listed dependencies depend on.
