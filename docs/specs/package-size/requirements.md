# Package size: requirements

A person should be able to read a whole module in about half a day. So a module has a size limit, enforced on every pull request, in the kit and in each app.

- R1 A module holds at most 5,000 lines of code. Comments and blank lines don't count.
- R2 A module that was over the limit when the check arrived gets a ceiling at its size, in a file in its repository, with the reason. It can't grow past the ceiling.
- R3 A ceiling is raised only by changing that file, with the reason, so that a review sees it.
- R4 A ceiling comes down as its module shrinks, and its row goes away once the module is within the limit.
- R5 A mistake in the file or the command (an unknown module, a row without a reason, a folder with nothing to count) fails the check. It never passes for want of something to measure.
- R6 One script serves every repository, Swift and Kotlin, and needs nothing beyond the Ruby that macOS brings.
- R7 The kit's CI fails when a module imports one it reaches neither directly nor through a module `Package.swift` lists for it.
