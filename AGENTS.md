# Homebrew tap maintenance

Keep cask versions, release asset URLs, and SHA256 values consistent with the
published upstream assets. Never use a local build's checksum. Preserve the MIT
license and keep changes limited to packaging and installation.

Wink and NoCaps update hourly through the **Update Wink cask** and **Update
NoCaps cask** workflows. Each downloads the published stable ZIP and checksum,
then verifies the checksum, bundle version (and bundle identifier for NoCaps),
signature, and exact architecture (arm64 for Wink; universal arm64 + x86_64 for
NoCaps) before updating its cask. Older versions and unchanged files are
skipped. Updates use a normal push, so concurrent branch changes fail visibly
rather than being overwritten.

To recover an update or sync immediately, manually run the relevant workflow,
optionally with an existing release tag. This does not rebuild or replace the
release. GitHub can disable scheduled workflows in public repositories after 60
days without repository activity; re-enable the workflows and run them manually
if needed.

Keep the universal archive URL for `Casks/nocaps.rb`.

Run on macOS before publishing cask or updater changes:

```sh
ruby -c Casks/wink.rb
ruby -c Casks/nocaps.rb
ruby scripts/test-cask.rb
ruby scripts/test-release.rb
```

The archive verification checks require Apple's Command Line Tools or Xcode.
Use `DEVELOPER_DIR=/Library/Developer/CommandLineTools` if full Xcode is unavailable.
