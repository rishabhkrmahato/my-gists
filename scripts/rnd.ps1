<#
.SYNOPSIS
    Generates a short timestamped random filename token (yyMMdd_xxxx) and copies it.
#>

$em = [char]0x2014

if ($args.Count -eq 1 -and $args[0] -match '^(-h|--help|-help|/\?|-\?)$') {
    Write-Host @"

=== rnd $em Random Timestamped Filename Token ===
  rnd          Generate yyMMdd_xxxx, copy to clipboard, and print it
  rnd -h       Show this help menu

"@ -ForegroundColor Cyan
    return
}

$n = "$(Get-Date -Format yyMMdd)_$([guid]::NewGuid().ToString('N').Substring(0, 4))"
try {
    Set-Clipboard -Value $n
} catch {
    Write-Warning "Clipboard copy failed: $($_.Exception.Message)"
}
Write-Output $n
