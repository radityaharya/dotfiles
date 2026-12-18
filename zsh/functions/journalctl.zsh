# Resolve a unit name to "--user" or "" depending on where it lives.
__unit_scope() {
  local unit="$1"
  [[ "$unit" == *.* ]] || unit="$unit.service"
  if systemctl --user cat "$unit" &>/dev/null; then
    print -- "--user"
  elif systemctl cat "$unit" &>/dev/null; then
    print -- ""
  else
    return 1
  fi
}

# jctl <unit> [journalctl args]: follow logs of a system or user service.
jctl() {
  if [[ -z "$1" || "$1" == "-h" || "$1" == "--help" ]]; then
    print "Usage: jctl <service> [journalctl args]   (default: -f -n 100)"
    return $(( ${#1} == 0 ))
  fi
  local unit="$1" scope
  shift
  scope=$(__unit_scope "$unit") || { print -u2 "jctl: no such unit: $unit"; return 1; }
  local -a args=("$@")
  (( $#args )) || args=(-f -n 100)
  if [[ "$scope" == --user ]]; then
    journalctl --user -u "$unit" "${args[@]}"
  else
    sudo journalctl -u "$unit" "${args[@]}"
  fi
}

# sctl <unit> [action]: status/restart/start/stop/enable/disable a system or user service.
#   sctl hermes-dashboard           -> status
#   sctl hermes-dashboard restart   -> restart, then show status
sctl() {
  if [[ -z "$1" || "$1" == "-h" || "$1" == "--help" ]]; then
    print "Usage: sctl <service> [status|restart|start|stop|enable|disable|reload]"
    return $(( ${#1} == 0 ))
  fi
  local unit="$1" action="${2:-status}" scope
  scope=$(__unit_scope "$unit") || { print -u2 "sctl: no such unit: $unit"; return 1; }
  local -a cmd
  if [[ "$scope" == --user ]]; then
    cmd=(systemctl --user)
  elif [[ "$action" == status ]]; then
    cmd=(systemctl)
  else
    cmd=(sudo systemctl)
  fi
  if [[ "$action" == status ]]; then
    "${cmd[@]}" --no-pager status "$unit"
  else
    "${cmd[@]}" "$action" "$unit" && "${cmd[@]}" --no-pager status "$unit" | head -5
  fi
}

_jctl() {
  local -a units
  units=(
    ${${(f)"$(systemctl --user list-units --type=service --all --no-pager --no-legend --plain 2>/dev/null)"}%%.service *}
    ${${(f)"$(systemctl list-units --type=service --no-pager --no-legend --plain 2>/dev/null)"}%%.service *}
  )
  if (( CURRENT == 2 )); then
    _describe -t units 'services' units
  elif [[ "$words[1]" == sctl && CURRENT == 3 ]]; then
    local -a actions=(status restart start stop enable disable reload)
    _describe -t actions 'actions' actions
  fi
}

compdef _jctl jctl sctl
