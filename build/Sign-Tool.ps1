#Requires -Version 5.1
<#
.SYNOPSIS
    Signs all scripts of the tool again. Needed only after you changed a script.
.DESCRIPTION
    Without a parameter it creates a certificate only for this one signing. The private key is deleted afterwards.
    Nothing is added to the certificate stores of this computer. Then run Setup-IntuneAppWatch.cmd again where you use the tool.
.EXAMPLE
    .\Sign-Tool.ps1 -Thumbprint 1234...
    Uses a code signing certificate of your company from your personal certificate store.
#>
[CmdletBinding()]
param([string]$Folder = (Split-Path $PSScriptRoot), [string]$Thumbprint)

$ErrorActionPreference = 'Stop'
$x = 'Security.Cryptography.X509Certificates'
$key = $null; $cert = $null
try {
    if ($Thumbprint) { $cert = Get-Item -LiteralPath "Cert:\CurrentUser\My\$($Thumbprint -replace '\s')" }
    else {
        $key = New-Object Security.Cryptography.RSACng 3072
        $req = New-Object "$x.CertificateRequest" 'CN=Intune App Watch (self-signed)', $key, ([Security.Cryptography.HashAlgorithmName]::SHA256), ([Security.Cryptography.RSASignaturePadding]::Pkcs1)
        $oid = New-Object Security.Cryptography.OidCollection; [void]$oid.Add((New-Object Security.Cryptography.Oid '1.3.6.1.5.5.7.3.3'))
        $req.CertificateExtensions.Add((New-Object "$x.X509BasicConstraintsExtension" $false, $false, 0, $true))
        $req.CertificateExtensions.Add((New-Object "$x.X509KeyUsageExtension" ([Security.Cryptography.X509Certificates.X509KeyUsageFlags]::DigitalSignature), $true))
        $req.CertificateExtensions.Add((New-Object "$x.X509EnhancedKeyUsageExtension" $oid, $true))
        $one = $req.CreateSelfSigned([DateTimeOffset]::Now.AddDays(-1), [DateTimeOffset]::Now.AddYears(5))
        # Windows signs only with a key that it can open by name. This temporary key is deleted by Dispose() below.
        $pw = [guid]::NewGuid().ToString(); $pfx = $one.Export('Pfx', $pw); $one.Dispose()
        $cert = New-Object "$x.X509Certificate2" $pfx, $pw, 'UserKeySet'; [Array]::Clear($pfx, 0, $pfx.Length)
    }
    foreach ($f in (Get-ChildItem -LiteralPath $Folder -Filter *.ps1 -Recurse -File)) {
        $s = Set-AuthenticodeSignature -LiteralPath $f.FullName -Certificate $cert -HashAlgorithm SHA256
        if (-not $s.SignerCertificate -or $s.SignerCertificate.Thumbprint -ne $cert.Thumbprint -or $s.Status -in 'HashMismatch', 'NotSigned') { throw "$($f.Name) was not signed: $($s.StatusMessage)" }
    }
    [IO.File]::WriteAllBytes((Join-Path $Folder 'IntuneAppWatch.cer'), $cert.Export('Cert'))
    "Signed with $($cert.Subject), thumbprint $($cert.Thumbprint), valid until $($cert.NotAfter.ToString('yyyy-MM-dd'))"
}
finally { if ($cert -and -not $Thumbprint) { $cert.Dispose() }; if ($key) { $key.Dispose() } }

# SIG # Begin signature block
# MIIHIQYJKoZIhvcNAQcCoIIHEjCCBw4CAQExDzANBglghkgBZQMEAgEFADB5Bgor
# BgEEAYI3AgEEoGswaTA0BgorBgEEAYI3AgEeMCYCAwEAAAQQH8w7YFlLCE63JNLG
# KX7zUQIBAAIBAAIBAAIBAAIBADAxMA0GCWCGSAFlAwQCAQUABCA0kyi4Pj6DMKwc
# 8Ka8W/ZMTrzZKz3Mnqp3WPD6bohqpKCCBBAwggQMMIICdKADAgECAggpgRmsIonq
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
# BCCuo3Vp8+KmXRxf49RviTQowrtWZcVwrd/kpvQaXaVkZzANBgkqhkiG9w0BAQEF
# AASCAYCJSS7501DLUaiPqGa4lXfKO3fW+2sonb9F2CLmKoSW+A1b+60KpY+hJZrL
# KpfyCLYSz2lhwxKESe3Gvf/+oVUm5bGT8toP98CVACxO3OMRgvgLU61OaysVbo8W
# /rS2KaURPXUSclkq+Gshp5pOD1C+uiggnP4q1YAbYI7Lf3jaafrV9n8Ihw0ljece
# kjGoh+xYN0yYaXwyN1tjlrrX6rOTH05YpfmC2Jtgfug4ZaJs5WAPaGjWi1EsIuCB
# /EcYkYqkMEAQLQ+uGwPOdQgUe6CZxbDxICDl7S2k9Yef7/vR/SOzx0+53//2YOwl
# 1/whjwJ7PiniMEdyI5ir7Rxf+sVQRF1aqi3A4waQtCxPgANl1OG/ILinmvGHLemj
# S+AZ/beR9rVjkfPtzy+hv+RVbsv6/foc7/pi9iPQGrym6kLaWP1Nn5IzzPBQ/klK
# 7dy/1T/9OIcOHuCbcokJd31eSVvdTt/Y8n1e1HtbzbiJJkj33uipKstTuZJRZMyr
# BvdWPBg=
# SIG # End signature block
