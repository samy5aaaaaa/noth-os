# Noth OS

> Un système d'exploitation de bureau minimaliste, monochrome et « à points », inspiré du design de Nothing OS sur téléphone et de l'ergonomie de macOS.

![Bureau Noth OS](design/maquettes/01-bureau.png)

> **Statut : développement (v0.11.1, à tester).** Le bureau de la maquette à l'identique (barre du haut, dock en verre, 8 widgets en deux colonnes) pour Fedora KDE Plasma.
> Projet personnel et indépendant, **sans lien avec Nothing Technology Ltd.** « Nothing » et « Nothing OS » sont des marques de leurs propriétaires.

---

## Sommaire

1. [L'idée](#lidée)
2. [Aperçu des maquettes](#aperçu-des-maquettes)
3. [Charte graphique](#charte-graphique)
4. [Fonctionnalités prévues](#fonctionnalités-prévues)
5. [Approche technique](#approche-technique)
6. [Installer la version de développement](#installer-la-version-de-développement)
7. [Structure du dépôt](#structure-du-dépôt)
8. [Environnement de test](#environnement-de-test)
9. [Feuille de route](#feuille-de-route)
10. [Inspirations et crédits](#inspirations-et-crédits)

---

## L'idée

Retrouver sur ordinateur l'esthétique des téléphones Nothing : fond noir, typographie en matrice de points, blanc pur et une seule couleur d'accent rouge. Le tout avec la fluidité et les habitudes d'un Mac :

- un **dock** en bas qui grossit sous le curseur, avec rebond au lancement et réduction des fenêtres « façon génie » ;
- une **barre de menus** en haut avec le menu de l'application active ;
- des **widgets** sur le bureau, comme sur le téléphone ;
- une intégration poussée avec **mon téléphone Nothing Phone (1)** et **mes écouteurs Nothing Ear** : batterie, notifications, partage de connexion, caméra du téléphone utilisée comme webcam.

L'utilisateur ne voit jamais la mécanique en dessous : tout ce qui s'affiche est conçu pour Noth OS.

---

## Aperçu des maquettes

> Captures de la maquette interactive. Les titres en police à points (Doto) y apparaissent dans une police de remplacement : l'horloge et les icônes à points sont, elles, fidèles.

### Bureau
Widgets (horloge à points, météo, batterie, musique, téléphone, écouteurs), réglages rapides, notification venue du téléphone, fenêtre Fichiers et dock.

![Bureau](design/maquettes/01-bureau.png)

### Écran de verrouillage et lanceur

| Écran de verrouillage | Lanceur (façon Spotlight) |
|---|---|
| ![Écran de verrouillage](design/maquettes/02-verrouillage.png) | ![Lanceur](design/maquettes/03-lanceur.png) |

### Applications

| Terminal | Réglages |
|---|---|
| ![Terminal](design/maquettes/04-terminal.png) | ![Réglages](design/maquettes/05-reglages.png) |

| Musique | Notes |
|---|---|
| ![Musique](design/maquettes/06-musique.png) | ![Notes](design/maquettes/07-notes.png) |

| Navigateur | Appareil photo |
|---|---|
| ![Navigateur](design/maquettes/08-navigateur.png) | ![Appareil photo](design/maquettes/09-appareil-photo.png) |

---

## Charte graphique

### Couleurs

| Rôle | Valeur |
|---|---|
| Fond | `#0C0C0C` + grille de points `#3A3A3A` (pas de 18 px) |
| Texte principal | `#F2F2F2` |
| Texte secondaire | `#C8C8C8`, `#9A9A9A`, `#8A8A8A` |
| Accent (unique) | `#E3242B`, à utiliser avec parcimonie : bouton fermer, point actif, alerte |
| Verre fumé (widgets, dock, notifications) | fond `rgba(40,40,40,0.4)`, flou `20px`, saturation `150%`, bordure `rgba(255,255,255,0.14)` |
| Fenêtres | fond `rgba(20,20,20,0.72)`, même flou et même bordure |

### Typographie

| Usage | Police |
|---|---|
| Heure, titres, chiffres | **Doto** (matrice de points) |
| Interface et texte | **Space Grotesk** |
| Terminal et code | **Space Mono** |

Les trois polices sont libres (Google Fonts).

### Formes et règles

- Rayons : widgets 28 px, fenêtres 22 px, dock 24 px, boutons en pilule.
- Boutons de fenêtre : trois ronds de 13 px (fermer en rouge, les deux autres en contour gris).
- Les jauges (batterie, progression, volume) sont faites de **points**, jamais de barres pleines.
- Une seule couleur d'accent à l'écran à la fois ; tout le reste est en niveaux de gris.
- Pas d'emoji ni de dégradés décoratifs : seulement des icônes au trait et des points.

---

## Fonctionnalités prévues

### Bureau et fenêtres
- Dock centré façon macOS : grossissement en vague, nom de l'app au survol, rebond au lancement, point sous les apps ouvertes, fenêtres réduites rangées à côté de la corbeille.
- Animations de fermeture et de réduction vers le dock.
- Barre de menus avec le nom de l'application active, Wi-Fi, batterie et heure à points.
- Lanceur de recherche (apps, fichiers, calculs).

### Widgets
- Horloge en matrice de points, météo, batterie, lecteur de musique.
- **Écouteurs Nothing Ear** : batterie gauche/droite en anneaux de points, connexion, mode anti-bruit / transparence.
- **Téléphone Nothing Phone (1)** : batterie, notifications, point d'accès, mode de sonnerie (son / vibreur / silencieux).

### Applications maison
Fichiers, Terminal, Réglages, Musique, Notes, Navigateur, Appareil photo (avec choix entre la caméra du PC et celle du téléphone).

---

## Approche technique

Noth OS n'est pas écrit à partir de zéro : un noyau **Linux** gère le matériel et les pilotes, de façon invisible, comme pour Android, ChromeOS ou SteamOS. Tout le travail porte sur ce que l'utilisateur voit.

| Brique | Choix envisagé |
|---|---|
| Base | **Fedora KDE Plasma** (Plasma 6) : menu global, effet Magic Lamp, widgets QML, puis remplacement progressif des éléments par un shell maison |
| Widgets et shell | QML / Qt (KDE Plasma) |
| Écouteurs Nothing | [`nothing-ear`](https://github.com/pedrordgs/nothing-ear) ou protocole RFCOMM rétro-ingénié par la communauté |
| Téléphone | [KDE Connect](https://kdeconnect.kde.org) : notifications, batterie, réponses aux messages |
| Point d'accès et mode sonnerie | Automatisation côté téléphone (Tasker + Shizuku) déclenchée depuis le PC |
| Caméra du téléphone | [`scrcpy`](https://github.com/Genymobile/scrcpy) `--video-source=camera` + `v4l2loopback` (webcam virtuelle) |
| Image d'installation | Recette d'ISO construite automatiquement par GitHub Actions |

---

## Installer la version de développement

Sur **Fedora KDE Plasma** (dans une machine virtuelle de préférence) :

```bash
sudo dnf install -y git
git clone https://github.com/samy5aaaaaa/noth-os.git
cd noth-os
bash install.sh
```

L'installation range ensuite le code dans `/opt/noth-os` (lecture seule) et retire le dossier `noth-os` du dossier personnel, pour que personne ne le modifie par erreur. Ensuite :

- **Mettre à jour :** `noth-update`
- **Tout annuler :** `noth-uninstall`

Détails et dépannage : [docs/DEVELOPPEMENT.md](docs/DEVELOPPEMENT.md).

---

## Structure du dépôt

```
noth-os/
├── README.md
├── install.sh            → applique Noth OS (thème, terminal, widgets)
├── uninstall.sh          → retire tout et restaure les réglages d'avant
├── docs/                 → documentation de développement
├── design/
│   └── maquettes/        → captures des maquettes
├── theme/
│   ├── fonts/            → Doto, Space Grotesk, Space Mono (OFL)
│   ├── colors/           → jeu de couleurs KDE
│   ├── wallpaper/        → fond d'écran à points
│   ├── konsole/          → profil et couleurs du terminal
│   ├── fastfetch/        → infos système avec le logo à points
│   ├── shell/            → invite de commande
│   ├── icons/            → logo à points
│   └── plasma-style/     → fond des panneaux (style Plasma Noth OS)
├── shell/
│   ├── components/       → cartes partagées (horloge, météo, batterie…)
│   ├── layout/           → disposition des barres et du bureau
│   └── widgets/          → widgets Plasma 6 (colonnes, dock, barre du haut, cartes seules)
├── tools/                → outils (génération du fond d'écran…)
└── iso/                  → recette de l'image d'installation (à venir)
```

---

## Environnement de test

Je travaille depuis plusieurs endroits, donc tout doit pouvoir se reconstruire depuis ce dépôt.

1. **Synchroniser** : `git pull` en arrivant, `git push` en partant.
2. **Tester en machine virtuelle** : VirtualBox (Windows, Mac, Linux) ou virt-manager / QEMU (Linux).
3. **Construire l'ISO automatiquement** : GitHub Actions fabrique l'image à chaque `push`, à télécharger depuis l'onglet *Actions*.
4. **Tester sur du vrai matériel** : copier l'ISO sur une clé **Ventoy** et démarrer dessus (utile pour le Wi-Fi, le Bluetooth, les écouteurs et le téléphone).

---

## Feuille de route

- [x] Maquette du bureau et des widgets
- [x] Maquettes des applications : Terminal, Réglages, Musique, Notes, Navigateur, Appareil photo
- [x] Écran de verrouillage et lanceur
- [x] Choix du nom : **Noth OS**
- [x] Mettre en place le dépôt et la machine virtuelle (Fedora KDE Plasma)
- [x] Appliquer le thème : couleurs, polices, fond à points, boutons de fenêtre à gauche, effet génie
- [x] Terminal : profil Konsole, invite, fastfetch avec le logo à points
- [x] Premier widget : horloge à points
- [ ] Construction automatique de l'ISO (GitHub Actions)
- [x] Barre du haut (logo, application active, menus, heure à points) et dock façon macOS
- [x] Widgets du bureau : horloge, météo, batterie, musique, téléphone, réglages rapides, agenda, écouteurs
- [ ] Écouteurs : batterie gauche/droite et mode anti-bruit via `nothing-ear`
- [x] Téléphone : nom, connexion et batterie via KDE Connect
- [ ] Téléphone : point d'accès et mode sonnerie depuis le PC
- [ ] Agenda : lecture des vrais rendez-vous
- [ ] Bascule caméra PC / téléphone avec `scrcpy`
- [ ] Applications maison
- [ ] Faire en sorte de pouvoir personnaliser le bureau comme on le souhaite avec une bibliothèque de widgets (projet nothing-kde-widgets)
- [ ] Première ISO installable

---

## Inspirations et crédits

- Le design de **Nothing OS** sur téléphone.
- Concept vidéo *« Nothing OS for Desktop / NOTHING DEX »* de **User 07**, utilisé comme inspiration seulement (les designs de cette vidéo appartiennent à leur auteur).
- *« Nothing OS Recreated on Arch Linux »* de **vxs** (Hyprland).
- [nothing-kde-widgets](https://github.com/jaxparrow07/nothing-kde-widgets) de **jaxparrow07**.
- *« Linux Nothing OS styled dots »* de **LATIOSAMV**.

---

## Licence

À définir. Les polices incluses dans `theme/fonts/` sont sous licence SIL Open Font License (voir les fichiers `OFL.txt`).
