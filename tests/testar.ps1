# Testa a troca em pastas falsas. Nao fecha, nao abre e nao toca no Claude de verdade.
# Runs against fake folders. Never closes, opens or touches the real Claude.
$ErrorActionPreference = 'Stop'
$script = Join-Path $PSScriptRoot '..\trocar-conta.ps1'
$raiz = Join-Path ([IO.Path]::GetTempPath()) ('contas-' + [guid]::NewGuid().ToString('N'))
$realLocal = $env:LOCALAPPDATA; $realRoaming = $env:APPDATA
$script:falhas = 0

function Conferir($o, $ok) {
    if ($ok) { Write-Host "  ok    $o" } else { Write-Host "  FALHA $o" -ForegroundColor Red; $script:falhas++ }
}
function Escrever($arq, $texto) {
    New-Item -ItemType Directory (Split-Path $arq) -Force | Out-Null
    [IO.File]::WriteAllText($arq, $texto)
}
function Ler($arq) { if (Test-Path -LiteralPath $arq) { [IO.File]::ReadAllText($arq) } }
function Rodar { $script:saida = & powershell -NoProfile -ExecutionPolicy Bypass -File $script -Teste @args 2>&1 | Out-String; $script:codigo = $LASTEXITCODE }
function Cenario($nome) {
    Write-Host "`n$nome"
    $script:pc = Join-Path $raiz ([guid]::NewGuid().ToString('N').Substring(0, 8))
    $env:LOCALAPPDATA = Join-Path $pc 'Local'; $env:APPDATA = Join-Path $pc 'Roaming'
    New-Item -ItemType Directory $env:LOCALAPPDATA, $env:APPDATA | Out-Null
}

try {
    $locais = [ordered]@{
        'versao atual (Claude-Data)'    = 'Local\Claude-Data\claude_abc123'
        'instalador classico (Roaming)' = 'Roaming\Claude'
        'MSIX antigo (LocalCache)'      = 'Local\Packages\Claude_abc123\LocalCache\Roaming\Claude'
    }
    foreach ($nome in $locais.Keys) {
        Cenario $nome
        $d = Join-Path $pc $locais[$nome]
        Escrever "$d\config.json" 'login-A'
        Escrever "$d\claude_desktop_config.json" 'mcp'
        Escrever "$d\claude-code-sessions\a\o\local_1.json" 'um'
        Escrever "$d\claude-code-sessions\a\o\local_2.json" 'dois'
        Escrever "$d\claude-code-sessions\a\o\deleted_2" ''
        Escrever "$d\claude-code-sessions\a\o\scheduled-tasks.json" 'tarefas-A'

        Rodar -Nova 'Trabalho 2'
        Conferir 'cria a conta e troca' ($codigo -eq 0 -and (Ler "$d\.conta") -eq 'Trabalho 2')
        Conferir 'conta nova comeca sem login e com os MCPs' (-not (Test-Path "$d\config.json") -and (Ler "$d\claude_desktop_config.json") -eq 'mcp')
        $guardada = Get-ChildItem (Split-Path $d) -Directory | Where-Object { $_.Name -like "$(Split-Path $d -Leaf).*" }
        Conferir 'conta antiga guardada inteira' ((Ler "$($guardada.FullName)\config.json") -eq 'login-A')

        Escrever "$d\config.json" 'login-B'
        Escrever "$d\claude-code-sessions\b\o\local_3.json" 'tres'
        Escrever "$d\claude-code-sessions\b\o\scheduled-tasks.json" 'tarefas-B'
        $primeira = Ler "$($guardada.FullName)\.conta"
        Rodar -Conta $primeira
        Conferir 'volta para a primeira com o login' ($codigo -eq 0 -and (Ler "$d\config.json") -eq 'login-A')
        Conferir 'historico juntado' ((Ler "$d\claude-code-sessions\a\o\local_3.json") -eq 'tres' -and (Ler "$d.Trabalho 2\claude-code-sessions\b\o\local_1.json") -eq 'um')
        Conferir 'sessao apagada continua apagada' (-not (Get-ChildItem $pc -Recurse -Filter 'local_2.json'))
        Conferir 'tarefas agendadas nao se misturam' ((Ler "$d\claude-code-sessions\a\o\scheduled-tasks.json") -eq 'tarefas-A' -and (Ler "$d.Trabalho 2\claude-code-sessions\b\o\scheduled-tasks.json") -eq 'tarefas-B')

        Rodar -Nova 'terceira'
        Rodar -Listar
        Conferir 'tres contas na lista' ($saida -match '\* terceira' -and $saida -match 'Trabalho 2' -and $saida -match $primeira)
    }

    Cenario 'pasta antiga com restos da migracao'
    Escrever "$env:LOCALAPPDATA\Claude-Data\claude_abc123\config.json" 'x'
    Escrever "$env:APPDATA\Claude\config.json" 'resto'
    Rodar -Nova 'b'
    Conferir 'usa a pasta nova' ((Ler "$env:LOCALAPPDATA\Claude-Data\claude_abc123\.conta") -eq 'b' -and -not (Test-Path "$env:APPDATA\Claude\.conta"))

    Cenario 'instalacao feita com a versao anterior'
    $d = "$env:LOCALAPPDATA\Claude-Data\claude_abc123"
    Escrever "$d\config.json" 'A'; Escrever "$d\.conta" "principal`r`n"
    Escrever "$d.conta2\config.json" 'B'; Escrever "$d.conta2\.conta" "conta2`r`n"
    Rodar -Conta conta2
    Conferir 'aproveita as contas existentes' ($codigo -eq 0 -and (Ler "$d\config.json") -eq 'B' -and (Ler "$d.principal\config.json") -eq 'A')

    Write-Host "`nerros"
    Rodar -Conta 'nao-existe'; Conferir 'conta inexistente nao muda nada' ($codigo -eq 1 -and (Ler "$d\config.json") -eq 'B')
    Rodar -Nova '..\fora';     Conferir 'nome invalido e recusado' ($codigo -eq 1 -and (Ler "$d\config.json") -eq 'B')
    Rodar -Nova 'PRINCIPAL';   Conferir 'nome repetido e recusado' ($codigo -eq 1 -and (Ler "$d\config.json") -eq 'B')
    $trava = [IO.File]::Open("$d.principal\config.json", 'Open', 'Read', 'None')
    Rodar -Conta principal
    $trava.Close()
    Conferir 'pasta em uso: desfaz a troca' ($codigo -eq 1 -and (Ler "$d\config.json") -eq 'B' -and (Ler "$d.principal\config.json") -eq 'A')

    Cenario 'PC sem Claude'
    Rodar -Listar; Conferir 'avisa e nao cria nada' ($codigo -eq 1 -and -not (Get-ChildItem $pc -Recurse -File))
} finally {
    $env:LOCALAPPDATA = $realLocal; $env:APPDATA = $realRoaming
    Remove-Item -LiteralPath $raiz -Recurse -Force -ErrorAction SilentlyContinue
}
Write-Host "`n$(if ($falhas) { "$falhas falha(s)" } else { 'Tudo certo' })"
exit $falhas
