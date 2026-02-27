# Setup Homebrew path and environment without invoking `brew shellenv`
if [[ -d "/home/linuxbrew/.linuxbrew" ]]; then
  export HOMEBREW_PREFIX="/home/linuxbrew/.linuxbrew"
elif [[ -d "$HOME/.linuxbrew" ]]; then
  export HOMEBREW_PREFIX="$HOME/.linuxbrew"
else
  return
fi

export HOMEBREW_CELLAR="$HOMEBREW_PREFIX/Cellar"
export HOMEBREW_REPOSITORY="$HOMEBREW_PREFIX/Homebrew"

path=("$HOMEBREW_PREFIX/bin" "$HOMEBREW_PREFIX/sbin" $path)
[[ -d "$HOMEBREW_PREFIX/share/man" ]] && MANPATH="$HOMEBREW_PREFIX/share/man:${MANPATH:-}"
[[ -d "$HOMEBREW_PREFIX/share/info" ]] && INFOPATH="$HOMEBREW_PREFIX/share/info:${INFOPATH:-}"
