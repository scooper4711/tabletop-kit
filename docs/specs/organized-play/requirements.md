# Organized Play: requirements

Chronicle Keeper and Turnkeeper both look up Paizo's Organized Play adventures
on Warhorn and keep the user's paizo.com sign-in. This library holds the one
copy of both, moved from Chronicle Keeper (tabletop-kit#144). Chronicle Keeper
switches to it in its own PR; Turnkeeper uses it for the scenario lookup and
for reporting sessions to Paizo.

## R1 Campaigns
- R1.1 The library knows the four Organized Play campaigns: Pathfinder Society
  first and second edition and Starfinder Society first and second edition,
  with the codes Warhorn and paizo.com give them (PFS1, PFS2, SFS1, SFS2).
- R1.2 Campaigns sort second-edition Pathfinder first, then second-edition
  Starfinder, then the first editions.

## R2 Looking up published adventures
- R2.1 A search takes the typed text and the campaigns to look in, and returns
  the adventures Paizo published in those campaigns whose name contains it,
  and whether the search read every match.
- R2.2 Warhorn names a scenario "PFS2 6-04: An Enkindled Carnival". A number
  ("6-04", "#6–0", "10-") is searched for under each campaign's code
  ("PFS2 6-04"), since the number alone is in thousands of names.
- R2.3 Text shorter than three characters that isn't a number, or a search in
  no campaign, asks Warhorn nothing.
- R2.4 A search reads at most 15 pages of 100 scenarios, and says it is
  incomplete when there are more. Warhorn allows 300 requests in five
  minutes, so the app debounces typing and cancels a search that is out of
  date.
- R2.5 Entries an event made for itself, other games' scenarios and stand-ins
  ("Scenario Pending", "Infinite Scenario") are left out.
- R2.6 An adventure has its campaign, its title spelled the way paizo.com spells
  it ("#6-04: An Enkindled Carnival", "Bounty #10: Hillcross Roundup"), its
  code (the part before the first colon, "#6-04" or "Bounty #10", empty when
  there is none), its levels, whether it is repeatable, and its cover.
- R2.7 One adventure is listed once, sorted by campaign (R1.2), then by title
  with numbers in order ("#6-04" before "#6-10").
- R2.8 A cover is kept only from Paizo's servers (paizo.com) and the places Paizo
  keeps its pictures (its two image buckets at Amazon, by exact name, and its
  folders on BigCommerce and on Amazon's shared S3 host, with no `.` or `..`
  segment), so the app never sends the user's address to a server its privacy
  policy doesn't name. Warhorn keeps no covers of its own: its cover addresses
  point wherever the picture already is.
- R2.9 A failure says what failed and why: Warhorn's HTTP status, its request to
  slow down (429), its own error message, or an answer the library can't read.
  An app can tell being offline apart from other failures.
- R2.10 Only the searched text is sent to Warhorn. Tests stand in for the
  network.

## R3 The paizo.com sign-in
- R3.1 The library keeps one paizo.com account (email and password) between
  launches, and can load, save and delete it.
- R3.2 The account is an internet password for paizo.com in the
  data-protection keychain, synchronized with iCloud Keychain, so it reaches
  the user's other devices. A build without that entitlement (ad hoc) keeps it
  in the login keychain instead.
- R3.3 Saving replaces the account kept before. Deleting an account that isn't
  there succeeds.
- R3.4 A Keychain failure says which operation failed and the Keychain's
  reason.
- R3.5 An in-memory store stands in for the Keychain in tests and demos. The CI
  runner has no login Keychain, so the one test of the real Keychain runs only
  in a desktop session.

## R4 The Society emblems
- R4.1 The library draws the Pathfinder Society and Starfinder Society
  emblems, one per game, for any campaign of that game, from the kit's own
  resources: an app copies nothing (tabletop-kit#154). Field Guide and
  Turnkeeper switch to them at their next kit bump.
- R4.2 An emblem is a template image, black on transparent, that takes the
  text's color, and stays sharp from a list row's size up to the largest
  accessibility size, on the iPad, the iPhone and the Mac.
- R4.3 An app that shows an emblem credits it in its About screen with the
  library's line: "The Pathfinder Society and Starfinder Society emblems are
  trademarks of Paizo Inc."

## R5 Calls to paizo.com's Organized Play pages
- R5.1 An app's calls go one at a time, in the order they were asked for, each
  half a second after the one before ended (Stephen's rule for these servers).
  A call that failed, or was canceled on its way, counts as one that ended.
- R5.2 A caller canceled before its call makes none, starts no pause and holds
  up nobody.
- R5.3 A step is tried again at most five times, after 1 to 5 seconds, and only
  for a failure the app says may pass. Each retry waits in line like a new
  call.
- R5.4 The line covers one app. Two apps side by side each have their own.
