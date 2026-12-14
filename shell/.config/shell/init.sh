# shell/init.sh
#
# Single entry point for shell customizations managed by this repo.
if [ -z "${SSH_CONNECTION-}" ] && [ -S "${HOME}/.bitwarden-ssh-agent.sock" ]; then
  export SSH_AUTH_SOCK="${HOME}/.bitwarden-ssh-agent.sock"
elif [ -n "${SSH_CONNECTION-}" ] && [ -S "${HOME}/.ssh/ssh_auth_sock" ]; then
  export SSH_AUTH_SOCK="${HOME}/.ssh/ssh_auth_sock"
fi

[ -f "${HOME}/.config/shell/history.sh" ] && . "${HOME}/.config/shell/history.sh"
[ -f "${HOME}/.config/shell/aliases.sh" ] && . "${HOME}/.config/shell/aliases.sh"
[ -f "${HOME}/.config/shell/prompt.sh" ] && . "${HOME}/.config/shell/prompt.sh"
