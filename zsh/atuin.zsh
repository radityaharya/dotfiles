if ! command -v atuin >/dev/null 2>&1; then
  return
fi

_atuin_cache="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/atuin-init.zsh"
mkdir -p "${_atuin_cache:h}"
if [[ ! -s "$_atuin_cache" || "${commands[atuin]}" -nt "$_atuin_cache" ]]; then
  "${commands[atuin]}" init zsh >| "$_atuin_cache" 2>/dev/null
fi
[[ -s "$_atuin_cache" ]] && source "$_atuin_cache"
unset _atuin_cache

# Optional startup checks. Disabled by default to keep shell startup fast.
if [[ "${ATUIN_STARTUP_CHECK:-0}" == "1" ]]; then
  [[ -f "$HOME/.config/atuin/config.toml" ]] || print -u2 "Warning: Atuin config not found"
  atuin status >/dev/null 2>&1 || print -u2 "Warning: Atuin may not be configured"
fi
