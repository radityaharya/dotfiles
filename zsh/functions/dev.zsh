# r: run a package.json script with the project's package manager.
#   r          - pick a script with fzf
#   r <script> - run it directly (extra args are passed through)
r() {
  local dir="$PWD"
  while [[ "$dir" != "/" && ! -f "$dir/package.json" ]]; do dir="${dir:h}"; done
  if [[ ! -f "$dir/package.json" ]]; then
    print -u2 "r: no package.json found"
    return 1
  fi

  local pm=npm
  if [[ -f "$dir/bun.lock" || -f "$dir/bun.lockb" ]]; then pm=bun
  elif [[ -f "$dir/pnpm-lock.yaml" ]]; then pm=pnpm
  elif [[ -f "$dir/yarn.lock" ]]; then pm=yarn
  else
    local declared
    declared=$(jq -r '.packageManager // empty' "$dir/package.json" 2>/dev/null)
    [[ -n "$declared" ]] && pm="${declared%%@*}"
  fi

  local script="$1"
  if [[ -z "$script" ]]; then
    script=$(jq -r '.scripts // {} | to_entries[] | "\(.key)\t\(.value)"' "$dir/package.json" \
      | fzf --height=40% --reverse --delimiter='\t' --with-nth=1,2 --prompt="$pm run> " \
      | cut -f1)
    [[ -n "$script" ]] || return 0
  else
    shift
  fi

  print -P "%F{8}$pm run $script $*%f"
  "$pm" run "$script" "$@"
}

# port <n>: show what is listening on a port. killport <n>: stop it.
port() {
  if [[ -z "$1" ]]; then
    ss -ltnp 2>/dev/null | sed 1d | awk '{print $4, $6}' | sort -t: -k2 -n -u | column -t
    return
  fi
  local out
  out=$(lsof -nP -iTCP:"$1" -sTCP:LISTEN 2>/dev/null)
  [[ -z "$out" ]] && out=$(sudo -n lsof -nP -iTCP:"$1" -sTCP:LISTEN 2>/dev/null)
  if [[ -n "$out" ]]; then
    print -r -- "$out"
  else
    local docker_hit
    docker_hit=$(docker ps --format '{{.Names}}\t{{.Ports}}' 2>/dev/null | grep -E "[:.]$1->" )
    [[ -n "$docker_hit" ]] && print -r -- "docker: $docker_hit" || print "nothing listening on :$1"
  fi
}

killport() {
  [[ -n "$1" ]] || { print -u2 "usage: killport <port> [signal]"; return 1; }
  local -a pids
  pids=(${(f)"$(lsof -t -nP -iTCP:"$1" -sTCP:LISTEN 2>/dev/null)"})
  if (( ! $#pids )); then
    local container
    container=$(docker ps --format '{{.Names}}\t{{.Ports}}' 2>/dev/null | grep -E "[:.]$1->" | cut -f1 | head -1)
    if [[ -n "$container" ]]; then
      print "port $1 is published by container '$container' — stop it with: docker stop $container"
    else
      print "nothing listening on :$1 (try: sudo lsof -i :$1)"
    fi
    return 1
  fi
  print "killing ${(j:, :)pids} on :$1"
  kill -"${2:-TERM}" $pids
}
