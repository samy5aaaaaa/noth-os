#!/usr/bin/env bash
# =============================================================================
#  Noth OS — désinstallation
#  Retire ce qu'a installé install.sh et restaure tes réglages d'avant.
#  fastfetch (paquet système) est laissé en place.
# =============================================================================
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
CONF="${XDG_CONFIG_HOME:-$HOME/.config}"
STATE="$DATA/noth-os"
BACKUP="$STATE/backup"

RED=$'\e[38;2;227;36;43m'; DIM=$'\e[90m'; BOLD=$'\e[1m'; RST=$'\e[0m'
step() { printf '\n%s●%s %s%s%s\n' "$RED" "$RST" "$BOLD" "$*" "$RST"; }
info() { printf '  %s%s%s\n' "$DIM" "$*" "$RST"; }

if [ "$(id -u)" -eq 0 ]; then
    echo "Lance ce script avec ton utilisateur normal, pas avec sudo." >&2
    exit 1
fi

step "Retrait des widgets"
gdbus call --session --dest org.kde.plasmashell --object-path /PlasmaShell \
    --method org.kde.PlasmaShell.evaluateScript \
    'desktops().forEach(function (d) { d.widgets().forEach(function (w) { if (w.type.indexOf("org.nothos.") === 0) w.remove(); }); });' \
    >/dev/null 2>&1 || true
