# venv [dir]: activate (or create) a virtualenv in the current folder.
# Defaults to .venv, falling back to an existing venv/. Uses uv when available.
venv() {
  local venv_path
  if [[ -n "$1" ]]; then
    venv_path="$PWD/$1"
  elif [[ ! -d "$PWD/.venv" && -d "$PWD/venv" ]]; then
    venv_path="$PWD/venv"
  else
    venv_path="$PWD/.venv"
  fi

  if [[ ! -f "$venv_path/bin/activate" ]]; then
    print "Creating ${venv_path:t}..."
    if (( $+commands[uv] )); then
      uv venv "$venv_path" || return 1
    elif (( $+commands[python3] )); then
      python3 -m venv "$venv_path" || return 1
    else
      print -u2 "venv: python3 is not installed"
      return 1
    fi
  fi

  source "$venv_path/bin/activate"
  __auto_venv_dir="${venv_path:h}"
  print "Activated ${venv_path/#$HOME/~}"
}
