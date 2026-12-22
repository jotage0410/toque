# Releasing Toque

How a version goes from a tag to people's Macs. Toque is free, with no sales and no paid Apple Developer
account, so its releases are **unsigned** (ad hoc, not notarized); the workflow also signs and notarizes
for a fork that has an account and adds its secrets. Everything below runs on GitHub Actions; no signing
key ever touches the repository.

## The pipeline at a glance

| Workflow | When | What it does |
| --- | --- | --- |
| [`ci.yml`](../.github/workflows/ci.yml) | every push to `main` and every pull request | universal Release build (ad hoc), DMG smoke test, unit tests, SwiftLint and ShellCheck (advisory), an unsigned test build as a download for 14 days |
| [`release.yml`](../.github/workflows/release.yml) | a pushed tag `v*`, or by hand for an existing tag | builds the release, signs and notarizes it when the secrets exist, writes checksums and provenance, publishes the GitHub Release |
| [`pages.yml`](../.github/workflows/pages.yml) | `site/` changes on `main`, after a signed release, or by hand | publishes `site/`, the theme schema and the newest `appcast.xml` on GitHub Pages |
| [`sync-labels.yml`](../.github/workflows/sync-labels.yml) | `.github/labels.yml` changes on `main` | creates and updates the issue labels |

What a release contains:

| | Without the Developer ID secrets | With them |
| --- | --- | --- |
| App signature | ad hoc | Developer ID, hardened runtime, notarized and stapled |
| Files | `Toque-<version>-unsigned.zip` | `Toque-<version>.dmg`, `Toque-<version>.zip`, `appcast.xml` |
| Release title | "Toque 0.1.0 (unsigned)", with a warning and the Gatekeeper steps on top of the notes | "Toque 0.1.0" |
| Automatic updates (Sparkle) | no | yes, once the feed is set up (below) |
| Homebrew | no | yes, through a tap |
| Always | `SHA256SUMS.txt`, build provenance attestation (public repository), notes from `CHANGELOG.md` | same |

The scripts behind the workflows live in [`scripts/`](../scripts) and work on a Mac too:
`build-app.sh`, `make-dmg.sh`, `notarize.sh`, `set-version.sh`, `changelog-section.sh`,
`sparkle-appcast.sh` and `update-cask.sh`. `./build.sh` wraps the everyday local commands.

## How Toque ships: free and unsigned

Toque ships without paying Apple; the cost is a little friction for the people who download it, which the
README, the FAQ and the release notes explain.

- **The app is signed ad hoc and not notarized.** It runs, but macOS treats a downloaded copy as coming
  from an unidentified developer.
- **First launch on macOS 15 and later:** double-clicking shows a warning with no way to open the app.
  The person must open **System Settings → Privacy & Security**, scroll to the message about Toque and
  click **Open Anyway**, then confirm with their password. The old Control-click → Open shortcut no
  longer works. People comfortable with Terminal can instead run
  `xattr -dr com.apple.quarantine /Applications/Toque.app`. In published tests on macOS 26.6, the first
  prompt for such an app only offered Move to Trash; the Privacy & Security route is still the one Apple
  documents.
- **Accessibility is lost on every update.** macOS ties the permission to the app's signature; an ad hoc
  signature changes with every build, so after each update the person removes Toque from
  **Privacy & Security → Accessibility** and adds it again.
- **No automatic updates.** The release workflow writes an appcast only for notarized builds, so Sparkle
  never offers a build that Gatekeeper would block. The app keeps Sparkle off until `Toque/Info.plist`
  has a feed and a key (`AppDelegate.hasUpdateFeed`).
- **No Homebrew.** Homebrew accepts only casks that pass Gatekeeper, in the official repository and,
  in practice, in taps.
- Building from source has none of these problems (no quarantine), which is why the README explains it.

## For forks with an Apple Developer account

Toque itself does not use this. A fork that has an account gets signed, notarized builds, a DMG, automatic
updates and a Homebrew tap from the same workflow, with this one-time setup.

### 1. Join the Apple Developer Program

- US$ 99 a year, charged in local currency. An **individual** account shows the owner's legal name in
  the certificate ("Developer ID Application: Name (TEAMID)"), visible to anyone who inspects the app.
  An **organization** account shows the company name and needs a D-U-N-S number (free) and takes longer
  to verify.
