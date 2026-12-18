# zj: pick a Zellij session with fzf (attach, resurrect, create, kill).
#   zj           - picker
#   zj <name>    - attach or create <name>
# In the picker: enter = attach/create, ctrl-x = kill + delete the session.
zj() {
  if [[ -n "$ZELLIJ" ]]; then
    print -u2 "zj: already inside Zellij (session: $ZELLIJ_SESSION_NAME). Use Ctrl+O w to switch."
    return 1
  fi

  if [[ -n "$1" ]]; then
    zellij attach --create "$1"
    return
  fi

  local default_name="${PWD:t}"
  [[ "$PWD" == "$HOME" ]] && default_name="home"
  default_name="${default_name//[^A-Za-z0-9_-]/-}"

  local out key choice
  out=$(
    {
      print -r -- "+ new: $default_name"
      zellij list-sessions --no-formatting 2>/dev/null \
        | sed -E 's/^([^ ]+) \[Created ([0-9]+[a-z]+)[^]]*\](.*)$/\1\t\2\t\3/' \
        | awk -F'\t' '{ state = ($3 ~ /EXITED/) ? "exited" : "live"; printf "%d %-24s %-7s %s ago\n", (state == "live"), $1, state, $2 }' \
        | sort -s -k1,1nr | cut -d' ' -f2-
    } | fzf --height=40% --reverse --no-sort --prompt='zellij> ' \
            --header='enter: attach/create · ctrl-x: kill+delete · type a new name to create' \
            --print-query --expect=ctrl-x
  ) || [[ -n "$out" ]] || return 0

  local query=${${(f)out}[1]}
  key=${${(f)out}[2]}
  choice=${${(f)out}[3]}

  if [[ "$key" == ctrl-x ]]; then
    [[ -z "$choice" || "$choice" == "+ new:"* ]] && return 0
    choice=${choice%% *}
    zellij kill-session "$choice" 2>/dev/null
    zellij delete-session "$choice" 2>/dev/null && print "deleted $choice"
    return
  fi

  if [[ -z "$choice" ]]; then
    [[ -n "$query" ]] || return 0
    zellij attach --create "$query"
  elif [[ "$choice" == "+ new:"* ]]; then
    zellij attach --create "${query:-$default_name}"
  else
    zellij attach "${choice%% *}"
  fi
}

# Open a project layout as a named session for the current folder.
__zj_layout() {
  local layout=$1 name="${PWD:t}"
  name="${name//[^A-Za-z0-9_-]/-}"
  if [[ -n "$ZELLIJ" ]]; then
    zellij action new-tab --layout "$layout" --name "$name" --cwd "$PWD"
  elif zellij list-sessions --short --no-formatting 2>/dev/null | grep -qx "$name"; then
    zellij attach "$name"
  else
    zellij --new-session-with-layout "$layout" --session "$name"
  fi
}

zj-compose() { __zj_layout compose }
zj-dev() { __zj_layout dev }
