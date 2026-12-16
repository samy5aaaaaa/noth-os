# Développer et tester Noth OS

## Ce qui est en place (version 0.4)

![Rendu du bureau v0.4](images/rendu-bureau-v0.4.png)


| Partie | Fichiers | Ce que ça fait |
|---|---|---|
| Polices | `theme/fonts/` | Doto, Space Grotesk, Space Mono (licence OFL, incluses dans le dépôt) |
| Couleurs | `theme/colors/NothOS.colors` | Jeu de couleurs KDE : noir, blanc, gris, accent `#E3242B` |
| Fond d'écran | `theme/wallpaper/NothOS/` | Grille de points avec lueurs rouge et blanche (bureau et verrouillage) |
| Fenêtres | dans `install.sh` | Boutons à gauche (fermer, réduire, agrandir), effet génie (Magic Lamp) |
| Terminal | `theme/konsole/`, `theme/fastfetch/`, `theme/shell/prompt.sh` | Profil Konsole Space Mono, invite avec chevron rouge, fastfetch avec le logo à points |
| Widget | `shell/widgets/org.nothos.dotclock/` | Horloge en matrice de points 5×7 (plasmoïde Plasma 6) |
| Dock | `shell/widgets/org.nothos.dock/` | Dock centré et flottant : applis épinglées et ouvertes, grossissement, point sous les applis ouvertes, rebond au lancement, clic droit pour épingler, corbeille |
| Barre du haut | `shell/widgets/org.nothos.appname/`, `org.nothos.menuclock/`, `shell/layout/noth-layout.js` | Logo à points (menu des applications), nom de l'application active, menus de l'application, icônes système, date et heure à points |
| Outils | `tools/gen_wallpaper.py` | Régénère le fond d'écran |

### Widgets du bureau : données réelles ou à venir

| Widget | Réel dès maintenant | À venir |
|---|---|---|
| Horloge à points | heure et date | — |
| Météo | température, ciel, min/max (Open-Meteo, Paris par défaut) | choix de la ville dans un menu |
| Batterie | pourcentage et charge (« SECTEUR » sur un PC sans batterie ou une VM) | — |
| Musique | titre, artiste, pochette, lecture/pause/suivant du lecteur actif (MPRIS) | — |
| Téléphone | nom, connexion et batterie via KDE Connect ; cloche → KDE Connect | point d'accès et mode sonnerie appliqués au téléphone (étape 4) |
| Réglages rapides | Wi-Fi, Bluetooth, thème sombre, luminosité (portable) | « Concentré » expérimental |
| Agenda | date du jour | vrais rendez-vous |
| Écouteurs | appareil et connexion Bluetooth | batterie G/D et mode anti-bruit via `nothing-ear` (étape 4) |

Pour le téléphone : installe **KDE Connect** sur ton Nothing Phone (Play Store) et appaire-le avec le PC (même réseau Wi-Fi).

### Comment le bureau reproduit la maquette (v0.4)

- **Deux colonnes** (`org.nothos.column`, côté gauche et côté droit) contiennent les cartes avec l'espacement exact de la maquette (300 px de large, 14 px d'écart). Sur un écran plus petit que 1440 × 900, elles se réduisent proportionnellement. Pour un rendu au pixel près, règle l'écran (ou la VM) en **1440 × 900**.
- **Style Plasma « Noth OS »** : les panneaux sont transparents ; le dock dessine son verre arrondi et la barre du haut un bandeau fumé avec un liseré.
- **Barre du haut** : logo à points (menu système), application active, menus (sur le bureau : Fichier, Édition, Affichage, Aller, Fenêtre, Aide), Wi-Fi / recherche / batterie, heure à points.
- **Tiroir caché** : la zone de notification de Plasma (notifications, volume, presse-papiers, Bluetooth…) est rangée sur le bord droit de l’écran, invisible ; elle glisse quand la souris pousse contre le bord droit. Elle reste indispensable : c’est elle qui affiche les notifications (téléphone compris) et gère les touches de volume. Les notifications apparaissent en haut à droite.
- **Polices et code** : `install.sh` relance le bureau à la fin, sinon Plasma garde les anciennes polices et l'ancien code des widgets en mémoire.
- Les cartes existent aussi en widgets séparés (clic droit sur le bureau → Ajouter des widgets → « Noth OS ») pour composer un bureau différent.

