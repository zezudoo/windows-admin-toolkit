# Kit de Administração Windows

Idioma: [English](README.md) | Português (Brasil)

Pequeno kit de scripts PowerShell para tarefas comuns de administração de
infraestrutura Windows.

## Scripts

- `Deploy-FolderToServers.ps1`: copia uma pasta local ou de rede para vários
  servidores Windows usando uma unidade mapeada temporária e Robocopy.
- `Find-UserSession.ps1`: procura sessões interativas de um usuário em
  computadores habilitados no AD usando `quser`.
- `Close-RemoteUserSessions.ps1`: desconecta/faz logoff de sessões remotas, com
  suporte a `-WhatIf`.
- `Get-ScheduledTasksByPrincipal.ps1`: exporta tarefas agendadas executadas por
  um principal específico.

## Requisitos

- Windows PowerShell 5.1 ou mais recente.
- Módulo RSAT Active Directory para `Find-UserSession.ps1` ao usar busca no AD.
- Permissão para consultar sessões remotas e compartilhamentos administrativos.
- Robocopy, disponível por padrão em versões modernas do Windows.

## Lista de Servidores

Crie um `servers.txt` local a partir do exemplo:

```powershell
Copy-Item .\servers.example.txt .\servers.txt
```

Não versionar nomes reais de servidores.

## Uso

Implantar uma pasta em múltiplos servidores:

```powershell
.\Deploy-FolderToServers.ps1 `
  -SourcePath "\\fileserver\share\AppFolder" `
  -DestinationRelativePath "ProgramData\AppFolder" `
  -ServersPath .\servers.txt
```

Encontrar onde um usuário está logado:

```powershell
.\Find-UserSession.ps1 `
  -SamAccountName jsmith `
  -SearchBase "OU=Computers,DC=example,DC=com"
```

Pré-visualizar ações de logoff:

```powershell
.\Close-RemoteUserSessions.ps1 -Server server01 -WhatIf
```

Exportar tarefas agendadas de um principal:

```powershell
.\Get-ScheduledTasksByPrincipal.ps1 `
  -Principal "EXAMPLE\svc-app" `
  -OutputPath .\scheduled_tasks.csv
```

