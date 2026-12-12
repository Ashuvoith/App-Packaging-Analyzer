# Fixtures.ps1 - builds made-up Intune logs. No real app, device or user is used.
$script:AppA = '11111111-aaaa-4aaa-8aaa-111111111111'
$script:AppB = '22222222-bbbb-4bbb-8bbb-222222222222'
$script:Codes = '[{"ReturnCode":0,"Type":1},{"ReturnCode":1707,"Type":1},{"ReturnCode":3010,"Type":2},{"ReturnCode":1641,"Type":3},{"ReturnCode":1618,"Type":4}]'

function New-FakePolicy {
    param([string]$Id = $script:AppA, [string]$Name = 'Contoso Reader 1.0', [int]$Intent = 3, [string]$Detection, [string]$Setup = 'ContosoReader.msi')
    if (-not $Detection) { $Detection = ConvertTo-Json -Compress -InputObject @(@{ DetectionType = 2; DetectionText = (ConvertTo-Json -Compress -InputObject @{ Path = '%ProgramFiles%\ContosoDoesNotExist'; FileOrFolderName = 'reader.exe'; Check32BitOn64System = $false; DetectionType = 1; Operator = 0; DetectionValue = $null }) }) }
    [ordered]@{ Id = $Id; Name = $Name; Version = 1; Intent = $Intent; DetectionRule = $Detection; InstallCommandLine = "msiexec /i `"$Setup`" /qn"; UninstallCommandLine = 'msiexec /x {0} /qn'; SetUpFilePath = $Setup
        InstallEx = '{"RunAs":1,"RequiresLogon":true,"MaxRetries":3,"RetryIntervalInMinutes":5,"MaxRunTimeInMinutes":60,"DeviceRestartBehavior":2}'; ReturnCodes = $script:Codes; FlatDependencies = $null }
}

function New-FakeLog {
    # $Steps: strings. "+30" moves the clock by 30 seconds. {A} is the app ID, {B} the ID of another app.
    param([string]$Folder, [string[]]$Steps, [object[]]$Policies = @((New-FakePolicy), (New-FakePolicy -Id $script:AppB -Name 'Fabrikam Tool 2.0')), [datetime]$Start = '2026-12-10 10:00:00', [string]$File = 'AppWorkload.log', [switch]$NoPolicy)
    if (-not (Test-Path -LiteralPath $Folder)) { [void](New-Item -ItemType Directory -Path $Folder) }
    $now = $Start; $sb = New-Object Text.StringBuilder
    $all = @(); if (-not $NoPolicy) { $all += 'Get policies = ' + (ConvertTo-Json -InputObject @($Policies) -Depth 6 -Compress) }; $all += $Steps
    foreach ($s in $all) {
        if ($s -match '^\+(\d+)$') { $now = $now.AddSeconds([int]$Matches[1]); continue }
        $now = $now.AddSeconds(1); $type = 1; if ($s -like '!*') { $type = 3; $s = $s.Substring(1) }
        $msg = $s.Replace('{A}', $script:AppA).Replace('{B}', $script:AppB)
        $c = [Globalization.CultureInfo]::InvariantCulture
        [void]$sb.Append("<![LOG[$msg]LOG]!><time=`"$($now.ToString('HH:mm:ss.fffffff', $c))`" date=`"$($now.ToString('M-d-yyyy', $c))`" component=`"AppWorkload`" context=`"`" type=`"$type`" thread=`"12`" file=`"`">`r`n")
    }
    [IO.File]::AppendAllText((Join-Path $Folder $File), $sb.ToString(), (New-Object Text.UTF8Encoding $false))
    return $now
}

$script:Begin = @(
    '[Win32App][V3Processor] Processing subgraph with app ids: {A}'
    '[Win32App][DetectionActionHandler] Detection for policy with id: {A} resulted in action status: Success and detection state: NotDetected.'
    '[Win32App][ApplicabilityActionHandler] Applicability check for policy with id: {A} resulted in action status: Success and applicability state: Applicable.'
)
$script:Run = @('[Win32App][GRSManager] Reset GRS value for app: {A} and user: 00000000-0000-0000-0000-000000000000.', '+20', '[Win32App] ===Step=== Execute retry 0', '[Win32App] Installer process timeout milliseconds: 3600000.', '+60')
$script:NotFound = '[Win32App] Exitcode is defined as success but it actually failed according to detection result'
$script:Found = '[Win32App][DetectionActionHandler] Detection for policy with id: {A} resulted in action status: Success and detection state: Detected.'
$script:Failed = '[Win32App][ExecutionActionHandler] Handler completed with action status: Failed.'
# Download with Delivery Optimization, wording of a real IntuneManagementExtension.log. The app ID is only in the file ID.
$script:Job = '33333333-cccc-4ccc-8ccc-333333333333'
$script:DoStart = @("DO Job Id = $Job ", "Add File to the Job, File Id: 501FCB7D-A970-4E34-A753-4B48FE5D8BEF_x-intunewin-bin_{A}_1", "Starting job $Job...", "...job $Job started", 'Waiting 1800000 ms for 1 jobs to complete')
$script:DoEnd = @("JobTransferred callback for job = $Job", "Completing job $Job", 'Notified DO Service the job is complete.', '[Win32App][Win32AppDownloadExecutor] Execution completed with action status: Success, enforcement state: InProgressDownloadCompleted, error code: , and download running in background: False.')

# SIG # Begin signature block
# MIIHIQYJKoZIhvcNAQcCoIIHEjCCBw4CAQExDzANBglghkgBZQMEAgEFADB5Bgor
# BgEEAYI3AgEEoGswaTA0BgorBgEEAYI3AgEeMCYCAwEAAAQQH8w7YFlLCE63JNLG
# KX7zUQIBAAIBAAIBAAIBAAIBADAxMA0GCWCGSAFlAwQCAQUABCDPeHL9gUuxyx2v
# UlzJYluSVZ8alhAVgDhXndnIazcGe6CCBBAwggQMMIICdKADAgECAggpgRmsIonq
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
# BCAPyo7TxJkBkYY4MGLmobUi4kA5NoOvASpVuwpBXTDgZTANBgkqhkiG9w0BAQEF
# AASCAYC1Lul6ZPSjR7+F0IkCKcO1+Y4X6jZsj4xwD3XafPDcarcfsjx3dH9+ymBC
# +jQ+EOZasEmn3dRgN3L5skHs618LydIkGYh55FletPKI2D7WlqAWyhhySNIR2pr3
# o9wMtP1wBOFkfV21ELPBdukyxYeaBMgrP1f83kw2FM0IyQSHtCozqWv2z6U7plH5
# nrSi0W5Y74DPMFPXBK7HhCUgUfdicIuM+ZvJ0Nb3PY4Ns4U5XbrVXFAPWmC6r+IL
# MlzgmUS0IPhJx5mnjODj7XpmqLb5CvsD8woHo8aUDBfcr9RHq7HYa/SptVJypMWC
# tygWbO2jdMIO5Bph+S3gkVRplvejA+Zjkg3MvfE8KGxi/TEuBcBqkAuY3qVLIsmc
# huxY4kQgriKEX5vJyhQ6ALjQmx5TdgpLeCxGLaeq9fMvssqf+TzEYpp/VXjlcZPs
# LBzTqdbaswMXDLmS+2QFJmQUOuT1osFHzMs9v8ZmI1RpbqIPGmvpdsl+AihhWMTQ
# 3flINN0=
# SIG # End signature block
