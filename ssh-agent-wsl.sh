# Bridges the WSL SSH agent socket to Windows Pageant via npiperelay + socat.
#
# Usage (in .bashrc):
#   source ~/ssh-agent-wsl.sh   # defines ssh_agent_bridge()
#   ssh_agent_bridge            # establish bridge at startup (silent, idempotent)
#
# Force a teardown and rebuild interactively:
#   ssh_agent_bridge --force

ssh_agent_bridge() {
    export SSH_AUTH_SOCK="$HOME/.ssh/agent.sock"

    local force=0
    [ "$1" = "--force" ] && force=1

    # Both default to well-known locations under WIN_HOME, but can be
    # overridden by exporting NPIPERELAY_BIN / PAGEANT_CONF before calling.
    local npiperelay_bin="${NPIPERELAY_BIN:-${WIN_HOME}/AppData/Local/Microsoft/WinGet/Packages/albertony.npiperelay_Microsoft.Winget.Source_8wekyb3d8bbwe/npiperelay.exe}"
    local conf_file="${PAGEANT_CONF:-${WIN_HOME}/.ssh/pageant.conf}"
    local pageant_pipe
    pageant_pipe=$(grep -i "IdentityAgent" "$conf_file" | awk '{print $2}' | sed 's/\\/\//g' | tr -d '"\r')

    if [ "$force" = 1 ]; then
        echo "ssh-agent bridge: tearing down existing bridge"
        pkill -f "socat UNIX-LISTEN:${SSH_AUTH_SOCK}"
        rm -f "${SSH_AUTH_SOCK}"
    fi

    if ! ss -elx | grep -q "${SSH_AUTH_SOCK}"; then
        rm -f "${SSH_AUTH_SOCK}"
        ( setsid nohup socat UNIX-LISTEN:"${SSH_AUTH_SOCK}",fork EXEC:"${npiperelay_bin} ${pageant_pipe}" >/dev/null 2>&1 & )
    fi

    if [ "$force" = 1 ]; then
        local i
        for i in 1 2 3 4 5; do
            ss -elx | grep -q "${SSH_AUTH_SOCK}" && break
            sleep 0.2
        done
        if ss -elx | grep -q "${SSH_AUTH_SOCK}"; then
            echo "ssh-agent bridge: re-established"
        else
            echo "ssh-agent bridge: FAILED to establish" >&2
        fi
    fi
}
