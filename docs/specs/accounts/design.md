# Accounts: design

A library target, `TablesideAccounts` (not `Accounts`, which is an Apple framework), depending on Foundation,
Security and SwiftUI. `OrganizedPlay` depends on it and re-exports it (`@_exported import`), so the credentials
moved out of `OrganizedPlay/Credentials.swift` keep working where apps already use them (R5.1).

- **`AccountProvider`.** The app's side of one account, a `@MainActor` class protocol: `serviceName` ("Paizo Library"),
  `kind`, `state`, `suggestedEmail`, `footnote`, `signOutMessage`, `signIn(_:) async throws` and
  `signOut() async throws`. The app's model implements it, usually an `@Observable` class, so the views follow
  its `state`. `signIn` checks the password with the service and keeps it only when the service accepts it, and
  throws an error whose description is the service's reason (R3.4). Update Password… calls it while
  signed in (R3.5), so the check runs in a session of its own: one already signed in must not pass a wrong
  password, and a failed or canceled change leaves the working session as it was. The kit never sees the app's Keychain items
  (R4.1).
- **`AccountKind`.** `.emailAndPassword`, or `.key(name:link:)` for a service that signs in with a key
  (DriveThruRPG's "Application Key", with a link to where the user makes one). A key comes to `signIn` as the
  password of `Credentials` with an empty email.
- **`AccountState`.** `.signedOut`, or `.signedIn(email:)`; the email is nil for a key account (R2.1, R2.2).
- **`SignInFormModel`.** The form's state, an `@Observable` class tested on its own: the fields, `canSubmit`
  (complete and not working, R3.2), `isWorking`, `problem`, and `submit(_:) async -> Bool`. The email is trimmed.
  A cancellation shows no problem. Success clears the password field.
- **`AccountSignInForm`.** The form in a `NavigationStack`, titled "Sign In to Paizo Library", with Cancel and the submit
  button (default "Sign In") as toolbar actions. It takes the sign-in action as a closure, or a provider's
  `signIn`. It is for a sign-in that stands on its own, never for one step of a larger run (R3.6). It calls
  `onSignedIn` when the action
  succeeds, and never after Cancel or a swipe: closing the form cancels the attempt, and `submit` reports a
  cancelled attempt as no success even when the app's `signIn` finished. A provider checks for cancellation
  just before keeping the credentials, since the kit can't take them back.
- **`SignInFields`.** The form's fields alone (R3.6): a `Section` with the email and password (or key) fields
  bound to a `SignInFormModel`, a message line in its header (the app's `message`, else the model's `problem`), the
  key's link and a footnote. No Cancel, no task, no `NavigationStack` and no dismissal: the app's own sheet and
  buttons decide those, and read `model.credentials` and `model.isComplete` for its submit button.
- **`AccountSection`.** One account's `Section` (R2): the state row, the buttons, the sign-in sheet, the sign-out
  confirmation and the sign-out error. The state row's words come from `AccountSection.Status`, tested on its own.
  The sheet hangs on the state row, which is always there, never on the `Section`: in a `Form` a section's
  modifiers go to each of its rows, and three sheets on one binding closed the form a moment after it opened on
  iPad (found in Scrollkeeper, v1.41.0). The sheet passes no `onSignedIn`, so nothing else changes as the form
  closes itself; a sign-out problem is cleared as the form opens. The sign-out question
  (`SignOutQuestion`) hangs on the Sign Out… button, so on iPad its popover points at the button tapped.
- **`AccountsForm`.** A grouped `Form` of the providers' sections: the Mac's Accounts tab (R1.1) and the sheet's
  content (R1.2).
- **`AccountsSheet`.** `AccountsForm` in a `NavigationStack` titled "Accounts" with Done, for iPad and iPhone.
  It and the sign-in form reset the tint (`.tint(nil)`, the app's accent color): in the painted style, sheets
  opened from a toolbar menu inherit a light tint; reset it with `.tint(nil)`. It left Done and Update Password…
  white on white on an iPhone, and Flat was fine (chronicle-keeper#166, Alex). The tint isn't a painted face's
  accent: where it was seen, Chronicle Keeper's Account menu is a toolbar item set outside every face, and
  PaintedSkins sets a tint nowhere but inside a face (`SkinInked`). A painted page gives its bar a color and the
  dark color scheme (`toolbarColorScheme`) and no tint. The remaining suspect is the system's own handling of a
  toolbar in that scheme, which isn't proven on a device; the kit has no tint of its own to take back there, and
  the reset holds either way. Only the tint:
  TablesideAccounts doesn't depend on PaintedSkins, so it can't use `systemLook()` (which, until tabletop-kit#201,
  also forced the primary color on secondary text and a destructive button). The kit's `AboutSheet`, opened from
  the same menus, resets it too.
- **`AccountsSettingsTab`.** `AccountsForm` with the tab's label ("Accounts", `person.crop.circle`), for the Mac's
  `Settings` scene.
- **`KeptPassword`.** The fence around the kept password (R4.4 to R4.8), an actor, one for each account and shared in
  the whole app. The app gives it the `CredentialStore` and keeps no other reference; it shows the `email` and
  `isRefused`, and hands the credentials out only to the closure of `signIn(with:)`. The closure sends them and returns
  `.accepted` or `.refused(saying:)`; whatever it throws counts as sent without an answer. So an app loads the sign-in
  page before it calls `signIn(with:)`. An actor lets another call in while one awaits, so callers that come during a
  sign-in wait for its answer: accepted ends theirs too, refused throws, and no answer lets the next one try, within
  the limit. `keep(_:)` and `forget()` are the user signing in and out. An answer that arrives after one of those is
  about the account before and is dropped.
- **`SignInRefusals`.** What is remembered (R4.9), in a `SettingsStorage` under the app's key: nothing, the refused
  item's modification date, or `true` for "until the user signs in". A second refusal always becomes `true`, so an
  item that something rewrites again and again is sent once more and not more (R4.5). A store without dates goes
  straight to `true`, and Scrollkeeper's own yes or no reads as it is. The date can't tell a new password from the old
  one that iCloud Keychain brings late (Mary, #262): the old one then uses up the one try, and the new one waits for
  the user's sign-in on that device.
- **`CredentialStore.loadKept()`.** The credentials with `kSecAttrModificationDate`, from one read. The default has no
  date, so an app's own store needs no change.
- **`TablesideAccountsTestSupport`.** For the apps' tests: `signInsPerLaunch` counts what each launch sends, which a
  test with one session can't see; `CountingService` refuses, accepts or loses its answer; `DatedCredentialStore` is a
  store whose item another device can change.

## Testing

`OrganizedPlayTests` builds `Credentials` with only `import OrganizedPlay`, pinning the re-export (R5.1).
`SignInFormModel` and `AccountSection.Status` are tested with a stand-in provider; the views are laid out in a test
host on the Mac, as `DocumentCapture`'s are. The credential stores keep their tests (moved from `OrganizedPlay`'s).
