# shell/aliases.sh

# Safety
alias rm='rm -i'
alias cp='cp -i'
alias mv='mv -i'

# Productivity
if [[ "$(uname -s)" == "Darwin" ]]; then
    alias ls='ls -G'
else
    alias ls='ls --color=auto'
fi

# Terminal specific
if [[ "${TERM-}" == "xterm-kitty" ]] && command -v kitty >/dev/null 2>&1; then
    alias ssh="kitty +kitten ssh"
fi

# Upload clipboard image to remote host (macOS local only)
if [[ "$(uname -s)" == "Darwin" && -z "${SSH_CONNECTION-}" ]]; then
    img2() (
        local host="${1:-${DOTFILES_IMG_HOST-}}" dir="${2:-/tmp}"
        local tmp src ext remote qdir t0 elapsed
        [[ -n "$host" ]] || { printf 'usage: img2 <host> [remote_dir]\n' >&2; exit 1; }

        if [[ -n "${ZSH_VERSION-}" ]] && zmodload zsh/datetime 2>/dev/null; then
            t0="$EPOCHREALTIME"
        else
            t0="$SECONDS"
        fi

        tmp="$(mktemp -d)" || exit 1
        trap 'command rm -rf -- "$tmp"' EXIT

        if osascript -e 'clipboard info' 2>/dev/null | grep -Fq '«class furl»'; then
            src="$(osascript -e 'POSIX path of (the clipboard as «class furl»)' 2>/dev/null || true)"
            ext="$(printf '%s' "${src##*.}" | tr '[:upper:]' '[:lower:]')"
            case "$ext" in
                png|jpg|jpeg|webp|gif) [[ -f "$src" ]] ;;
                *) false ;;
            esac || { printf 'error: clipboard file is not an image: %s\n' "$src" >&2; exit 1; }
        else
            command -v pngpaste >/dev/null 2>&1 || { printf 'error: pngpaste not found\n' >&2; exit 1; }
            ext="png"; src="${tmp}/clip.png"
            pngpaste "$src" || exit 1
        fi

        qdir="'$(printf '%s' "${dir%/}" | sed "s/'/'\\\\''/g")'"
        remote="$(ssh -T "$host" "umask 077 && d=\$(mktemp -d ${qdir}/img2.XXXXXX) && f=\"\$d/image.${ext}\" && cat > \"\$f\" && printf '%s' \"\$f\"" < "$src")" || exit 1

        printf '%s' "$remote" | pbcopy || {
            printf 'error: clipboard write failed\n' >&2
            printf 'uploaded: %s\n' "$remote" >&2
            exit 1
        }

        if [[ -n "${ZSH_VERSION-}" && "$t0" == *.* ]]; then
            elapsed="$(awk -v a="$t0" -v b="$EPOCHREALTIME" 'BEGIN { printf "%.2fs", b - a }')"
        else
            elapsed="$(( SECONDS - t0 ))s"
        fi
        printf 'copied: %s (%s)\n' "$remote" "$elapsed"
    )

    if [[ -n "${ZSH_VERSION-}" ]] && command -v compdef >/dev/null 2>&1; then
        _img2() {
            [[ "$CURRENT" -eq 2 ]] || return 0
            local -a hosts; local f h
            while IFS= read -r h; do [[ -n "$h" ]] && hosts+=("$h"); done <<EOF
$(for f in ~/.ssh/config ~/.ssh/config.local ~/.orbstack/ssh/config; do [[ -r "$f" ]] && awk '{sub(/#.*/,"")} /^[ \t]*[Hh]ost[ \t]+/{for(i=2;i<=NF;i++) if($i !~ /[*?!]/) print $i}' "$f"; done)
EOF
            (( ${#hosts[@]} )) && compadd -a hosts
        }
        compdef _img2 img2
    fi
fi
