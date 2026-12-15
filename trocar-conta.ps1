# Claude Account Switcher - https://github.com/biancadcastro/claude-account-switcher
param(
    [string]$Conta,     # troca direto para esta conta / switch straight to this account
    [string]$Nova,      # cria a conta e troca para ela / create this account and switch to it
    [switch]$Listar,    # so mostra as contas / only list the accounts
    [switch]$Teste      # usado por tests\testar.ps1: nao fecha nem abre o Claude
)
$ErrorActionPreference = 'Stop'
$pt = (Get-UICulture).TwoLetterISOLanguageName -eq 'pt'
function T($textoPt, $textoEn) { if ($pt) { $textoPt } else { $textoEn } }

trap {
    Write-Host "`n$(T 'ERRO' 'ERROR'): $_" -ForegroundColor Red
    if (-not $Teste) { Read-Host (T 'Pressione Enter para fechar' 'Press Enter to close') | Out-Null }
    exit 1
}

$marca = '.conta'
$comum = Join-Path $env:APPDATA 'ClaudeCompartilhado\sessoes'

# ---------- Onde o Claude guarda os dados ----------
function Ultimo-Uso($pastaDados) {
    $datas = foreach ($n in 'Preferences', 'config.json', 'Local State', $marca) {
        $arq = Join-Path $pastaDados $n
        if (Test-Path -LiteralPath $arq) { (Get-Item -LiteralPath $arq -Force).LastWriteTime }
    }
    if ($datas) { ($datas | Sort-Object -Descending)[0] }
}

