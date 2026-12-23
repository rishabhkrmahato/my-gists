[← Back to `my-gists` Index](../../README.md) · [View in Live Book ↗](https://rishabhkrmahato.github.io/my-gists/?p=archive/espanso/README.md)

# Espanso v2 Windows Snippet Pack

> [!WARNING]
> **`[Archived / Unmaintained]`** — Provided for reference only and no longer actively maintained. Review triggers carefully before dropping into a live Espanso profile.

Replaced by the native AutoHotkey v2 expander in [Windows Text Expander](../../guides/windows-text-expander.md).

Cleaned Espanso v2 `config/` and `match/` YAML packs for Windows.

---

## Prerequisites

Install **[Espanso](https://espanso.org/)** (`winget install --id Espanso.Espanso -e`) and launch it once so `%APPDATA%\espanso\` is created.

---

## Install Paths & Files (Espanso v2 on Windows)

Copy the folders into your Espanso configuration directory:

* **`config/`** → `%APPDATA%\espanso\config\` ([`config/default.yml`](./config/default.yml), [`config/edge.yml`](./config/edge.yml))
* **`match/`** → `%APPDATA%\espanso\match\` (18 match files)

<details>
<summary>Browse all 18 match YAML files</summary>

* [`match/add-to-path-powershell.yml`](./match/add-to-path-powershell.yml) — Append directory to Machine PATH
* [`match/ascii-art.yml`](./match/ascii-art.yml) — Emoticon choice picker (`;ascii`)
* [`match/browser-notepad.yml`](./match/browser-notepad.yml) — Dark browser scratchpad (`;bnp`)
* [`match/chatting.yml`](./match/chatting.yml) — Casual bare-word chat shorthand
* [`match/contractions.yml`](./match/contractions.yml) — Bare-word apostrophe contractions
* [`match/dateandtime.yml`](./match/dateandtime.yml) — Date and time stamps
* [`match/ffmpeg-split.yml`](./match/ffmpeg-split.yml) — Lossless video split template
* [`match/fun-with-random.yml`](./match/fun-with-random.yml) — Dice roll and card draw
* [`match/indian-rupee.yml`](./match/indian-rupee.yml) — Rupee symbol (`₹`) triggers
* [`match/ip.yml`](./match/ip.yml) — Public IPv4/IPv6 shell lookup
* [`match/jokeandquote.yml`](./match/jokeandquote.yml) — Random joke and quote API
* [`match/markdown-helpers.yml`](./match/markdown-helpers.yml) — Bold, italic, code wrappers
* [`match/passgen.yml`](./match/passgen.yml) — Python stdlib password generator
* [`match/paths.yml`](./match/paths.yml) — Windows system path variables
* [`match/tar-split.yml`](./match/tar-split.yml) — 7-Zip split `.tar` template
* [`match/typo-fixes.yml`](./match/typo-fixes.yml) — Common English typo autocorrect
* [`match/update-packages.yml`](./match/update-packages.yml) — Package manager update snippets
* [`match/weather.yml`](./match/weather.yml) — Weather lookup via `wttr.in`

</details>

---

## Important Caveats

> [!CAUTION]
> **Aggressive bare-word triggers:** [`match/chatting.yml`](./match/chatting.yml), [`match/contractions.yml`](./match/contractions.yml), and [`match/indian-rupee.yml`](./match/indian-rupee.yml) use unprefixed bare-word triggers (`u`, `r`, `id`, `ill`, `its`, `shed`, plus `rupee`, `rupees`, `inr`, `rs` → `₹`). These can misfire inside code editors, terminals, and technical prose—skip or disable them if you only want `;`-prefixed snippets.

* **Hardcoded paths & tool prerequisites:** [`match/tar-split.yml`](./match/tar-split.yml) hardcodes `C:\Program Files\7-Zip\7z.exe`, [`match/ffmpeg-split.yml`](./match/ffmpeg-split.yml) requires `ffmpeg` on `PATH`, and [`match/add-to-path-powershell.yml`](./match/add-to-path-powershell.yml) writes to **Machine** `PATH` (requires an Administrator PowerShell).
* **Live API dependencies:** [`match/ip.yml`](./match/ip.yml) (`ifconfig.me`), [`match/weather.yml`](./match/weather.yml) (`wttr.in`), and [`match/jokeandquote.yml`](./match/jokeandquote.yml) (`v2.jokeapi.dev`, `dummyjson.com`) require internet access and rely on third-party endpoints staying online.
* **Python on `PATH`:** [`match/passgen.yml`](./match/passgen.yml) (`;passgen`) runs Python 3 stdlib (`secrets`, `string`) via `python -c` and requires `python` on your Windows `PATH`.
* **Elevated windows & Microsoft Edge:**
  1. Register Espanso to launch at logon with highest privileges via **Task Scheduler** (so expansions work inside Administrator terminals/tools).
  2. Disable Espanso's default user startup entry in **Task Manager → Startup** to avoid duplicate non-admin instances.
  3. In Microsoft Edge, disable **Enhanced Security Mode** (`edge://settings/privacy`) if expansions still fail to inject (see `espanso/espanso#2254`).
