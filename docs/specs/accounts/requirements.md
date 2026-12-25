# Accounts: requirements

Chronicle Keeper (paizo.com), Scrollkeeper (Paizo's store, DriveThruRPG) and Turnkeeper (paizo.com, for
reporting) each sign in to a service, and each did it its own way (tabletop-kit#190). Stephen wants one experience
across the suite. This library holds the shared account settings, the sign-in form and the credentials they work
with. Each app keeps its own way of checking a password with its service, and its own Keychain items.

## R1 Where accounts live
- R1.1 On the Mac, accounts are in the app's Settings window (⌘,), in an Accounts tab.
- R1.2 On iPad and iPhone, accounts are in a sheet the app opens from an "Accounts…" item in its menu.
- R1.3 Both show the same form: one section per account, named for its service ("DriveThruRPG Account").
- R1.4 Services that share a brand but not a password get names that tell them apart. Paizo's store
  (store.paizo.com, Scrollkeeper) and paizo.com's Organized Play pages (Chronicle Keeper, Turnkeeper) are separate
  sign-ins with separate passwords, though both say "paizo.com". They are the "Paizo Library Account" and the
  "Paizo Organized Play Account" (Stephen's names), never just "Paizo Account". Their Keychain items stay apart
  (`store.paizo.com`, `paizo.com`).

## R2 What an account shows
- R2.1 Signed out: "Not signed in", and Sign In….
- R2.2 Signed in: "Signed in as" and the email address, or, for an account with a key, "Signed in with an
  application key" (the key's own name). Then Update Password… (Update Key…) and Sign Out…. "Update", not
  "Change": it takes in a password already changed elsewhere, such as on the service's website, and doesn't change
  it there (Stephen, 2026-12-15).
- R2.3 The app can add one line under the section, such as where the password is kept or what the account is for.
- R2.4 Sign Out… asks first ("Sign out of your Paizo Library account?"), with the app's own message about what signing
  out removes.
- R2.5 When signing out fails, the section says why and the account stays as it is.

## R3 Signing in
- R3.1 One form for every account: an email address and a password, or one key field for a service that signs in
  with a key. The email is filled in with the one the app knows, if any.
- R3.2 Sign In is the default button and stays disabled until every field has something in it (spaces around
  the email don't count). Cancel closes the form; what the app does after a sign-in (such as sending a report)
  never follows a canceled one. A password the service accepted just before Cancel may already be kept.
- R3.3 While the app checks the password with the service, the fields and Sign In are disabled and progress is
  shown. Cancel stays available.
- R3.4 The app checks the password with the service before keeping it. A rejected password keeps the form open
  with the service's reason, so the user can try again; an accepted one closes it and clears the password field.
- R3.5 Changing the password is signing in again over the kept account, with the same form.
- R3.6 Where signing in is one step of something larger that must not be left half done, such as Turnkeeper's
  report to Paizo, the app doesn't use the form: Cancel stays available there while the service is asked, and the
  form closes itself. Stephen: "We can't let half-filled in event reports clutter up the Paizo reporting." Such an
  app shows the form's fields alone (the same email, password and message line), inside its own sheet, and keeps
  control of when the user can cancel and when the sheet closes.
- R3.7 The words are "Sign In" and "Sign Out", never "Log In" or "Log Out".

## R4 Shared behavior
- R4.1 Passwords live in the Keychain only (`KeychainCredentialStore`), never in settings or files.
- R4.2 An app never asks for a sign-in at launch. It asks when a call needs one, which matters at a convention
  with poor Wi-Fi.
- R4.3 Tests use an in-memory store (`InMemoryCredentialStore`): the CI Macs have no login Keychain.

- R4.4 Once a service has refused the kept password, no app sends it again by itself, also not at a later launch
  (tabletop-kit#262): a row of refused sign-ins could lock the account. This lasts until the user signs in or out; no
  other button ends it.
- R4.5 A password that arrived after the refusal, from another device through iCloud Keychain, is sent once. If it is
  refused too, only the user's sign-in helps.
- R4.6 A refusal is only an answer the app recognizes as one. No connection, a timeout, an error status and an answer
  the app can't tell are not.
- R4.7 Without an answer, the kept password is sent at most twice in one run of the app, whatever retries it, as the
  service may have refused it unheard. After that, a button the user presses may send it once more. The next launch
  starts anew: the service may just have been down. A try of which the app says that the password never left the device,
  as when it is offline, isn't one of the two (#295).
- R4.8 One sign-in with the kept password runs at a time. Whoever else needs one waits for its answer.
- R4.9 What is remembered is in the app's settings, and holds neither the password nor anything made from it.

## R5 Compatibility
- R5.1 `Credentials`, `CredentialStore`, `InMemoryCredentialStore`, `KeychainCredentialStore` and `KeychainError`
  move from `OrganizedPlay` to this library, unchanged except that the Keychain errors name the item's server. `OrganizedPlay` re-exports them, so an app that imports
  it builds as before.
