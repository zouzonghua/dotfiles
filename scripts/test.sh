#!/bin/bash

set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(dirname "$script_dir")"
tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT

run_make() {
	local home="$1"
	shift
	if ! HOME="$home" make -s --no-print-directory -C "$repo_root" "$@" > "${tmp_dir}/make.log" 2>&1; then
		cat "${tmp_dir}/make.log" >&2
		return 1
	fi
}

expect_make_failure() {
	local home="$1"
	shift
	if HOME="$home" make -s --no-print-directory -C "$repo_root" "$@" >/dev/null 2>&1; then
		printf 'error: command unexpectedly succeeded: make %s\n' "$*" >&2
		exit 1
	fi
}

# Optional version failures must warn; required version failures must fail.
fake_bin="${tmp_dir}/fake-bin"
mkdir -p "$fake_bin"
printf '%s\n' '#!/bin/sh' "printf 'NVIM v0.11.4\\n'" > "${fake_bin}/nvim"
chmod +x "${fake_bin}/nvim"
PATH="${fake_bin}:$PATH" bash "${repo_root}/scripts/check.sh" > "${tmp_dir}/nvim-check.out"
grep -Fq 'nvim >= 0.12            [WARN]' "${tmp_dir}/nvim-check.out"

printf '%s\n' '#!/bin/sh' "printf 'git version 2.36.0\\n'" > "${fake_bin}/git"
chmod +x "${fake_bin}/git"
if PATH="${fake_bin}:$PATH" bash "${repo_root}/scripts/check.sh" git > "${tmp_dir}/git-check.out"; then
	printf 'error: unsupported Git version was accepted\n' >&2
	exit 1
fi
grep -Fq 'git >= 2.37             [FAIL]' "${tmp_dir}/git-check.out"

# Full install must be repeatable and uninstall must restore rc files exactly.
full_home="${tmp_dir}/full-home"
mkdir -p "${full_home}/.ssh"
printf 'without-newline' > "${full_home}/.bashrc"
printf 'with-newline\n' > "${full_home}/.zshrc"
cp "${full_home}/.bashrc" "${tmp_dir}/bashrc.before"
cp "${full_home}/.zshrc" "${tmp_dir}/zshrc.before"

run_make "$full_home" PROFILE=server dry-run
run_make "$full_home" PROFILE=server install
[[ -L "${full_home}/.agents/skills/karpathy-guidelines/SKILL.md" ]]
cmp -s "${full_home}/.agents/skills/karpathy-guidelines/SKILL.md" "${repo_root}/agents/skills/karpathy-guidelines/SKILL.md"
if [[ "$(uname -s)" == "Darwin" ]]; then
	[[ -L "${full_home}/.config/aerospace/aerospace.toml" ]]
	cmp -s "${full_home}/.config/aerospace/aerospace.toml" "${repo_root}/aerospace/.config/aerospace/aerospace.toml"
fi
[[ ! -e "${full_home}/.codex/skills/karpathy-guidelines/SKILL.md" ]]
[[ "$(tail -n 3 "${full_home}/.bashrc")" == "$(printf '%s\n%s\n%s' '# BEGIN ZOUZONGHUA DOTFILES' '[ -f ~/.config/shell/init.sh ] && source ~/.config/shell/init.sh' '# END ZOUZONGHUA DOTFILES')" ]]
[[ "$(tail -n 3 "${full_home}/.zshrc")" == "$(printf '%s\n%s\n%s' '# BEGIN ZOUZONGHUA DOTFILES' '[ -f ~/.config/shell/init.sh ] && source ~/.config/shell/init.sh' '# END ZOUZONGHUA DOTFILES')" ]]
run_make "$full_home" PROFILE=server install
run_make "$full_home" PROFILE=server uninstall
cmp -s "${full_home}/.bashrc" "${tmp_dir}/bashrc.before"
cmp -s "${full_home}/.zshrc" "${tmp_dir}/zshrc.before"
[[ -z "$(find "$full_home" -type l -print -quit)" ]]

# Stow conflicts must fail without modifying user data or creating partial links.
conflict_home="${tmp_dir}/conflict-home"
mkdir -p "${conflict_home}/.config/tmux"
printf 'user tmux config\n' > "${conflict_home}/.config/tmux/tmux.conf"
cp "${conflict_home}/.config/tmux/tmux.conf" "${tmp_dir}/tmux.conf.before"
expect_make_failure "$conflict_home" tmux
cmp -s "${conflict_home}/.config/tmux/tmux.conf" "${tmp_dir}/tmux.conf.before"
[[ -z "$(find "$conflict_home" -type l -print -quit)" ]]

