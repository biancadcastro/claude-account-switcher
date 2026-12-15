# Claude Account Switcher

[English](README.md)

Troque de conta no Claude Desktop para Windows sem fazer login toda vez, mantendo o histórico do Claude Code em comum entre elas.

Ferramenta não oficial, sem vínculo com a Anthropic.

## Instalar

1. Abra o Claude Desktop pelo menos uma vez.
2. Nesta página, clique em **Code > Download ZIP** e extraia o arquivo.
3. Dê dois cliques em `Instalar.bat`.

O atalho **Trocar conta do Claude** aparece na Área de Trabalho. Para atualizar, rode o `Instalar.bat` de novo.

## Usar

Salve o que estiver fazendo: **a troca fecha o Claude**, inclusive sessões do Claude Code em andamento, e abre de novo na outra conta.

Abra o atalho e escolha:

| Opção | O que faz |
| --- | --- |
| um número | Troca para aquela conta |
| `N` | Cria uma conta, troca para ela e deixa você fazer login |
| `R` | Renomeia uma conta |
| `S` | Sai |

Com exatamente duas contas, Enter troca para a outra.

Por um terminal fora do Claude, em `%USERPROFILE%\ClaudeContas`:

```powershell
powershell -ExecutionPolicy Bypass -File .\trocar-conta.ps1 -Conta trabalho   # troca
powershell -ExecutionPolicy Bypass -File .\trocar-conta.ps1 -Nova trabalho    # cria e troca
powershell -ExecutionPolicy Bypass -File .\trocar-conta.ps1 -Listar           # lista
```

## Como funciona

Cada conta tem sua própria pasta de dados do Claude. A troca fecha o Claude e renomeia as pastas, para a conta escolhida ficar com o nome que o Claude espera. O script acha a pasta sozinho:

| Versão do Claude | Pasta de dados |
| --- | --- |
| Atual | `%LOCALAPPDATA%\Claude-Data\claude_...` |
| Instalador clássico | `%APPDATA%\Claude` |
| MSIX antigo | `%LOCALAPPDATA%\Packages\Claude_...\LocalCache\Roaming\Claude` |

As sessões do Claude Code são copiadas entre as contas por `%APPDATA%\ClaudeCompartilhado`. As sessões que você apaga saem das duas contas na troca. As tarefas agendadas ficam cada uma na sua conta. Uma conta nova mostra o histórico em comum a partir da segunda vez que você a abre, porque o Claude só cria a pasta de sessões depois do login.

Tudo fica no seu PC. O script não acessa a internet.

## Antes de usar

- O README do próprio Claude pede para não renomear a pasta de dados, e é exatamente isso que esta ferramenta faz. Se a renomeação falhar, o script desfaz a troca, mas **faça um backup da pasta antes** se não puder perder esses dados.
- Cada conta ocupa seu próprio espaço em disco, que pode passar de vários GB se você usa o Cowork.
- Só funciona no Windows. PCs de empresa podem bloquear scripts do PowerShell.
- Se uma atualização do Claude mudar a pasta de dados de lugar, as contas guardadas ao lado da pasta antiga não vão junto.

## Recuperar

Se o PC desligar no meio de uma troca, o Claude pode abrir sem login. Nada foi apagado:

1. Feche o Claude e abra a pasta onde fica a pasta de dados (veja a tabela acima).
2. Se existir uma pasta com o nome simples, como `claude_...`, acrescente `.quebrada` ao nome dela.
3. Tire o final `.nome-da-conta` da pasta da conta que você quer e abra o Claude.

## Testes

```powershell
powershell -ExecutionPolicy Bypass -File .\tests\testar.ps1
```

Eles rodam em pastas falsas e nunca mexem no Claude de verdade. Os três formatos de pasta são testados assim; com o app real, só a versão atual foi conferida.
