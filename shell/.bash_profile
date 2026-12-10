#
# ~/.bash_profile
#

[[ -f ~/.bashrc ]] && . ~/.bashrc
# >>> Photon CLI >>>
case ":$PATH:" in
  *:'/home/andrea/.photon/bin':*) ;;
  *) export PATH="$PATH":'/home/andrea/.photon/bin' ;;
esac
# <<< Photon CLI <<<
