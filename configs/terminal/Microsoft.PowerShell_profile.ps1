# Interactive-only terminal UI (skip when redirected by scripts/tools)
$isInteractiveTty = ($Host.Name -eq 'ConsoleHost') -and (-not [Console]::IsInputRedirected) -and (-not [Console]::IsOutputRedirected)
if ($isInteractiveTty) {
    if (Get-Module -ListAvailable PSReadLine) {
        Import-Module PSReadLine -ErrorAction SilentlyContinue
        $psrl = Get-Module PSReadLine
        if ($psrl -and $psrl.Version -ge [version]'2.2.0') {
            Set-PSReadLineOption -PredictionSource History
            Set-PSReadLineOption -PredictionViewStyle InlineView
            Set-PSReadLineOption -Colors @{ InlinePrediction = '#52525b' }
        }
        Set-PSReadLineOption -HistorySearchCursorMovesToEnd
        Set-PSReadLineOption -BellStyle None

        Set-PSReadLineKeyHandler -Key UpArrow -Function HistorySearchBackward
        Set-PSReadLineKeyHandler -Key DownArrow -Function HistorySearchForward
        Set-PSReadLineKeyHandler -Key Tab -Function MenuComplete
        Set-PSReadLineKeyHandler -Key Ctrl+d -Function DeleteCharOrExit
    }

    # Emit OSC 9;9 so Windows Terminal split panes and new tabs inherit the current directory
    function Invoke-Starship-PreCommand {
        $loc = $executionContext.SessionState.Path.CurrentLocation
        if ($loc.Provider.Name -eq 'FileSystem') {
            [Console]::Write("$([char]27)]9;9;`"$($loc.ProviderPath)`"$([char]7)")
        }
    }

    if (Get-Command starship -ErrorAction SilentlyContinue) {
        Invoke-Expression (&starship init powershell --print-full-init | Out-String)
    }
}

# Clipboard/argument URL slugifier
function slug {
    $t = if ($args.Count) { ($args | ForEach-Object { $_ }) -join ' ' } elseif ($MyInvocation.ExpectingInput) { ($input | ForEach-Object { $_ }) -join ' ' } else { Get-Clipboard -Raw }
    $s = if ($t) { ($t.Normalize([Text.NormalizationForm]::FormKD) -replace '[\p{Mn}\p{Cf}]' -replace '[''\u2018\u2019]' -replace '&+', ' and ' -replace '%+', ' percent ' -replace '\$+', ' dollar ' -replace '[^a-z0-9]+', '-').Trim('-').ToLowerInvariant() }
    if ($s) { Set-Clipboard -Value $s; $s } else { Write-Warning 'Nothing to slugify.' }
}