- Note the **Team ID**: developer.apple.com → Account → Membership details.

### 2. Create the Developer ID certificate

Only the Account Holder can create Developer ID certificates.

1. Xcode → Settings → Accounts → select the team → **Manage Certificates…** → **+** →
   **Developer ID Application**. Xcode creates the key in the login keychain.
2. Keychain Access → My Certificates → right-click "Developer ID Application: …" → **Export…** → save
   as `.p12` with a long, unique password.
3. Turn it into one line of base64 for GitHub, outside any synced folder:
   `base64 -i DeveloperID.p12 -o DeveloperID.p12.b64`
4. Keep the `.p12` and its password in your password manager. Delete the `.b64` file after step 5.

A Developer ID certificate lasts five years. Apps signed with a timestamp keep opening after it expires;
only new releases need the new certificate.

### 3. Create an app-specific password for notarization

account.apple.com → Sign-In and Security → **App-Specific Passwords** → generate one named
"Toque notarization". Notarization uses it with the Apple ID and the Team ID.

### 4. Create Sparkle's update keys

Sparkle checks every update with an EdDSA signature, independent of Apple's.

1. Download the Sparkle release that matches `Sparkle.framework` (2.10.1 today, see
   `SPARKLE_VERSION` in `release.yml`) from github.com/sparkle-project/Sparkle/releases and open
   its `bin/` folder in Terminal.
2. `./generate_keys` creates the private key in your login keychain and prints the **public key**.
3. `./generate_keys -x sparkle-private-key.txt` exports the private key for GitHub. Store a copy in your
   password manager: **if the private key is lost, people stay on the version they have**, because no
   new update can be signed. Delete the exported file after step 6.
4. In `Toque/Info.plist`, add:
   - `SUPublicEDKey`: the public key from step 2;
   - `SUFeedURL`: `https://jotage0410.github.io/toque/appcast.xml` (the Pages address of the repository;
     change it if the site moves to its own domain).

   Commit that change. The release workflow refuses a feed that still points at MTMR, and skips the
   appcast while either key is missing. `Toque/dsa_pub.pem` is MTMR's old key and can go.

### 5. Create the `release` environment and its secrets

The release job runs in a GitHub environment called `release`, so the signing secrets are available only
to it, and only after approval.

1. Settings → Environments → **New environment** → `release`.
2. **Required reviewers:** the owner. **Deployment branches and tags:** add a tag rule `v*`.
3. Add six environment secrets. With the GitHub CLI the value comes from a file or standard input,
   never from the command line or the shell history:

   ```bash
   gh secret set MACOS_CERTIFICATE_P12      --env release < DeveloperID.p12.b64
   gh secret set MACOS_CERTIFICATE_PASSWORD --env release        # paste the .p12 password, then Ctrl-D
   gh secret set NOTARY_APPLE_ID            --env release        # the Apple ID e-mail
   gh secret set NOTARY_TEAM_ID             --env release        # the 10-character Team ID
   gh secret set NOTARY_PASSWORD            --env release        # the app-specific password
   gh secret set SPARKLE_ED_PRIVATE_KEY     --env release < sparkle-private-key.txt
   ```

   The five Apple secrets go together: with all of them the build is signed; with none it is published
   unsigned; with only some the workflow stops, so a typo never ships an unsigned build by accident.

### 6. Turn on GitHub Pages and the labels

- Settings → Pages → Build and deployment → Source: **GitHub Actions**. Then run the **Pages** workflow
  once (Actions → Pages → Run workflow).
- Actions → **Sync labels** → Run workflow, to create the labels the issue forms use.
- Optional: Settings → Code security → enable private vulnerability reporting (SECURITY.md points to it)
  and Dependabot alerts.

## Cutting a release

1. **Notes.** In `CHANGELOG.md`, rename `## [Unreleased]` to the version and date, for example
   `## [0.1.0] - 2026-12-20`, and start a new empty `## [Unreleased]` above it. The workflow stops if
   the section is missing or empty.
2. **Version number.** Nothing to edit: the tag sets `CFBundleShortVersionString`, and the build number
   (`CFBundleVersion`, which Sparkle compares) is 1000 plus the number of commits up to the tag. It grows
   along `main` and stays above the build numbers inherited from MTMR. Builds from the source (`./build.sh`)
   take the newest version in `CHANGELOG.md` and count the commits the same way.
