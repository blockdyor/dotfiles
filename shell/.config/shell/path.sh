# Shared by Bash and Zsh login and interactive shells.
case ":$PATH:" in
  *":$HOME/.photon/bin:"*) ;;
  *) export PATH="$PATH:$HOME/.photon/bin" ;;
esac