for w in "$REPO"/shell/widgets/*/; do
    id="$(basename "$w")"
    kpackagetool6 --type Plasma/Applet --remove "$id" >/dev/null 2>&1 && info "Retiré : $id" || true
done

step "Retrait du thème"
rm -rf "$DATA/fonts/noth-os" "$DATA/wallpapers/NothOS" "$CONF/noth-os" "$DATA/plasma/desktoptheme/noth-os" "$DATA/icons/NothOS"
rm -f "$DATA/color-schemes/NothOS.colors" "$DATA/konsole/NothOS.profile" "$DATA/konsole/NothOS.colorscheme" "$DATA/konsole/noth-terminal-glow.png"
# Lanceur : arrêt, fichiers, démarrage auto et raccourcis
"$HOME/.local/bin/noth-launcher" --quit >/dev/null 2>&1 || true
python3 "$DATA/noth-os/apps/launcher/noth-shortcut.py" --remove >/dev/null 2>&1 || true
rm -f "$DATA/kglobalaccel/org.nothos.launcher.desktop" "$DATA/applications/org.nothos.noth-launcher.desktop"
kwriteconfig6 --file kglobalshortcutsrc --group services --group org.nothos.noth-launcher.desktop --key _launch --delete 2>/dev/null || true
rm -f "$HOME/.local/bin/noth-launcher" "$DATA/applications/org.nothos.launcher.desktop" \
      "$HOME/.config/autostart/org.nothos.launcher-daemon.desktop"
kwriteconfig6 --file kglobalshortcutsrc --group services --group org.nothos.launcher.desktop --key _launch --delete 2>/dev/null || true
kwriteconfig6 --file kglobalshortcutsrc --group services --group org.kde.krunner.desktop \
    --key _launch "Alt+Space	Alt+F2	Search" 2>/dev/null || true
rm -rf "$DATA/aurorae/themes/NothOS" "$DATA/plasma/shells/org.nothos.desktop" "$DATA/noth-os/apps"
rm -f "$HOME/.local/bin/noth-files" "$DATA/applications/org.nothos.files.desktop"
rm -f "$HOME/.local/bin/noth-camera" "$DATA/applications/org.nothos.camera.desktop"
rm -f "$HOME/.local/bin/noth-settings" "$HOME/.local/bin/noth-style" "$DATA/applications/org.nothos.settings.desktop"
systemctl --user disable --now noth-theme-auto.timer >/dev/null 2>&1 || true
rm -f "$CONF/systemd/user/noth-theme-auto.timer" "$CONF/systemd/user/noth-theme-auto.service"
xdg-mime default org.kde.dolphin.desktop inode/directory 2>/dev/null || true
rm -f "$CONF/systemd/user/plasma-kwin_wayland.service.d/noth-os-lockscreen.conf"
rmdir "$CONF/systemd/user/plasma-kwin_wayland.service.d" 2>/dev/null || true
systemctl --user daemon-reload >/dev/null 2>&1 || true
rm -f "$CONF/fastfetch/config.jsonc" "$CONF/fastfetch/noth-logo.txt" "$CONF/fastfetch/noth-logo.raw"
command -v fc-cache >/dev/null 2>&1 && fc-cache -f >/dev/null 2>&1 || true
# Retire le bloc ajouté à ~/.bashrc
if [ -f "$HOME/.bashrc" ]; then
    sed -i '/# >>> noth-os >>>/,/# <<< noth-os <<</d' "$HOME/.bashrc"
fi

# Thème Kvantum Noth OS (menus et fenêtres KDE) : le style d'origine revient avec kdeglobals
rm -rf "$CONF/Kvantum/NothOS"
if [ "$(kreadconfig6 --file "$CONF/Kvantum/kvantum.kvconfig" --group General --key theme 2>/dev/null || true)" = NothOS ]; then
    kwriteconfig6 --file "$CONF/Kvantum/kvantum.kvconfig" --group General --key theme --delete
fi
[ "$(kreadconfig6 --file kdeglobals --group KDE --key widgetStyle 2>/dev/null || true)" = kvantum ] \
    && kwriteconfig6 --file kdeglobals --group KDE --key widgetStyle Breeze

step "Restauration de tes réglages"
if [ -d "$BACKUP" ]; then
    for f in kdeglobals kwinrc konsolerc kscreenlockerrc plasmarc; do
        if [ -f "$BACKUP/$f" ]; then
            cp -a "$BACKUP/$f" "$CONF/$f"
            info "Restauré : $f"
        fi
    done
    # Panneaux d'origine (barre des tâches) : le bureau doit être arrêté pendant la copie
    if [ -f "$BACKUP/plasma-org.kde.plasma.desktop-appletsrc" ]; then
        info "Restauration des panneaux d'origine (le bureau va redémarrer)…"
        systemctl --user stop plasma-plasmashell.service >/dev/null 2>&1 || kquitapp6 plasmashell >/dev/null 2>&1 || true
        sleep 2
        cp -a "$BACKUP/plasma-org.kde.plasma.desktop-appletsrc" "$CONF/"
        [ -f "$BACKUP/plasmashellrc" ] && cp -a "$BACKUP/plasmashellrc" "$CONF/"
        systemctl --user start plasma-plasmashell.service >/dev/null 2>&1 || (kstart plasmashell >/dev/null 2>&1 &)
        sleep 3
    fi
    # Réapplique ce qui était actif avant l'installation
    scheme="$(kreadconfig6 --file "$CONF/kdeglobals" --group General --key ColorScheme 2>/dev/null || true)"
    plasma-apply-colorscheme "${scheme:-BreezeLight}" >/dev/null 2>&1 || true
    dtheme="$(kreadconfig6 --file "$CONF/plasmarc" --group Theme --key name 2>/dev/null || true)"
    plasma-apply-desktoptheme "${dtheme:-default}" >/dev/null 2>&1 || true
    if [ -f "$BACKUP/plasma-org.kde.plasma.desktop-appletsrc" ]; then
        # (le fond d'écran d'origine est dans les panneaux restaurés ; on le réapplique par sécurité)
        img="$(grep -m1 '^Image=' "$BACKUP/plasma-org.kde.plasma.desktop-appletsrc" | cut -d= -f2- | sed 's#^file://##')"
        [ -n "$img" ] && plasma-apply-wallpaperimage "$img" >/dev/null 2>&1 || true
    fi
    gdbus call --session --dest org.kde.KWin --object-path /KWin --method org.kde.KWin.reconfigure >/dev/null 2>&1 || true
    rm -rf "$STATE"
else
    info "Pas de sauvegarde trouvée : réglages laissés tels quels."
fi

# Commandes et code source rangé dans /opt (en tout dernier : ce script peut en faire partie)
rm -f "$HOME/.local/bin/noth-update" "$HOME/.local/bin/noth-uninstall"
if [ -d /opt/noth-os ]; then
    sudo rm -rf /opt/noth-os && info "Code source retiré de /opt/noth-os." || warn "Retire /opt/noth-os à la main : sudo rm -rf /opt/noth-os"
fi

printf '\n%s●%s %sNoth OS est désinstallé.%s\n' "$RED" "$RST" "$BOLD" "$RST"
info "Déconnecte-toi puis reconnecte-toi pour que tout redevienne comme avant."