# A single package must not trigger unrelated Shell or SSH setup.
scoped_home="${tmp_dir}/scoped-home"
mkdir -p "${scoped_home}/.config/shell" "${scoped_home}/.ssh"
: > "${scoped_home}/.config/shell/init.sh"
printf '%s\n%s\n%s\n' \
	'# END ZOUZONGHUA DOTFILES' \
	'# BEGIN ZOUZONGHUA DOTFILES' \
	'[ -f ~/.config/shell/init.sh ] && source ~/.config/shell/init.sh' > "${scoped_home}/.bashrc"
: > "${scoped_home}/.zshrc"
printf 'LocalForward 8080 localhost:8080\n' > "${scoped_home}/.ssh/config.local"
chmod 644 "${scoped_home}/.ssh/config.local"
cp "${scoped_home}/.bashrc" "${tmp_dir}/scoped-bashrc.before"

run_make "$scoped_home" tmux
cmp -s "${scoped_home}/.bashrc" "${tmp_dir}/scoped-bashrc.before"
find "${scoped_home}/.ssh/config.local" -perm 0644 -print -quit | grep -q .
expect_make_failure "$scoped_home" shell

# Modified managed blocks must never be overwritten or removed.
modified_home="${tmp_dir}/modified-home"
mkdir -p "$modified_home"
printf '%s\n%s\n%s\n' \
	'# BEGIN ZOUZONGHUA DOTFILES' \
	'echo user-modification' \
	'# END ZOUZONGHUA DOTFILES' > "${modified_home}/.bashrc"
: > "${modified_home}/.zshrc"
cp "${modified_home}/.bashrc" "${tmp_dir}/modified-bashrc.before"
if HOME="$modified_home" bash "${repo_root}/scripts/setup.sh" --check shell >/dev/null 2>&1; then
	printf 'error: modified Shell block was accepted by setup\n' >&2
	exit 1
fi
if HOME="$modified_home" bash "${repo_root}/scripts/uninstall.sh" --check >/dev/null 2>&1; then
	printf 'error: modified Shell block was accepted by uninstall\n' >&2
	exit 1
fi
cmp -s "${modified_home}/.bashrc" "${tmp_dir}/modified-bashrc.before"

# Valid managed blocks followed by user content (e.g., pnpm/nvm) must succeed and uninstall cleanly.
misplaced_home="${tmp_dir}/misplaced-home"
mkdir -p "$misplaced_home"
printf '%s\n%s\n%s\n%s\n' \
	'# BEGIN ZOUZONGHUA DOTFILES' \
	'[ -f ~/.config/shell/init.sh ] && source ~/.config/shell/init.sh' \
	'# END ZOUZONGHUA DOTFILES' \
	'export USER_CONTENT=1' > "${misplaced_home}/.zshrc"
: > "${misplaced_home}/.bashrc"
cp "${misplaced_home}/.zshrc" "${tmp_dir}/misplaced-zshrc.before"
run_make "$misplaced_home" shell
cmp -s "${misplaced_home}/.zshrc" "${tmp_dir}/misplaced-zshrc.before"
run_make "$misplaced_home" uninstall
[[ "$(cat "${misplaced_home}/.zshrc")" == "export USER_CONTENT=1" ]]

# Explicitly source the installed config: detached startup can hide errors.
(
	export HOME="$scoped_home"
	unset TMUX
	tmux_socket="dotfiles-test-$$"
	tmux -L "$tmux_socket" -f /dev/null new-session -d -s dotfiles-test
	trap 'tmux -L "$tmux_socket" kill-server' EXIT
	tmux -L "$tmux_socket" source-file "${HOME}/.config/tmux/tmux.conf"
)

# SSH Agent Socket Binding Unit Tests (path selection and symlink updates, not agent protocol).
sh -n "${repo_root}/ssh/.ssh/rc"
agent_home="${tmp_dir}/agent-home"
mkdir -p "${agent_home}/.ssh"
chmod 700 "${agent_home}/.ssh"
run_make "$agent_home" ssh
find -L "${agent_home}/.ssh/rc" -perm 0600 -print -quit | grep -q .

if command -v python3 >/dev/null 2>&1; then
	sock_a="${tmp_dir}/agent-a.sock"
	sock_b="${tmp_dir}/agent-b.sock"
	sock_bw="${agent_home}/.bitwarden-ssh-agent.sock"
	python3 -c "import socket, sys
