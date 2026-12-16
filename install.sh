#!/usr/bin/env bash
# =============================================================================
#  Noth OS — installation (version de développement)
#  Applique Noth OS sur une installation Fedora KDE Plasma (Plasma 6).
#
#  Usage :   bash install.sh               installe ou met à jour
#            bash install.sh --no-dnf      sans installer de paquets (pas de sudo)
#            bash install.sh --no-layout   sans toucher à la barre du haut ni au dock
#            bash install.sh --reset-layout  remet la barre du haut, le dock et les widgets comme la maquette
#
#  Mise à jour : tes choix sont gardés (fond d'écran, dock, widgets du bureau, ville, animations,
#  notifications, accent, thème…). Seul le code de Noth OS est remplacé.
#
#  Tout est installé dans ton dossier personnel (~/.local, ~/.config).
#  Une sauvegarde de tes réglages est faite avant : bash uninstall.sh la restaure.
# =============================================================================
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
CONF="${XDG_CONFIG_HOME:-$HOME/.config}"
STATE="$DATA/noth-os"
BACKUP="$STATE/backup"
USE_DNF=1
USE_LAYOUT=1
RESET_LAYOUT=0

for arg in "$@"; do
    case "$arg" in
        --no-dnf) USE_DNF=0 ;;
        --no-layout) USE_LAYOUT=0 ;;
        --reset-layout) RESET_LAYOUT=1 ;;
        -h|--help) sed -n '2,17p' "$0"; exit 0 ;;
        *) echo "Option inconnue : $arg" >&2; exit 1 ;;
    esac
done

# Déjà installé ? Alors c'est une mise à jour : on ne remet pas les réglages par défaut
UPDATE=0
[ -f "$STATE/installed" ] && UPDATE=1
APPLETSRC="$CONF/plasma-org.kde.plasma.desktop-appletsrc"
has_widget() { [ -f "$APPLETSRC" ] && grep -q "^plugin=$1\$" "$APPLETSRC"; }
shell_js_text() {   # script de Plasma passé en texte
    gdbus call --session --dest org.kde.plasmashell --object-path /PlasmaShell \
        --method org.kde.PlasmaShell.evaluateScript "$1" >/dev/null 2>&1
}

# --- Affichage ---------------------------------------------------------------
RED=$'\e[38;2;227;36;43m'; DIM=$'\e[90m'; BOLD=$'\e[1m'; RST=$'\e[0m'
step() { printf '\n%s●%s %s%s%s\n' "$RED" "$RST" "$BOLD" "$*" "$RST"; }
info() { printf '  %s%s%s\n' "$DIM" "$*" "$RST"; }
warn() { printf '  %s! %s%s\n' "$RED" "$*" "$RST"; }

printf '\n%s  ●   ●   ●%s\n%s  ●   %s●%s   ●%s     %sNoth OS%s — installation\n%s  ●   ●   ●%s\n' \
    "$BOLD" "$RST" "$BOLD" "$RED" "$BOLD" "$RST" "$BOLD" "$RST" "$BOLD" "$RST"

# --- Vérifications -----------------------------------------------------------
step "Vérification du système"
if [ "$(id -u)" -eq 0 ]; then
    warn "Lance ce script avec ton utilisateur normal, pas avec sudo."
    exit 1
fi
if ! grep -qi '^ID=fedora' /etc/os-release 2>/dev/null; then
    warn "Ce script est prévu pour Fedora. Je continue, mais certaines étapes peuvent échouer."
fi
missing=()
for cmd in kwriteconfig6 plasma-apply-colorscheme plasma-apply-wallpaperimage kpackagetool6 gdbus fc-cache; do
    command -v "$cmd" >/dev/null 2>&1 || missing+=("$cmd")
done
if [ "${#missing[@]}" -gt 0 ]; then
    warn "Commandes introuvables : ${missing[*]}"
    warn "Il faut une session KDE Plasma 6 (Fedora KDE Plasma Desktop)."
    exit 1
fi
info "Fedora KDE Plasma détecté."

# --- Sauvegarde --------------------------------------------------------------
step "Sauvegarde de tes réglages actuels"
if [ -d "$BACKUP" ]; then
    info "Sauvegarde déjà présente (première installation) : je la garde telle quelle."
else
    mkdir -p "$BACKUP"
    for f in kdeglobals kwinrc konsolerc kscreenlockerrc plasma-org.kde.plasma.desktop-appletsrc plasmarc plasmashellrc; do
        [ -f "$CONF/$f" ] && cp -a "$CONF/$f" "$BACKUP/$f"
    done
    [ -f "$HOME/.bashrc" ] && cp -a "$HOME/.bashrc" "$BACKUP/bashrc"
    date -Iseconds > "$BACKUP/date"
    info "Sauvegarde dans $BACKUP"
fi

# --- Paquets -----------------------------------------------------------------
step "Paquets"
if [ "$USE_DNF" -eq 1 ]; then
    # fastfetch : terminal ; kde-connect : téléphone ; brightnessctl : luminosité ;
    # elisa-player, kwrite : Musique et Notes du dock ; qt6-qtmultimedia : caméra de l'appli Appareil photo
    # kvantum : moteur de thème Qt (dépôts officiels Fedora) pour les menus et fenêtres KDE à la charte
    PKGS=(fastfetch kde-connect brightnessctl elisa-player kwrite python3-pyside6 qt6-qtmultimedia kvantum)
    TODO=()
    for p in "${PKGS[@]}"; do
        rpm -q "$p" >/dev/null 2>&1 || TODO+=("$p")
    done
    if [ "${#TODO[@]}" -gt 0 ]; then
        info "Installation de : ${TODO[*]} (ton mot de passe peut être demandé)…"
        sudo dnf install -y "${TODO[@]}" || warn "Certains paquets n'ont pas pu être installés : je continue."
    else
        info "Paquets déjà installés."
    fi
