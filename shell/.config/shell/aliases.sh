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
    img2() {
        local host="${1:-${DOTFILES_IMG_HOST-}}" dir="${2:-/tmp}"
        local tmp src ext remote w h rc=1
        [[ -n "$host" ]] || { printf 'usage: img2 <host> [remote_dir]\n' >&2; return 1; }
        tmp="$(mktemp -d)" || return 1

        if osascript -e 'clipboard info' 2>/dev/null | grep -Fq '«class furl»'; then
            src="$(osascript -e 'POSIX path of (the clipboard as «class furl»)' 2>/dev/null || true)"
            ext="$(printf '%s' "${src##*.}" | tr '[:upper:]' '[:lower:]')"
            case "$ext" in
                png|jpg|jpeg|webp|gif) [[ -f "$src" ]] ;;
                *) false ;;
            esac || { printf 'error: clipboard file is not an image: %s\n' "$src" >&2; command rm -rf "$tmp"; return 1; }
        else
            command -v pngpaste >/dev/null 2>&1 || { printf 'error: pngpaste not found\n' >&2; command rm -rf "$tmp"; return 1; }
            ext="png"; src="${tmp}/clip.png"
            pngpaste "$src" || { command rm -rf "$tmp"; return 1; }
        fi

        if [[ "$ext" == "png" || "$ext" == "jpg" || "$ext" == "jpeg" ]] && command -v sips >/dev/null 2>&1; then
            read -r w h <<EOF
$(sips -g pixelWidth -g pixelHeight "$src" 2>/dev/null | awk '/pixelWidth:/{w=$2} /pixelHeight:/{h=$2} END{if(w~/^[0-9]+$/ && h~/^[0-9]+$/) print w, h}')
EOF
            local -a sips_opts=(-s format jpeg -s formatOptions 85)
            [[ -n "$w" && -n "$h" ]] && (( w > 2048 || h > 2048 )) && sips_opts=(-Z 2048 "${sips_opts[@]}")
            sips "${sips_opts[@]}" "$src" --out "${tmp}/out.jpg" >/dev/null 2>&1 || true
            if [[ -s "${tmp}/out.jpg" ]] && (( $(wc -c < "${tmp}/out.jpg") < $(wc -c < "$src") )); then
                src="${tmp}/out.jpg"; ext="jpg"
            fi
        fi

        remote="${dir%/}/clip_$(date +%Y%m%d_%H%M%S).${ext}"
        if scp -q "$src" "${host}:${remote}"; then
            printf '%s' "$remote" | pbcopy
            printf 'copied: %s\n' "$remote"
            rc=0
        fi
        command rm -rf "$tmp"
        return "$rc"
    }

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