for p in sys.argv[1:]:
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    s.bind(p)" "$sock_a" "$sock_b" "$sock_bw"

	# Non-interactive SSH must not create or overwrite ssh_auth_sock.
	HOME="$agent_home" SSH_TTY="" SSH_AUTH_SOCK="$sock_a" sh "${repo_root}/ssh/.ssh/rc" </dev/null
	[[ ! -e "${agent_home}/.ssh/ssh_auth_sock" ]]

	# Interactive logins must pin ssh_auth_sock to the latest login's socket.
	HOME="$agent_home" SSH_TTY="/dev/pts/0" SSH_AUTH_SOCK="$sock_a" sh "${repo_root}/ssh/.ssh/rc" </dev/null
	[[ "$(readlink "${agent_home}/.ssh/ssh_auth_sock")" == "$sock_a" ]]

	HOME="$agent_home" SSH_TTY="/dev/pts/1" SSH_AUTH_SOCK="$sock_b" sh "${repo_root}/ssh/.ssh/rc" </dev/null
	[[ "$(readlink "${agent_home}/.ssh/ssh_auth_sock")" == "$sock_b" ]]

	# Subsequent non-interactive commands or logins without an agent must preserve the active socket.
	HOME="$agent_home" SSH_TTY="" SSH_AUTH_SOCK="$sock_a" sh "${repo_root}/ssh/.ssh/rc" </dev/null
	[[ "$(readlink "${agent_home}/.ssh/ssh_auth_sock")" == "$sock_b" ]]

	HOME="$agent_home" SSH_TTY="/dev/pts/2" SSH_AUTH_SOCK="" sh "${repo_root}/ssh/.ssh/rc" </dev/null
	[[ "$(readlink "${agent_home}/.ssh/ssh_auth_sock")" == "$sock_b" ]]

	# A broken symlink target must recover on the next qualifying interactive login.
	rm -f "$sock_b"
	[[ -L "${agent_home}/.ssh/ssh_auth_sock" ]]
	HOME="$agent_home" SSH_TTY="/dev/pts/3" SSH_AUTH_SOCK="$sock_a" sh "${repo_root}/ssh/.ssh/rc" </dev/null
	[[ "$(readlink "${agent_home}/.ssh/ssh_auth_sock")" == "$sock_a" ]]

	# Non-interactive shells must leave SSH_AUTH_SOCK untouched.
	non_interactive_sock="$(
		HOME="$agent_home" bash -c 'export SSH_CONNECTION="1.2.3.4 1000 5.6.7.8 22"; export SSH_AUTH_SOCK="$2"; source "$1"; printf "%s" "$SSH_AUTH_SOCK"' _ "${repo_root}/shell/.config/shell/init.sh" "$sock_a"
	)"
	[[ "$non_interactive_sock" == "$sock_a" ]]

	# Interactive shells must select local Bitwarden vs remote fixed symlink.
	local_sock="$(
		HOME="$agent_home" bash -ic 'unset SSH_CONNECTION SSH_AUTH_SOCK; source "$1"; printf "%s" "$SSH_AUTH_SOCK"' _ "${repo_root}/shell/.config/shell/init.sh"
	)"
	[[ "$local_sock" == "$sock_bw" ]]

	remote_sock="$(
		HOME="$agent_home" bash -ic 'export SSH_CONNECTION="1.2.3.4 1000 5.6.7.8 22"; unset SSH_AUTH_SOCK; source "$1"; printf "%s" "$SSH_AUTH_SOCK"' _ "${repo_root}/shell/.config/shell/init.sh"
	)"
	[[ "$remote_sock" == "${agent_home}/.ssh/ssh_auth_sock" ]]
fi

# Verify tmux-space installation, PATH integration, and session creation.
sh -n "${repo_root}/tmux/.local/bin/tmux-space"
[[ -x "${scoped_home}/.local/bin/tmux-space" ]]
path_with_local_bin="$(
	HOME="$scoped_home" bash -c 'PATH="/usr/bin:/bin"; source "$1"; printf "%s" "$PATH"' _ "${repo_root}/shell/.config/shell/init.sh"
)"
[[ ":${path_with_local_bin}:" == *":${scoped_home}/.local/bin:"* ]]

space_home="${tmp_dir}/space-home"
mkdir -p "${space_home}/personal"
(
	export HOME="$space_home"
	unset TMUX
	space_tmux_tmp="${tmp_dir}/space-tmux"
	mkdir -p "$space_tmux_tmp"
	chmod 700 "$space_tmux_tmp"
	export TMUX_TMPDIR="$space_tmux_tmp"
	trap 'tmux kill-server >/dev/null 2>&1 || true' EXIT

	if "${repo_root}/tmux/.local/bin/tmux-space" invalid >/dev/null 2>&1; then
		printf 'error: tmux-space accepted invalid session name\n' >&2
		exit 1
	fi
	if "${repo_root}/tmux/.local/bin/tmux-space" work >/dev/null 2>&1; then
		printf 'error: tmux-space succeeded with missing work directory\n' >&2
		exit 1
	fi

	# attach-session fails without a TTY after creating the session; verify created windows.
	"${repo_root}/tmux/.local/bin/tmux-space" home >/dev/null 2>&1 || true
	windows="$(tmux list-windows -t '=home' -F '#{window_index}:#{window_name}')"
	expected_windows="$(printf '1:lab\n2:note\n3:fin\n4:env\n5:aac\n6:misc')"
	[[ "$windows" == "$expected_windows" ]]
)

printf 'all tests passed\n'
