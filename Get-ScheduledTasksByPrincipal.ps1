[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$Principal,

    [string]$OutputPath = ".\scheduled_tasks_by_principal.csv"
)

$tasks = Get-ScheduledTask | Where-Object {
    $_.Principal.UserId -ieq $Principal
} | ForEach-Object {
    $actions = @($_ | Get-ScheduledTaskAction)

    [PSCustomObject]@{
        TaskName      = $_.TaskName
        TaskPath      = $_.TaskPath
        Principal     = $_.Principal.UserId
        RunLevel      = $_.Principal.RunLevel
        ActionCommand = ($actions.Execute -join '; ')
        Arguments     = ($actions.Arguments -join '; ')
    }
}

$tasks | Export-Csv -Path $OutputPath -NoTypeInformation -Encoding UTF8
Write-Host "Report exported to: $OutputPath"

