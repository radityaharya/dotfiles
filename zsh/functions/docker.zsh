d-restart() {
  docker restart "$@"
}

d-stop() {
  docker stop "$@"
}

d-start() {
  docker start "$@"
}

d-logs() {
  docker logs -f --tail 200 "$@"
}

d-exec() {
  docker exec -it "$@" sh -c 'command -v bash >/dev/null && exec bash || exec sh'
}

d-rm() {
  docker rm "$@"
}

d-rmi() {
  docker rmi "$@"
}

d-ps() {
  docker ps --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}' "$@"
}

d-psa() {
  docker ps -a --format 'table {{.Names}}\t{{.Status}}\t{{.Image}}' "$@"
}

_docker_containers() {
  local containers
  containers=(${(f)"$(docker ps -a --format '{{.Names}}' 2>/dev/null)"})
  _describe 'containers' containers
}

_docker_images() {
  local images
  images=(${(f)"$(docker images --format '{{.Repository}}:{{.Tag}}' 2>/dev/null)"})
  _describe 'images' images
}

_compose_services() {
  local services
  services=(${(f)"$(docker compose config --services 2>/dev/null)"})
  _describe 'services' services
}

compdef _docker_containers d-restart d-stop d-start d-logs d-exec d-rm
compdef _docker_images d-rmi
compdef _compose_services dcr dcrb dcl dcrl dcu

# Compose shortcuts (pass service names to target specific services)
dcr()  { docker compose down "$@" && docker compose up -d "$@"; }
dcrb() { docker compose down "$@" && docker compose up -d --build "$@"; }
dcl()  { docker compose logs -f --tail 200 "$@"; }
dcrl() { dcr "$@" && dcl "$@"; }
dcu()  { docker compose pull "$@" && docker compose up -d "$@"; }

# Compose stacks under $DOCKER_SERVICES_DIR (compose file in the folder or one level down).
__ds_stacks() {
  local root="${DOCKER_SERVICES_DIR:-$HOME/docker-services}" f
  setopt local_options extended_glob
  for f in "$root"/*/(compose|docker-compose)*.y(a|)ml(N.) "$root"/*/*/(compose|docker-compose)*.y(a|)ml(N.); do
    print -r -- "${${f:h}#$root/}"
  done | sort -u
}

# ds: jump to a compose stack in $DOCKER_SERVICES_DIR (default ~/docker-services).
#   ds         - fzf pick (preview shows container status)
#   ds <name>  - cd directly
ds() {
  local root="${DOCKER_SERVICES_DIR:-$HOME/docker-services}"
  local target
  if [[ -n "$1" ]]; then
    target="$1"
  else
    target=$(__ds_stacks | fzf --height=50% --reverse --prompt='stack> ' \
      --preview "cd '$root'/{} && docker compose ps --format 'table {{.Service}}\t{{.State}}\t{{.Status}}' 2>/dev/null")
    [[ -n "$target" ]] || return 0
  fi
  cd "$root/$target"
}

_ds() {
  local -a stacks
  stacks=(${(f)"$(__ds_stacks)"})
  _describe 'stacks' stacks
}
compdef _ds ds

# dsall: running/down status of every compose stack in $DOCKER_SERVICES_DIR.
dsall() {
  local root="${DOCKER_SERVICES_DIR:-$HOME/docker-services}"
  local -A running total
  local dir state
  while IFS=$'\t' read -r dir state; do
    [[ -n "$dir" ]] || continue
    (( total[$dir]++ ))
    [[ "$state" == running ]] && (( running[$dir]++ ))
  done < <(docker ps -a --format '{{.Label "com.docker.compose.project.working_dir"}}\t{{.State}}' 2>/dev/null)

  local stack n
  for stack in ${(f)"$(__ds_stacks)"}; do
    n=${running[$root/$stack]:-0}
    if (( n )); then
      print -P "%F{green}●%f ${(r:32:)stack} $n/${total[$root/$stack]} running"
    elif (( ${total[$root/$stack]:-0} )); then
      print -P "%F{yellow}◐%f ${(r:32:)stack} stopped"
    else
      print -P "%F{8}○ ${(r:32:)stack} down%f"
    fi
  done
}
