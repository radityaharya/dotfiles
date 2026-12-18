# Auto-name the Zellij tab this shell lives in: the running command while it runs,
# the folder name at the prompt. Tabs you rename by hand are left alone.
[[ -n "$ZELLIJ" && -n "$ZELLIJ_PANE_ID" ]] && (( $+commands[zellij] )) || return

typeset -g __zj_tab_id="" __zj_tab_last="" __zj_tab_pinned=0

__zj_tab_lookup() {
  local json
  json=$(zellij action list-panes --tab --json 2>/dev/null) || return 1
  __zj_tab_id=$(print -r -- "$json" | jq -r --argjson p "$ZELLIJ_PANE_ID" \
    '.[] | select(.is_plugin == false and .id == $p) | .tab_id' 2>/dev/null)
  [[ -n "$__zj_tab_id" ]]
}

__zj_tab_rename() {
  (( __zj_tab_pinned )) && return
  local name="${1[1,24]}"
  [[ "$name" == "$__zj_tab_last" ]] && return
  [[ -n "$__zj_tab_id" ]] || __zj_tab_lookup || return

  # Stop auto-naming if the tab now has a name we didn't set (renamed by hand).
  if [[ -n "$__zj_tab_last" ]]; then
    local current
    current=$(zellij action list-tabs --json 2>/dev/null \
      | jq -r --argjson t "$__zj_tab_id" '.[] | select(.tab_id == $t) | .name' 2>/dev/null)
    if [[ -n "$current" && "$current" != "$__zj_tab_last" ]]; then
      __zj_tab_pinned=1
      return
    fi
  fi

  __zj_tab_last="$name"
  zellij action rename-tab-by-id "$__zj_tab_id" "$name" &>/dev/null &!
}

__zj_tab_precmd() {
  local name="${PWD:t}"
  [[ "$PWD" == "$HOME" ]] && name="~"
  __zj_tab_rename "$name"
}

__zj_tab_preexec() {
  local -a words=(${(z)1})
  local cmd="${words[1]}"
  case "$cmd" in
    sudo|exec|time|nohup) cmd="${words[2]}" ;;
  esac
  case "$cmd" in
    ''|cd|ls|la|l|ll|z|c|clear|pwd|cat|echo|print|which|..|.-) return ;;
    dc|d|pnpm|bun|npm|npx|git|docker|go|py|python|python3|uv|systemctl)
      cmd="${cmd} ${words[2]}" ;;
  esac
  __zj_tab_rename "${PWD:t}: ${cmd%% }"
}

autoload -Uz add-zsh-hook
add-zsh-hook precmd __zj_tab_precmd
add-zsh-hook preexec __zj_tab_preexec
