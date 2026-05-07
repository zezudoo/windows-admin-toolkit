# Windows Admin Toolkit

Language: English | [Português (Brasil)](README.pt-BR.md)

Small PowerShell toolkit for common Windows infrastructure administration tasks.

## Scripts

- `Deploy-FolderToServers.ps1`: copies a local or network folder to multiple
  Windows servers by using a temporary mapped drive and Robocopy.
- `Find-UserSession.ps1`: searches for a user's interactive sessions on
  enabled AD computers by using `quser`.
- `Close-RemoteUserSessions.ps1`: disconnects and logs off remote sessions,
  with `-WhatIf` support.
- `Get-ScheduledTasksByPrincipal.ps1`: exports scheduled tasks that run under a
  specific principal.

## Requirements

- Windows PowerShell 5.1 or later.
- RSAT Active Directory module for `Find-UserSession.ps1` when using AD search.
- Permission to query remote sessions and administrative shares.
- Robocopy, available by default in modern Windows versions.

## Server List

Create a local `servers.txt` file from the example:

```powershell
Copy-Item .\servers.example.txt .\servers.txt
```

Do not commit real server names.

## Usage

Deploy a folder to multiple servers:

```powershell
.\Deploy-FolderToServers.ps1 `
  -SourcePath "\\fileserver\share\AppFolder" `
  -DestinationRelativePath "ProgramData\AppFolder" `
  -ServersPath .\servers.txt
```

Find where a user is logged in:

```powershell
.\Find-UserSession.ps1 `
  -SamAccountName jsmith `
  -SearchBase "OU=Computers,DC=example,DC=com"
```

Preview logoff actions:

```powershell
.\Close-RemoteUserSessions.ps1 -Server server01 -WhatIf
```

Export scheduled tasks for a principal:

```powershell
.\Get-ScheduledTasksByPrincipal.ps1 `
  -Principal "EXAMPLE\svc-app" `
  -OutputPath .\scheduled_tasks.csv
```
