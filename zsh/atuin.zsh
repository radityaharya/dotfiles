(( $+commands[atuin] )) || return

# atuin init spawns `atuin uuid` when no session is set; generate a UUIDv7-shaped id in-shell instead.
if [[ -z "${ATUIN_SESSION:-}" || "${ATUIN_SHLVL:-}" != "$SHLVL" ]]; then
  export ATUIN_SESSION="$(__uuid7)"
  export ATUIN_SHLVL=$SHLVL
fi

_atuin_cache="$ZSH_CACHE_DIR/atuin-init.zsh"
if [[ ! -s "$_atuin_cache" || "${commands[atuin]}" -nt "$_atuin_cache" || "${(%):-%x}" -nt "$_atuin_cache" ]]; then
  # Ctrl+R opens Atuin; the up arrow stays on inline history (see keybindings.zsh).
  "${commands[atuin]}" init zsh --disable-up-arrow >| "$_atuin_cache" 2>/dev/null
fi
[[ -s "$_atuin_cache" ]] && source "$_atuin_cache"
unset _atuin_cache

# Optional startup checks. Disabled by default to keep shell startup fast.
if [[ "${ATUIN_STARTUP_CHECK:-0}" == "1" ]]; then
  [[ -f "$HOME/.config/atuin/config.toml" ]] || print -u2 "Warning: Atuin config not found"
  atuin status >/dev/null 2>&1 || print -u2 "Warning: Atuin may not be configured"
fi
