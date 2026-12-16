# shellcheck shell=bash
# Noth OS — invite de commande et accueil du terminal
# Chargé depuis ~/.bashrc par install.sh. Ne fait rien hors d'un shell interactif.

case $- in
    *i*) ;;
    *) return ;;
esac

# Invite : utilisateur@machine  dossier  › (chevron rouge)
PS1='\[\e[1;97m\]\u@\h\[\e[0m\] \[\e[90m\]\w\[\e[0m\] \[\e[38;2;227;36;43m\]›\[\e[0m\] '

# Affiche fastfetch une fois à l'ouverture d'une fenêtre Konsole
if [ -n "${KONSOLE_VERSION:-}" ] && [ -z "${NOTH_FETCHED:-}" ] && command -v fastfetch >/dev/null 2>&1; then
    export NOTH_FETCHED=1
    fastfetch
fi

# Le logo en vrais ronds est une image que seul Konsole sait afficher :
# ailleurs (console texte, autre terminal), fastfetch utilise le logo en caractères
if [ -z "${KONSOLE_VERSION:-}" ] && [ -f "$HOME/.config/fastfetch/noth-logo.txt" ]; then
    alias fastfetch='fastfetch --logo "$HOME/.config/fastfetch/noth-logo.txt" --logo-type file --logo-width 22 --logo-height 8'
fi
