# shell/init.sh
#
# Single entry point for shell customizations managed by this repo.
case ":${PATH}:" in
  *:"${HOME}/.local/bin":*) ;;
  *) [ -d "${HOME}/.local/bin" ] && PATH="${HOME}/.local/bin:${PATH}" ;;
esac
export PATH

# SSH Agent (interactive shells only, to avoid overriding forwarded sockets before ~/.ssh/rc)
case "$-" in
  *i*)
    if [ -n "${SSH_CONNECTION-}" ]; then
      export SSH_AUTH_SOCK="${HOME}/.ssh/ssh_auth_sock"
    elif [ -S "${HOME}/.bitwarden-ssh-agent.sock" ]; then
      export SSH_AUTH_SOCK="${HOME}/.bitwarden-ssh-agent.sock"
    fi
    ;;
esac

[ -f "${HOME}/.config/shell/history.sh" ] && . "${HOME}/.config/shell/history.sh"
[ -f "${HOME}/.config/shell/aliases.sh" ] && . "${HOME}/.config/shell/aliases.sh"
[ -f "${HOME}/.config/shell/prompt.sh" ] && . "${HOME}/.config/shell/prompt.sh"
