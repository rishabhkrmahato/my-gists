[← Back to `my-gists` Index](../README.md)

# Remove PDF Passwords Offline on Android (Termux + `qpdf`)

Unlock password-protected PDFs (bank statements, payslips, Aadhaar/ID exports) **100% offline** directly on your phone—no web uploaders, no ads, and no file size limits.

> [!NOTE]
> **Why `qpdf`?** `qpdf` is native C++, lightweight, and actively maintained in Termux (unlike legacy `pdftk`, which depends on heavy Java runtimes and regularly breaks across Termux updates).

---

## 1. Install `qpdf` in Termux

*(Requires Termux from **F-Droid** or official [GitHub Releases](https://github.com/termux/termux-app/releases)—not the Play Store build.)*

```bash
termux-setup-storage
pkg update && pkg upgrade -y
pkg install qpdf -y
```

---

## 2. Decrypt a PDF

Move into your `Downloads` folder and run `qpdf` with **single quotes** around the password so special characters like `$`, `!`, or spaces aren't interpreted by Bash:

```bash
cd ~/storage/downloads
qpdf --password='YOUR_PASSWORD' --decrypt "locked.pdf" "unlocked.pdf"
```

* **`unlocked.pdf`** is saved cleanly in the same folder with encryption permanently removed.
* If the file opens without prompting after decryption, you can delete `locked.pdf`.

---

## 3. Privacy & Windows Equivalent

* **Offline privacy:** Sensitive documents like bank statements and tax PDFs never leave your device—everything runs locally in memory/storage.
* **Windows equivalent:** Install `qpdf` via WinGet and run the exact same command in PowerShell:
  ```powershell
  winget install --id QPDF.QPDF -e
  qpdf --password='YOUR_PASSWORD' --decrypt "locked.pdf" "unlocked.pdf"
  ```

---

## 4. Troubleshooting

* **`pkg update` fails or hangs on a mirror:** Run `termux-change-repo`, choose an active mirror, and re-run `pkg update && pkg install qpdf -y`.
* **`Permission denied` in `~/storage/downloads`:** Re-run `termux-setup-storage` and grant storage permission in Android **Settings → Apps → Termux**.
* **`invalid password` error:** Double-check case sensitivity and keep single quotes (`'...'`) around the password. If the password itself contains a literal `'`, escape it or use `--password="YOUR_PASSWORD"` (avoiding unescaped `$`).