function Achar-Pasta-Ativa {
    $raizNova = Join-Path $env:LOCALAPPDATA 'Claude-Data'
    $novas = @(Get-ChildItem $raizNova -Directory -Filter 'claude*' -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -notlike '*.*' } | ForEach-Object { $_.FullName })
    $antigas = @(Join-Path $env:APPDATA 'Claude')
    $antigas += @(Get-ChildItem (Join-Path $env:LOCALAPPDATA 'Packages') -Directory -Filter 'Claude_*' -ErrorAction SilentlyContinue |
        ForEach-Object { Join-Path $_.FullName 'LocalCache\Roaming\Claude' })

    # A pasta nova tem preferencia: depois da migracao a antiga fica so com restos.
    foreach ($grupo in $novas, $antigas) {
        $achada = $grupo | Where-Object { (Test-Path -LiteralPath $_) -and (Ultimo-Uso $_) } |
            Sort-Object { Ultimo-Uso $_ } -Descending | Select-Object -First 1
        if ($achada) { return $achada }
    }
    throw (T "Nao achei a pasta de dados do Claude. Abra o Claude Desktop uma vez neste PC e tente de novo. Se uma troca foi interrompida, veja 'Recuperar' no README." `
             "Claude's data folder was not found. Open Claude Desktop once on this PC and try again. If a switch was interrupted, see 'Recovering' in the README.")
}

# ---------- Contas ----------
function Ler-Marca($pastaDados) {
    $arq = Join-Path $pastaDados $marca
    if (Test-Path -LiteralPath $arq) { ([IO.File]::ReadAllText($arq)).Trim() }
}
function Gravar-Marca($pastaDados, $nome) {
    [IO.File]::WriteAllText((Join-Path $pastaDados $marca), $nome, (New-Object Text.UTF8Encoding $false))
}
function Outras-Contas {
    Get-ChildItem $base -Directory -Force | Where-Object { $_.Name -like "$pasta.*" -and (Ler-Marca $_.FullName) } |
        ForEach-Object { $_.Name.Substring($pasta.Length + 1) } | Sort-Object
}
function Validar-Nome($nome) {
    $nome = "$nome".Trim()
    if ($nome -notmatch '^[\p{L}\p{N}_-][\p{L}\p{N} _-]{0,29}$') {
        throw (T "Nome invalido: '$nome'. Use ate 30 letras, numeros, espacos, _ ou -." "Invalid name: '$nome'. Use up to 30 letters, numbers, spaces, _ or -.")
    }
    if ($nome -eq $atual -or (Test-Path -LiteralPath (Join-Path $base "$pasta.$nome"))) {
        throw (T "Ja existe uma conta chamada '$nome'." "An account named '$nome' already exists.")
    }
    $nome
}

# ---------- Historico do Claude Code ----------
function Pastas-Sessoes($perfil) {
    $raiz = Join-Path $perfil 'claude-code-sessions'
    if (-not (Test-Path -LiteralPath $raiz)) { return }
    Get-ChildItem -LiteralPath $raiz -Directory | ForEach-Object { Get-ChildItem -LiteralPath $_.FullName -Directory -Force }
}
function Copiar($de, $para) {
    # Estes arquivos sao de cada conta: copiar apagaria, por exemplo, as tarefas agendadas da outra.
    robocopy $de $para /E /XO /R:2 /W:1 /NFL /NDL /NJH /NJS /NP /XF scheduled-tasks.json account-plugins-sent.json *.enc *.tmp | Out-Null
    if ($LASTEXITCODE -ge 8) { throw (T "Falha ao copiar o historico de $de para $para" "Could not copy the history from $de to $para") }
}
function Juntar-Sessoes($perfil) {
    foreach ($org in Pastas-Sessoes $perfil) {
        if ($org.Attributes -band [IO.FileAttributes]::ReparsePoint) {
            [IO.Directory]::Delete($org.FullName)   # remove so a juncao de versoes antigas, nao o conteudo
            New-Item -ItemType Directory $org.FullName | Out-Null
            continue
        }
        Copiar $org.FullName $comum
    }
}
function Distribuir-Sessoes($perfil) {
    foreach ($org in Pastas-Sessoes $perfil) { Copiar $comum $org.FullName }
}
function Aplicar-Exclusoes($perfis) {
    $pastas = @($comum) + @($perfis | ForEach-Object { Pastas-Sessoes $_ } | ForEach-Object { $_.FullName })
    foreach ($excluida in Get-ChildItem -LiteralPath $comum -Filter 'deleted_*' -File) {
        $sessao = 'local_' + $excluida.Name.Substring(8) + '.json'
        foreach ($p in $pastas) { Remove-Item -LiteralPath (Join-Path $p $sessao) -Force -ErrorAction SilentlyContinue }
    }
}

# ---------- App ----------
$appClassico = Join-Path $env:LOCALAPPDATA 'AnthropicClaude'
function Processos-Claude {
    Get-Process | Where-Object {
        $_.Path -and ($_.Path -like '*\WindowsApps\Claude_*' -or $_.Path -like "$appClassico\*" -or
            $_.Path -like "$ativa\*" -or $_.Path -like '*\Packages\Claude_*\LocalCache\Local\uv\*')
    }
}
function Conferir-Origem {
    # Aberto de dentro do Claude, o script seria fechado junto com ele no meio da troca.
    $todos = @{}
    Get-CimInstance Win32_Process | ForEach-Object { $todos[[int]$_.ProcessId] = $_ }
    $p = $todos[$PID]
    for ($i = 0; $p -and $i -lt 20; $i++) {
        if ($p.ExecutablePath -like '*\WindowsApps\Claude_*' -or $p.ExecutablePath -like "$appClassico\*") {
            throw (T 'Abra pelo atalho da Area de Trabalho, e nao de dentro do Claude.' 'Run this from the desktop shortcut, not from inside Claude.')
        }
        $p = $todos[[int]$p.ParentProcessId]
    }
}
function Achar-App {
    # Devolve o AppID da versao da Store/MSIX ou o caminho do .exe do instalador classico.
    $aberto = Get-Process claude -ErrorAction SilentlyContinue | Where-Object { $_.Path } | ForEach-Object { $_.Path }
    $exe = Join-Path $appClassico 'claude.exe'
    if ((Test-Path -LiteralPath $exe) -and ($aberto -like "$appClassico\*")) { return $exe }
    $pacote = Get-AppxPackage -Name 'Claude' -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($pacote) { return "shell:AppsFolder\$($pacote.PackageFamilyName)!Claude" }
    if (Test-Path -LiteralPath $exe) { return $exe }
}
function Abrir-Claude($app) {
    if ($app -like 'shell:*') { Start-Process 'explorer.exe' $app }
    elseif ($app) { Start-Process $app }
    else { Write-Host (T 'Nao achei o app; abra o Claude pelo menu Iniciar.' 'App not found; open Claude from the Start menu.') }
}
function Fechar-Claude {
    Processos-Claude | Stop-Process -Force -ErrorAction SilentlyContinue
    for ($i = 0; $i -lt 40 -and (Processos-Claude); $i++) { Start-Sleep -Milliseconds 250 }
    Start-Sleep -Seconds 2
}
function Renomear($caminho, $novoNome) {
    for ($i = 1; ; $i++) {
        try { Rename-Item -LiteralPath $caminho $novoNome; return }
        catch {
            if ($i -ge 10) { throw (T "Nao consegui renomear $caminho. Feche programas que usam essa pasta (por exemplo, extensoes do Claude) e tente de novo. $_" `
                                      "Could not rename $caminho. Close programs using that folder (for example, Claude extensions) and try again. $_") }
            Start-Sleep -Milliseconds 500
        }
    }
}

