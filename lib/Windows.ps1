# Windows.ps1 - the question at the start and the second window.
# Two windows: the live window writes the picked app into a small file in the profile of the user, the analysis window reads it.

function Select-View {
    # Returns View (Live, App, Both, Quit) and Name.
    Write-Host ''; Write-Host '  What do you want to do?' -ForegroundColor Cyan
    Write-Host '  1 = Live: see every app that Intune installs on this device'
    Write-Host '  2 = One app: type its name and watch it'
    Write-Host '  3 = Both, in two windows'
    $a = (Read-Host '  Number or app name (Enter = 3, Q = quit)').Trim()
    $view = switch ($a) { '' { 'Both' } '1' { 'Live' } '2' { 'App' } '3' { 'Both' } 'q' { 'Quit' } default { 'App' } }
    return [pscustomobject]@{ View = $view; Name = $(if ($a -notin '', '1', '2', '3', 'q') { $a }) }
}

function Set-WindowTitle { param([string]$Text) try { $Host.UI.RawUI.WindowTitle = $Text } catch { Write-Verbose 'No window title.' } }

function ConvertTo-ScriptCall {
    # Builds the PowerShell command that starts the tool again with the same options.
    param([string]$Script, [Collections.IDictionary]$Options)
    $quote = { param($x) "'" + [Management.Automation.Language.CodeGeneration]::EscapeSingleQuotedStringContent("$x") + "'" }
    $t = "& $(& $quote $Script)"
    foreach ($k in ($Options.Keys | Sort-Object)) {
        $v = $Options[$k]
        if ($v -is [switch] -or $v -is [bool]) { if ($v) { $t += " -$k" } }
        elseif ($v -is [array]) { if ($v.Count) { $t += " -$k " + (@($v | ForEach-Object { & $quote $_ }) -join ',') } }
        elseif ("$v" -ne '') { $t += " -$k $(& $quote $v)" }
    }
    return $t
}

function New-AnalysisWindow {
    # Opens the second window with the same rights as this one.
    param([string]$Script, [Collections.IDictionary]$Bound, [string]$PickFile, [string]$Name)
    $o = @{}; foreach ($k in $Bound.Keys) { if ($k -notin 'AppName', 'View', 'PickFile', 'Once', 'ShowDatabase') { $o[$k] = $Bound[$k] } }
    $o.View = 'App'; $o.PickFile = $PickFile; if ($Name) { $o.AppName = $Name }
    $exe = (Get-Process -Id $PID).Path
    return Start-Process -FilePath $exe -ArgumentList ('-NoProfile -Command ' + (ConvertTo-NativeArgument (ConvertTo-ScriptCall $Script $o))) -PassThru
}

function Send-Pick {
    param([string]$File, [string]$Text)
    $d = Split-Path $File; if (-not (Test-Path -LiteralPath $d)) { [void](New-Item -ItemType Directory -Path $d -Force) }
    [IO.File]::WriteAllText("$File.new", $Text)
    Move-Item -LiteralPath "$File.new" -Destination $File -Force
}

function Receive-Pick {
    # Returns the app picked in the live window, or nothing. The text is only used to search for an app.
    param([string]$File)
    if (-not $File -or -not (Test-Path -LiteralPath $File)) { return }
    try { $t = [IO.File]::ReadAllText($File); Remove-Item -LiteralPath $File -Force -ErrorAction Stop } catch { return }
    $t = ($t -replace '[^\x20-\x7E\xA0-\uFFFD]', '').Trim(); if ($t.Length -gt 100) { $t = $t.Substring(0, 100) }
    return $t
}

function Read-AppName {
    # Asks for an app in the analysis window. A pick in the live window answers the question too.
    param($Live, [string]$PickFile)
    Write-Host ''; Write-Host '  App name or part of it.  L + name = everything the app changed' -ForegroundColor Cyan
    Write-Host '  T = track own setup  C = Copilot  ? = known errors  Q = quit' -ForegroundColor Cyan
    if ($PickFile) { Write-Host '  Or type a number, or L and a number, in the live window.' -ForegroundColor DarkGray }
    if (-not (Test-Keyboard)) { return (Read-Host '  >') }
    $Live.Typed = ''; [Console]::Write('  > ')
    while ($true) {
        $p = Receive-Pick $PickFile; if ($p) { Write-Host '(picked in the live window)' -ForegroundColor DarkGray; return $p }
        while ([Console]::KeyAvailable) {
            $r = Add-LiveKey $Live ([Console]::ReadKey($true))
            if ($r) { Write-Host ''; if ($r.Text) { return $r.Text }; [Console]::Write('  > '); continue }
            [Console]::Write("`r  > $($Live.Typed.PadRight(62))`r  > $($Live.Typed)")
        }
        Start-Sleep -Milliseconds 100
    }
}

