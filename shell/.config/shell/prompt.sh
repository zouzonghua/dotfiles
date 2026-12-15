# shell/prompt.sh
#
# Modern space-separated prompt:
# - user@host in green
# - cwd in blue
# - git branch with Nerd Font icon (green when clean, red when dirty)

prompt_git_state() {
  local git_status line branch oid
  git_status=$(git status --porcelain=v2 --branch --no-ahead-behind 2>/dev/null) || return

  PROMPT_GIT_BRANCH=''
  PROMPT_GIT_DIRTY=0
  while IFS= read -r line; do
    case "$line" in
      "# branch.head "*) branch=${line#\# branch.head }; PROMPT_GIT_BRANCH=$branch ;;
      "# branch.oid "*) oid=${line#\# branch.oid } ;;
      "# "*) ;;
      *) PROMPT_GIT_DIRTY=1 ;;
    esac
  done <<< "$git_status"

  if [ "$PROMPT_GIT_BRANCH" = '(detached)' ]; then
    PROMPT_GIT_BRANCH=${oid:0:7}
  fi
  [ -n "$PROMPT_GIT_BRANCH" ]
}

prompt_git_segment() {
  local shell_kind="$1"
  local color_open color_close branch
  local icon=$'\xef\x84\xa6'
  prompt_git_state || return

  branch=$PROMPT_GIT_BRANCH
  case "$shell_kind" in
    zsh)
      if [ "$PROMPT_GIT_DIRTY" -eq 1 ]; then
        color_open='%F{red}'
      else
        color_open='%F{green}'
      fi
      color_close='%f'
      # Escape '%' so branch names are not re-interpreted by Zsh PROMPT_SUBST.
      branch=${branch//\%/%%}
      ;;
    bash)
      if [ "$PROMPT_GIT_DIRTY" -eq 1 ]; then
        color_open=$'\001\033[31m\002'
      else
        color_open=$'\001\033[32m\002'
      fi
      color_close=$'\001\033[0m\002'
      ;;
  esac

  printf ' %s%s %s%s' "$color_open" "$icon" "$branch" "$color_close"
}

if [ -n "${ZSH_VERSION-}" ]; then
  setopt PROMPT_SUBST
  PROMPT='%B%F{green}%n@%m%f%b %B%F{blue}%~%f%b$(prompt_git_segment zsh) %# '

elif [ -n "${BASH_VERSION-}" ]; then
  PS1='\[\033[01;32m\]\u@\h\[\033[00m\] \[\033[01;34m\]\w\[\033[00m\]$(prompt_git_segment bash) \$ '
fi
