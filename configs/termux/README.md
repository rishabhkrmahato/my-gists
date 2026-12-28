[← Back to `my-gists` Index](../../README.md) · [View in Live Book ↗](https://rishabhkrmahato.github.io/my-gists/?p=configs/termux/README.md)

# Termux — Android Fresh-Phone Setup

Clean, zero-bloat **[Termux](https://termux.dev/)** (Android terminal emulator) baseline on Android: single-source [F-Droid](https://f-droid.org/) (open-source Android app store) APK install, fast mirror setup, storage linking, a 1-tap `PASTE` extra-keys bar with quiet UI via [`termux.properties`](./termux.properties), optional instant Gallery indexing with [Termux:API](https://f-droid.org/en/packages/com.termux.api/) (Android media/hardware bridge), and optional 1-tap home-screen shortcuts via [Termux:Widget](https://f-droid.org/en/packages/com.termux.widget/).

---

## 1. Install From One Consistent Source (F-Droid Recommended)

Install **Termux** from **[F-Droid](https://f-droid.org/en/packages/com.termux/)** — **not** Google Play Store, and **never** mix F-Droid APKs with GitHub Releases APKs (different signing keys trigger `INSTALL_FAILED_SHARED_USER_INCOMPATIBLE` when adding plugins).

Verify your installed source inside Termux:

```bash
echo "$TERMUX_APK_RELEASE"
```

Expect `F_DROID`. *(Play Protect sideload warnings and an older APK release date are normal—CLI tools update independently through `pkg upgrade`, not APK updates.)*

---

## 2. Switch to a Fast Mirror

1. Run `termux-change-repo` → choose **Single mirror**.
2. Pick a fast nearby mirror (e.g., `mirrors.ravidwivedi.in` or `mirror.nag.albony.in` in India, or `grimler.se` (Europe/global)).
3. Upgrade base packages and install `curl`:

```bash
pkg upgrade -y && pkg install -y curl
```

---

## 3. Link Android Storage

Grant shared storage access once—tap **Allow** on Android's storage prompt before running the second line—and verify `~/storage/downloads` resolves as a symlink (`l` prefix pointing to `/storage/emulated/0/Download`):

<!-- copy: lines -->
```bash
termux-setup-storage
ls -ld ~/storage/downloads
```

---

## 4. Apply `termux.properties` (1-Tap `PASTE` + Quiet UI)

Save [`termux.properties`](./termux.properties) to `~/.termux/termux.properties` and reload Termux settings:

```bash
mkdir -p ~/.termux
cat > ~/.termux/termux.properties << 'EOF'
# Termux extra keys & quiet UI
# Copy to ~/.termux/termux.properties, then run: termux-reload-settings
extra-keys = [['ESC','/','-','HOME','UP','END','PASTE'],['TAB','CTRL','ALT','LEFT','DOWN','RIGHT','PGDN']]
disable-terminal-session-change-toast = true
bell-character = ignore
EOF
termux-reload-settings
```

`PASTE` renders as a top-right clipboard icon on the extra-keys bar, bypassing mobile keyboard clipboard truncation (e.g., Gboard) and long-press touch selection handles.

---

## 5. Optional — Instant Gallery Refresh (`Termux:API`)

1. Install **[Termux:API](https://f-droid.org/en/packages/com.termux.api/)** from the **exact same source** (F-Droid) as Termux.
2. Install the CLI companion and verify a quick scan finishes in ~1–2 seconds:

```bash
pkg install -y termux-api
termux-media-scan -v /sdcard/Download
```

---

## 6. Optional — 1-Tap Home-Screen Shortcuts (Termux:Widget)

1. Install **[Termux:Widget](https://f-droid.org/en/packages/com.termux.widget/)** from the **exact same source** (F-Droid) so signing keys match Termux.
2. Put executable (`chmod +x`) scripts in the folder matching the behavior you want:
   - **`~/.shortcuts/`** — opens a visible Termux window when tapped.
   - **`~/.shortcuts/tasks/`** — runs silently in the background with no terminal popup.
3. For reliable silent widgets, grant three Android permissions:
   - **Display over other apps** ON for **Termux** (and **Termux:Widget**) so background scripts can launch URLs or apps.
   - **App battery usage → Unrestricted** on **Termux** and its plugins.
   - **Notifications ON** for **Termux:API** (required for interactive `termux-notification` cards and silent widget error alerts).

See [`windows-ssh-termux-remote.md`](../../guides/windows-ssh-termux-remote.md) for the full 6-widget Windows SSH remote suite, or [`home-cloud-copyparty.md`](../../guides/home-cloud-copyparty.md) for the standalone Copyparty switch.

<details>
<summary>Gotchas: Keep base lean, Termux:API hangs, background toasts, keyboard shortcuts, and paste highlight</summary>

- **Keep base Termux vanilla:** Install heavier media/PDF/SSH tools (`yt-dlp`, `ffmpeg`, `qpdf`, `exiftool`, `openssh`) only when needed—see [`yt-dlp-termux.md`](../../guides/yt-dlp-termux.md), [`remove-pdf-password-android.md`](../../guides/remove-pdf-password-android.md), [`whatsapp-media-date-fix.md`](../../guides/whatsapp-media-date-fix.md), [`home-cloud-copyparty.md`](../../guides/home-cloud-copyparty.md), and [`windows-ssh-termux-remote.md`](../../guides/windows-ssh-termux-remote.md).
- **`Termux:API` hang trap:** Never install the `termux-api` package without installing the matching **Termux:API** APK from the same signing source—otherwise `termux-media-scan` hangs indefinitely until `Ctrl + C`.
- **Background `termux-toast` drops:** Modern Android frequently drops background `termux-toast` popups from `Termux:API`—prefer `termux-vibrate` (haptic) or `termux-notification` for reliable silent widget feedback.
- **Hardware shortcut vs touch `PASTE`:** `Ctrl + Alt + V` only works on a physical hardware keyboard; on touch screens, tap the top-right `PASTE` clipboard icon added by [`termux.properties`](./termux.properties).
- **White highlight on paste:** Seeing pasted text highlighted in white before pressing **Enter** is normal **Bash Bracketed Paste Mode**—it prevents multi-line clipboard contents from executing prematurely.

</details>
