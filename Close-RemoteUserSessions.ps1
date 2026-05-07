[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$Server = 'localhost',

    [string[]]$ExcludeUser = @('Administrator'),

    [int]$WaitSeconds = 2,

    [int]$Attempts = 3,

    [bool]$UseResetFallback = $true
)

try {
    $currentUser = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
    if ($currentUser -and ($ExcludeUser -notcontains $currentUser)) {
        $ExcludeUser += $currentUser
    }
}
catch {
    Write-Verbose "Could not detect current user: $($_.Exception.Message)"
}

function Get-RemoteSession {
    $output = query user /server:$Server 2>$null
    if (-not $output) {
        return @()
    }

    foreach ($line in ($output | Select-Object -Skip 1)) {
        if ([string]::IsNullOrWhiteSpace($line)) {
            continue
        }

        $clean = $line -replace '^\s*>', ''
        $match = [regex]::Match($clean, '^\s*(?<User>\S+)\s+(\S+|\s)\s+(?<Id>\d+)\s+(?<State>\S+)')

        if ($match.Success) {
            [PSCustomObject]@{
                User  = $match.Groups['User'].Value.Trim()
                Id    = [int]$match.Groups['Id'].Value.Trim()
                State = $match.Groups['State'].Value.Trim()
            }
        }
    }
}

function Test-RemoteSessionExists {
    param([Parameter(Mandatory)][int]$Id)
    return @(Get-RemoteSession | Where-Object { $_.Id -eq $Id }).Count -gt 0
}

function Test-IsExcludedUser {
    param([Parameter(Mandatory)][string]$User)

    foreach ($excluded in $ExcludeUser) {
        if ($User.Equals($excluded, 'InvariantCultureIgnoreCase')) {
            return $true
        }

        if ($excluded -match '\\Administrator$' -and $User.Equals('Administrator', 'InvariantCultureIgnoreCase')) {
            return $true
        }
    }

    return $false
}

$sessions = @(Get-RemoteSession)
if (-not $sessions) {
    Write-Host "No sessions found on server $Server."
    exit 0
}

$targets = @($sessions | Where-Object { -not (Test-IsExcludedUser -User $_.User) } | Sort-Object Id -Unique)
if (-not $targets) {
    Write-Host 'Only excluded user sessions were found. Nothing to do.'
    exit 0
}

foreach ($target in $targets) {
    $description = "session $($target.Id) for user $($target.User) on $Server"
    if (-not $PSCmdlet.ShouldProcess($description, 'Disconnect and log off')) {
        continue
    }

    Write-Host "Processing $description (state: $($target.State))..."

    $completed = $false
    for ($attempt = 1; $attempt -le $Attempts -and -not $completed; $attempt++) {
        try {
            & tsdiscon $target.Id /server:$Server /v 2>$null | Out-Null
            Start-Sleep -Seconds $WaitSeconds

            & logoff $target.Id /server:$Server /v 2>$null | Out-Null
            Start-Sleep -Seconds $WaitSeconds

            if (-not (Test-RemoteSessionExists -Id $target.Id)) {
                Write-Host "Session $($target.Id) logged off."
                $completed = $true
                break
            }

            if ($UseResetFallback) {
                Write-Host "Session still exists. Reset fallback attempt $attempt of $Attempts..."
                & rwinsta $target.Id /server:$Server 2>$null | Out-Null
                Start-Sleep -Seconds ($WaitSeconds + 1)

                if (-not (Test-RemoteSessionExists -Id $target.Id)) {
                    Write-Host "Session $($target.Id) reset/logged off."
                    $completed = $true
                    break
                }
            }

            Write-Warning "Session $($target.Id) is still present after attempt $attempt."
        }
        catch {
            Write-Warning "Attempt $attempt failed for session $($target.Id): $($_.Exception.Message)"
        }
    }

    if (-not $completed) {
        Write-Error "Could not close session $($target.Id) for $($target.User)."
    }
}

Write-Host 'Completed.'

