[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateScript({ Test-Path $_ })]
    [string]$SourcePath,

    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$DestinationRelativePath,

    [string]$ServersPath = (Join-Path $PSScriptRoot 'servers.txt'),

    [pscredential]$Credential,

    [string]$CredentialPath,

    [string]$LogDirectory = (Join-Path $PSScriptRoot 'logs'),

    [switch]$Mirror,

    [ValidateRange(1, 128)]
    [int]$Threads = 8,

    [ValidatePattern('^[A-Z]$')]
    [string]$DriveLetter = 'R'
)

$ErrorActionPreference = 'Stop'

if ($DestinationRelativePath -match '^[A-Za-z]:' -or
    $DestinationRelativePath -match '^\\\\' -or
    $DestinationRelativePath -match '(^|[\\/])\.\.([\\/]|$)') {
    throw 'DestinationRelativePath must be relative to the remote system drive.'
}

if (-not (Test-Path $ServersPath)) {
    throw "Server list not found: $ServersPath"
}

if ($CredentialPath) {
    if (-not (Test-Path $CredentialPath)) {
        throw "Credential file not found: $CredentialPath"
    }
    $Credential = Import-Clixml -Path $CredentialPath
}

if (-not $Credential) {
    $Credential = Get-Credential -Message 'Credential used to access remote administrative shares'
}

New-Item -ItemType Directory -Path $LogDirectory -Force | Out-Null

$servers = Get-Content -Path $ServersPath |
    ForEach-Object { $_.Trim() } |
    Where-Object { $_ -and -not $_.StartsWith('#') }

if (-not $servers) {
    throw "No valid servers were found in: $ServersPath"
}

$results = foreach ($server in $servers) {
    $driveName = $DriveLetter.TrimEnd(':')
    $remoteRoot = "\\$server\c$"
    $destinationPath = Join-Path "$driveName`:" $DestinationRelativePath
    $timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $logFile = Join-Path $LogDirectory "$server-$timestamp.log"

    Write-Host ""
    Write-Host "[$server] Starting..." -ForegroundColor Cyan

    try {
        if (-not (Test-Connection -ComputerName $server -Count 1 -Quiet -ErrorAction SilentlyContinue)) {
            throw 'Server did not respond to ping'
        }

        if (Get-PSDrive -Name $driveName -ErrorAction SilentlyContinue) {
            Remove-PSDrive -Name $driveName -Force -ErrorAction SilentlyContinue
        }

        New-PSDrive `
            -Name $driveName `
            -PSProvider FileSystem `
            -Root $remoteRoot `
            -Credential $Credential `
            -Persist `
            -ErrorAction Stop | Out-Null

        New-Item -ItemType Directory -Path $destinationPath -Force | Out-Null

        $robocopyArgs = @(
            $SourcePath,
            $destinationPath,
            '/Z',
            '/R:2',
            '/W:2',
            '/COPY:DAT',
            '/DCOPY:DAT',
            "/MT:$Threads",
            '/FFT',
            '/NP',
            "/LOG:$logFile"
        )

        if ($Mirror) {
            $robocopyArgs += '/MIR'
        }
        else {
            $robocopyArgs += '/E'
        }

        & robocopy @robocopyArgs | Out-Null
        $robocopyCode = $LASTEXITCODE

        if ($robocopyCode -ge 8) {
            throw "Robocopy failed with code $robocopyCode. See log: $logFile"
        }

        Write-Host "[$server] Success - Robocopy code: $robocopyCode" -ForegroundColor Green

        [PSCustomObject]@{
            Server  = $server
            Status  = 'Success'
            Code    = $robocopyCode
            Log     = $logFile
            Message = 'Copy completed'
        }
    }
    catch {
        Write-Host "[$server] Failed - $($_.Exception.Message)" -ForegroundColor Red

        [PSCustomObject]@{
            Server  = $server
            Status  = 'Failed'
            Code    = $null
            Log     = $logFile
            Message = $_.Exception.Message
        }
    }
    finally {
        if (Get-PSDrive -Name $driveName -ErrorAction SilentlyContinue) {
            Remove-PSDrive -Name $driveName -Force -ErrorAction SilentlyContinue
        }
    }
}

Write-Host ""
Write-Host "========== SUMMARY ==========" -ForegroundColor Yellow
$results | Format-Table -AutoSize

$summaryPath = Join-Path $LogDirectory ("summary-" + (Get-Date -Format 'yyyyMMdd-HHmmss') + ".csv")
$results | Export-Csv -Path $summaryPath -NoTypeInformation -Encoding UTF8

Write-Host ""
Write-Host "Summary exported to: $summaryPath" -ForegroundColor Yellow

