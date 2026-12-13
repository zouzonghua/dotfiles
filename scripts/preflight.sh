#!/bin/bash

set -euo pipefail

if [[ "$#" -eq 0 ]]; then
	printf 'usage: %s <package>...\n' "$0" >&2
	exit 2
fi

command -v stow >/dev/null 2>&1 || {
	printf 'stow is required\n' >&2
	exit 1
}

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
for package in "$@"; do
	if [[ "$package" == "git" ]]; then
		bash "${script_dir}/check.sh" git
	fi
done
bash "${script_dir}/setup.sh" --check "$@"

# Validate the complete Stow transaction before changing anything under HOME.
stow --simulate --verbose --restow --no-folding -t "$HOME" "$@"