# SIG # Begin signature block
# MIIHIQYJKoZIhvcNAQcCoIIHEjCCBw4CAQExDzANBglghkgBZQMEAgEFADB5Bgor
# BgEEAYI3AgEEoGswaTA0BgorBgEEAYI3AgEeMCYCAwEAAAQQH8w7YFlLCE63JNLG
# KX7zUQIBAAIBAAIBAAIBAAIBADAxMA0GCWCGSAFlAwQCAQUABCDaXsEf1JqZJRUM
# pzRd7mAtqRLFESnQY1vhmAWPsF5RJaCCBBAwggQMMIICdKADAgECAggpgRmsIonq
# FDANBgkqhkiG9w0BAQsFADApMScwJQYDVQQDEx5JbnR1bmUgQXBwIFdhdGNoIChz
# ZWxmLXNpZ25lZCkwHhcNMjYxMjExMTI1NjI4WhcNMzExMjEyMTI1NjI4WjApMScw
# JQYDVQQDEx5JbnR1bmUgQXBwIFdhdGNoIChzZWxmLXNpZ25lZCkwggGiMA0GCSqG
# SIb3DQEBAQUAA4IBjwAwggGKAoIBgQDF1//uQb68/NhcpniPnsp8eVJJcmftK18l
# UMTE4TpmkCm1vhxpqZwaAT1rIfOgKJaSqGmd1blhimS3AZ2ZrLjCV3rit33MEaJo
# 4tC2QJE1fYW8Q/LjqkxtsdTPmNJk8dvSnigwA/dwCwgWmXoY+ffMZcV9vlR7vyzG
# oSKuVHOur5QtwC6000lsfB4nVGMrTr5dpVHIzqQE/YUkjeWUg1DJ/ktRzNrItJXM
# dZCuUMGGMWhXHa3AUETvQL/fCJ9wjy8Xh3DDkMuKti5OLoLHmMSJ/FDBdgSymeM/
# CfpbuDTXcXlTO2MezqlvN1wNfpkzt1sJyRWDB7sDF9Ec2KkJzXDLlVP5UfsUwzfq
# F3ifR2JeS4v7aYZmk8wNCOm9IF6L4H3+2B40GCtTMVqFTZ3Qf1f/cukwnO93QSQa
# MMPwSh19CLias68VwXWKnUk4lCGq14wFzTJeF9ed7SpkqrbAm5BkDQnUfPFcfaol
# pUDg9h62khvid22rQk8b8XJO9tK9dJkCAwEAAaM4MDYwDAYDVR0TAQH/BAIwADAO
# BgNVHQ8BAf8EBAMCB4AwFgYDVR0lAQH/BAwwCgYIKwYBBQUHAwMwDQYJKoZIhvcN
# AQELBQADggGBALBnOpA5YEG5/5YM7VRQxDcYDB10el9c64gnmqGbbndW8jY+FVRS
# KQ6RdBb1fspiw0L9hcOmfsJO0NXiU9bPd9DIiIZNl7/9uoEUUMJKx3p7NRSF7NKE
# kzSw56SC9kioeYx46S9UZym+krCiiEFVFg8hl8tjln4IHVo+J/eeY8yjj284i40t
# 2dHQNSu+EwI6nl+KwPA8HfzdvBeg+rhWVRNTgmjJyZ3GrwB6piYl4pb4tQ3TO7n/
# MdzgMmCYbba3gzEuyeLvfIVPvgfN1ra04bwAGaElPDJ5idZaVAcTswsi7LRPDYFV
# 8jfiIVWPQ2vltZHZbkP2ezFQYOjPUxAvlSajb6xK9Sowb4F55fosIYMw11mrFrYo
# L8CL1XEigvpjfg12aiEJbNZGJZGrk+o5doz8gjY+RkKYuWGDhjsIthW8Lv0Dd4V1
# FQc8t6f5xnTiDKLErOT6zoQGEZU/i1pviW1QbEjzKC3ZSW3Ls7BuqMcp3zLWFmGX
# YL0deHrkgewN7jGCAmcwggJjAgEBMDUwKTEnMCUGA1UEAxMeSW50dW5lIEFwcCBX
# YXRjaCAoc2VsZi1zaWduZWQpAggpgRmsIonqFDANBglghkgBZQMEAgEFAKCBhDAY
# BgorBgEEAYI3AgEMMQowCKACgAChAoAAMBkGCSqGSIb3DQEJAzEMBgorBgEEAYI3
# AgEEMBwGCisGAQQBgjcCAQsxDjAMBgorBgEEAYI3AgEVMC8GCSqGSIb3DQEJBDEi
# BCD3n61wUOPuEYboy8SaeVDLZ+OttNA6p0OmL2iOSZAIlTANBgkqhkiG9w0BAQEF
# AASCAYArtKYE5FoghPU2E7zsI/iJO9z8cBnHHVi4TU213ERUzxjyoAQLjLo8fEBu
# vrSvy25cdxFLHutz70qOlYsPGabqAiLNInhO7oz3r7VgsFtZ//R7JcXn75J7cGBz
# uaxzFDpvhemq9242lDb7iPlxffuNipOcQA4DszYc/cqvN0I78xi18gkJKLIf2ngC
# hBUamvKYCRsFdIZT8eyfRePIotkHyY0YD5HEuVzyldYUJB23C3NuVVWwiOt4vCkn
# Z++NsHnKNCiv3s0dRMih8cv/C5DQJ59dQK55r2hvS5FTEU14FA0MkzyH+i4ld++a
# TB+RGBY7WkDXPt7yDQzz7jhj7AWn3nZVGR7wK9BClYhJrJGymbNJ8D9T+0GkuZhm
# kgwdf4HxLkpjEv4aJHTfRjyb+8Adgp1AGKk/ELft6Jed/tetyOpRQcXnYtq8BKL6
# 07d4A50w2eRxrBtVmzmTHQ1hnmZsJLc1f6wcOOc2Ocuj7ko6WE5CmYyB4G0BWG8g
# 0GFgT9I=
# SIG # End signature block
