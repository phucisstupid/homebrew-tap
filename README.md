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

See [AGENTS.md](AGENTS.md) for cask maintenance and verification.
