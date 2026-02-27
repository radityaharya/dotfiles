# export QT_SCALE_FACTOR=2
export DONT_PROMPT_WSL_INSTALL=true
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
export GPG_TTY="${TTY:-$(tty)}"
export FLYCTL_INSTALL="$HOME/.fly"
export PNPM_HOME="$HOME/.local/share/pnpm"
export BUN_INSTALL="$HOME/.bun"

typeset -U path PATH

__source_if_exists() {
  [[ -r "$1" ]] && source "$1"
}

__lazy_source_and_run() {
  local file="$1"
  local fn="$2"
  shift 2

  unfunction "$fn" 2>/dev/null
  source "$file"
  "$fn" "$@"
}

if [[ -f "$HOME/.env" ]]; then
  set -a
  source "$HOME/.env"
  set +a
fi

# SSH agent setup only for login shells
if [[ -o login ]]; then
  if [[ -z "$SSH_AUTH_SOCK" ]]; then
    eval "$(ssh-agent -s)" >/dev/null 2>&1
  fi

  if ! ssh-add -l >/dev/null 2>&1; then
    for key in "$HOME/.ssh/id_rsa" "$HOME/.ssh/id_ed25519" "$HOME/.ssh/id_ecdsa"; do
      [[ -f "$key" ]] && ssh-add "$key" >/dev/null 2>&1
    done
  fi
fi

