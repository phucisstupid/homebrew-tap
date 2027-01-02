# Homebrew tap

Homebrew casks for [Wink](https://github.com/phucisstupid/wink),
[NoCaps](https://github.com/phucisstupid/nocaps) and [Veil](https://github.com/phucisstupid/veil).

```sh
brew install --cask phucisstupid/tap/wink
brew install --cask phucisstupid/tap/nocaps
brew install --cask phucisstupid/tap/veil
```

Wink and NoCaps require macOS 13 or later. Veil requires macOS 14 or later.
Wink supports Apple Silicon. NoCaps and Veil support Apple Silicon and Intel.
Homebrew adds this tap automatically when installing a cask.

The app repositories include migration entries for existing installations.
Run `brew update`; if Homebrew requests trust for the new cask, use its
fully qualified install command above.

## Veil releases

[Update Veil cask](https://github.com/phucisstupid/homebrew-tap/actions/workflows/update-veil-cask.yml) checks hourly for the highest stable Veil release. Publish a tag like `v1.9` or `v1.9.1` with the universal `Veil.zip` and `Veil.zip.sha256` assets. Generate the checksum from the directory containing the final ZIP with `shasum -a 256 Veil.zip > Veil.zip.sha256`.

For an immediate check, select **Run workflow** and leave the tag blank. The workflow verifies the download, signature, architectures, bundle ID and version before updating the tap. To upgrade an installed copy, run `brew update` followed by `brew upgrade --cask phucisstupid/tap/veil`.

See [AGENTS.md](AGENTS.md) for cask maintenance and verification.
