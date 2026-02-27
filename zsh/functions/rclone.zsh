rc-mount(){
  sudo rclone mount "$1:" "$2" --allow-other -vvv &
  RCLONE_PID=$!
  trap "fusermount -u '$2'; kill $RCLONE_PID" EXIT
  wait $RCLONE_PID
}

rc-copy() {
  local src=$1
  local dest=$2

  if [ -d "$src" ]; then
    src="$src"
  else
    src="$src:"
  fi

  if [ -d "$dest" ]; then
    dest="$dest"
  else
    dest="$dest:"
  fi

  rclone copy "$src" "$dest" -P
}

# Completion for rc-mount
_rc_mount() {
  local curcontext="$curcontext" state line
  typeset -A opt_args
  local -a remotes
  remotes=(${${(f)"$(rclone listremotes 2>/dev/null)"}%:})

  _arguments \
    '1:remote name:->remotes' \
    '2:local directory:_files -/' && return 0

  case $state in
    remotes)
      _describe -t remotes 'rclone remotes' remotes
      ;;
  esac
}

compdef _rc_mount rc-mount

_rc_copy() {
  local curcontext="$curcontext" state line
  typeset -A opt_args
  local -a remotes
  remotes=(${${(f)"$(rclone listremotes 2>/dev/null)"}%:})

  _arguments \
    '1:source:->sources' \
    '2:destination:->destinations' && return 0

  case $state in
    sources)
      _describe -t remotes 'rclone remotes' remotes
      _files -/
      ;;
    destinations)
      _describe -t remotes 'rclone remotes' remotes
      _files -/
      ;;
  esac
}

compdef _rc_copy rc-copy
