$ErrorActionPreference = 'Stop'
$pt = (Get-UICulture).TwoLetterISOLanguageName -eq 'pt'
$destino = Join-Path $env:USERPROFILE 'ClaudeContas'
$nome = if ($pt) { 'Trocar conta do Claude' } else { 'Switch Claude account' }

New-Item -ItemType Directory $destino -Force | Out-Null
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'trocar-conta.ps1') $destino -Force
Unblock-File -LiteralPath (Join-Path $destino 'trocar-conta.ps1')
$bat = Join-Path $destino "$nome.bat"
Set-Content -LiteralPath $bat '@powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0trocar-conta.ps1" %*' -Encoding ascii

$s = (New-Object -ComObject WScript.Shell).CreateShortcut((Join-Path ([Environment]::GetFolderPath('Desktop')) "$nome.lnk"))
$s.TargetPath = $bat
$s.WorkingDirectory = $destino
$s.IconLocation = "$env:SystemRoot\System32\imageres.dll,109"
$s.Save()

if ($pt) { Write-Host "`nInstalado. Use o atalho `"$nome`" na Area de Trabalho." }
else { Write-Host "`nInstalled. Use the `"$nome`" shortcut on your desktop." }
