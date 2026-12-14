#!/bin/bash

set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${script_dir}/lib/shell-block.sh"

ensure_block() {
	local file="$1"
	local content="$2"
	local tmp_file state_dir state_file last_byte
	touch "$file"

	if grep -Fqx "$block_start" "$file"; then
		return 0
	fi

	tmp_file="$(mktemp)"
	cat "$file" > "$tmp_file"

	state_dir="${HOME}/.local/state/dotfiles"
	state_file="${state_dir}/$(basename "$file").missing-final-newline"
	if [[ -s "$tmp_file" ]]; then
		last_byte="$(tail -c 1 "$tmp_file" | od -An -tx1 | tr -d ' ')"
		if [[ "$last_byte" != "0a" ]]; then
			mkdir -p "$state_dir"
			touch "$state_file"
			printf '\n' >> "$tmp_file"
		else
			rm -f "$state_file"
		fi
	fi
	printf '%s\n%s\n%s\n' "$block_start" "$content" "$block_end" >> "$tmp_file"
	cat "$tmp_file" > "$file"
	rm -f "$tmp_file"
}

setup_ssh_permissions() {
	local config_file
	if [[ -d "${HOME}/.ssh" ]]; then
		chmod 700 "${HOME}/.ssh"
	fi

	for config_file in "${HOME}/.ssh/config" "${HOME}/.ssh/config.local" "${HOME}/.ssh/rc" "${HOME}/.ssh/"*.pub; do
		if [[ -f "$config_file" ]]; then
			chmod 600 "$config_file"
		fi
	done
}

setup_shell_init() {
	local rc
	[[ -f "${HOME}/.config/shell/init.sh" ]] || return 0

	for rc in "${HOME}/.zshrc" "${HOME}/.bashrc"; do
		validate_block "$rc" --create
	done
	for rc in "${HOME}/.zshrc" "${HOME}/.bashrc"; do
		ensure_block "$rc" "$shell_init_source"
	done
}

setup_macos_fonts() {
	local src_dir="/System/Applications/Utilities/Terminal.app/Contents/Resources/Fonts"
	local dst_dir="${HOME}/Library/Fonts"
	local font target

	[[ "$(uname -s)" == "Darwin" ]] || return 0
	[[ -d "$src_dir" ]] || return 0

	mkdir -p "$dst_dir"
	for font in "${src_dir}"/SF-Mono-*.otf; do
		[[ -f "$font" ]] || continue
		target="${dst_dir}/$(basename "$font")"
		if [[ ! -f "$target" ]] || ! cmp -s "$font" "$target"; then
			cp "$font" "$target"
		fi
	done
}

check_only=0
if [[ "${1-}" == "--check" ]]; then
	check_only=1
	shift
fi

packages=("$@")

should_setup() {
	local target="$1"
	local package
	[[ "${#packages[@]}" -eq 0 ]] && return 0
	for package in "${packages[@]}"; do
		[[ "$package" == "$target" ]] && return 0
	done
	return 1
}

if [[ "$check_only" -eq 1 ]]; then
	if should_setup shell; then
		for rc in "${HOME}/.zshrc" "${HOME}/.bashrc"; do
			validate_block "$rc" --create
		done
	fi
	exit 0
fi

should_setup ssh && setup_ssh_permissions
should_setup shell && setup_shell_init
should_setup ghostty && setup_macos_fonts
exit 0
