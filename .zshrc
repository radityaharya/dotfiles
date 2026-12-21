# export QT_SCALE_FACTOR=2
export DONT_PROMPT_WSL_INSTALL=true
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
export GPG_TTY="${TTY:-$(tty)}"
export FLYCTL_INSTALL="$HOME/.fly"
export PNPM_HOME="$HOME/.local/share/pnpm"
export BUN_INSTALL="$HOME/.bun"
export EDITOR=micro VISUAL=micro
export ZSH_CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/zsh"

typeset -U path PATH fpath
zmodload zsh/datetime
[[ -d "$ZSH_CACHE_DIR" ]] || mkdir -p "$ZSH_CACHE_DIR"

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

# UUIDv7-shaped id without spawning a process.
__uuid7() {
  local ms=$(( ${EPOCHREALTIME%.*} * 1000 + 10#${${EPOCHREALTIME#*.}[1,3]} ))
  printf '%012x7%03x%04x%06x%06x' $ms $(( RANDOM & 0xfff )) $(( (RANDOM & 0x3fff) | 0x8000 )) \
    $(( (RANDOM << 9) ^ RANDOM )) $(( (RANDOM << 9) ^ RANDOM ))
}

if [[ -f "$HOME/.env" ]]; then
  set -a
  source "$HOME/.env"
  set +a
fi

# Reuse the persistent gpg-agent SSH socket instead of starting an ssh-agent per shell.
if [[ -z "$SSH_AUTH_SOCK" && -S "${XDG_RUNTIME_DIR:-/run/user/$UID}/gnupg/S.gpg-agent.ssh" ]]; then
  export SSH_AUTH_SOCK="${XDG_RUNTIME_DIR:-/run/user/$UID}/gnupg/S.gpg-agent.ssh"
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

# Tailscale IP for the prompt: read from cache, refresh in the background when stale.
_tailscale_cache="$ZSH_CACHE_DIR/tailscale-ipv4"
if [[ -z "$TAILSCALE_IP" && -r "$_tailscale_cache" ]]; then
  read -r TAILSCALE_IP <"$_tailscale_cache"
  export TAILSCALE_IP
fi

if (( $+commands[tailscale] )) && [[ -S /var/run/tailscale/tailscaled.sock ]]; then
  zmodload -F zsh/stat b:zstat 2>/dev/null
  typeset -i _tailscale_mtime=0
  [[ -e "$_tailscale_cache" ]] && _tailscale_mtime=$(zstat +mtime -- "$_tailscale_cache" 2>/dev/null)
  if (( EPOCHSECONDS - _tailscale_mtime >= ${TAILSCALE_IP_CACHE_TTL:-300} )); then
    (
      _new_ip="$(tailscale ip -4 2>/dev/null)"
      _new_ip="${_new_ip%%$'\n'*}"
      [[ -n "$_new_ip" ]] && print -r -- "$_new_ip" >| "$_tailscale_cache"
    ) &!
  fi
  unset _tailscale_mtime
fi
unset _tailscale_cache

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
  command bash "$HOME/dotfiles/install.sh"
fi

# Homebrew
__source_if_exists "$HOME/dotfiles/zsh/homebrew.zsh"

# Oh-My-Posh (cached init; session id is per shell, not baked into the cache)
if (( $+commands[oh-my-posh] )); then
  _omp_cache="$ZSH_CACHE_DIR/oh-my-posh-init.zsh"
  if [[ ! -s "$_omp_cache" || "$HOME/dotfiles/omp.json" -nt "$_omp_cache" || "${commands[oh-my-posh]}" -nt "$_omp_cache" ]]; then
    "${commands[oh-my-posh]}" init zsh --config "$HOME/dotfiles/omp.json" 2>/dev/null \
      | sed 's/export POSH_SESSION_ID="[^"]*";[[:space:]]*//' >| "$_omp_cache"
  fi
  export POSH_SESSION_ID="$(__uuid7)"
  __source_if_exists "$_omp_cache"
  unset _omp_cache
fi

# Zinit and Plugins
__source_if_exists "$HOME/dotfiles/zsh/zinit.zsh"

# Atuin
__source_if_exists "$HOME/dotfiles/zsh/atuin.zsh"

# Keybindings
__source_if_exists "$HOME/dotfiles/zsh/keybindings.zsh"
# Keep Atuin's interactive history picker on Up after custom arrow handlers load.
if (( $+commands[atuin] )); then
  bindkey '^[[A' atuin-up-search
  bindkey $'\eOA' atuin-up-search
fi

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
elif (( $+commands[bun] )); then
  mkdir -p "$HOME/.bun" 2>/dev/null
  bun completions >"$HOME/.bun/_bun" 2>/dev/null
  [[ -s "$HOME/.bun/_bun" ]] && fpath=("$HOME/.bun" $fpath)
fi

# Completion: full security check at most once a day, otherwise trust the dump.
autoload -Uz compinit
zstyle ':completion:*' use-cache on
zstyle ':completion:*' cache-path "$ZSH_CACHE_DIR"

_zcompdump="$ZSH_CACHE_DIR/.zcompdump-${ZSH_VERSION}"
_zcompdump_stale=( "$_zcompdump"(N.mh+24) )
if [[ -s "$_zcompdump" && -z "$_zcompdump_stale" ]]; then
  compinit -C -d "$_zcompdump"
else
  compinit -i -d "$_zcompdump"
  touch "$_zcompdump"
fi
if [[ ! -s "$_zcompdump.zwc" || "$_zcompdump" -nt "$_zcompdump.zwc" ]]; then
  zcompile "$_zcompdump" &!
fi
unset _zcompdump _zcompdump_stale

# Lazy-loaded functions
typeset -A __lazy_function_files
__lazy_function_files=(
  cd "$HOME/dotfiles/zsh/functions/cd.zsh"
  dotenv "$HOME/dotfiles/zsh/functions/dotenv.zsh"
  rc-mount "$HOME/dotfiles/zsh/functions/rclone.zsh"
  rc-copy "$HOME/dotfiles/zsh/functions/rclone.zsh"
)

for __lazy_fn __lazy_file in ${(kv)__lazy_function_files}; do
  eval "${__lazy_fn}() { __lazy_source_and_run '${__lazy_file}' '${__lazy_fn}' \"\$@\"; }"
done
unset __lazy_fn __lazy_file __lazy_function_files

# Workflow functions (small, sourced after compinit so their compdefs register)
__source_if_exists "$HOME/dotfiles/zsh/functions/docker.zsh"
__source_if_exists "$HOME/dotfiles/zsh/functions/dev.zsh"
__source_if_exists "$HOME/dotfiles/zsh/functions/zellij.zsh"
__source_if_exists "$HOME/dotfiles/zsh/functions/journalctl.zsh"
__source_if_exists "$HOME/dotfiles/zsh/functions/python.zsh"
__source_if_exists "$HOME/dotfiles/zsh/zellij-tabs.zsh"

# List the folder after every directory change (cd, z, ds, ...); summarize huge ones.
__auto_ls() {
  [[ -o interactive && -z "$__auto_ls_off" ]] || return
  local -a entries=(*(N))
  if (( $#entries > 120 )); then
    print -P "%F{8}${#entries} entries%f"
  elif (( $+commands[eza] )); then
    eza --group-directories-first --icons=auto --grid --width="${COLUMNS:-80}"
  else
    ls --color=auto
  fi
}
autoload -Uz add-zsh-hook
add-zsh-hook chpwd __auto_ls

# Activate a project's .venv on entering it; deactivate on leaving (only venvs we activated).
__auto_venv() {
  local dir="$PWD" found=""
  while [[ "$dir" != "/" ]]; do
    if [[ -f "$dir/.venv/bin/activate" ]]; then found="$dir"; break; fi
    dir="${dir:h}"
  done
  if [[ -n "$found" ]]; then
    [[ "$VIRTUAL_ENV" == "$found/.venv" ]] && return
    [[ -n "$VIRTUAL_ENV" && -z "$__auto_venv_dir" ]] && return  # respect a manually activated venv
    source "$found/.venv/bin/activate"
    __auto_venv_dir="$found"
  elif [[ -n "$__auto_venv_dir" && -n "$VIRTUAL_ENV" ]]; then
    [[ "$PWD/" == "$__auto_venv_dir/"* ]] && return
    (( $+functions[deactivate] )) && deactivate
    unset __auto_venv_dir
  fi
}
add-zsh-hook chpwd __auto_venv
__auto_venv

# Completions (load only for installed commands)
for file in "$HOME"/dotfiles/zsh/completions/*.zsh(N); do
  (( $+commands[${${file:t}%.zsh}] )) && source "$file"
done
unset file

# fzf: keep Ctrl+T / Alt+C, leave Ctrl+R to Atuin.
if (( $+commands[fzf] )); then
  _fzf_cache="$ZSH_CACHE_DIR/fzf-init.zsh"
  if [[ ! -s "$_fzf_cache" || "${commands[fzf]}" -nt "$_fzf_cache" ]]; then
    "${commands[fzf]}" --zsh >| "$_fzf_cache" 2>/dev/null
  fi
  FZF_CTRL_R_COMMAND= __source_if_exists "$_fzf_cache"
  unset _fzf_cache
fi
__source_if_exists "$HOME/.cargo/env"

# Zoxide
if (( $+commands[zoxide] )); then
  _zoxide_cache="$ZSH_CACHE_DIR/zoxide-init.zsh"
  if [[ ! -s "$_zoxide_cache" || "${commands[zoxide]}" -nt "$_zoxide_cache" ]]; then
    "${commands[zoxide]}" init zsh >| "$_zoxide_cache" 2>/dev/null
  fi
  __source_if_exists "$_zoxide_cache"
  unset _zoxide_cache
fi

# Machine-specific config (not tracked)
__source_if_exists "$HOME/.zshrc.local"