## Limites connues (v0.4)

- Le grossissement du dock reste dans la hauteur du dock : les icônes ne dépassent pas au-dessus, comme sur macOS. Un vrai dépassement demandera une fenêtre de dock dédiée (prévu plus tard).
- Les menus de la barre du haut s'affichent pour les applications KDE et Qt. Certaines applications (Firefox, applications GTK) gardent leurs menus dans leur fenêtre.
- `install.sh` remplace la barre des tâches de KDE. Pour garder la tienne : `bash install.sh --no-layout`. `bash uninstall.sh` remet la barre d'origine.

## Tester dans la machine virtuelle

Une fois Fedora KDE installé dans la VM, ouvre **Konsole** et tape :

```bash
sudo dnf install -y git
git clone https://github.com/samy5aaaaaa/noth-os.git
cd noth-os
bash install.sh
```

GitHub te demandera de te connecter, puisque le dépôt est privé. Utilise ton nom d'utilisateur et un **jeton d'accès** (GitHub → Settings → Developer settings → Personal access tokens) à la place du mot de passe, ou installe `gh` et lance `gh auth login`.

Ensuite :
- ouvre un **nouveau Konsole** pour voir l'invite et fastfetch ;
- l'horloge à points apparaît en haut à gauche du bureau ;
- si les polices des titres ou les boutons n'ont pas changé, **déconnecte-toi puis reconnecte-toi**.

> Astuce : prends un **instantané** de la VM avant `bash install.sh`. Si quelque chose se passe mal, tu reviens en arrière en un clic.

## Récupérer une nouvelle version

```bash
cd ~/noth-os
git pull
bash install.sh
```

Le script peut être relancé autant de fois que tu veux : il met à jour ce qui a changé.

## Tout annuler

```bash
cd ~/noth-os
bash uninstall.sh
```

Le script restaure les réglages sauvegardés lors de la première installation (`~/.local/share/noth-os/backup`).

## Modifier un widget

1. Modifie les fichiers dans `shell/widgets/<nom-du-widget>/`.
2. Relance `bash install.sh` : il met le widget à jour.
3. Si le changement n'apparaît pas, redémarre le bureau : `systemctl --user restart plasma-plasmashell`.

Pour voir les erreurs d'un widget : `journalctl --user -f | grep -i qml`.

## Fenêtres et terminal (v0.5)

- **Cadre des fenêtres** : thème Aurorae `theme/window-decoration/NothOS`, généré par `tools/gen_decoration.py` (modifier le script puis le relancer plutôt que les SVG à la main). Boutons ronds à gauche : fermer en rouge plein, réduire et agrandir en cercles creux ; au survol ils se remplissent et montrent leur symbole (×, −, +). Fenêtre inactive : trois cercles gris. Coins hauts arrondis, liseré blanc très léger, titre à droite en police Doto.
- **Konsole** : onglets en pilules (`theme/konsole/konsole-tabs.css`), toujours visibles, bouton « + », sans barre de menus ni barres d'outils ; halo rouge discret en bas à droite (`noth-terminal-glow.png`, fond d'image du schéma de couleurs).
- **fastfetch** : logo 3 × 3 vrais ronds (centre rouge), image affichée par Konsole (protocole graphique kitty) sur 22 colonnes × 8 lignes, générée par `tools/gen_terminal_logo.py` ; hors de Konsole, logo en caractères, libellés en français, ligne « Thème » et « Police », pastilles de couleur rondes.
- Limites : le titre affiché est le vrai titre de la fenêtre (KDE ne permet pas de le mettre en majuscules ni de le remplacer par « TERMINAL ») ; les onglets restent sur une ligne sous le titre (KDE ne peut pas les placer dans la barre de titre) ; Konsole n'a pas de barre d'état en bas.

## Animations des fenêtres (v0.5.1)

- **Réduire** : effet génie (magiclamp). Le dock publie la position de chaque icône (`requestPublishDelegateGeometry`), donc la fenêtre tombe dans son icône du dock et en ressort quand on la rouvre. Sans cette information, KWin l'envoyait vers le haut.
- **Ouvrir / fermer** : effet « Échelle » (scale) : la fenêtre grandit légèrement en apparaissant et rétrécit en s'effaçant (220 ms). Les effets « Fondu » et « Glisser » sont désactivés pour ne pas se cumuler.

