<p align="center">
  <img src="assets/icon_mac.png" width="160" height="160" alt="Tables Icon" />
</p>

<h1 align="center">Tables</h1>

<p align="center">
  An Apple Mail compose extension that adds an interactive table builder to your compose toolbar.
</p>

<p align="center">
  <a href="https://github.com/passs0/tables/releases/latest"><img src="https://img.shields.io/github/v/release/passs0/tables?label=Latest%20Release&color=007AFF" alt="Latest Release" /></a>
  <img src="https://img.shields.io/badge/macOS-13.0%2B%20%7C%20Apple%20Silicon%20%26%20Intel-black?logo=apple" alt="macOS 13.0+" />
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-green" alt="MIT License" /></a>
</p>

<p align="center">
  <img src="assets/preview_playground.png" width="680" alt="Tables Mail Compose Extension" />
  <br/><br/>
  <img src="assets/preview_setup.png" width="600" alt="Tables Setup" />
</p>

---

## What it does

- **Grid editor:** Add or delete rows and columns, navigate cells with `Tab`, and preview four themes (`Classic`, `Apple Blue`, `Minimal`, `Graphite`), header rows, zebra striping, borders, and alignment live.
- **Paste-to-table:** Paste CSV, TSV, or Markdown pipe tables directly in the **Editor** (`⌘⇧V` or the one-click clipboard banner), or edit raw text in the **Import** tab (`⌘↩` to load).
- **Cell formulas:** Use `=SUM(...)`, `=AVG(...)`, `=COUNT(...)`, and direct cell references (e.g. `=SUM(B2:B4)`) with live evaluation, a formula bar, and an `f(x)` quick-insert menu.
- **Table templates:** Save your own table layouts and formulas as reusable templates, or start from four built-in templates.
- **Insert into Mail:** Press `⌘↩` (or click **Copy Table**) to copy a styled HTML table (with RTF and Markdown fallbacks), then press `⌘V` in your email — or test layouts in the host app's **Playground** tab.

> Apple Mail compose extensions are sandboxed and cannot edit the email body directly, so Tables uses clipboard copy-and-paste.

## Install

Download **`tables-v2.1.0.dmg`** from [Releases](https://github.com/passs0/tables/releases/latest) and drag `Tables.app` to `/Applications`. Because CI builds are unsigned and Apple Mail extensions require a trusted code signature (ad-hoc signatures are rejected), sign `Tables.app` locally with a certificate from Keychain (such as an Apple Development or self-signed Code Signing certificate), or build with Xcode:

```zsh
git clone https://github.com/passs0/tables.git && cd tables
brew install xcodegen
xcodegen generate
open Tables.xcodeproj
```

Select your signing team for both targets in Xcode and run the **Tables** scheme, then enable **Tables** under **Mail → Settings → Extensions** and click the table button in any compose toolbar.

## Credits

Built with [Google Antigravity](https://antigravity.google) — 100% AI-written code and UI, steered and tested by hand.

## License

[MIT](LICENSE)