if [[ -f "$HOME/.global.env" ]]; then
  set -a
  while IFS= read -r line || [[ -n "$line" ]]; do
    line="${line#"${line%%[![:space:]]*}"}"
    line="${line%"${line##*[![:space:]]}"}"

    if [[ -z "$line" || "$line" == \#* ]]; then
      continue
    fi

    if [[ "$line" == [A-Za-z_][A-Za-z0-9_]*=* ]]; then
      export "${line%%=*}"="${line#*=}"
    else
      print -u2 "Ignoring invalid line: $line"
    fi
  done <"$HOME/.global.env"
  set +a
fi

_tailscale_cache="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/tailscale-ipv4"
_tailscale_stamp="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/tailscale-ipv4.ts"
typeset -i _tailscale_ttl _tailscale_now _tailscale_last
_tailscale_ttl="${TAILSCALE_IP_CACHE_TTL:-300}"

if [[ -z "$TAILSCALE_IP" && -r "$_tailscale_cache" ]]; then
  read -r TAILSCALE_IP <"$_tailscale_cache"
  export TAILSCALE_IP
fi

if (( $+commands[tailscale] )) && pgrep -x tailscaled >/dev/null 2>&1; then
  _tailscale_now="${EPOCHSECONDS:-0}"
  if (( _tailscale_now == 0 )); then
    _tailscale_now="$(date +%s)"
  fi

  _tailscale_last=0
  if [[ -r "$_tailscale_stamp" ]]; then
    read -r _tailscale_last <"$_tailscale_stamp"
  fi

  if (( _tailscale_last <= 0 || (_tailscale_now - _tailscale_last) >= _tailscale_ttl )); then
    (
      _new_ip="$(tailscale ip -4 2>/dev/null)"
      _new_ip="${_new_ip%%$'\n'*}"
      if [[ -n "$_new_ip" ]]; then
        mkdir -p "${_tailscale_cache:h}"
        print -r -- "$_new_ip" >| "$_tailscale_cache"
        print -r -- "${EPOCHSECONDS:-$(date +%s)}" >| "$_tailscale_stamp"
      fi
    ) &!
  fi
fi
unset _tailscale_cache _tailscale_stamp _tailscale_ttl _tailscale_now _tailscale_last

path=(
  "$HOME/.opencode/bin"
  "$HOME/.local/bin"
  "$BUN_INSTALL/bin"
  "$HOME/bin"
  "/usr/local/bin"
  "$FLYCTL_INSTALL/bin"
  "/snap/bin"
  "/usr/lib/postgresql/16/bin"
  "/home/linuxbrew/.linuxbrew/bin"
  "$HOME/go/bin"
  "/usr/local/go/bin"
  "$HOME/flutter/bin"
  "$PNPM_HOME"
  $path
)

# Add Android SDK to PATH
export ANDROID_HOME="$HOME/Android/Sdk"
path+=("$ANDROID_HOME/tools" "$ANDROID_HOME/platform-tools")

if [[ ! -d "$HOME/dotfiles" ]]; then
  print "Dotfiles repository not found. Cloning..."
  git clone https://github.com/radityaharya/dotfiles "$HOME/dotfiles"
  print "Dotfiles repository cloned successfully."
  command sh "$HOME/dotfiles/install.sh"
fi

# Homebrew
__source_if_exists "$HOME/dotfiles/zsh/homebrew.zsh"

# Oh-My-Posh
if (( $+commands[oh-my-posh] )); then
  _omp_cache="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/oh-my-posh-init.zsh"
  if [[ ! -s "$_omp_cache" || "$HOME/dotfiles/omp.json" -nt "$_omp_cache" || "${commands[oh-my-posh]}" -nt "$_omp_cache" ]]; then
    mkdir -p "${_omp_cache:h}"
    "${commands[oh-my-posh]}" init zsh --config "$HOME/dotfiles/omp.json" >| "$_omp_cache" 2>/dev/null
  fi
  __source_if_exists "$_omp_cache"
  unset _omp_cache
fi

# Zinit and Plugins
__source_if_exists "$HOME/dotfiles/zsh/zinit.zsh"

# Atuin
__source_if_exists "$HOME/dotfiles/zsh/atuin.zsh"

# Keybindings
__source_if_exists "$HOME/dotfiles/zsh/keybindings.zsh"

# Configs
__source_if_exists "$HOME/dotfiles/zsh/config/history.zsh"
__source_if_exists "$HOME/dotfiles/zsh/config/zstyle.zsh"
# __source_if_exists "$HOME/dotfiles/zsh/config/autosuggestions.zsh"

# Aliases
__source_if_exists "$HOME/dotfiles/zsh/aliases.zsh"

# Infisical
# __source_if_exists "$HOME/dotfiles/zsh/infisical.zsh"

# Bun completion path before compinit
if [[ -s "$HOME/.bun/_bun" ]]; then
  fpath=("$HOME/.bun" $fpath)
elif command -v bun >/dev/null 2>&1; then
  mkdir -p "$HOME/.bun" 2>/dev/null
  bun completions >"$HOME/.bun/_bun" 2>/dev/null
  [[ -s "$HOME/.bun/_bun" ]] && fpath=("$HOME/.bun" $fpath)
fi

# Completion cache
autoload -Uz compinit
zstyle ':completion:*' use-cache on
zstyle ':completion:*' cache-path "${XDG_CACHE_HOME:-$HOME/.cache}/zsh"

_zcompdump="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/.zcompdump-${ZSH_VERSION}"
mkdir -p "${_zcompdump:h}"
if [[ -f "$_zcompdump" ]]; then
  compinit -C -d "$_zcompdump"
else
  compinit -d "$_zcompdump"
fi
unset _zcompdump

# Lazy-loaded functions
typeset -A __lazy_function_files
__lazy_function_files=(
  cd "$HOME/dotfiles/zsh/functions/cd.zsh"
  d-restart "$HOME/dotfiles/zsh/functions/docker.zsh"
  d-stop "$HOME/dotfiles/zsh/functions/docker.zsh"
  d-start "$HOME/dotfiles/zsh/functions/docker.zsh"
  d-logs "$HOME/dotfiles/zsh/functions/docker.zsh"
  d-exec "$HOME/dotfiles/zsh/functions/docker.zsh"
  d-rm "$HOME/dotfiles/zsh/functions/docker.zsh"
  d-rmi "$HOME/dotfiles/zsh/functions/docker.zsh"
  d-ps "$HOME/dotfiles/zsh/functions/docker.zsh"
  d-psa "$HOME/dotfiles/zsh/functions/docker.zsh"
  dotenv "$HOME/dotfiles/zsh/functions/dotenv.zsh"
  jctl "$HOME/dotfiles/zsh/functions/journalctl.zsh"
  venv "$HOME/dotfiles/zsh/functions/python.zsh"
  rc-mount "$HOME/dotfiles/zsh/functions/rclone.zsh"
  rc-copy "$HOME/dotfiles/zsh/functions/rclone.zsh"
  t "$HOME/dotfiles/zsh/functions/tmux.zsh"
  tk "$HOME/dotfiles/zsh/functions/tmux.zsh"
  tkall "$HOME/dotfiles/zsh/functions/tmux.zsh"
  tls "$HOME/dotfiles/zsh/functions/tmux.zsh"
  trn "$HOME/dotfiles/zsh/functions/tmux.zsh"
)

for __lazy_fn __lazy_file in ${(kv)__lazy_function_files}; do
  eval "${__lazy_fn}() { __lazy_source_and_run '${__lazy_file}' '${__lazy_fn}' \"\$@\"; }"
done
unset __lazy_fn __lazy_file __lazy_function_files

# Completions (load only for installed commands)
for file in "$HOME"/dotfiles/zsh/completions/*.zsh(N); do
  cmd="${${file:t}%.zsh}"
  command -v "$cmd" >/dev/null 2>&1 && source "$file"
done
unset cmd

if [[ -x "/home/linuxbrew/.linuxbrew/bin/fzf" ]]; then
  _fzf_cache="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/fzf-init.zsh"
  if [[ ! -s "$_fzf_cache" || "/home/linuxbrew/.linuxbrew/bin/fzf" -nt "$_fzf_cache" ]]; then
    mkdir -p "${_fzf_cache:h}"
    /home/linuxbrew/.linuxbrew/bin/fzf --zsh >| "$_fzf_cache" 2>/dev/null
  fi
  __source_if_exists "$_fzf_cache"
  unset _fzf_cache
fi
__source_if_exists "$HOME/.cargo/env"

# Zoxide
if (( $+commands[zoxide] )); then
  _zoxide_cache="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zoxide-init.zsh"
  if [[ ! -s "$_zoxide_cache" || "${commands[zoxide]}" -nt "$_zoxide_cache" ]]; then
    mkdir -p "${_zoxide_cache:h}"
    "${commands[zoxide]}" init zsh >| "$_zoxide_cache" 2>/dev/null
  fi
  __source_if_exists "$_zoxide_cache"
  unset _zoxide_cache
fi
