case ":$PATH:" in
  *":/c/Program Files/starship/bin:"*) ;;
  *) [ -d "/c/Program Files/starship/bin" ] && PATH="$PATH:/c/Program Files/starship/bin" ;;
esac

if command -v starship >/dev/null 2>&1; then
  eval "$(starship init bash)"
fi