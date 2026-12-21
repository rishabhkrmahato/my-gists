[← Back to `my-gists` Index](../README.md) · [View in Live Book ↗](https://rishabhkrmahato.github.io/my-gists/?p=guides/remove-pdf-password-android.md)

# Remove PDF Passwords Offline on Android (Termux + `qpdf`)

Unlock password-protected PDFs (bank statements, payslips, Aadhaar/ID exports) **100% offline** directly on your phone—no web uploaders, no ads, and no file size limits.

> [!NOTE]
> **Why [`qpdf`](https://github.com/qpdf/qpdf)?** `qpdf` is native C++, lightweight, and actively maintained in Termux (unlike [pdftk](https://gitlab.com/pdftk-java/pdftk), a legacy Java PDF CLI that depends on heavy Java runtimes and regularly breaks across Termux updates).

---

## 1. Install `qpdf` in Termux

*(Requires Termux from [**F-Droid**](https://f-droid.org/packages/com.termux/) or official [GitHub Releases](https://github.com/termux/termux-app/releases), not the Play Store build; see [Termux setup](../configs/termux/README.md).)*

Grant storage access first (tap **Allow** on the Android prompt):

```bash
termux-setup-storage
```

Then update packages and install `qpdf`:

```bash
pkg update && pkg upgrade -y && pkg install qpdf -y
```

---

## 2. Decrypt a PDF

Move into your `Downloads` folder and run `qpdf` with **single quotes** around the password so special characters like `$`, `!`, or spaces aren't interpreted by Bash:

<!-- inputs: PASSWORD="PDF Password|YOUR_PASSWORD", IN_PDF="Locked PDF|locked.pdf", OUT_PDF="Output PDF|unlocked.pdf" -->
```bash
cd ~/storage/downloads
qpdf --password='<PASSWORD>' --decrypt "<IN_PDF>" "<OUT_PDF>"
```

* **`unlocked.pdf`** is saved cleanly in the same folder with encryption permanently removed.
* If the file opens without prompting after decryption, you can delete `locked.pdf`.

---

## 3. Privacy & Windows Equivalent

* **Offline privacy:** Sensitive documents like bank statements and tax PDFs never leave your device—everything runs locally in memory/storage.
* **Windows equivalent:** Install `qpdf` via [WinGet](https://learn.microsoft.com/en-us/windows/package-manager/winget/):
  ```powershell
  winget install --id QPDF.QPDF -e
  ```
  **Close and reopen PowerShell** so `qpdf` is on `PATH`, then decrypt in **PowerShell**:
  <!-- inputs: PASSWORD="PDF Password|YOUR_PASSWORD", IN_PDF="Locked PDF|locked.pdf", OUT_PDF="Output PDF|unlocked.pdf" -->
  ```powershell
  qpdf --password='<PASSWORD>' --decrypt "<IN_PDF>" "<OUT_PDF>"
  ```
  *(Note: Single quotes `'...'` work in **PowerShell** and **Bash/Termux**—do **not** use single quotes in Windows CMD, where `cmd.exe` passes `'` as a literal character inside the password.)*

---

<details>
<summary>Troubleshooting (mirror errors, storage permission & invalid password)</summary>

* **`pkg update` fails or hangs on a mirror:** Run `termux-change-repo`, choose an active mirror, and re-run `pkg update && pkg install qpdf -y`.
* **`Permission denied` in `~/storage/downloads`:** Re-run `termux-setup-storage` and grant storage permission in Android **Settings → Apps → Termux**.
* **`invalid password` error:** Double-check case sensitivity and keep single quotes (`'...'`) around the password. If the password itself contains a literal `'`, escape it or use `--password="YOUR_PASSWORD"` (avoiding unescaped `$`).

</details>
