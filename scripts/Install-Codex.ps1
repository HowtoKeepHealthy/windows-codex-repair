# Run with Windows PowerShell 5.1. No install without -Interactive and UPDATE.
[CmdletBinding()]
param(
    [string]$PackagePath,
    [switch]$Interactive
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
try {
    if (!$PackagePath) { $PackagePath = Join-Path $PSScriptRoot 'Codex.msix' }
    if ($PSVersionTable.PSEdition -ne 'Desktop') { throw 'Use Windows PowerShell 5.1 for Appx.' }
    Import-Module "$PSHOME\Modules\Microsoft.PowerShell.Security\Microsoft.PowerShell.Security.psd1"
    $old = Get-AppxPackage -Name OpenAI.Codex
    if (!$old -or $old.PackageFamilyName -ne 'OpenAI.Codex_2p2nqsd0c76g0' -or $old.SignatureKind -ne 'Store') {
        throw 'Expected the existing Microsoft Store edition of OpenAI.Codex.'
    }
    $file = Get-Item -LiteralPath $PackagePath
    if ($file.Extension -ine '.msix' -or $file.PSIsContainer) { throw 'Expected a single MSIX.' }
    $sig = Get-AuthenticodeSignature -LiteralPath $file.FullName
    if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -ne $old.Publisher -or
        $sig.SignerCertificate.Issuer -notmatch 'CN=Microsoft Marketplace CA\b') {
        throw 'MSIX signature, Store issuer or publisher mismatch.'
    }
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = [IO.Compression.ZipFile]::OpenRead($file.FullName)
    try {
        $entry = $zip.GetEntry('AppxManifest.xml')
        if (!$entry -or $entry.Length -gt 4MB) { throw 'Invalid app manifest.' }
        $doc = New-Object System.Xml.XmlDocument
        $doc.XmlResolver = $null
        $doc.Load($entry.Open())
        $identity = $doc.Package.Identity
        if ($identity.Name -ne $old.Name -or $identity.Publisher -ne $old.Publisher -or
            $identity.ProcessorArchitecture -ine $old.Architecture.ToString()) { throw 'Wrong package identity or architecture.' }
        $target = [version]$identity.Version
    } finally { $zip.Dispose() }
    Write-Output "Signature=Valid Family=$($old.PackageFamilyName) Current=$($old.Version) Target=$target"
    if ($target -le [version]$old.Version) { Write-Output 'No upgrade required. Nothing installed.'; exit 0 }
    if (!$Interactive) { Write-Output 'Check only. Nothing installed.'; exit 0 }
    Write-Host 'Save work in all Codex/ChatGPT windows. Windows may close this app during update.'
    if ((Read-Host 'Type UPDATE to install, or Enter to cancel') -cne 'UPDATE') { Write-Output 'Cancelled'; exit 0 }
    Add-AppxPackage -Path $file.FullName -ForceTargetApplicationShutdown
    $new = Get-AppxPackage -Name OpenAI.Codex
    if ($new.PackageFamilyName -ne $old.PackageFamilyName -or [version]$new.Version -ne $target -or $new.Status -ne 'Ok') {
        throw "Registration not confirmed. Current version: $($new.Version)"
    }
    Write-Output "Status=Success RegisteredVersion=$($new.Version)"
    Start-Process -FilePath "$env:SystemRoot\explorer.exe" -ArgumentList "shell:AppsFolder\$($old.PackageFamilyName)!App"
} catch {
    Write-Output 'Status=Failed'
    Write-Output $_.Exception.Message
    exit 1
}
