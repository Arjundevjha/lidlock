# lidlock Project Rules

- **Stack**: Swift macOS app/utility (`Package.swift`, `Sources/`, `Tests/`) distributed via Homebrew Cask (`Casks/`).
- **Testing & Packaging**: Run `swift test` after code changes; never commit build archives (`LidLock.zip`, `dist/`) unless explicitly releasing.