## Écran de verrouillage (v0.6)

- **Paquet** : `theme/lockscreen/org.nothos.desktop`, installé dans `~/.local/share/plasma/shells/`. Dans Plasma 6.8, l'écran de verrouillage fait partie du « paquet d'interface » du bureau (`contents/lockscreen/LockScreen.qml`). Notre paquet ne contient que l'écran de verrouillage ; tout le reste est pris dans le paquet standard `org.kde.plasma.desktop` (`X-Plasma-FallbackPackage`).
- **Activation** : seul le verrouilleur doit utiliser ce paquet. Il est lancé par KWin avec l'environnement de KWin ; on pose donc `PLASMA_DEFAULT_SHELL=org.nothos.desktop` dans un complément du service `plasma-kwin_wayland.service` (`~/.config/systemd/user/plasma-kwin_wayland.service.d/noth-os-lockscreen.conf`). plasmashell (le bureau) ne voit pas cette variable et garde son paquet habituel. Prise en compte après une déconnexion / reconnexion.
- **Aperçu sans verrouiller** : `/usr/libexec/kscreenlocker_greet --testing --shell org.nothos.desktop` (se ferme en tapant son mot de passe).
- **Sécurité** : si le QML ne se charge pas, kscreenlocker affiche son écran de secours intégré : on ne peut pas se retrouver bloqué dehors. La logique de déverrouillage (authentificateurs, délais PAM, mot de passe partagé entre écrans, session sans mot de passe) est reprise de Plasma 6.8.
- **Fond** : le fond Noth OS est lu directement dans `~/.local/share/wallpapers/NothOS` (l’élément « wallpaper » de kscreenlocker ne s’affiche pas de façon fiable hors de Breeze).
- **Contenu** : date, grande horloge à points (`DotClock.qml`), Wi-Fi et batterie, dernière notification du téléphone via KDE Connect (`code/phone-notification.py`, contenu jamais lu), initiale (ou photo) de l'utilisateur, champ « Mot de passe », Veille · Redémarrer · Éteindre ; Redémarrer et Éteindre demandent d’abord le mot de passe (Échap annule), puis agissent sans fenêtre de confirmation (elle serait cachée derrière l’écran verrouillé).
- **Tests** : rendu hors écran et scénarios (mauvais / bon mot de passe, session sans mot de passe, boutons du bas) avec des modules de remplacement pour kscreenlocker.

## Appli Fichiers (v0.7)