3. **Commit** on `main` and wait for CI to pass on that commit.
4. **Tag and push:**

   ```bash
   git tag -a v0.1.0 -m "Toque 0.1.0"
   git push origin v0.1.0
   ```

   Tags with a suffix (`v0.2.0-beta.1`) become prereleases: they get every file, but their appcast is not
   published, so automatic updates only offer stable versions.
5. **Approve** the run waiting for the `release` environment (Actions → Release). Notarization usually
   takes a few minutes per file; the job has two (the app, then the DMG).
6. **Check the release** on GitHub, then on a Mac:

   ```bash
   shasum -a 256 -c SHA256SUMS.txt
   gh attestation verify Toque-0.1.0.dmg --repo jotage0410/toque
   spctl --assess --type open --context context:primary-signature -v Toque-0.1.0.dmg
   xcrun stapler validate Toque-0.1.0.dmg
   ```

   Open the DMG on a Mac that never ran Toque: it must open without any Gatekeeper prompt.
7. **Updates.** After a signed stable release, the Pages workflow republishes the site with the new
   `appcast.xml`. Open the previous version and choose **Check for Updates…**.
8. **Homebrew** (below).

To build a tag again (a failed notarization, a fixed secret): Actions → Release → Run workflow, pick the
tag under **Use workflow from** (the `release` environment accepts only `v*` tags) and type the same tag
in the field. The release keeps its page; its files are replaced.

## Homebrew

[`packaging/homebrew/toque.rb`](../packaging/homebrew/toque.rb) is the cask. It needs a notarized DMG.

**Own tap (available from the first signed release):**

1. Create the public repository `jotage0410/homebrew-tap` and copy the cask to `Casks/toque.rb`.
2. After each release, take the DMG checksum from `SHA256SUMS.txt` (the job summary prints the exact
   command) and run, in the tap:
   `path/to/toque/scripts/update-cask.sh 0.1.0 <sha256> Casks/toque.rb`, then commit and push.
3. People install with `brew install --cask jotage0410/tap/toque`. Recent Homebrew versions ask them to
   trust a third-party tap the first time.

**Official homebrew-cask:** once the project meets Homebrew's notability rules
([Acceptable Casks](https://docs.brew.sh/Acceptable-Casks)), submit the cask by pull request to
Homebrew/homebrew-cask following their contribution guide. After that, `brew bump-cask-pr --version
<version> toque` updates it, and Homebrew's own automation often does it first, because the cask has a
`livecheck` and `auto_updates true`.

When `LSMinimumSystemVersion` changes, update `depends_on macos:` in the cask to match.

## When something goes wrong

- **Notarization rejected:** the log is printed in the job. Usual causes are a nested binary without the
  hardened runtime or a timestamp, or an entitlement that needs a provisioning profile.
- **"Some signing secrets are set and some are missing":** compare the names with the table above;
  environment secrets and repository secrets with the same name are both visible to the job.
- **No appcast:** the job warns when `SUFeedURL` or `SUPublicEDKey` is missing from `Toque/Info.plist`.
- **Pages did not update:** check that Pages uses GitHub Actions as its source, then run the Pages
  workflow by hand; it picks the newest stable release that has an `appcast.xml`.
- **Bad release:** delete the GitHub Release and the tag (`git push --delete origin v0.1.0`), fix, and
  tag a new patch version. Never reuse a version number that people may have installed.

## Keys and who holds them

| Key | Where it lives | If it leaks | If it is lost |
| --- | --- | --- | --- |
| Developer ID certificate (`.p12`) | owner's keychain and password manager; `release` environment | revoke it at developer.apple.com and make a new one | make a new one; old releases keep working |
| App-specific password | owner's password manager; `release` environment | revoke it at account.apple.com | make a new one |
| Sparkle private key | owner's keychain and password manager; `release` environment | anyone could sign updates for people who trust the public key: rotate it with a release signed by both the Developer ID and the new key (see Sparkle's documentation on key rotation) | people stay on their version until they download a new one by hand |

Only the owner adds or changes these secrets. Pull requests never see them: CI has no secrets, and the
release job runs only for tags, inside the protected environment.
