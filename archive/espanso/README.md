[← Back to `my-gists` Index](../../README.md)

# Espanso v2 Windows Snippet Pack

> [!WARNING]
> **`[Archived / Unmaintained]`** — Provided for reference only and no longer actively maintained. Review triggers carefully before dropping into a live Espanso profile.

Cleaned Espanso v2 `config/` and `match/` YAML packs for Windows.

---

## Install Paths (Espanso v2 on Windows)

Copy the folders into your Espanso configuration directory:

* `config/` → `%APPDATA%\espanso\config\` (`default.yml`, `edge.yml`)
* `match/` → `%APPDATA%\espanso\match\` (18 match files)

---

## Important Caveats

> [!CAUTION]
> **Aggressive bare-word triggers:** `match/chatting.yml` and `match/contractions.yml` use unprefixed bare-word triggers such as `u`, `r`, `id`, `ill`, `its`, and `shed`. These can misfire inside code editors, terminals, and technical prose—skip or disable those two files if you only want `;`-prefixed snippets.

* **Live API dependencies:** `ip.yml` (`ifconfig.me`), `weather.yml` (`wttr.in`), and `jokeandquote.yml` (`v2.jokeapi.dev`, `dummyjson.com`) require internet access and rely on third-party endpoints staying online.
* **Python on `PATH`:** `passgen.yml` (`;passgen`) runs Python 3 stdlib (`secrets`, `string`) via `python -c` and requires `python` on your Windows `PATH`.
* **Elevated windows & Microsoft Edge:**
  1. Register Espanso to launch at logon with highest privileges via **Task Scheduler** (so expansions work inside Administrator terminals/tools).
  2. Disable Espanso's default user startup entry in **Task Manager → Startup** to avoid duplicate non-admin instances.
  3. In Microsoft Edge, disable **Enhanced Security Mode** (`edge://settings/privacy`) if expansions still fail to inject (see `espanso/espanso#2254`).
