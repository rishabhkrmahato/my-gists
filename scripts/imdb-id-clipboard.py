#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Rishabh Kumar Mahato (rishabhkrm) | https://github.com/rishabhkrmahato/my-gists
"""
IMDb ID Clipboard Watcher (Windows, Zero Dependencies)

Runs quietly in the background. Whenever you copy an IMDb title or name URL,
it extracts the ID (e.g., tt10251286 or nm0000206) and puts it straight back
on your clipboard—ready to paste.

Usage:
  py imdb-id-clipboard.py            # Auto-replace clipboard with IMDb ID
  py imdb-id-clipboard.py --no-copy  # Print IDs only, leave clipboard untouched
"""

from __future__ import annotations

import argparse
import ctypes
import re
import sys
import time
from ctypes import wintypes

if sys.platform != "win32":
    raise SystemExit("This zero-dependency script uses the native Windows clipboard API.")

CF_UNICODETEXT = 13
GMEM_MOVEABLE = 0x0002

user32 = ctypes.WinDLL("user32", use_last_error=True)
kernel32 = ctypes.WinDLL("kernel32", use_last_error=True)

user32.GetClipboardSequenceNumber.argtypes = []
user32.GetClipboardSequenceNumber.restype = wintypes.DWORD
user32.OpenClipboard.argtypes = [wintypes.HWND]
user32.OpenClipboard.restype = wintypes.BOOL
user32.CloseClipboard.argtypes = []
user32.CloseClipboard.restype = wintypes.BOOL
user32.EmptyClipboard.argtypes = []
user32.EmptyClipboard.restype = wintypes.BOOL
user32.IsClipboardFormatAvailable.argtypes = [wintypes.UINT]
user32.IsClipboardFormatAvailable.restype = wintypes.BOOL
user32.GetClipboardData.argtypes = [wintypes.UINT]
user32.GetClipboardData.restype = wintypes.HANDLE
user32.SetClipboardData.argtypes = [wintypes.UINT, wintypes.HANDLE]
user32.SetClipboardData.restype = wintypes.HANDLE

kernel32.GlobalAlloc.argtypes = [wintypes.UINT, ctypes.c_size_t]
kernel32.GlobalAlloc.restype = wintypes.HGLOBAL
kernel32.GlobalLock.argtypes = [wintypes.HGLOBAL]
kernel32.GlobalLock.restype = ctypes.c_void_p
kernel32.GlobalUnlock.argtypes = [wintypes.HGLOBAL]
kernel32.GlobalUnlock.restype = wintypes.BOOL
kernel32.GlobalFree.argtypes = [wintypes.HGLOBAL]
kernel32.GlobalFree.restype = wintypes.HGLOBAL

# Matches imdb.com, www.imdb.com, m.imdb.com with optional locale prefix (title or name URLs only)
IMDB_PATTERN = re.compile(
    r"^(?:https?://)?(?:(?:www|m)\.)?imdb\.com/(?:[a-z]{2}(?:-[a-z]{2})?/)?(?:title|name)/((?:tt|nm)\d+)(?!\d)(?:[/?#]\S*)?$",
    re.IGNORECASE,
)


def _open_clipboard(retries: int = 5, delay: float = 0.05) -> bool:
    for _ in range(retries):
        if user32.OpenClipboard(None):
            return True
        time.sleep(delay)
    return False


def get_clipboard_text() -> str | None:
    if not _open_clipboard():
        return None
    try:
        if not user32.IsClipboardFormatAvailable(CF_UNICODETEXT):
            return None
        handle = user32.GetClipboardData(CF_UNICODETEXT)
        if not handle:
            return None
        ptr = kernel32.GlobalLock(handle)
        if not ptr:
            return None
        try:
            return ctypes.wstring_at(ptr)
        finally:
            kernel32.GlobalUnlock(handle)
    finally:
        user32.CloseClipboard()


def set_clipboard_text(text: str) -> bool:
    buf = ctypes.create_unicode_buffer(text)
    size = ctypes.sizeof(buf)
    hmem = kernel32.GlobalAlloc(GMEM_MOVEABLE, size)
    if not hmem:
        return False

    ptr = kernel32.GlobalLock(hmem)
    if not ptr:
        kernel32.GlobalFree(hmem)
        return False
    ctypes.memmove(ptr, buf, size)
    kernel32.GlobalUnlock(hmem)

    if not _open_clipboard():
        kernel32.GlobalFree(hmem)
        return False

    try:
        user32.EmptyClipboard()
        if not user32.SetClipboardData(CF_UNICODETEXT, hmem):
            kernel32.GlobalFree(hmem)
            return False
        # Ownership transfers to Windows on success; do not free hmem.
        return True
    finally:
        user32.CloseClipboard()


def extract_imdb_id(text: str) -> str | None:
    stripped = text.strip()
    match = IMDB_PATTERN.match(stripped)
    return match.group(1).lower() if match else None


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Watch Windows clipboard for IMDb URLs and extract their IDs."
    )
    parser.add_argument(
        "--no-copy",
        action="store_true",
        help="Print extracted IDs only without replacing the clipboard.",
    )
    args = parser.parse_args()

    mode = "print-only" if args.no_copy else "auto-copy"
    print(f"Watching clipboard for IMDb links ({mode})... Press Ctrl+C to stop.\n")

    # Seed with current sequence so an old URL already in clipboard doesn't fire on launch
    last_seq = user32.GetClipboardSequenceNumber()

    try:
        while True:
            seq = user32.GetClipboardSequenceNumber()
            if seq != last_seq:
                last_seq = seq
                content = get_clipboard_text()
                if content:
                    imdb_id = extract_imdb_id(content)
                    if imdb_id:
                        if args.no_copy:
                            print(f"[ID] {imdb_id}")
                        elif set_clipboard_text(imdb_id):
                            last_seq = user32.GetClipboardSequenceNumber()
                            print(f"[Copied] {imdb_id}")
                        else:
                            print(f"[ID] {imdb_id} (clipboard busy; copy failed)")
            time.sleep(0.35)
    except KeyboardInterrupt:
        print("\nStopped.")
        return 0


if __name__ == "__main__":
    raise SystemExit(main())