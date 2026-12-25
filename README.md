<p align="center">
  <img src="assets/icon_mac.png" width="160" height="160" alt="Tables Icon" />
</p>

<h1 align="center">Tables</h1>

<p align="center">
  A MailKit compose extension that adds an interactive table builder to Apple Mail's compose toolbar.
</p>

<p align="center">
  <a href="https://github.com/passs0/tables/releases/latest"><img src="https://img.shields.io/github/v/release/passs0/tables?label=Latest%20Release&color=007AFF" alt="Latest Release" /></a>
  <img src="https://img.shields.io/badge/macOS-13.0%2B%20%7C%20Apple%20Silicon%20%26%20Intel-black?logo=apple" alt="macOS 13.0+" />
  <img src="https://img.shields.io/badge/framework-MailKit%20%7C%20SwiftUI-blue" alt="Frameworks" />
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-green" alt="MIT License" /></a>
</p>

<p align="center">
  <img src="assets/preview_playground.png" width="680" alt="Tables Mail Compose Extension" />
  <br/><br/>
  <img src="assets/preview_setup.png" width="520" alt="Tables Setup" />
</p>

---

## What it does

- **Grid editor:** Add/delete rows and columns, edit cells with `Tab` navigation, and preview header styling, zebra striping, borders, and alignment live.
- **Paste-to-table:** Paste CSV, TSV, or Markdown pipe tables directly in Mail compose (`⌘⇧V` or the one-click clipboard banner), or edit raw text in the **Import** tab.
- **Cell formulas:** Use `=SUM(...)`, `=AVG(...)`, and `=COUNT(...)` over cell ranges (e.g. `=SUM(B2:B4)`), with live evaluation and an `fx` quick-insert menu.
- **Table templates:** Save your favorite table layouts and formulas as reusable templates, or start from built-in templates.
- **Insert into Mail:** Press `⌘↩` (or click **Copy Table**) to copy the styled HTML table (with RTF and Markdown fallbacks), then press `⌘V` in your email.

> MailKit extensions are sandboxed and cannot mutate the email DOM directly, so Tables uses clipboard copy-and-paste.

## Install

Because MailKit extensions require a trusted code-signing certificate (`pluginkit` rejects ad-hoc signatures), sign locally with a self-signed certificate in Keychain or build with Xcode:

```zsh
brew install xcodegen
xcodegen generate
open Tables.xcodeproj
```

Enable **Tables** under **Mail → Settings → Extensions**, then click the table button in any compose toolbar.

## Credits

Built with [Google Antigravity](https://antigravity.google) — 100% AI-written code and UI, steered and tested by hand.

## License

[MIT](LICENSE)
