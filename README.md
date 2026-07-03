# WSL to Pageant SSH agent bridge

`ssh-agent-wsl.sh` lets SSH clients inside WSL use the keys held by
[Pageant](https://www.chiark.greenend.org.uk/~sgtatham/putty/) running on
Windows, so you don't need a separate agent (or a copy of your keys) in WSL.

It exposes a Unix socket at `~/.ssh/agent.sock` (via `SSH_AUTH_SOCK`) and
bridges it to Pageant's Windows named pipe using `socat` + `npiperelay.exe`.

## How it works

`socat` listens on the Unix socket and forwards each connection through
`npiperelay.exe` to Pageant's named pipe. The pipe path is read from Pageant's
OpenSSH config file (the `IdentityAgent` line). The bridge is started once and
is idempotent — sourcing it repeatedly (e.g. from `.bashrc`) does nothing if the
bridge is already up.

## Prerequisites

**Windows side**

- **Pageant** running with your keys loaded, and configured to publish an
  OpenSSH-compatible named pipe **and** write its config to
  `%USERPROFILE%\.ssh\pageant.conf`:

  ```
  pageant --openssh-config %USERPROFILE%\.ssh\pageant.conf
  ```

  That file must contain an `IdentityAgent \\.\pipe\...` line — the script
  parses the pipe path from it.

- **npiperelay.exe** installed. Via winget:

  ```
  winget install albertony.npiperelay
  ```

  By default the script expects it under the winget package path
  (`.../albertony.npiperelay_.../npiperelay.exe`); set `NPIPERELAY_BIN` to
  override (see below).

**WSL side**

- **`socat`** installed:

  ```
  sudo apt install socat
  ```

- **`WIN_HOME`** environment variable set to your Windows user home as seen from
  WSL, e.g.:

  ```bash
  export WIN_HOME="/mnt/c/Users/<you>"
  ```

  It's used to build the default locations of both `npiperelay.exe` and
  `pageant.conf`.

## Overriding the defaults

If your `npiperelay.exe` or Pageant config live somewhere other than the
`WIN_HOME`-based defaults, export these before calling the script (they take
precedence over the defaults):

| Variable         | Default                                                                                          |
| ---------------- | ------------------------------------------------------------------------------------------------ |
| `NPIPERELAY_BIN` | `$WIN_HOME/AppData/Local/Microsoft/WinGet/Packages/albertony.npiperelay_.../npiperelay.exe`       |
| `PAGEANT_CONF`   | `$WIN_HOME/.ssh/pageant.conf`                                                                     |

```bash
export NPIPERELAY_BIN="/mnt/c/tools/npiperelay.exe"
export PAGEANT_CONF="/mnt/c/Users/<you>/.ssh/pageant.conf"
```

## Usage

Add to your `.bashrc`:

```bash
source ~/ssh-agent-wsl.sh   # defines ssh_agent_bridge()
ssh_agent_bridge         # establish the bridge at startup (silent, idempotent)
```

To tear down and rebuild the bridge if it stops working:

```bash
ssh_agent_bridge --force
```

`--force` kills the existing bridge, restarts it, verifies the socket is
listening, and prints the result. Without `--force` the script is silent and
does nothing when the bridge is already up.

Verify keys are visible:

```bash
ssh-add -l
```
