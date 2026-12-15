# Claude Account Switcher

[Português](README.pt-BR.md)

Switch between accounts in Claude Desktop for Windows without signing in again each time, and keep your Claude Code history shared between them.

Unofficial tool. Not affiliated with Anthropic.

## Install

1. Open Claude Desktop at least once.
2. On this page, choose **Code > Download ZIP** and extract it.
3. Double-click `Instalar.bat`.

A **Switch Claude account** shortcut appears on your desktop. Run `Instalar.bat` again to update.

## Use

Save your work first: **switching closes Claude**, including any running Claude Code session, and reopens it on the other account.

Open the shortcut and pick an option:

| Option | What it does |
| --- | --- |
| a number | Switches to that account |
| `N` | Creates an account, switches to it and lets you sign in |
| `R` | Renames an account |
| `Q` | Quits |

With exactly two accounts, Enter switches to the other one.

From a terminal outside Claude, in `%USERPROFILE%\ClaudeContas`:

```powershell
powershell -ExecutionPolicy Bypass -File .\trocar-conta.ps1 -Conta work   # switch
powershell -ExecutionPolicy Bypass -File .\trocar-conta.ps1 -Nova work    # create and switch
powershell -ExecutionPolicy Bypass -File .\trocar-conta.ps1 -Listar       # list
```

## How it works

Each account has its own Claude data folder. Switching closes Claude and renames the folders, so the chosen one takes the name Claude expects. The script finds the folder by itself:

| Claude version | Data folder |
| --- | --- |
| Current | `%LOCALAPPDATA%\Claude-Data\claude_...` |
| Classic installer | `%APPDATA%\Claude` |
| Older MSIX | `%LOCALAPPDATA%\Packages\Claude_...\LocalCache\Roaming\Claude` |

Claude Code sessions are copied between accounts through `%APPDATA%\ClaudeCompartilhado`. Sessions you delete are removed from both accounts in the switch. Scheduled tasks stay with their own account. A new account shows the shared history from the second time you open it, because Claude only creates its session folder after you sign in.

Everything stays on your PC. The script makes no network requests.

## Before you use it

- Claude's own README asks you not to rename its data folder, and this tool does exactly that. If a rename fails, the script undoes the switch, but **back up the folder first** if you cannot afford to lose it.
- Each account takes its own disk space, which can be several GB if you use Cowork.
- Windows only. Company PCs may block PowerShell scripts.
- If Claude moves its data to a new folder in an update, accounts saved next to the old folder are not moved with it.

## Recovering

If the PC shuts down in the middle of a switch, Claude may open signed out. Nothing was deleted:

1. Close Claude and open the folder that contains the data folder (see the table above).
2. If a folder with the plain name exists, such as `claude_...`, add `.broken` to its name.
3. Remove the `.account-name` ending from the account you want, and open Claude.

## Tests

```powershell
powershell -ExecutionPolicy Bypass -File .\tests\testar.ps1
```

They run on fake folders and never touch the real Claude. The three folder layouts are tested this way; the real app has only been checked on the current version.