- **Code** : `shell/apps/files/` — `noth-files.py` (logique en Python : lecture des dossiers, copier / couper / coller dans un fil séparé, renommage, corbeille via `gio trash`, fichiers récents d'après `recently-used.xbel`, espace disque) et `Main.qml` + `DotIcon.qml` (interface).
- **Interface** (maquette « Fichiers ») : fenêtre sans cadre KDE, coins arrondis ; en-tête avec boutons ronds, « FICHIERS » en Doto, recherche en pilule ; barre latérale FAVORIS (Récents, Documents, Images, Musique, Téléchargements, Dossier perso) et STOCKAGE (barre rouge au-delà de 90 %) ; titre du dossier en Doto 32, nombre d'éléments, tuiles de 132 px aux icônes en points (dossier, document, image, audio, vidéo, archive), élément sélectionné en rouge.
- **Raccourcis** : Entrée ouvrir, F2 renommer, Suppr corbeille, Ctrl+C / X / V, Ctrl+A, Ctrl+H fichiers cachés, Ctrl+Maj+N nouveau dossier, Ctrl+F recherche, Retour arrière / Alt+↑ dossier parent, Alt+← / Alt+→ historique, F5 actualiser, Échap.
- **Installation** : `~/.local/share/noth-os/apps/files`, lanceur `~/.local/bin/noth-files` (ouvre Dolphin si PySide6 manque), entrée `org.nothos.files.desktop`, appli par défaut pour les dossiers (`xdg-mime`), premier bouton du dock. Paquet requis : `python3-pyside6`.
- **Pas encore** : glisser-déposer, clés USB et disques externes dans la barre latérale, aperçus des images.

## Fichiers : menus du clic droit (v0.8)

- **Dans le vide** : Trier par ▸ (Nom, Date de modification, Type, Taille), Actualiser, Coller, Nouveau ▸ (Dossier, Document texte, Document Markdown, Script shell exécutable, puis les modèles de `~/Modèles`), Ouvrir un terminal ici, Afficher / masquer les fichiers cachés, Propriétés du dossier.
- **Sur un élément** : Ouvrir, Ouvrir avec ▸ (applis données par `gio mime`, l'appli par défaut en premier ; lancement par `gio launch`), Ouvrir dans un terminal (dossier), Couper, Copier, Dupliquer (« nom - Copie »), Copier le chemin, Renommer, Compresser en ZIP, Extraire ici (zip, tar, tar.gz/bz2/xz ; une archive qui écrirait hors de son dossier est refusée), Mettre à la corbeille, Propriétés (type, emplacement, taille, contenu d'un dossier, date, droits).
- **Raccourcis ajoutés** : Ctrl+D dupliquer, Ctrl+Maj+C copier le chemin, Alt+Entrée propriétés.
- Les menus sont construits en QML (`menuEntries` / `runMenu` dans `Main.qml`, composant `MenuPopup` pour le menu et le sous-menu qui s'ouvre au survol).

## Écran de verrouillage : saisie du mot de passe fiable (v0.8.1)

Constats dans le code de kscreenlocker 6.8 : une réponse envoyée sans demande de PAM en cours est ignorée ; la pause après un échec (`inPasswordDelay`) est seulement informative et son signal n'est pas relayé à l'écran ; la première demande de PAM peut arriver avant le chargement de l'écran ; arrêter l'authentification relance le vérificateur (lent).
Donc : Entrée envoie le mot de passe tout de suite **et** le garde jusqu'au verdict (renvoyé automatiquement à la prochaine demande de PAM, jamais après un échec) ; l'authentification reste active tant que l'écran est verrouillé ; plus d'attente de la fin de la pause. Testé avec une imitation de kscreenlocker 6.8 : déverrouillage en 0,2 s dans tous les cas (1,3 s si le vérificateur démarrait encore).

## Appli Réglages et style Noth OS (v0.9)

- **Code** : `shell/apps/settings/` — `noth-settings.py` (logique), `Main.qml` (interface de la maquette « Réglages »), `noth_style.py` (outil de style, aussi lancé par `noth-style`).
- **Sections** : Wi-Fi (nmcli ; mot de passe transmis par l'entrée standard), Bluetooth (bluetoothctl : activer, appareils associés, rechercher 10 s, associer, oublier), Appareils (KDE Connect : batterie, faire sonner, associer / dissocier), Affichage (kscreen-doctor : résolution, échelle ; brightnessctl ; veilleuse KWin), Son (pactl : volumes, muet, sortie / entrée par défaut), Fond d'écran (plasma-apply-wallpaperimage ; option écran de verrouillage → `~/.local/share/noth-os/lock-wallpaper`), Apparence, Dock et bureau (grossissement, masquage, widgets, ville de la météo via le géocodage Open-Meteo), Notifications (ne pas déranger, position, durée), Batterie (upower, powerprofilesctl), Confidentialité (verrouillage automatique, délai, au réveil, effacer les récents), Système (à propos, nom de l'ordinateur, mises à jour, réglages KDE avancés).
- **Style** : `~/.config/noth-os/style.json` (accent, transparence, police à points, thème, …). `noth-style apply` repart des copies d'origine de `~/.local/share/noth-os/build` (widgets, écran de verrouillage, applis) et remplace `#E3242B` par l'accent et l'opacité du verre `rgba(40,40,40,0.40)` par la transparence choisie, puis redémarre plasmashell. install.sh le relance à chaque installation. Thème : Sombre = NothOS, Clair = BreezeLight (applis), Automatique = minuteur systemd `noth-theme-auto.timer` (clair de 7 h à 19 h). Accent des applis KDE : `plasma-apply-colorscheme --accent-color`.
- **Tests** : rendu des 12 sections ; actions vérifiées avec des imitations des commandes (nmcli, bluetoothctl, kdeconnect-cli, kscreen-doctor, pactl, upower, powerprofilesctl…) : chaque bouton envoie la bonne commande.

## Réglages : page Compte et défilement (v0.9.1)

- **Compte** (clic sur la carte du compte) : nom affiché et photo via AccountsService (`busctl --system … SetRealName / SetIconFile`, copie aussi dans `~/.face.icon`), choix de la photo parmi le dossier Images ou l'initiale, changement du mot de passe avec `passwd` dans un pseudo-terminal (rien sur la ligne de commande ; messages : changé, mot de passe actuel incorrect, trop simple). « Autres comptes » ouvre le module KDE.
- **Photos rondes** : dessinées dans un Canvas (découpe en cercle, recadrage au centre), aussi sur l'écran de verrouillage (l'ancien masque ne s'affichait pas).
- **Défilement** : la liste des sections défile (barre de défilement visible quand elle dépasse) ; molette cran par cran (`WheelScroll`, 60 px par cran) dans la liste et dans le panneau, jusqu'au bout.

## v0.9.2 — Options avancées du compte dans Réglages

La fenêtre KDE « Utilisateurs » ne peut pas prendre la charte (seulement les couleurs) : tout ce qu'elle fait est désormais dans la page **Compte** de Réglages.

- Profil : adresse e-mail (AccountsService `SetEmail`), nom d'utilisateur et type de compte affichés.
- Autres utilisateurs : liste (`ListCachedUsers`), passage Administrateur ⇄ Standard (`SetAccountType`, refusé pour son propre compte), suppression avec confirmation, en gardant ou non ses fichiers (`DeleteUser`).
- Ajouter un utilisateur : nom complet, identifiant proposé automatiquement, mot de passe (8 caractères minimum, chiffré par `openssl passwd -6` avant `SetPassword`), case Administrateur.
- Toutes les actions système passent par AccountsService : Fedora demande le mot de passe administrateur (polkit) quand il le faut.

## v0.9.3 — Horloge à points sans points éteints

Sur l'écran de verrouillage (`DotClock.qml`) et le widget horloge du bureau (`DotClockCard.qml`), les points éteints de la grille sont devenus transparents : seuls les points qui dessinent l'heure (blancs, et les deux points rouges) s'affichent.

## v0.9.4 — Réglages gardés à chaque mise à jour, coins à 18 px

**Pourquoi les réglages revenaient par défaut :**
- `install.sh` réappliquait à chaque fois le fond d'écran, les animations, la position des notifications, et refaisait la barre du haut, le dock et les widgets du bureau. Les applis épinglées, le grossissement, le masquage, la ville de la météo et les widgets masqués étaient donc perdus.
- `noth_style.load()` ne gardait que les clés connues : les choix « Dock et bureau » étaient effacés de `style.json` à la réouverture de Réglages.

**Correction :**
- `install.sh` sait si c'est une mise à jour (fichier `~/.local/share/noth-os/installed`). En mise à jour, il garde le fond d'écran, les animations et les notifications. Il garde aussi la barre, le dock et les widgets s'ils sont déjà là (le code des widgets est quand même mis à jour). `--reset-layout` les refait comme la maquette.
- `style.json` garde maintenant `dock`, `wallpaper` et `animations`. Réglages y enregistre le fond d'écran et les animations.
- `noth-style restore` remet ces choix dans Plasma. `install.sh` l'appelle quand il a dû refaire la barre, le dock ou les widgets.
- Au redémarrage, rien n'est réécrit : tout est dans les fichiers de configuration de KDE et dans `style.json`.

**Coins :** Fichiers et Réglages passent de 22 à 18 px, et les coins hauts du cadre Noth OS de 12 à 18 px (`tools/gen_decoration.py`).

## v0.9.5 — Menus à la charte (Kvantum) et widgets du bureau toujours en place

**Menus :** le menu du clic droit sur le bureau (et ceux des applis KDE) est un menu Qt dessiné par le style des applis, que le jeu de couleurs ne peut que recolorer.
- Nouveau thème Kvantum `theme/kvantum/NothOS`, généré par `tools/gen_kvantum.py` à partir de KvGnomeDark (GPL-3). Gris de Noth OS et accent rouge. Menus et bulles redessinés comme le menu de Fichiers : rayon 10, fond #1C1C1C à 96 % avec flou, liseré blanc 12 %, élément survolé en pastille arrondie, séparateurs blancs à 8 %.
- `install.sh` installe le paquet `kvantum` (dépôts Fedora) et le thème. `noth-style` choisit le style Kvantum en sombre et Breeze en clair, et remplace aussi l'accent dans le thème Kvantum.
- Vérifié avec Kvantum (Qt 5) : menu, onglets, champs, cases, curseurs, liste, boutons.

**Widgets du bureau :** Plasma retient une position par résolution d'écran. Quand la résolution change (fenêtre de la VM), il déplace les colonnes : elles se chevauchent ou sortent de l'écran.
- Chaque colonne vérifie sa place 4 s après un changement de taille. Si elle est fausse, elle lance `noth-style relayout L H`, qui repose les deux colonnes (32 px des bords) et remet la ville de la météo.
- Garde-fous : rien si les widgets sont masqués dans Réglages, un essai par 30 s, 3 essais au plus par résolution en 10 min.

## v0.9.6 — Détection de Kvantum

Le style Kvantum est cherché sous tout nom contenant « kvantum » dans les dossiers de styles Qt 6, et `install.sh` retente `dnf install kvantum` à l'étape des menus s'il manque.

## v0.9.7 — Kvantum bien détecté

`find … | grep -q .` échouait sous `set -o pipefail` : `find` sort en erreur quand un des dossiers cherchés manque (`/usr/lib/qt6` sur Fedora), même s'il a trouvé le fichier. La détection utilise maintenant `compgen -G` dossier par dossier.

## v0.9.8 — Icônes Noth OS à la place des icônes en couleur

Les menus (clic droit sur le bureau, « Ouvrir avec » de Konsole, Dolphin…) montraient les icônes en couleur de Fedora / Breeze : dossiers bleus, logos d'applis, « Bureau et fond d'écran », « Configuration d'affichage ».

- `tools/gen_icons.py` génère `theme/icon-theme/NothOS` (356 fichiers SVG, grille de 24 px) avec les mêmes dessins que le dock.
  - Applis : tuile arrondie comme le dock en grande taille (`apps/scalable`), dessin au trait seul en 16 et 22 px pour les menus (`apps/16`, `apps/22`).
  - Dossiers (avec un petit dessin pour Documents, Téléchargements, Musique…), appareils et préférences : trait de la couleur du texte (feuille de style `current-color-scheme` de KDE, donc juste en clair comme en sombre) et un point rouge.
- `install.sh` les ajoute au thème d'icônes NothOS (le reste vient toujours du thème hérité) et vide le cache d'icônes. `noth-style` passe le point rouge à l'accent choisi.
- Le dock connaît les mêmes applis (Gwenview, Filelight, Ark, Okular, Spectacle, KCalc, KDE Connect…) pour ne pas mettre une tuile dans une tuile.
- Vérifié : planche d'icônes, et menus rendus avec Kvantum.

## v0.9.9 — Icônes des réglages enfin prises en compte

Le dossier `preferences/scalable` du thème d'icônes était déclaré avec `Context=Preferences`. KIconThemes ne connaît pas ce contexte et ignore alors tout le dossier : fond d'écran, affichage, souris, icônes… restaient en Breeze. Il est maintenant déclaré `Context=Categories`. Vérifié en lisant `index.theme` comme KIconThemes (aucun dossier refusé).

## v0.9.10 — Deux points rouges dans l'heure de la barre du haut

Le « : » de la police Doto ressemblait à deux croix. `org.nothos.menuclock` affiche maintenant « MER 16 DÉC 22 », deux points ronds rouges (3 px, couleur d'accent), puis « 23 ». Les points sont centrés sur le contour réel des chiffres (`FontMetrics.tightBoundingRect`). Ça marche aussi avec Space Grotesk quand la police à points est désactivée dans Réglages.

## v0.9.11 — Widgets mis à jour bien rechargés

Plasma garde le code QML compilé des widgets dans `~/.cache/plasmashell/qmlcache` et pouvait réafficher l'ancienne version d'un widget mis à jour. `install.sh` et `noth-style` vident ce cache avant de relancer le bureau.

## v0.10 — Lanceur (façon Spotlight)

Maquette « 03 · Lanceur », dans `shell/apps/launcher` (Python + PySide6 + QML, comme Fichiers et Réglages).
- **Recherche :**
  - Applications (fichiers `.desktop` de KDE, Flatpak compris), avec les noms Noth OS de la maquette : Navigateur, Musique, Notes, Appareil photo, Terminal…
  - Réglages Noth OS (« wifi » → Réglages › Wi-Fi).
  - Fichiers du dossier personnel (index refait en arrière-plan toutes les 2 min, dossiers cachés exclus).
  - Calculs (`12*3+4`, `2^10`, `15% de 80`, `sqrt(2)`, virgule décimale ; Entrée copie le résultat).
  - Recherche web (DuckDuckGo).
- **Sans texte :** les 6 applis de la maquette et les 3 derniers fichiers ouverts.
- **Clavier :** ↑ ↓ (ou Tab), Entrée, Échap (vide le champ puis ferme). Un clic à côté ou un changement de fenêtre ferme aussi.
- **Toujours prêt :** `noth-launcher --daemon` démarre caché à la connexion (`~/.config/autostart`). `noth-launcher` lui envoie « toggle » par un socket Unix (`$XDG_RUNTIME_DIR/noth-launcher.sock`), sans charger Qt, donc il s'ouvre aussitôt. S'il ne tourne pas, il est démarré détaché.
- **Raccourcis :** Méta+Espace et Alt+Espace (`kglobalshortcutsrc`, actifs après reconnexion). KRunner garde Alt+F2. La loupe de la barre du haut et « Rechercher une application… » du menu Noth ouvrent le lanceur.
- **Testé :** rendus (vide, fichiers, calcul, réglages), calculs, cycle du service (démarrage, ouverture, doublon ignoré, arrêt).

## v0.10.1 — Alt+Espace ouvre bien le lanceur

Deux causes :
- Le service des raccourcis de KDE (kglobalacceld, dans KWin) ignore les commandes dont le `.desktop` a `NoDisplay=true`. Celui du lanceur l'avait, pour ne pas apparaître dans les menus.
- Ce service garde les raccourcis en mémoire et réécrit `kglobalshortcutsrc` à la déconnexion. Les changements faits avec `kwriteconfig6` étaient donc perdus, et KRunner gardait Alt+Espace.

Correction :
- Le `.desktop` du lanceur est rangé dans `~/.local/share/kglobalaccel/` (comme les commandes personnalisées de KDE), sans `NoDisplay`.
- `shell/apps/launcher/noth-shortcut.py` règle les touches en direct par D-Bus (`doRegister`, `actionList`, `shortcutKeys`, `setForeignShortcutKeys`). Il retire Méta+Espace et Alt+Espace à leur détenteur (KRunner garde Alt+F2 et la touche Recherche), puis les donne au lanceur. Le service enregistre lui-même le résultat.
- Si le service n'est pas joignable, on retombe sur l'écriture du fichier. `--remove` (désinstallation) rend Alt+Espace à KRunner.
- Testé contre un faux service : retrait chez KRunner, attribution, deuxième passage sans effet, retour arrière.

## v0.10.2 — Icônes Redémarrer, Se déconnecter, Suspendre

Le thème d'icônes donnait le dessin « Éteindre » à `system-reboot` et `system-log-out`. Ils ont maintenant leur dessin : flèche qui tourne en rond avec un point rouge au centre (redémarrer), porte avec une flèche (se déconnecter), lune (`system-suspend`, veille).

## v0.10.3 — Lancement du lanceur par raccourci

KDE ne lance que les `.desktop` rangés dans un dossier d'applications. Celui de `~/.local/share/kglobalaccel` était refusé (« Impossible de rendre le service Lanceur exécutable »).

- L'entrée est maintenant `~/.local/share/applications/org.nothos.noth-launcher.desktop` (`kbuildsycoca6` lancé ensuite). Elle porte un nouveau nom pour que KDE ne réutilise pas l'ancienne entrée gardée en mémoire.
- `noth-shortcut.py` retire les touches de l'ancienne entrée et la désenregistre (`unregister`). Elle reste cachée dans le lanceur Noth OS.

## v0.11 — Appareil photo

Maquette « 09 · Appareil photo », dans `shell/apps/camera` (Python + PySide6 + QtMultimedia + QML). L'appli remplace Kamoso dans le dock : épinglage migré par `install.sh` pour un dock déjà en place, nouveau défaut dans `main.xml`. Paquet ajouté : `qt6-qtmultimedia`.

**Fonctions :**
- **Viseur :**
  - en miroir ; les fichiers enregistrés sont dans le sens réel ;
  - grille des tiers, carré de mise au point rouge qui se place au clic ;
  - infos « 720P · 30 IPS · CAMÉRA DU PC » lues sur le format choisi ;
  - format de la caméra : meilleure définition jusqu'à 1080p, en préférant 24 images/s ou plus.
- **Photo :** l'image affichée au moment du déclic (`QVideoSink`), en JPEG qualité 92, dans `~/Images/Appareil photo`.
- **Portrait :**
  - aperçu : cadre 4:5 et fond flouté en direct (`MultiEffect`, masque radial dessiné par un `Canvas` placé sous l'image, parce qu'un Canvas caché ne se dessine pas) ;
  - photo : recadrage 4:5, flou du fond (réduction/agrandissement lissés), sujet net en ovale fondu, léger vignettage.
- **Vidéo :** `QMediaRecorder` avec le premier format que la machine sait encoder (MP4/H.264, WebM/VP9, WebM/VP8, MKV…), son du micro s'il y en a un, dans `~/Vidéos/Appareil photo`. Durée affichée, déclencheur en carré rouge.
- **Flash :** l'écran devient blanc 0,26 s pendant la prise. **Minuteur :** 3 s, 10 s ou désactivé, compte à rebours en Doto aux points ronds (`font.variableAxes: { "ROND": 100 }`). Un second appui annule.
- **Téléphone :** les appareils KDE Connect joignables sont proposés en bas. Le déclencheur lance `kdeconnect-cli -d <id> --photo <fichier>`, puis l'appli attend la photo (2 min au plus). Seul le mode Photo est possible.
- **Galerie :** nombre de photos et vidéos, dernière prise en fond. Un clic ouvre le dossier dans Fichiers.
- **Sans caméra :** message clair, avec la marche à suivre pour connecter une webcam dans VMware. Les caméras branchées ensuite sont détectées (`videoInputsChanged`).

**Tests** (Xvfb + OpenGL, caméra de test `NOTH_CAMERA_TEST=1` qui envoie des images de synthèse par `QVideoFrameInput` ; scénario `NOTH_CAMERA_SCRIPT`) :
- photo 1280×720, photo avec flash, minuteur 3 s, portrait 576×720 (4:5) ;
- vidéo MP4 1280×720 de 2,7 s vérifiée avec `ffprobe`, compteur de galerie ;
- téléphone simulé (faux `kdeconnect-cli`), cas sans caméra ;
- choix du format de la webcam, démarrage d'une caméra sans appareil ;
- migration du dock, étape d'installation et lanceur `noth-camera`.

## v0.11.1 — Code source rangé à l'abri

Le dossier `~/noth-os` (scripts et réglages du système) était visible et modifiable dans le dossier personnel.

**À la fin de `install.sh` :**
- copie du dépôt dans `/opt/noth-os`, propriété de root, en lecture seule pour les utilisateurs (`u=rwX,go=rX`) ;
- retrait du dossier du dossier personnel, en tout dernier, et seulement s'il est propre (`git status --porcelain` vide) ;
- les fichiers installés pour l'utilisateur restaient déjà dans des dossiers cachés (`~/.local/share`, `~/.config`).

**Nouvelles commandes :**
- `noth-update` : `sudo git fetch` et `reset --hard origin/main` dans `/opt/noth-os`, puis `install.sh` lancé de là. Réglages › Système › Mettre à jour l'utilise.
- `noth-uninstall` : lance `uninstall.sh`, qui retire aussi `/opt/noth-os` et les deux commandes.

**Testé :** installation depuis `~/noth-os` → `/opt` (root, lecture seule), dossier personnel nettoyé, refus de supprimer un dossier modifié, `noth-update` depuis un dépôt distant simulé, `noth-uninstall`, et fin du script après suppression de son propre dossier.
