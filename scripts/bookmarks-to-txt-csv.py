#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Rishabh Kumar Mahato (rishabhkrm) | https://github.com/rishabhkrmahato/my-gists
"""
Browser Bookmarks HTML -> TXT & CSV Converter (Zero Dependencies)

Works with standard Netscape bookmark HTML exports from Chrome, Edge,
Firefox, Brave, Vivaldi, Opera, and Safari.

Outputs next to the input file:
  - <name>.txt  (one bookmark per line, with folder path)
  - <name>.csv  (UTF-8 with BOM so Microsoft Excel renders Unicode/emojis cleanly)
"""

from __future__ import annotations

import csv
import sys
from datetime import datetime, timezone
from html.parser import HTMLParser
from pathlib import Path


class BookmarkParser(HTMLParser):
    """Parses Netscape Bookmark HTML while preserving folder paths and dates."""

    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.bookmarks: list[tuple[str, str, str, str]] = []
        self._folder_stack: list[str] = []
        self._dl_pushed_folder: list[bool] = []
        self._pending_folder: str | None = None

        self._in_h3 = False
        self._in_a = False
        self._current_href = ""
        self._current_date = ""
        self._text_chunks: list[str] = []

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        tag = tag.lower()
        attr_map = {k.lower(): (v or "") for k, v in attrs}

        if tag == "dl":
            if self._pending_folder is not None:
                self._folder_stack.append(self._pending_folder)
                self._pending_folder = None
                self._dl_pushed_folder.append(True)
            else:
                self._dl_pushed_folder.append(False)

        elif tag == "h3":
            self._in_h3 = True
            self._text_chunks = []

        elif tag == "a":
            self._pending_folder = None
            href = attr_map.get("href", "").strip()
            if href:
                self._in_a = True
                self._current_href = href
                self._current_date = format_timestamp(attr_map.get("add_date", ""))
                self._text_chunks = []

    def handle_data(self, data: str) -> None:
        if self._in_h3 or self._in_a:
            self._text_chunks.append(data)

    def handle_endtag(self, tag: str) -> None:
        tag = tag.lower()

        if tag == "h3" and self._in_h3:
            folder_name = " ".join("".join(self._text_chunks).split())
            self._pending_folder = folder_name or "Untitled Folder"
            self._in_h3 = False
            self._text_chunks = []

        elif tag == "a" and self._in_a:
            title = " ".join("".join(self._text_chunks).split()) or "(Untitled)"
            folder_path = " / ".join(self._folder_stack)
            self.bookmarks.append(
                (folder_path, title, self._current_href, self._current_date)
            )
            self._in_a = False
            self._current_href = ""
            self._current_date = ""
            self._text_chunks = []

        elif tag == "dl" and self._dl_pushed_folder:
            if self._dl_pushed_folder.pop() and self._folder_stack:
                self._folder_stack.pop()


def format_timestamp(raw: str) -> str:
    """Convert Unix seconds, milliseconds, or microseconds timestamp to YYYY-MM-DD (UTC)."""
    raw = raw.strip()
    if not raw.isdigit():
        return ""
    ts = int(raw)
    if ts > 10**15:
        ts //= 1_000_000
    elif ts > 10**12:
        ts //= 1_000
    try:
        return datetime.fromtimestamp(ts, tz=timezone.utc).strftime("%Y-%m-%d")
    except (OSError, OverflowError, ValueError):
        return ""


def normalize_path(raw: str) -> Path:
    """Clean quotes, whitespace, and PowerShell drag-and-drop prefixes."""
    cleaned = raw.strip()
    if cleaned.startswith("& "):
        cleaned = cleaned[2:].strip()
    cleaned = cleaned.strip('"').strip("'")
    return Path(cleaned).expanduser().resolve()


def safe_output_path(input_path: Path, ext: str) -> Path:
    """Derive output path next to input without overwriting the input file."""
    candidate = input_path.with_suffix(ext)
    if candidate == input_path:
        return input_path.with_name(f"{input_path.stem}_converted{ext}")
    return candidate


def convert_bookmarks(input_path: Path) -> int:
    if not input_path.is_file():
        print(f"Error: File not found -> {input_path}")
        return 1

    try:
        html_content = input_path.read_text(encoding="utf-8", errors="replace")
    except OSError as exc:
        print(f"Error reading file: {exc}")
        return 1

    parser = BookmarkParser()
    parser.feed(html_content)
    parser.close()

    if not parser.bookmarks:
        print("No bookmarks found. Make sure this is a browser-exported HTML file.")
        return 1

    txt_path = safe_output_path(input_path, ".txt")
    csv_path = safe_output_path(input_path, ".csv")

    try:
        with txt_path.open("w", encoding="utf-8") as txt_file:
            for folder, title, url, _ in parser.bookmarks:
                prefix = f"[{folder}] " if folder else ""
                txt_file.write(f"{prefix}{title} - {url}\n")

        # utf-8-sig writes a BOM so Microsoft Excel opens Unicode/emojis cleanly
        with csv_path.open("w", encoding="utf-8-sig", newline="") as csv_file:
            writer = csv.writer(csv_file)
            writer.writerow(["Folder", "Title", "URL", "Date Added"])
            writer.writerows(parser.bookmarks)
    except PermissionError as exc:
        print(f"Error saving output (close the file if it is open in Excel): {exc}")
        return 1
    except OSError as exc:
        print(f"Error saving output: {exc}")
        return 1

    print(f"Done! Extracted {len(parser.bookmarks)} bookmarks:")
    print(f"  TXT -> {txt_path}")
    print(f"  CSV -> {csv_path}")
    return 0


def main() -> int:
    print("Browser Bookmarks HTML -> TXT & CSV Converter\n")

    if len(sys.argv) > 1:
        raw_path = " ".join(sys.argv[1:])
    else:
        try:
            raw_path = input("Path to bookmarks HTML (or drag & drop file here): ")
        except (EOFError, KeyboardInterrupt):
            print("\nCancelled.")
            return 1

    if not raw_path.strip():
        print("Error: No file path provided.")
        return 1

    return convert_bookmarks(normalize_path(raw_path))


if __name__ == "__main__":
    raise SystemExit(main())