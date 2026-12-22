# Security policy

KludgeSmith installs updates on people's Macs and writes to their keyboards, so we take security and
hardware safety seriously.

## Supported versions

Only the **latest release** gets fixes. If you're on an older version, please update first and check
whether the problem is still there. The app can update itself (**KludgeSmith → Check for Updates…**, or
**Check Now** under Updates on the App Settings page), or you can download the newest version from
[Releases](https://github.com/Thre4dripper/KludgeSmith-MacApp/releases/latest).

| Version | Supported |
|---|---|
| Latest release | ✅ |
| Anything older | ❌ |

## Reporting a vulnerability

**Please don't open a public issue for security problems.**

Report it privately through GitHub's private vulnerability reporting: open the repository's **Security** tab
and choose **Report a vulnerability**, or go straight to
[github.com/Thre4dripper/KludgeSmith-MacApp/security/advisories/new](https://github.com/Thre4dripper/KludgeSmith-MacApp/security/advisories/new).

Helpful things to include:

- What the problem is and what an attacker (or a bad write) could do with it.
- Steps to reproduce, or a proof of concept.
- The app version, macOS version and, for keyboard issues, the model, USB product ID and firmware.
- Whether it's already public anywhere.

### Hardware damage counts

If KludgeSmith can put a keyboard into a bad state, such as bricking it, corrupting its settings so they can't
be reset, or wearing out its flash, **treat it as a security issue** and report it privately as above. Until
it's fixed, please stop using the feature that caused it.

## What's in scope

- **Updates:** anything that gets around Sparkle's EdDSA signature check, makes the app install an unsigned
  or tampered update, or abuses the appcast feed.
- **Release signing:** problems with how releases are signed, notarized or packaged, or with the release
  workflow and its secrets.
- **The HID protocol code** (`Sources/S98Kit`): anything that writes to the wrong device, skips the identity
  check, sends commands the safety rules forbid, or could leave a keyboard in a bad state.
- **Data leaks:** anything that sends data off your Mac beyond the optional weather request, or exposes
  audio, keystrokes or settings to other apps or people.

## What's out of scope

- Bugs in macOS, Sparkle, RK's firmware or GitHub itself. Please report those upstream (we're happy to help
  if it affects KludgeSmith).
- Problems that need someone to already control your Mac or your user account.
- Ad-hoc-signed builds showing a Gatekeeper warning; that's expected (see the README).
- Builds you made yourself from a modified source tree.
- Ordinary bugs with no security or hardware-safety impact. Please use a
  [bug report](https://github.com/Thre4dripper/KludgeSmith-MacApp/issues/new?template=bug_report.yml) for those.

## What to expect

KludgeSmith is a volunteer project, so this is best effort:

- We aim to reply within a week to say we've received your report.
- We'll keep you posted while we investigate and work on a fix.
- Once a fix is released, we'll publish an advisory and credit you, unless you'd rather stay anonymous.

Please give us a reasonable chance to fix the problem before you share details publicly. Thank you for
helping keep KludgeSmith and its users' keyboards safe.