function Trocar($proxima, [switch]$criar) {
    $destino = Join-Path $base "$pasta.$proxima"
    if (-not $Teste) { Conferir-Origem }
    Write-Host "$atual  ->  $proxima"
    if (-not $Teste) { $app = Achar-App; Fechar-Claude }
    try {
        if ($criar) {
            New-Item -ItemType Directory $destino | Out-Null
            Gravar-Marca $destino $proxima
            Copy-Item -LiteralPath (Join-Path $ativa 'claude_desktop_config.json') $destino -ErrorAction SilentlyContinue
        }
        New-Item -ItemType Directory $comum -Force | Out-Null
        Juntar-Sessoes $ativa
        Juntar-Sessoes $destino
        Aplicar-Exclusoes @($ativa, $destino)
        Distribuir-Sessoes $ativa
        Distribuir-Sessoes $destino
        Copy-Item -LiteralPath (Join-Path $ativa 'git-worktrees.json') $destino -Force -ErrorAction SilentlyContinue

        Renomear $ativa "$pasta.$atual"
        try { Renomear $destino $pasta }
        catch {
            Renomear (Join-Path $base "$pasta.$atual") $pasta   # desfaz para nao deixar o app sem pasta de dados
            throw
        }
    } finally {
        if (-not $Teste -and (Test-Path -LiteralPath $ativa)) { Abrir-Claude $app }
    }
    Write-Host (T "Pronto. Claude na conta: $proxima" "Done. Claude is on account: $proxima") -ForegroundColor Green
    if ($criar) { Write-Host (T 'Faca login com essa conta quando o Claude abrir.' 'Sign in with that account when Claude opens.') }
    if (-not $Teste) { Start-Sleep -Seconds 3 }
}

function Renomear-Conta($de, $para) {
    $para = Validar-Nome $para
    if ($de -eq $atual) { Gravar-Marca $ativa $para; $script:atual = $para }
    else {
        Renomear (Join-Path $base "$pasta.$de") "$pasta.$para"
        Gravar-Marca (Join-Path $base "$pasta.$para") $para
    }
}

# ---------- Inicio ----------
if ($Teste -and $env:LOCALAPPDATA -eq [Environment]::GetFolderPath('LocalApplicationData')) {
    throw '-Teste: use tests\testar.ps1'
}
$ativa = Achar-Pasta-Ativa
$base  = Split-Path $ativa -Parent
$pasta = Split-Path $ativa -Leaf
$atual = Ler-Marca $ativa
if (-not $atual) { $atual = T 'principal' 'main'; Gravar-Marca $ativa $atual }

if ($Listar) {
    Write-Host "* $atual"
    Outras-Contas | ForEach-Object { Write-Host "  $_" }
    return
}
if ($Nova) { Trocar (Validar-Nome $Nova) -criar; return }
if ($Conta) {
    $alvo = Outras-Contas | Where-Object { $_ -eq $Conta }
    if ($Conta -eq $atual) { Write-Host (T "Voce ja esta na conta $atual." "You are already on account $atual."); return }
    if (-not $alvo) { throw (T "Nao existe a conta '$Conta'." "There is no account '$Conta'.") }
    Trocar $alvo; return
}

while ($true) {
    $outras = @(Outras-Contas)
    $todas  = @($atual) + $outras
    Write-Host "`n$(T 'Contas do Claude' 'Claude accounts')" -ForegroundColor Cyan
    for ($i = 0; $i -lt $todas.Count; $i++) {
        Write-Host ("  {0}. {1}{2}" -f ($i + 1), $todas[$i], $(if ($i -eq 0) { T '  (ativa)' '  (active)' }))
    }
    Write-Host (T "`n  [numero] trocar   [N] nova conta   [R] renomear   [S] sair" "`n  [number] switch   [N] new account   [R] rename   [Q] quit")
    Write-Host (T '  A troca fecha e reabre o Claude.' '  Switching closes and reopens Claude.')
    if ($outras.Count -eq 1) { Write-Host (T "  Enter troca para $($outras[0])." "  Enter switches to $($outras[0]).") }
    $op = (Read-Host '>').Trim()

    if ($op -eq '' -and $outras.Count -eq 1) { Trocar $outras[0]; return }
    if ($op -in '', 's', 'q') { return }
    if ($op -eq 'n') { Trocar (Validar-Nome (Read-Host (T 'Nome da nova conta' 'New account name'))) -criar; return }
    $n = 0
    if ($op -eq 'r') {
        if ([int]::TryParse((Read-Host (T 'Numero da conta' 'Account number')), [ref]$n) -and $n -ge 1 -and $n -le $todas.Count) {
            Renomear-Conta $todas[$n - 1] (Read-Host (T 'Novo nome' 'New name'))
        }
        continue
    }
    if ([int]::TryParse($op, [ref]$n) -and $n -ge 2 -and $n -le $todas.Count) { Trocar $todas[$n - 1]; return }
    Write-Host (T 'Opcao invalida.' 'Invalid option.') -ForegroundColor Yellow
}
