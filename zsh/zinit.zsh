[[ -r "${XDG_DATA_HOME:-${HOME}/.local/share}/zinit/zinit.git/zinit.zsh" ]] || return
source "${XDG_DATA_HOME:-${HOME}/.local/share}/zinit/zinit.git/zinit.zsh"
# Free `zi` for zoxide's interactive picker (zinit defines it as an alias).
unalias zi zini 2>/dev/null

# Completion definitions only extend $fpath, so load them before .zshrc runs compinit.
zinit ice blockf lucid
zinit light zsh-users/zsh-completions

zinit wait lucid for \
  OMZP::git \
  OMZP::sudo \
  OMZP::ubuntu \
  OMZP::command-not-found \
  OMZP::systemd

ZSH_AUTOSUGGEST_MANUAL_REBIND=1
ZSH_AUTOSUGGEST_BUFFER_MAX_SIZE=100

zinit wait lucid for \
  atload"zicdreplay" \
  zdharma-continuum/fast-syntax-highlighting \
  atload"!_zsh_autosuggest_start" \
  zsh-users/zsh-autosuggestions \
  Aloxaf/fzf-tab