else
    info "Ignoré (--no-dnf)."
fi

# --- Polices -----------------------------------------------------------------
step "Polices : Doto, Space Grotesk, Space Mono"
mkdir -p "$DATA/fonts/noth-os"
cp -f "$REPO"/theme/fonts/*/*.ttf "$DATA/fonts/noth-os/"
fc-cache -f "$DATA/fonts/noth-os" >/dev/null
info "Polices installées."

GROTESK="Space Grotesk,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
GROTESK_SMALL="Space Grotesk,8,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
# Titre des fenêtres en police à points (comme « TERMINAL » dans la maquette)
GROTESK_TITLE="Doto,11,-1,5,900,0,0,0,0,0,0,0,0,0,0,1"
MONO="Space Mono,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
kwriteconfig6 --file kdeglobals --group General --key font "$GROTESK"
kwriteconfig6 --file kdeglobals --group General --key menuFont "$GROTESK"
kwriteconfig6 --file kdeglobals --group General --key toolBarFont "$GROTESK"
kwriteconfig6 --file kdeglobals --group General --key smallestReadableFont "$GROTESK_SMALL"
kwriteconfig6 --file kdeglobals --group General --key fixed "$MONO"
kwriteconfig6 --file kdeglobals --group WM --key activeFont "$GROTESK_TITLE"

# --- Couleurs ----------------------------------------------------------------
step "Jeu de couleurs Noth OS"
mkdir -p "$DATA/color-schemes"
cp -f "$REPO/theme/colors/NothOS.colors" "$DATA/color-schemes/"
plasma-apply-colorscheme NothOS >/dev/null
info "Couleurs appliquées (noir, blanc, gris, accent rouge)."

# --- Style Plasma Noth OS (barres) -------------------------------------------
step "Style Plasma Noth OS"
STYLE="$DATA/plasma/desktoptheme/noth-os"
BASE=""
for b in /usr/share/plasma/desktoptheme/breeze-dark /usr/share/plasma/desktoptheme/default; do
    [ -d "$b" ] && { BASE="$b"; break; }
done
if [ -n "$BASE" ]; then
    rm -rf "$STYLE"
    mkdir -p "$(dirname "$STYLE")"
    cp -r "$BASE" "$STYLE"
    # Identité du style
    python3 - "$STYLE" <<'PY'
import json, os, sys
d = sys.argv[1]
p = os.path.join(d, "metadata.json")
m = json.load(open(p)) if os.path.exists(p) else {}
k = m.setdefault("KPlugin", {})
k["Id"] = "noth-os"
k["Name"] = "Noth OS"
k["Description"] = "Style Plasma de Noth OS"
for key in list(k):
    if key.startswith("Name[") or key.startswith("Description["):
        del k[key]
json.dump(m, open(p, "w"), ensure_ascii=False, indent=4)
PY
    rm -f "$STYLE/metadata.desktop"
    # Fond des panneaux (normal, opaque et translucide)
    for v in "" opaque translucent; do
        mkdir -p "$STYLE/$v/widgets"
        rm -f "$STYLE/$v/widgets/panel-background.svgz" "$STYLE/$v/widgets/panel-background.svg"
        cp -f "$REPO/theme/plasma-style/panel-background.svg" "$STYLE/$v/widgets/panel-background.svg"
    done
    # Couleurs du style : survol translucide (gris fumé) au lieu du blanc de la sélection
    cp -f "$REPO/theme/plasma-style/colors" "$STYLE/colors"
    # Pas de flou rectangulaire derrière le dock arrondi
    kwriteconfig6 --file "$STYLE/plasmarc" --group BlurBehindEffect --key enabled false
    kwriteconfig6 --file "$STYLE/plasmarc" --group ContrastEffect --key enabled false
    kwriteconfig6 --file "$STYLE/plasmarc" --group AdaptiveTransparency --key enabled false
    plasma-apply-desktoptheme noth-os >/dev/null 2>&1 || warn "Style Plasma non appliqué."
    info "Barres transparentes : le dock et la barre du haut dessinent le style de la maquette."
else
    warn "Style Breeze introuvable : barres laissées au style par défaut."
fi

# --- Thème d'icônes Noth OS ---------------------------------------------------
# Hérite du thème d'icônes actuel ; remplace seulement la petite flèche de la zone de
# notification (arrow-down-symbolic) par une icône vide, pour une barre du haut identique à la maquette.
step "Thème d'icônes"
CURRENT_ICONS="$(kreadconfig6 --file kdeglobals --group Icons --key Theme 2>/dev/null || true)"
case "$CURRENT_ICONS" in ""|NothOS) CURRENT_ICONS="breeze-dark" ;; esac
ICONS="$DATA/icons/NothOS"
rm -rf "$ICONS"
for d in actions/16 actions/22 actions/24 actions/symbolic; do
    mkdir -p "$ICONS/$d"
    cp -f "$REPO/theme/icon-theme/empty.svg" "$ICONS/$d/arrow-down-symbolic.svg"
done
# Icônes Noth OS (tools/gen_icons.py) : applis en tuiles comme le dock, dossiers, appareils et
# préférences au trait avec un point rouge, à la place des icônes en couleur de Fedora / Breeze
NOTH_DIRS=""
for ctx in apps places devices mimetypes preferences; do
    if [ -d "$REPO/theme/icon-theme/NothOS/$ctx/scalable" ]; then
        mkdir -p "$ICONS/$ctx"
        cp -r "$REPO/theme/icon-theme/NothOS/$ctx/scalable" "$ICONS/$ctx/scalable"
        NOTH_DIRS="$NOTH_DIRS,$ctx/scalable"
    fi
done
# Applis en petite taille (menus) : le dessin seul, sans tuile
for size in 16 22; do
    if [ -d "$REPO/theme/icon-theme/NothOS/apps/$size" ]; then
        cp -r "$REPO/theme/icon-theme/NothOS/apps/$size" "$ICONS/apps/$size"
        NOTH_DIRS="$NOTH_DIRS,apps/$size"
    fi
done
{
    printf '[Icon Theme]\nName=Noth OS\nComment=Icones de Noth OS (herite de %s)\n' "$CURRENT_ICONS"
    printf 'Inherits=%s,breeze,hicolor\n' "$CURRENT_ICONS"
    printf 'Directories=actions/16,actions/22,actions/24,actions/symbolic%s\n\n' "$NOTH_DIRS"
    for d in ${NOTH_DIRS//,/ }; do
        case "$d" in
            apps/16|apps/22) printf '[%s]\nSize=%s\nContext=Applications\nType=Fixed\n\n' "$d" "${d#apps/}"; continue ;;
        esac
        case "${d%%/*}" in
            apps) c=Applications ;; places) c=Places ;; devices) c=Devices ;; mimetypes) c=MimeTypes ;; *) c=Categories ;;   # « Preferences » est refusé par KDE
        esac
        printf '[%s]\nSize=48\nMinSize=8\nMaxSize=512\nContext=%s\nType=Scalable\n\n' "$d" "$c"
    done
    printf '[actions/16]\nSize=16\nContext=Actions\nType=Fixed\n\n'
    printf '[actions/22]\nSize=22\nContext=Actions\nType=Fixed\n\n'
    printf '[actions/24]\nSize=24\nContext=Actions\nType=Fixed\n\n'
    printf '[actions/symbolic]\nSize=16\nMinSize=8\nMaxSize=512\nContext=Actions\nType=Scalable\n'
} > "$ICONS/index.theme"
kwriteconfig6 --file kdeglobals --group Icons --key Theme NothOS
rm -f "$HOME/.cache/icon-cache.kcache"   # les applis relisent les icônes
info "Icônes Noth OS : applis, dossiers, appareils et réglages ; le reste vient de $CURRENT_ICONS."

# --- Fond d'écran ------------------------------------------------------------
step "Fond d'écran à points"
mkdir -p "$DATA/wallpapers"
rm -rf "$DATA/wallpapers/NothOS"
cp -r "$REPO/theme/wallpaper/NothOS" "$DATA/wallpapers/NothOS"
if [ "$UPDATE" -eq 0 ]; then
    plasma-apply-wallpaperimage "$DATA/wallpapers/NothOS" >/dev/null
    kwriteconfig6 --file kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General \
        --key Image "file://$DATA/wallpapers/NothOS/contents/images/3840x2160.png"
    info "Bureau et écran de verrouillage."
else
    info "Mise à jour : ton fond d'écran est gardé."
fi

# --- Écran de verrouillage ----------------------------------------------------
# Plasma 6 lit l'écran de verrouillage dans le « paquet d'interface » du bureau. On installe un paquet
# Noth OS qui ne contient QUE l'écran de verrouillage (le reste vient du paquet Plasma standard) et on
# ne le donne qu'au verrouilleur : la variable PLASMA_DEFAULT_SHELL est posée sur le seul service KWin
# (qui lance le verrouilleur), jamais sur plasmashell, dont le bureau reste inchangé.
step "Écran de verrouillage"
LOCK_PKG="$DATA/plasma/shells/org.nothos.desktop"
mkdir -p "$DATA/plasma/shells"
rm -rf "$LOCK_PKG"
cp -r "$REPO/theme/lockscreen/org.nothos.desktop" "$LOCK_PKG"
DROPIN="$CONF/systemd/user/plasma-kwin_wayland.service.d"
mkdir -p "$DROPIN"
printf '# Noth OS : écran de verrouillage (voir install.sh)\n[Service]\nEnvironment=PLASMA_DEFAULT_SHELL=org.nothos.desktop\n' \
    > "$DROPIN/noth-os-lockscreen.conf"
systemctl --user daemon-reload >/dev/null 2>&1 || true
# Une valeur explicite dans plasmashellrc passerait avant la variable : on retire la valeur par défaut
if [ "$(kreadconfig6 --file plasmashellrc --group Shell --key ShellPackage)" = "org.kde.plasma.desktop" ]; then
    kwriteconfig6 --file plasmashellrc --group Shell --key ShellPackage --delete
fi
info "Écran de verrouillage Noth OS installé (actif après une déconnexion / reconnexion)."
info "Aperçu sans verrouiller : /usr/libexec/kscreenlocker_greet --testing --shell org.nothos.desktop"

# --- Fenêtres (KWin) ---------------------------------------------------------
step "Fenêtres façon macOS"
# Cadre Noth OS (Aurorae) : boutons ronds, coins arrondis, titre à droite
mkdir -p "$DATA/aurorae/themes"
rm -rf "$DATA/aurorae/themes/NothOS"
cp -r "$REPO/theme/window-decoration/NothOS" "$DATA/aurorae/themes/NothOS"
kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key library "org.kde.kwin.aurorae"
kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme "__aurorae__svg__NothOS"
kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key BorderSize "Normal"
kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key BorderSizeAuto false
# Boutons à gauche : fermer, réduire, agrandir
kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnLeft "XIA"
kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnRight ""
# Effet « génie » à la réduction
# Animations : activées à la première installation, ensuite c'est ton choix dans Réglages → Apparence
[ "$UPDATE" -eq 0 ] && kwriteconfig6 --file kwinrc --group Plugins --key magiclampEnabled true
kwriteconfig6 --file kwinrc --group Plugins --key squashEnabled false
kwriteconfig6 --file kwinrc --group Effect-magiclamp --key AnimationDuration 450
# Ouverture / fermeture : la fenêtre grandit en apparaissant et rétrécit en s'effaçant
[ "$UPDATE" -eq 0 ] && kwriteconfig6 --file kwinrc --group Plugins --key scaleEnabled true
kwriteconfig6 --file kwinrc --group Plugins --key glideEnabled false
kwriteconfig6 --file kwinrc --group Plugins --key kwin4_effect_fadeEnabled false
kwriteconfig6 --file kwinrc --group Plugins --key fadeEnabled false
kwriteconfig6 --file kwinrc --group Effect-scale --key Duration 220
kwriteconfig6 --file kwinrc --group Effect-scale --key InScale 0.9
kwriteconfig6 --file kwinrc --group Effect-scale --key OutScale 0.85
gdbus call --session --dest org.kde.KWin --object-path /KWin --method org.kde.KWin.reconfigure >/dev/null 2>&1 \
    || warn "KWin n'a pas pu recharger : déconnecte-toi puis reconnecte-toi."
# Recharger la config ne suffit pas à démarrer un effet nouvellement activé : on le charge directement
kwin_effect() {
    gdbus call --session --dest org.kde.KWin --object-path /Effects --method "org.kde.kwin.Effects.$1" "$2" >/dev/null 2>&1 || true
}
for e in squash fade glide; do kwin_effect unloadEffect "$e"; done
for e in magiclamp scale; do
    if [ "$(kreadconfig6 --file kwinrc --group Plugins --key "${e}Enabled" --default true)" = true ]; then
        kwin_effect loadEffect "$e"
    fi
done
info "Cadre Noth OS, boutons ronds, effet génie vers le dock et animation d'ouverture / fermeture."

# --- Menus et fenêtres KDE (Kvantum) ------------------------------------------
step "Menus et fenêtres KDE à la charte"
# Le menu du clic droit sur le bureau, les menus et fenêtres des applis KDE (Dolphin, Konsole…) sont
# dessinés par le style Qt : le thème Kvantum « NothOS » leur donne le verre sombre arrondi et l'accent.
mkdir -p "$CONF/Kvantum"
rm -rf "$CONF/Kvantum/NothOS"
cp -r "$REPO/theme/kvantum/NothOS" "$CONF/Kvantum/NothOS"
kwriteconfig6 --file "$CONF/Kvantum/kvantum.kvconfig" --group General --key theme NothOS
kvantum_present() {
    # Simple recherche par motif : pas de « find | grep », qui échoue avec pipefail si un dossier manque
    compgen -G '/usr/lib64/qt6/plugins/styles/*kvantum*' >/dev/null \
        || compgen -G '/usr/lib/qt6/plugins/styles/*kvantum*' >/dev/null \
        || compgen -G '/usr/lib/*/qt6/plugins/styles/*kvantum*' >/dev/null
}
if ! kvantum_present && [ "$USE_DNF" -eq 1 ]; then
    info "Installation de Kvantum (ton mot de passe peut être demandé)…"
    sudo dnf install -y kvantum || warn "dnf n'a pas pu installer « kvantum »."
fi
if kvantum_present; then
    # Le style est choisi par noth-style (Kvantum en sombre, Breeze en clair), appliqué plus bas
    info "Thème Kvantum Noth OS : menus arrondis en verre sombre, accent rouge, applis KDE assorties."
else
    warn "Kvantum absent : les menus gardent le style KDE."
    warn "Envoie le résultat de : rpm -q kvantum ; rpm -ql kvantum | grep -i styles"
fi

# --- Terminal ----------------------------------------------------------------
step "Terminal : profil Konsole, invite et fastfetch"
mkdir -p "$DATA/konsole" "$CONF/fastfetch" "$CONF/noth-os"
cp -f "$REPO/theme/konsole/NothOS.profile" "$REPO/theme/konsole/NothOS.colorscheme" \
    "$REPO/theme/konsole/noth-terminal-glow.png" "$DATA/konsole/"
# Halo rouge discret en bas à droite (chemin absolu obligatoire)
kwriteconfig6 --file "$DATA/konsole/NothOS.colorscheme" --group General --key Wallpaper "$DATA/konsole/noth-terminal-glow.png"
kwriteconfig6 --file konsolerc --group "Desktop Entry" --key DefaultProfile "NothOS.profile"
# Onglets en pilules toujours visibles, bouton « + », pas de bouton de fermeture sur les onglets
cp -f "$REPO/theme/konsole/konsole-tabs.css" "$CONF/noth-os/konsole-tabs.css"
kwriteconfig6 --file konsolerc --group TabBar --key TabBarVisibility "AlwaysShowTabBar"
kwriteconfig6 --file konsolerc --group TabBar --key TabBarPosition "Top"
kwriteconfig6 --file konsolerc --group TabBar --key CloseTabButton "None"
kwriteconfig6 --file konsolerc --group TabBar --key NewTabButton true
kwriteconfig6 --file konsolerc --group TabBar --key ExpandTabWidth false
kwriteconfig6 --file konsolerc --group TabBar --key TabBarUseUserStyleSheet true
kwriteconfig6 --file konsolerc --group TabBar --key TabBarUserStyleSheetFile "file://$CONF/noth-os/konsole-tabs.css"
# Ni barre de menus (les menus sont dans la barre du haut) ni barres d'outils
kwriteconfig6 --file konsolerc --group KonsoleWindow --key ShowMenuBarByDefault false
kwriteconfig6 --file konsolerc --group MainWindow --key MenuBar "Disabled"
for tb in mainToolBar sessionToolbar; do
    kwriteconfig6 --file konsolerc --group MainWindow --group "Toolbar $tb" --key Hidden true
done
# L'état mémorisé de la fenêtre réafficherait les barres d'outils : on l'oublie
kwriteconfig6 --file konsolerc --group MainWindow --key State --delete
STATE_RC="${XDG_STATE_HOME:-$HOME/.local/state}/konsolestaterc"
[ -f "$STATE_RC" ] && kwriteconfig6 --file "$STATE_RC" --group MainWindow --key State --delete
cp -f "$REPO/theme/fastfetch/config.jsonc" "$REPO/theme/fastfetch/noth-logo.txt" "$REPO/theme/fastfetch/noth-logo.raw" "$CONF/fastfetch/"
cp -f "$REPO/theme/shell/prompt.sh" "$CONF/noth-os/prompt.sh"
MARK="# >>> noth-os >>>"
if ! grep -qF "$MARK" "$HOME/.bashrc" 2>/dev/null; then
    {
        printf '\n%s\n' "$MARK"
        printf '[ -f "%s" ] && . "%s"\n' "$CONF/noth-os/prompt.sh" "$CONF/noth-os/prompt.sh"
        printf '%s\n' "# <<< noth-os <<<"
    } >> "$HOME/.bashrc"
fi
info "Ferme tous les Konsole puis rouvre-en un pour voir le résultat."

# --- Widgets -----------------------------------------------------------------
step "Appli Fichiers"
# Gestionnaire de fichiers Noth OS (Python + Qt) : remplace Dolphin dans le dock et pour ouvrir les dossiers.
# Dolphin reste installé ; si PySide6 manque, le lanceur ouvre Dolphin à la place.
APPS="$DATA/noth-os/apps"
mkdir -p "$APPS" "$HOME/.local/bin" "$DATA/applications"
rm -rf "$APPS/files"
cp -r "$REPO/shell/apps/files" "$APPS/files"
cat > "$HOME/.local/bin/noth-files" <<EOF
#!/bin/sh
# Noth OS — Fichiers
if python3 -c "import PySide6.QtQuick" 2>/dev/null; then
    exec python3 "$APPS/files/noth-files.py" "\$@"
fi
exec dolphin "\$@"
EOF
chmod +x "$HOME/.local/bin/noth-files"
cat > "$DATA/applications/org.nothos.files.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Fichiers
GenericName=Gestionnaire de fichiers
Comment=Parcourir les fichiers et les dossiers
Exec=$HOME/.local/bin/noth-files %u
Icon=system-file-manager
Terminal=false
Categories=System;FileManager;Utility;Core;
MimeType=inode/directory;
StartupWMClass=org.nothos.files
StartupNotify=true
Keywords=fichiers;dossiers;explorateur;documents;
EOF
update-desktop-database "$DATA/applications" >/dev/null 2>&1 || true
xdg-mime default org.nothos.files.desktop inode/directory 2>/dev/null || true
if python3 -c "import PySide6.QtQuick" 2>/dev/null; then
    info "Appli Fichiers installée (dock et ouverture des dossiers)."
else
    warn "PySide6 absent : le bouton Fichiers ouvre Dolphin (relance sans --no-dnf pour l'installer)."
fi

step "Widgets"
BUILD="$STATE/build"
rm -rf "$BUILD"
mkdir -p "$BUILD"
for w in "$REPO"/shell/widgets/*/; do
    id="$(basename "$w")"
    # Chaque widget reçoit les cartes partagées (shell/components) et leurs scripts
    cp -r "$w" "$BUILD/$id"
    cp -f "$REPO"/shell/components/*.qml "$BUILD/$id/contents/ui/"
    mkdir -p "$BUILD/$id/contents/code"
    cp -f "$REPO"/shell/components/code/*.sh "$BUILD/$id/contents/code/"
    if kpackagetool6 --type Plasma/Applet --show "$id" >/dev/null 2>&1; then
        kpackagetool6 --type Plasma/Applet --upgrade "$BUILD/$id" >/dev/null
        info "Mis à jour : $id"
    else
        kpackagetool6 --type Plasma/Applet --install "$BUILD/$id" >/dev/null
        info "Installé : $id"
    fi
done

step "Appli Réglages et style Noth OS"
# Copies d'origine (sans couleur d'accent ni transparence personnalisées) : noth-style repart d'elles
mkdir -p "$BUILD/apps"
rm -rf "$BUILD/lockscreen" "$BUILD/apps/files" "$BUILD/apps/settings"
cp -r "$REPO/theme/lockscreen/org.nothos.desktop" "$BUILD/lockscreen"
cp -r "$REPO/shell/apps/files" "$BUILD/apps/files"
cp -r "$REPO/shell/apps/settings" "$BUILD/apps/settings"
rm -rf "$BUILD/kvantum" "$BUILD/icons"
cp -r "$REPO/theme/kvantum/NothOS" "$BUILD/kvantum"
cp -r "$REPO/theme/icon-theme/NothOS" "$BUILD/icons"
rm -rf "$APPS/settings"
cp -r "$REPO/shell/apps/settings" "$APPS/settings"
# Fichiers de disposition du bureau (Réglages → « Widgets du bureau »)
mkdir -p "$STATE/layout"
cp -f "$REPO"/shell/layout/*.js "$STATE/layout/"
grep -o 'v[0-9][0-9.]*' "$REPO/README.md" | head -n 1 > "$STATE/version" || true
cat > "$HOME/.local/bin/noth-settings" <<EOF
#!/bin/sh
# Noth OS — Réglages
if python3 -c "import PySide6.QtQuick" 2>/dev/null; then
    exec python3 "$APPS/settings/noth-settings.py" "\$@"
fi
exec systemsettings
EOF
cat > "$HOME/.local/bin/noth-style" <<EOF
#!/bin/sh
# Noth OS — applique le style choisi dans Réglages (accent, transparence, police de l'horloge, thème)
exec python3 "$APPS/settings/noth_style.py" "\$@"
EOF
chmod +x "$HOME/.local/bin/noth-settings" "$HOME/.local/bin/noth-style"
cat > "$DATA/applications/org.nothos.settings.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Réglages
GenericName=Réglages du système
Comment=Wi-Fi, Bluetooth, affichage, son, fond d'écran, apparence…
Exec=$HOME/.local/bin/noth-settings %u
Icon=preferences-system
Terminal=false
Categories=Settings;System;
StartupWMClass=org.nothos.settings
StartupNotify=true
Keywords=réglages;paramètres;préférences;wifi;bluetooth;son;écran;fond;thème;
EOF
update-desktop-database "$DATA/applications" >/dev/null 2>&1 || true

# --- Appareil photo -------------------------------------------------------------
step "Appli Appareil photo"
rm -rf "$APPS/camera"
cp -r "$REPO/shell/apps/camera" "$APPS/camera"
cat > "$HOME/.local/bin/noth-camera" <<EOF
#!/bin/sh
# Noth OS — Appareil photo (caméra du PC ou téléphone via KDE Connect)
if python3 -c "import PySide6.QtQuick, PySide6.QtMultimedia" 2>/dev/null; then
    exec python3 "$APPS/camera/noth-camera.py" "\$@"
elif command -v kamoso >/dev/null 2>&1; then
    exec kamoso "\$@"
else
    notify-send -a "Appareil photo" "Appareil photo" "Il manque le module caméra de Qt : sudo dnf install qt6-qtmultimedia python3-pyside6"
fi
EOF
chmod +x "$HOME/.local/bin/noth-camera"
cat > "$DATA/applications/org.nothos.camera.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Appareil photo
GenericName=Photos et vidéos
Comment=Photos, vidéos et portraits avec la caméra du PC ou du téléphone
Exec=$HOME/.local/bin/noth-camera
Icon=camera-photo
Terminal=false
Categories=AudioVideo;Video;Graphics;Photography;
Keywords=caméra;webcam;photo;vidéo;selfie;portrait;
StartupWMClass=org.nothos.camera
StartupNotify=true
EOF
update-desktop-database "$DATA/applications" >/dev/null 2>&1 || true
if python3 -c "import PySide6.QtMultimedia" 2>/dev/null; then
    info "Appareil photo installé (photos : ~/Images/Appareil photo, vidéos : ~/Vidéos/Appareil photo)."
else
    warn "Module caméra de Qt absent : relance sans --no-dnf (paquet qt6-qtmultimedia)."
fi

# --- Lanceur (façon Spotlight) -------------------------------------------------
step "Lanceur"
rm -rf "$APPS/launcher"
cp -r "$REPO/shell/apps/launcher" "$APPS/launcher"
cat > "$HOME/.local/bin/noth-launcher" <<EOF
#!/bin/sh
# Noth OS — Lanceur (recherche d'apps, fichiers, réglages, calculs)
if python3 -c "import PySide6.QtQuick" 2>/dev/null; then
    exec python3 "$APPS/launcher/noth-launcher.py" "\$@"
else
    exec krunner
fi
EOF
chmod +x "$HOME/.local/bin/noth-launcher"
# Commande à raccourci : dans le dossier des applications (KDE refuse de lancer un .desktop rangé
# ailleurs) et sans NoDisplay (sinon le service des raccourcis l'ignore)
rm -f "$DATA/applications/org.nothos.launcher.desktop" "$DATA/kglobalaccel/org.nothos.launcher.desktop"
cat > "$DATA/applications/org.nothos.noth-launcher.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Lanceur
Comment=Rechercher une app, un fichier, un réglage ou faire un calcul
Exec=$HOME/.local/bin/noth-launcher
Icon=search
Terminal=false
StartupNotify=false
Categories=Utility;
X-KDE-Shortcuts=Meta+Space,Alt+Space
EOF
kbuildsycoca6 >/dev/null 2>&1 || true   # KDE relit la liste des applications
# Prêt en arrière-plan dès la connexion, pour s'ouvrir sans attendre
mkdir -p "$CONF/autostart"
cat > "$CONF/autostart/org.nothos.launcher-daemon.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Lanceur Noth OS (arrière-plan)
Exec=$HOME/.local/bin/noth-launcher --daemon
NoDisplay=true
X-KDE-autostart-phase=2
EOF
# Raccourcis : Méta+Espace et Alt+Espace ouvrent le lanceur ; KRunner garde Alt+F2.
# Réglés en direct dans le service des raccourcis de KDE (le fichier seul serait réécrit à la déconnexion).
if SHORTCUT_MSG=$(python3 "$APPS/launcher/noth-shortcut.py" 2>&1); then
    SHORTCUT_LIVE=1
else
    SHORTCUT_LIVE=0
    # Service injoignable (installation hors session) : pris en compte à la prochaine connexion
    kwriteconfig6 --file kglobalshortcutsrc --group services --group org.nothos.launcher.desktop --key _launch --delete
    kwriteconfig6 --file kglobalshortcutsrc --group services --group org.nothos.noth-launcher.desktop \
        --key _launch "Meta+Space	Alt+Space"
    kwriteconfig6 --file kglobalshortcutsrc --group services --group org.kde.krunner.desktop \
        --key _launch "Alt+F2	Search"
fi
update-desktop-database "$DATA/applications" >/dev/null 2>&1 || true
# Nouvelle version : on arrête l'ancien lanceur et on démarre le nouveau en arrière-plan
"$HOME/.local/bin/noth-launcher" --quit >/dev/null 2>&1 || true
sleep 1
(setsid "$HOME/.local/bin/noth-launcher" --daemon >/dev/null 2>&1 &)
if [ "$SHORTCUT_LIVE" -eq 1 ]; then
    info "Méta+Espace, Alt+Espace ou la loupe de la barre du haut ouvrent le lanceur (KRunner : Alt+F2)."
else
    warn "Raccourcis du lanceur actifs après reconnexion ($SHORTCUT_MSG)."
fi
# Réapplique le style enregistré (accent, transparence…) sur les fichiers tout juste réinstallés
python3 "$APPS/settings/noth_style.py" apply --no-restart >/dev/null 2>&1 || warn "Style Noth OS non réappliqué."
info "Appli Réglages installée (dock, menu du logo)."

# --- Barre du haut et dock ---------------------------------------------------
# En mise à jour, la barre et le dock déjà en place sont gardés tels quels (applis épinglées, grossissement,
# masquage…) : le code des widgets est déjà remplacé plus haut. --reset-layout les refait à neuf.
LAYOUT_DONE=0
if [ "$USE_LAYOUT" -eq 1 ] && [ "$RESET_LAYOUT" -eq 0 ] && [ "$UPDATE" -eq 1 ] && has_widget org.nothos.dock; then
    step "Barre du haut et dock"
    # L'appareil photo épinglé (Kamoso) devient celui de Noth OS ; le reste du dock ne bouge pas
    shell_js_text 'panels().forEach(function (p) { p.widgets("org.nothos.dock").forEach(function (w) {
        w.currentConfigGroup = ["General"];
        var l = w.readConfig("launchers", "");
        var s = (typeof l === "string") ? l : l.join(",");
        if (s.indexOf("org.kde.kamoso.desktop") >= 0) {
            w.writeConfig("launchers", s.split("org.kde.kamoso.desktop").join("org.nothos.camera.desktop").split(","));
        }
    }); });' || true
    info "Mise à jour : barre du haut et dock gardés avec tes réglages (bash install.sh --reset-layout pour les refaire)."
elif [ "$USE_LAYOUT" -eq 1 ]; then
    step "Barre du haut et dock"
    # Les panneaux d'origine sont dans la sauvegarde ; on garde aussi une copie avant chaque remplacement
    if [ -f "$CONF/plasma-org.kde.plasma.desktop-appletsrc" ] && [ ! -f "$BACKUP/plasma-org.kde.plasma.desktop-appletsrc" ]; then
        cp -a "$CONF/plasma-org.kde.plasma.desktop-appletsrc" "$BACKUP/"
    fi
    if [ -f "$CONF/plasmashellrc" ] && [ ! -f "$BACKUP/plasmashellrc" ]; then
        cp -a "$CONF/plasmashellrc" "$BACKUP/"
    fi
    mkdir -p "$STATE"
    cp -f "$REPO/theme/icons/noth-logo.svg" "$STATE/noth-logo.svg"
    LAYOUT_JS="$(sed "s#@ICON@#$STATE/noth-logo.svg#" "$REPO/shell/layout/noth-layout.js")"
    if gdbus call --session --dest org.kde.plasmashell --object-path /PlasmaShell \
            --method org.kde.PlasmaShell.evaluateScript "$LAYOUT_JS" >/dev/null 2>&1; then
        info "Barre du haut et dock en place (l'ancienne barre des tâches est retirée)."
        LAYOUT_DONE=1
        info "Zone de notification rangée dans un tiroir caché : pousse la souris contre le bord droit."
    else
        warn "Impossible de modifier les panneaux automatiquement."
    fi
    # Notifications en haut à droite (comme la maquette), la zone de notification étant dans le tiroir
    [ "$UPDATE" -eq 0 ] && kwriteconfig6 --file plasmanotifyrc --group Notifications --key PopupPosition 3
else
    info "Barre du haut et dock ignorés (--no-layout)."
fi

# --- Widgets du bureau -------------------------------------------------------
step "Widgets du bureau (disposition de la maquette)"
shell_js() {
    gdbus call --session --dest org.kde.plasmashell --object-path /PlasmaShell \
        --method org.kde.PlasmaShell.evaluateScript "$(cat "$1")" >/dev/null 2>&1
}
# Masqués dans Réglages → Dock et bureau ? On respecte ce choix.
WIDGETS_OFF=$(python3 -c 'import json,sys
try: print("1" if json.load(open(sys.argv[1])).get("dock", {}).get("widgets") is False else "0")
except Exception: print("0")' "$CONF/noth-os/style.json")
if [ "$UPDATE" -eq 1 ] && [ "$RESET_LAYOUT" -eq 0 ] && { has_widget org.nothos.column || [ "$WIDGETS_OFF" = 1 ]; }; then
    info "Mise à jour : widgets du bureau gardés tels quels (place, ville de la météo, affichés ou non)."
else
    shell_js "$REPO/shell/layout/noth-clear-desktop.js" || true
    sleep 1
    if shell_js "$REPO/shell/layout/noth-desktop.js"; then
        LAYOUT_DONE=1
        info "Colonne de gauche : horloge, météo, batterie, musique, téléphone."
        info "Colonne de droite : réglages rapides, agenda, écouteurs."
    else
        warn "Ajoute les widgets à la main : clic droit sur le bureau → Ajouter des widgets → « Noth OS »."
    fi
fi

# --- Redémarrage du bureau ---------------------------------------------------
# Plasma charge les polices et le code des widgets au démarrage : on le relance.
step "Redémarrage du bureau"
sleep 2
if systemctl --user stop plasma-plasmashell.service >/dev/null 2>&1; then
    STOPPED=systemd
else
    kquitapp6 plasmashell >/dev/null 2>&1 || true
    STOPPED=kquit
fi
sleep 2
# Plasma garde une version compilée du code des widgets : sans ce ménage, il peut
# afficher l'ancienne version d'un widget mis à jour (par exemple l'heure de la barre du haut)
rm -rf "$HOME/.cache/plasmashell/qmlcache" "$HOME/.cache/plasmashell/qmlcache"* 2>/dev/null || true
if [ "$STOPPED" = systemd ]; then
    systemctl --user start plasma-plasmashell.service >/dev/null 2>&1 || (kstart plasmashell >/dev/null 2>&1 &)
else
    (kstart plasmashell >/dev/null 2>&1 &)
fi
info "Bureau relancé."

# Barre, dock ou widgets refaits à neuf : on y remet tes choix enregistrés par Réglages
if [ "$LAYOUT_DONE" -eq 1 ] && [ -f "$CONF/noth-os/style.json" ]; then
    for _ in $(seq 1 20); do
        gdbus introspect --session --dest org.kde.plasmashell --object-path /PlasmaShell >/dev/null 2>&1 && break
        sleep 1
    done
    sleep 3
    python3 "$APPS/settings/noth_style.py" restore 2>/dev/null | sed 's/^/  /' || true
fi

# --- Code source de Noth OS : rangé à l'abri ----------------------------------
# Le dossier téléchargé (~/noth-os) contient les scripts et les réglages du système : on le range
# dans /opt/noth-os, qui appartient à l'administrateur (lecture seule pour les utilisateurs),
# et on le retire du dossier personnel pour qu'il ne soit plus visible ni modifiable par erreur.
step "Code source de Noth OS"
SRC_SYS=/opt/noth-os
cat > "$HOME/.local/bin/noth-update" <<'EOF'
#!/bin/bash
# Noth OS — mise à jour : dernière version depuis GitHub, puis installation
set -e
SRC=/opt/noth-os
[ -d "$SRC/.git" ] || { echo "Code source de Noth OS introuvable dans $SRC"; exit 1; }
cd /
echo "● Téléchargement de la dernière version de Noth OS (ton mot de passe peut être demandé)…"
sudo git -C "$SRC" fetch origin
sudo git -C "$SRC" reset --hard origin/main
cd "$SRC"
exec bash install.sh "$@"
EOF
cat > "$HOME/.local/bin/noth-uninstall" <<'EOF'
#!/bin/bash
# Noth OS — désinstallation
[ -f /opt/noth-os/uninstall.sh ] || { echo "Code source de Noth OS introuvable dans /opt/noth-os"; exit 1; }
cd / && exec bash /opt/noth-os/uninstall.sh "$@"
EOF
chmod +x "$HOME/.local/bin/noth-update" "$HOME/.local/bin/noth-uninstall"
MOVED_FROM=""
if [ "$REPO" = "$SRC_SYS" ]; then
    info "Code source dans /opt/noth-os (lecture seule)."
elif [ -d "$REPO/.git" ] && sudo mkdir -p /opt \
    && sudo rm -rf "$SRC_SYS.new" \
    && sudo cp -a "$REPO" "$SRC_SYS.new" \
    && sudo chown -R root:root "$SRC_SYS.new" \
    && sudo chmod -R u=rwX,go=rX "$SRC_SYS.new" \
    && sudo rm -rf "$SRC_SYS" \
    && sudo mv "$SRC_SYS.new" "$SRC_SYS"; then
    info "Code source rangé dans /opt/noth-os (lecture seule pour les utilisateurs)."
    # Le dossier du dossier personnel n'est retiré que s'il ne contient aucune modification
    case "$REPO" in
        "$HOME"/?*)
            if [ -f "$REPO/install.sh" ] && [ -z "$(git -C "$REPO" status --porcelain 2>/dev/null)" ]; then
                MOVED_FROM="$REPO"
            else
                warn "Des fichiers modifiés restent dans $REPO : dossier laissé en place."
            fi ;;
    esac
else
    warn "Code source laissé dans $REPO (copie dans /opt/noth-os impossible)."
fi

# --- Fin ---------------------------------------------------------------------
date -Iseconds > "$STATE/installed"
printf '\n%s●%s %sNoth OS est installé.%s\n' "$RED" "$RST" "$BOLD" "$RST"
info "Si quelque chose n'a pas changé (polices des titres, boutons), déconnecte-toi puis reconnecte-toi."
info "Mise à jour : noth-update   ·   Tout annuler : noth-uninstall"
if [ -n "$MOVED_FROM" ]; then
    # En tout dernier : bash lit ce script depuis un fichier déjà ouvert, il peut finir sans lui
    rm -rf "$MOVED_FROM"
    info "Le dossier $MOVED_FROM a été retiré de ton dossier personnel. Tape « cd » pour quitter ce dossier."
fi
