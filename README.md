# xcstrings-audit

Small command-line tool that tells you which translations are missing in
your Xcode string catalogs (`.xcstrings`).

I localize my apps in up to 25 languages. Xcode shows completion
percentages per catalog, but there's no quick way to answer "which keys
are still untranslated in German, across the whole project?" without
clicking around. This answers it in one command — and fails your CI build
if you want it to.

```
$ xcstrings-audit MyApp/

Localizable.xcstrings  (source: en)
  de       [##################..] 92%  241/262
  en       [####################] 100%  262/262
  it       [####################] 100%  262/262
  ...

21 missing translations in total.
```

## Usage

```bash
xcstrings-audit <file-or-directory> ...   # directories are walked recursively
xcstrings-audit --verbose MyApp/          # list every missing key
xcstrings-audit --lang de,fr MyApp/       # only check some languages
xcstrings-audit --strict MyApp/           # exit 1 if anything is missing
```

`--strict` is the CI use case. Add it as a build step and a PR can't merge
with half-translated strings again.

## What counts as missing

- a key with no entry for a language → missing
- state `new` or `stale` → missing
- state `needs_review` → not missing, but reported separately
- `shouldTranslate: false` keys are skipped entirely
- keys with no explicit source-language entry are fine (they fall back to
  the key itself, that's how catalogs work)

Plural variations are counted as present without checking each variant —
good enough for my projects so far. PRs welcome if you need more.

## Install

```bash
swift build -c release
cp .build/release/xcstrings-audit /usr/local/bin/
```

No dependencies, just Foundation. Needs macOS 13+ and Swift 5.9.

## Tests

```bash
swift test
```

MIT license.
