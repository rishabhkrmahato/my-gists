<#
.SYNOPSIS
    Converts arguments, pipeline text, or clipboard contents into a clean URL slug.
.DESCRIPTION
    Universal PS 5.1 + PS 7+ utility. Copies the resulting slug to the clipboard
    and writes it to stdout. Never overwrites the clipboard on empty input.
#>

$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
$prevInputEncoding  = $null
$prevOutputEncoding = $null
try { $prevInputEncoding  = [Console]::InputEncoding  } catch {}
try { $prevOutputEncoding = [Console]::OutputEncoding } catch {}

try {
    try { [Console]::InputEncoding  = $utf8NoBom } catch {}
    try { [Console]::OutputEncoding = $utf8NoBom } catch {}

    $em = [char]0x2014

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

    if ($args.Count -eq 1 -and $args[0] -match '^(-h|--help|-help|/\?|-\?)$') {
        Write-Host @"

=== slug $em URL Slug Generator ===
  slug Hello World!        Slugify arguments and copy to clipboard
  "Hello World" | slug     Slugify pipeline input and copy to clipboard
  slug                     Slugify current clipboard text

Tip: Clipboard mode (slug) or piping ("text" | slug) avoids CMD % and & mangling.

"@ -ForegroundColor Cyan
        return
    }

    $raw = if ($args.Count -gt 0) {
        ($args | ForEach-Object { "$_" }) -join ' '
    } else {
        $pipeInput = $null
        if ($MyInvocation.ExpectingInput) {
            # Look up $input dynamically so PS 5.1 -File does not pre-drain stdin before Read-RedirectedStdin
            $rawPipe = $ExecutionContext.SessionState.PSVariable.GetValue('input')
            if ($null -ne $rawPipe) {
                $pipeItems = @($rawPipe | ForEach-Object { "$_" })
                if ($pipeItems.Count -gt 0) { $pipeInput = $pipeItems -join ' ' }
            }
        }
        if ($null -ne $pipeInput) {
            $pipeInput
        } elseif ([Console]::IsInputRedirected) {
            Read-RedirectedStdin
        } elseif ($MyInvocation.ExpectingInput) {
            ''
        } else {
            try { Get-Clipboard -Raw } catch { Write-Warning "Clipboard read failed: $($_.Exception.Message)"; '' }
        }
    }

    if ([string]::IsNullOrWhiteSpace($raw)) {
        Write-Warning 'Nothing to slugify.'
        return
    }

    # Transliterate non-decomposing Latin characters before FormKD
    $transliterated = $raw `
        -creplace '[\u00DF\u1E9E]', 'ss' `
        -creplace '[\u00E6\u00C6]', 'ae' `
        -creplace '[\u0153\u0152]', 'oe' `
        -creplace '[\u00F8\u00D8]', 'o' `
        -creplace '[\u0142\u0141]', 'l' `
        -creplace '[\u0111\u0110]', 'd' `
        -creplace '[\u00F0\u00D0]', 'd' `
        -creplace '[\u00FE\u00DE]', 'th'

    $normalized = $transliterated.Normalize([System.Text.NormalizationForm]::FormKD)
    $slug = ($normalized `
        -replace '[\p{Mn}\p{Cf}]', '' `
        -replace '[''\u2018\u2019]', '' `
        -replace '&+',  ' and ' `
        -replace '%+',  ' percent ' `
        -replace '\$+', ' dollar ' `
        -replace '[^a-zA-Z0-9]+', '-'
    ).Trim('-').ToLowerInvariant()

    if ([string]::IsNullOrWhiteSpace($slug)) {
        Write-Warning 'Input produced an empty slug.'
        return
    }

    try {
        Set-Clipboard -Value $slug
    } catch {
        Write-Warning "Clipboard copy failed: $($_.Exception.Message)"
    }
    Write-Output $slug
} finally {
    if ($null -ne $prevInputEncoding)  { try { [Console]::InputEncoding  = $prevInputEncoding  } catch {} }
    if ($null -ne $prevOutputEncoding) { try { [Console]::OutputEncoding = $prevOutputEncoding } catch {} }
}
