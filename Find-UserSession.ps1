[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$SamAccountName,

    [string]$SearchBase,

    [string]$ComputerNameFilter = '*',

    [switch]$OneLevel,

    [string[]]$ComputerName,

    [string]$OutputPath
)

function ConvertFrom-QuserLine {
    param(
        [Parameter(Mandatory)][string]$Line,
        [Parameter(Mandatory)][string]$Computer
    )

    $clean = $Line -replace '^\s*>', ''
    $pattern = '^\s*(?<User>\S+)\s+(?<SessionName>\S+)?\s+(?<Id>\d+)\s+(?<State>\S+)\s+(?<IdleTime>\S+)\s+(?<LogonTime>.+)$'
    $match = [regex]::Match($clean, $pattern)

    if (-not $match.Success) {
        return $null
    }

    [PSCustomObject]@{
        Computer    = $Computer
        User        = $match.Groups['User'].Value
        SessionName = $match.Groups['SessionName'].Value
        Id          = [int]$match.Groups['Id'].Value
        State       = $match.Groups['State'].Value
        IdleTime    = $match.Groups['IdleTime'].Value
        LogonTime   = $match.Groups['LogonTime'].Value.Trim()
    }
}

if (-not $ComputerName -or $ComputerName.Count -eq 0) {
    Import-Module ActiveDirectory -ErrorAction Stop

    $adParams = @{
        Filter      = "Enabled -eq 'True' -and Name -like '$ComputerNameFilter'"
        SearchScope = if ($OneLevel) { 'OneLevel' } else { 'Subtree' }
    }

    if ($SearchBase) {
        $adParams.SearchBase = $SearchBase
    }

    $ComputerName = Get-ADComputer @adParams | Sort-Object Name | Select-Object -ExpandProperty Name
}

if (-not $ComputerName) {
    throw 'No computers were provided or found.'
}

$total = $ComputerName.Count
$index = 0
$results = foreach ($computer in $ComputerName) {
    $index++

    Write-Progress `
        -Activity "Searching sessions for $SamAccountName" `
        -Status "$computer ($index of $total)" `
        -PercentComplete (($index / $total) * 100)

    if (-not (Test-Connection -ComputerName $computer -Count 1 -Quiet -ErrorAction SilentlyContinue)) {
        continue
    }

    try {
        $output = quser /server:$computer 2>$null
        if (-not $output) {
            continue
        }

        $output |
            Select-Object -Skip 1 |
            Where-Object { $_ -match [regex]::Escape($SamAccountName) } |
            ForEach-Object { ConvertFrom-QuserLine -Line $_ -Computer $computer }
    }
    catch {
        Write-Verbose "Could not query ${computer}: $($_.Exception.Message)"
    }
}

Write-Progress -Activity "Searching sessions for $SamAccountName" -Completed

$results = @($results | Where-Object { $_ })

if ($OutputPath) {
    $results | Export-Csv -Path $OutputPath -NoTypeInformation -Encoding UTF8
    Write-Host "Results exported to: $OutputPath"
}
else {
    $results | Format-Table -AutoSize
}

if (-not $results) {
    Write-Host "No sessions found for '$SamAccountName'."
}
