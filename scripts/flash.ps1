<#
.SYNOPSIS
    Instant timestamped Flash Thoughts capture & AI cleanup bundler.
.DESCRIPTION
    Standalone CLI for PS 5.1, PS 7+, and CMD (via flash.cmd).
    Flags are ONLY recognized as a single argument; multi-word input is always
    saved verbatim so flags like -o or --dark-mode inside notes never collide.
#>

$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
$utf8Read  = [System.Text.Encoding]::UTF8
$prevInputEncoding  = $null
$prevOutputEncoding = $null
try { $prevInputEncoding  = [Console]::InputEncoding  } catch {}
try { $prevOutputEncoding = [Console]::OutputEncoding } catch {}

try {
    try { [Console]::InputEncoding  = $utf8NoBom } catch {}
    try { [Console]::OutputEncoding = $utf8NoBom } catch {}

    $em = [char]0x2014
    $dir = if (-not [string]::IsNullOrWhiteSpace($env:FLASH_DIR)) {
        $env:FLASH_DIR.Trim()
    } else {
        Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'FlashThoughts'
    }
    $flash  = Join-Path $dir 'flash.txt'
    $backup = Join-Path $dir 'flash.bak'
    $master = Join-Path $dir 'master-ideas.md'

    function Show-FlashHelp {
        Write-Host @"

=== Flash Thoughts (flash) $em Quick Guide ===
  flash <idea>     Save a timestamped thought to flash.txt
  flash            Show the last 10 flash thoughts
  flash -i         Interactive multi-line capture (empty line saves)
  flash -p         Save current clipboard text (supports multi-line)
  flash -o         Open flash.txt (VS Code / Notepad++ / Notepad)
  flash -m         Open master-ideas.md
  flash -ai        Copy AI merge prompt + both files to clipboard
  flash -clear     Backup to flash.bak & empty flash.txt (asks y/N)
  flash -n <text>  Force-save text verbatim (e.g. 'flash -n -o')
  flash -h         Show this help menu

Tip: Use -i, -p, or Ctrl+Alt+F for multi-line notes or ( ) % & $.

"@ -ForegroundColor Cyan
    }

    function Open-NoteFile {
        param([string]$Path)
        $q = '"' + $Path + '"'
        $codeCmd    = Get-Command 'code' -ErrorAction SilentlyContinue
        $nppCmd     = Get-Command 'notepad++' -ErrorAction SilentlyContinue
        $nppDefault = 'C:\Program Files\Notepad++\notepad++.exe'
        if ($codeCmd) {
            Start-Process -FilePath $codeCmd.Source -ArgumentList $q -WindowStyle Hidden
        } elseif ($nppCmd) {
            Start-Process -FilePath $nppCmd.Source -ArgumentList $q
        } elseif (Test-Path -LiteralPath $nppDefault -PathType Leaf) {
            Start-Process -FilePath $nppDefault -ArgumentList $q
        } else {
            Start-Process -FilePath 'notepad.exe' -ArgumentList $q
        }
    }

    function Read-RedirectedStdin {
        $inStream = [Console]::OpenStandardInput()
        $ms = New-Object System.IO.MemoryStream
        try {
            $inStream.CopyTo($ms)
            $bytes = $ms.ToArray()
        } finally { $ms.Dispose() }
        if ($bytes.Length -eq 0) { return '' }
        $off = if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) { 3 } else { 0 }
        try {
            $text = ([System.Text.UTF8Encoding]::new($false, $true)).GetString($bytes, $off, $bytes.Length - $off)
        } catch {
            $enc = if ($null -ne $prevInputEncoding) { $prevInputEncoding } else { [System.Text.Encoding]::Default }
            $text = $enc.GetString($bytes)
        }
        return $text.TrimStart([char]0xFEFF)
    }

    function Add-FlashEntry {
        param([string]$RawText)
        if ($null -eq $RawText) { $RawText = '' }
        $RawText = $RawText.TrimStart([char]0xFEFF)
        if ([string]::IsNullOrWhiteSpace($RawText)) {
            Write-Warning 'Nothing to save.'
            return
        }

        $normalized = $RawText -replace "\r\n?", "`n"
        $allLines   = $normalized.Split("`n")
        $start = 0
        while ($start -lt $allLines.Length -and [string]::IsNullOrWhiteSpace($allLines[$start])) { $start++ }
        $end = $allLines.Length - 1
        while ($end -ge $start -and [string]::IsNullOrWhiteSpace($allLines[$end])) { $end-- }
        if ($start -gt $end) {
            Write-Warning 'Nothing to save.'
            return
        }

        $nl = [Environment]::NewLine
        $ts = Get-Date -Format 'dd-MM-yyyy HH:mm'
        $out = New-Object System.Collections.Generic.List[string]
        $out.Add("[$ts] $($allLines[$start].Trim())")
        for ($i = $start + 1; $i -le $end; $i++) {
            $out.Add("  $($allLines[$i].TrimEnd())")
        }

        $prefix = ''
        if (Test-Path -LiteralPath $flash -PathType Leaf) {
            $fs = [System.IO.File]::OpenRead($flash)
            try {
                if ($fs.Length -gt 0) {
                    $fs.Seek(-1, [System.IO.SeekOrigin]::End) | Out-Null
                    if ($fs.ReadByte() -ne 10) { $prefix = $nl }
                }
            } finally {
                $fs.Dispose()
            }
        }

        $payload = $prefix + ($out -join $nl) + $nl
        [System.IO.File]::AppendAllText($flash, $payload, $utf8NoBom)
        Write-Host "Saved [$ts]" -ForegroundColor Green
    }

    # Help check before creating storage directory/files
    if ($args.Count -eq 1 -and $args[0] -match '^(-h|--help|-help|/\?|-\?)$') {
        Show-FlashHelp
        return
    }

    if (-not (Test-Path -LiteralPath $dir))    { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    if (-not (Test-Path -LiteralPath $flash))  { [System.IO.File]::WriteAllText($flash,  '', $utf8NoBom) }
    if (-not (Test-Path -LiteralPath $master)) { [System.IO.File]::WriteAllText($master, '', $utf8NoBom) }

    if ($args.Count -eq 0) {
        $pipeInput = $null
        if ($MyInvocation.ExpectingInput) {
            # Look up $input dynamically so PS 5.1 -File does not pre-drain stdin before Read-RedirectedStdin
            $rawPipe = $ExecutionContext.SessionState.PSVariable.GetValue('input')
            if ($null -ne $rawPipe) {
                $pipeItems = @($rawPipe | ForEach-Object { "$_" })
                if ($pipeItems.Count -gt 0) { $pipeInput = $pipeItems -join "`n" }
            }
        }
        if ($null -ne $pipeInput) {
            Add-FlashEntry $pipeInput
            return
        }
        if ([Console]::IsInputRedirected) {
            Add-FlashEntry (Read-RedirectedStdin)
            return
        }
        if ($MyInvocation.ExpectingInput) {
            Add-FlashEntry ''
            return
        }

        Write-Host "`n--- Latest Flash Thoughts ---" -ForegroundColor Cyan
        $entries = New-Object System.Collections.Generic.List[object]
        $current = $null
        foreach ($line in [System.IO.File]::ReadAllLines($flash, $utf8Read)) {
            if ($line -match '^\[\d{2}-\d{2}-\d{4} \d{2}:\d{2}\]') {
                if ($null -ne $current) { $entries.Add($current) }
                $current = New-Object System.Collections.Generic.List[string]
                $current.Add($line)
            } elseif ($null -ne $current) {
                $current.Add($line)
            } elseif (-not [string]::IsNullOrWhiteSpace($line)) {
                $current = New-Object System.Collections.Generic.List[string]
                $current.Add($line)
            }
        }
        if ($null -ne $current) { $entries.Add($current) }

        if ($entries.Count -eq 0) {
            Write-Host "(empty $em run 'flash <idea>' to jot one down)" -ForegroundColor DarkGray
        } else {
            $startIdx = [Math]::Max(0, $entries.Count - 10)
            for ($i = $startIdx; $i -lt $entries.Count; $i++) {
                $entryLines = $entries[$i]
                $lastNonBlank = $entryLines.Count - 1
                while ($lastNonBlank -ge 0 -and [string]::IsNullOrWhiteSpace($entryLines[$lastNonBlank])) {
                    $lastNonBlank--
                }
                for ($j = 0; $j -le $lastNonBlank; $j++) {
                    Write-Host $entryLines[$j]
                }
            }
        }
        return
    }

    if ($args.Count -eq 1) {
        if ($args[0] -eq '-n') {
            Write-Warning 'Nothing to save.'
            return
        }
        switch -Regex ($args[0]) {
            '^-o$' { Open-NoteFile -Path $flash;  return }
            '^-m$' { Open-NoteFile -Path $master; return }
            '^-i$' {
                Write-Host 'Enter multi-line thought (empty line to save, Ctrl+C to cancel):' -ForegroundColor Cyan
                $buf = New-Object System.Collections.Generic.List[string]
                $cancelled = $false
                while ($true) {
                    $line = $null
                    try {
                        $line = Read-Host
                    } catch {
                        $cancelled = $true
                        break
                    }
                    if ($null -eq $line) {
                        $cancelled = $true
                        break
                    }
                    if ($line -eq '') { break }
                    $buf.Add($line)
                }
                if ($cancelled) {
                    Write-Host 'Cancelled.' -ForegroundColor Yellow
                    return
                }
                Add-FlashEntry ($buf -join "`n")
                return
            }
            '^-p$' {
                $clip = ''
                try {
                    $clip = Get-Clipboard -Raw
                } catch {
                    Write-Warning "Clipboard read failed: $($_.Exception.Message)"
                    return
                }
                if ([string]::IsNullOrWhiteSpace($clip)) {
                    Write-Warning 'Clipboard is empty.'
                    return
                }
                Add-FlashEntry $clip
                return
            }
            '^-clear$' {
                $existing = [System.IO.File]::ReadAllText($flash, $utf8Read)
                if ([string]::IsNullOrWhiteSpace($existing)) {
                    Write-Host 'flash.txt is already empty.' -ForegroundColor DarkGray
                    return
                }
                $resp = $null
                try { $resp = Read-Host 'Wipe flash.txt? (y/N)' } catch { $resp = $null }
                if ($null -eq $resp) {
                    Write-Host 'Aborted.' -ForegroundColor Yellow
                    return
                }
                $confirm = $resp.Trim([char]0xFEFF, ' ', "`t")
                if ($confirm -match '^y(es)?$') {
                    [System.IO.File]::Copy($flash, $backup, $true)
                    [System.IO.File]::WriteAllText($flash, '', $utf8NoBom)
                    Write-Host 'flash.txt cleared (backup saved to flash.bak).' -ForegroundColor Yellow
                } else {
                    Write-Host 'Aborted.' -ForegroundColor Yellow
                }
                return
            }
            '^-ai$' {
                $flashText = [System.IO.File]::ReadAllText($flash, $utf8Read).Trim()
                if ([string]::IsNullOrWhiteSpace($flashText)) {
                    Write-Warning 'Nothing in flash.txt to merge.'
                    return
                }
                $masterText = [System.IO.File]::ReadAllText($master, $utf8Read).Trim()
                if (-not $masterText) { $masterText = '(empty)' }

                $nl = [Environment]::NewLine
                $bundle = @'
Merge my new flash thoughts into my Master Ideas list.
Rules:
1. Deduplicate exact and semantic repeats.
2. Place each new item into the cleanest existing category (or add a category only if truly needed).
3. Keep checkboxes [ ] and preserve original intent concisely without losing technical specifics.
4. Output ONLY the complete updated master-ideas.md inside one clean 4+ backtick outer code fence (````markdown ... ````) so inner triple-backtick snippets never break, followed by a 3-bullet summary of what was added/merged.

=== CURRENT MASTER-IDEAS.MD ===
'@ + $nl + $masterText + $nl + $nl + @'
=== NEW PC FLASH THOUGHTS ===
'@ + $nl + $flashText + $nl + $nl + @'
=== NEW MOBILE / EXTRA NOTES (paste below if any) ===
'@
                try {
                    Set-Clipboard -Value $bundle
                    Write-Host 'AI cleanup bundle copied! Paste into AI (+ mobile/extra notes if any).' -ForegroundColor Cyan
                } catch {
                    Write-Warning "Clipboard copy failed: $($_.Exception.Message)"
                }
                return
            }
        }
    }

    # Literal note capture (strip optional '-n' escape prefix)
    $noteParts = if ($args[0] -eq '-n' -and $args.Count -gt 1) { $args[1..($args.Count - 1)] } else { $args }
    $noteText  = ($noteParts | ForEach-Object { "$_" }) -join ' '
    Add-FlashEntry $noteText
} finally {
    if ($null -ne $prevInputEncoding)  { try { [Console]::InputEncoding  = $prevInputEncoding  } catch {} }
    if ($null -ne $prevOutputEncoding) { try { [Console]::OutputEncoding = $prevOutputEncoding } catch {} }
}
