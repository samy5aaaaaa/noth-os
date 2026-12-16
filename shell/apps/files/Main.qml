pragma ComponentBehavior: Bound

/*
    Noth OS — Fichiers (maquette « Fichiers »)
    En-tête : boutons ronds, FICHIERS en police à points, recherche en pilule.
    Barre latérale : FAVORIS, STOCKAGE (espace disque). Contenu : nom du dossier en police à points,
    nombre d'éléments, tuiles arrondies avec icônes en points. Logique : noth-files.py (objet « files »).
*/
import QtQuick
import QtQuick.Window
import QtQuick.Controls.Basic

Window {
    id: win
    width: 960
    height: 640
    minimumWidth: 640
    minimumHeight: 420
    visible: true
    title: "Fichiers — " + files.title
    color: "transparent"
    flags: Qt.Window | Qt.FramelessWindowHint

    readonly property color accent: "#E3242B"
    readonly property color ink: "#F2F2F2"
    readonly property string grotesk: "Space Grotesk"
    readonly property string doto: "Doto"
    readonly property bool maximized: visibility === Window.Maximized || visibility === Window.FullScreen
    readonly property real radius: maximized ? 0 : 18   // même rayon que toutes les fenêtres (effet coins arrondis)

    // Sélection : chemins choisis
    property var selection: []
    property string renaming: ""
    property string toast: ""

    function isSelected(p) { return selection.indexOf(p) >= 0; }
    function select(p, additive) {
        if (additive) {
            const s = selection.slice();
            const i = s.indexOf(p);
            if (i >= 0) s.splice(i, 1); else s.push(p);
            selection = s;
        } else {
            selection = [p];
        }
    }
    function selectAll() {
        const s = [];
        for (let i = 0; i < grid.count; i++) {
            const it = grid.itemAtIndex(i);
            if (it) s.push(it.path);
        }
        selection = s;
    }
    function startRename() {
        if (selection.length === 1 && files.path !== "recent:")
            renaming = selection[0];
    }
    function openSelection() {
        if (selection.length === 1)
            files.open(selection[0]);
        else
            for (const p of selection) if (!p.endsWith("/")) files.open(p);
    }

    Connections {
        target: files
        function onChanged() {
            // On ne garde sélectionnés que les éléments encore affichés
            const keep = [];
            for (let i = 0; i < grid.count; i++) {
                const it = grid.itemAtIndex(i);
                if (it && win.isSelected(it.path)) keep.push(it.path);
            }
            if (keep.length !== win.selection.length) win.selection = keep;
        }
        function onMessage(text) {
            win.toast = text;
            toastTimer.restart();
        }
        function onRenameRequested(path) {
            win.selection = [path];
            win.renaming = path;
        }
    }
    Connections {
        target: files
        function onPathChanged() {}
    }
    property string lastPath: files.path
    onLastPathChanged: { selection = []; renaming = ""; search.text = ""; grid.positionViewAtBeginning(); }

    Timer { id: toastTimer; interval: 2600; onTriggered: win.toast = "" }

    // --- Raccourcis clavier
    Shortcut { sequences: ["Alt+Left", "Back"]; onActivated: files.goBack() }
    Shortcut { sequences: ["Alt+Right", "Forward"]; onActivated: files.goForward() }
    Shortcut { sequences: ["Alt+Up"]; onActivated: files.goUp() }
    Shortcut { sequence: "Backspace"; enabled: !search.activeFocus && win.renaming === ""; onActivated: files.goUp() }
    Shortcut { sequences: [StandardKey.Find]; onActivated: search.forceActiveFocus() }
    Shortcut { sequences: [StandardKey.SelectAll]; enabled: !search.activeFocus && win.renaming === ""; onActivated: win.selectAll() }
    Shortcut { sequences: [StandardKey.Copy]; enabled: !search.activeFocus && win.renaming === ""; onActivated: files.copy(win.selection, false) }
    Shortcut { sequences: [StandardKey.Cut]; enabled: !search.activeFocus && win.renaming === ""; onActivated: files.copy(win.selection, true) }
    Shortcut { sequences: [StandardKey.Paste]; enabled: !search.activeFocus && win.renaming === ""; onActivated: files.paste() }
    Shortcut { sequences: ["Delete"]; enabled: !search.activeFocus && win.renaming === ""; onActivated: files.trash(win.selection) }
    Shortcut { sequence: "F2"; onActivated: win.startRename() }
    Shortcut { sequences: ["Ctrl+D"]; enabled: !search.activeFocus && win.renaming === "" && files.path !== "recent:"; onActivated: files.duplicate(win.selection) }
    Shortcut { sequences: ["Ctrl+Shift+C"]; enabled: !search.activeFocus && win.renaming === ""; onActivated: files.copyPath(win.selection) }
    Shortcut { sequences: ["Alt+Return"]; onActivated: propsDialog.show(win.selection.length === 1 ? win.selection[0] : files.path) }
    Shortcut { sequences: ["Ctrl+H"]; onActivated: files.toggleHidden() }
    Shortcut { sequences: ["Ctrl+Shift+N"]; onActivated: files.newFolder() }
    Shortcut { sequences: ["F5", StandardKey.Refresh]; onActivated: files.reload() }
    Shortcut { sequences: ["Return", "Enter"]; enabled: !search.activeFocus && win.renaming === ""; onActivated: win.openSelection() }
    Shortcut { sequence: "Escape"; onActivated: { if (win.renaming !== "") win.renaming = ""; else if (search.text !== "") search.text = ""; else win.selection = []; } }
    Shortcut { sequences: [StandardKey.Close]; onActivated: win.close() }

    // --- Fenêtre en verre fumé, coins arrondis
    Rectangle {
        id: frame
        anchors.fill: parent
        radius: win.radius
        color: Qt.rgba(20 / 255, 20 / 255, 20 / 255, 0.94)
        border.width: win.maximized ? 0 : 1
        border.color: Qt.rgba(1, 1, 1, 0.09)
        clip: true

        // --- En-tête (48 px) : boutons, titre, recherche ---------------------
        Item {
            id: header
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: 48

            // Déplacer la fenêtre / double-clic pour agrandir
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton
                onPressed: win.startSystemMove()
                onDoubleClicked: win.maximized ? win.showNormal() : win.showMaximized()
            }

            Row {
                anchors.left: parent.left
                anchors.leftMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8
                WinButton { filled: true; glyph: "x"; tip: "Fermer"; onClicked: win.close() }
                WinButton { glyph: "-"; tip: "Réduire"; onClicked: win.showMinimized() }
                WinButton { glyph: "+"; tip: "Agrandir"; onClicked: win.maximized ? win.showNormal() : win.showMaximized() }
            }

            Text {
                anchors.centerIn: parent
                text: "FICHIERS"
                color: win.ink
                font.family: win.doto
                font.weight: Font.Black
                font.pixelSize: 18
                font.letterSpacing: 1.44
                renderType: Text.QtRendering
            }

            // Recherche dans le dossier
            Rectangle {
                anchors.right: parent.right
                anchors.rightMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                width: 180
                height: 30
                radius: 15
                color: "#222222"
                border.width: search.activeFocus ? 1 : 0
                border.color: Qt.rgba(1, 1, 1, 0.18)

                Glyph {
                    id: lens
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    size: 14
                    color: "#9A9A9A"
                    d: "M18 11 A7 7 0 1 1 4 11 A7 7 0 1 1 18 11 M20 20 L16.5 16.5"
                }
                TextInput {
                    id: search
                    anchors.left: lens.right
                    anchors.leftMargin: 8
                    anchors.right: clearSearch.left
                    anchors.rightMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    color: win.ink
                    selectionColor: Qt.rgba(1, 1, 1, 0.25)
                    font.family: win.grotesk
                    font.pixelSize: 13
                    clip: true
                    onTextChanged: files.setFilter(text)
                    Keys.onDownPressed: grid.forceActiveFocus()
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: search.text === ""
                        text: "Rechercher"
                        color: "#9A9A9A"
                        font: search.font
                    }
                }
                Text {
                    id: clearSearch
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    visible: search.text !== ""
                    text: "×"
                    color: "#9A9A9A"
                    font.pixelSize: 15
                    MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: search.text = "" }
                }
            }

            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 1
                color: "#232323"
            }
        }

        // --- Barre latérale (170 px) -------------------------------------------
        Item {
            id: sidebar
            anchors { left: parent.left; top: header.bottom; bottom: parent.bottom }
            width: 170

            Column {
                anchors.fill: parent
                anchors.topMargin: 18
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 4

                SideLabel { text: "FAVORIS" }

                Repeater {
                    model: files.places
                    delegate: Rectangle {
                        id: place
                        required property var modelData
                        readonly property bool current: files.path === modelData.path
                        width: parent.width
                        height: 35
                        radius: 10
                        color: current ? "#262626" : (placeArea.containsMouse ? Qt.rgba(1, 1, 1, 0.04) : "transparent")
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            anchors.right: parent.right
                            anchors.rightMargin: 6
                            elide: Text.ElideRight
                            text: place.modelData.name
                            color: place.current ? win.ink : "#C8C8C8"
                            font.family: win.grotesk
                            font.pixelSize: 14
                            font.weight: place.current ? Font.DemiBold : Font.Normal
                        }
                        MouseArea {
                            id: placeArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: files.go(place.modelData.path)
                        }
                    }
                }

                Item { width: 1; height: 10 }
                SideLabel { text: "STOCKAGE" }
                Text {
                    leftPadding: 10
                    text: files.storageText
                    color: "#C8C8C8"
                    font.family: win.grotesk
                    font.pixelSize: 13
                }
                Item {
                    width: parent.width
                    height: 14
                    Rectangle {
                        x: 10
                        y: 8
                        width: parent.width - 20
                        height: 6
                        radius: 3
                        color: "#2A2A2A"
                        Rectangle {
                            width: parent.width * Math.max(0.02, Math.min(1, files.storageRatio))
                            height: parent.height
                            radius: 3
                            color: files.storageRatio > 0.9 ? win.accent : win.ink
                        }
                    }
                }
            }

            Rectangle {
                anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
                width: 1
                color: "#232323"
            }
        }

        // --- Contenu --------------------------------------------------------------
        Item {
            id: content
            anchors { left: sidebar.right; right: parent.right; top: header.bottom; bottom: parent.bottom }

            // Clic dans le vide : désélectionner ; clic droit : menu du dossier
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: mouse => {
                    win.selection = [];
                    win.renaming = "";
                    grid.forceActiveFocus();
                    if (mouse.button === Qt.RightButton)
                        menu.popupFor(null, mapToItem(frame, mouse.x, mouse.y));
                }
            }

            // Titre du dossier, nombre d'éléments
            Item {
                id: titleRow
                anchors { left: parent.left; right: parent.right; top: parent.top }
                anchors.leftMargin: 26
                anchors.rightMargin: 26
                anchors.topMargin: 22
                height: 40

                Row {
                    id: titleLeft
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.right: countText.left
                    anchors.rightMargin: 12
                    spacing: 10

                    // Retour (n'apparaît que s'il y a un dossier précédent)
                    Rectangle {
                        visible: files.canGoBack
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 6
                        width: 28
                        height: 28
                        radius: 14
                        color: backArea.containsMouse ? "#2A2A2A" : "#1E1E1E"
                        border.width: 1
                        border.color: "#2C2C2C"
                        Glyph { anchors.centerIn: parent; size: 14; color: win.ink; d: "M15 6l-6 6 6 6" }
                        MouseArea { id: backArea; anchors.fill: parent; hoverEnabled: true; onClicked: files.goBack() }
                    }
                    Text {
                        id: folderTitle
                        width: Math.min(implicitWidth, titleLeft.width - (files.canGoBack ? 38 : 0))
                        elide: Text.ElideRight
                        text: files.title
                        color: win.ink
                        font.family: win.doto
                        font.weight: Font.Black
                        font.pixelSize: 32
                        renderType: Text.QtRendering
                    }
                }
                Text {
                    id: countText
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 7
                    text: files.count + " élément" + (files.count > 1 ? "s" : "")
                    color: "#9A9A9A"
                    font.family: win.grotesk
                    font.pixelSize: 13
                }
            }

            // Emplacement (petit, sous le titre)
            Text {
                id: locationText
                anchors { left: parent.left; right: parent.right; top: titleRow.bottom }
                anchors.leftMargin: 26
                anchors.rightMargin: 26
                anchors.topMargin: 2
                elide: Text.ElideMiddle
                text: files.location
                color: "#6E6E6E"
                font.family: win.grotesk
                font.pixelSize: 12
            }

            // Grille de tuiles
            GridView {
                id: grid
                anchors { left: parent.left; right: parent.right; top: locationText.bottom; bottom: statusBar.top }
                anchors.leftMargin: 26
                anchors.rightMargin: 12
                anchors.topMargin: 16
                clip: true
                focus: true
                boundsBehavior: Flickable.StopAtBounds
                readonly property int columns: Math.max(2, Math.floor((width - 14 + 14) / (132 + 14)))
                cellWidth: Math.floor((width - 14) / columns)
                cellHeight: 132 + 14
                model: files.model
                ScrollBar.vertical: ScrollBar {
                    policy: ScrollBar.AsNeeded
                    contentItem: Rectangle { implicitWidth: 4; radius: 2; color: Qt.rgba(1, 1, 1, 0.22) }
                }

                delegate: Item {
                    id: cell
                    required property int index
                    required property string name
                    required property string path
                    required property bool isDir
                    required property string kind
                    required property bool hidden
                    readonly property bool selected: win.isSelected(path)
                    width: grid.cellWidth
                    height: grid.cellHeight

                    Rectangle {
                        id: tile
                        x: 0
                        y: 0
                        width: cell.width - 14
                        height: 132
                        radius: 18
                        color: cell.selected ? "#262626" : (tileArea.containsMouse ? "#202020" : "#1B1B1B")
                        border.width: 1
                        border.color: cell.selected ? Qt.rgba(1, 1, 1, 0.22) : "#262626"
                        opacity: cell.hidden ? 0.6 : 1
                        Behavior on color { ColorAnimation { duration: 100 } }

                        DotIcon {
                            id: icon
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 32
                            kind: cell.kind
                            color: cell.selected ? win.accent : (cell.isDir ? win.ink : "#A8A8A8")
                        }

                        Text {
                            visible: win.renaming !== cell.path
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            y: icon.y + icon.height + 12
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            text: cell.name
                            color: "#E6E6E6"
                            font.family: win.grotesk
                            font.pixelSize: 13
                        }

                        // Renommage dans la tuile
                        Rectangle {
                            visible: win.renaming === cell.path
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            y: icon.y + icon.height + 8
                            height: 26
                            radius: 8
                            color: "#111111"
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.3)
                            TextInput {
                                id: renameInput
                                anchors.fill: parent
                                anchors.leftMargin: 6
                                anchors.rightMargin: 6
                                verticalAlignment: TextInput.AlignVCenter
                                horizontalAlignment: TextInput.AlignHCenter
                                clip: true
                                color: win.ink
                                selectionColor: Qt.rgba(1, 1, 1, 0.3)
                                font.family: win.grotesk
                                font.pixelSize: 13
                                onVisibleChanged: {
                                    if (visible) {
                                        text = cell.name;
                                        forceActiveFocus();
                                        const dot = cell.isDir ? -1 : text.lastIndexOf(".");
                                        select(0, dot > 0 ? dot : text.length);
                                    }
                                }
                                Keys.onReturnPressed: { files.rename(cell.path, text); win.renaming = ""; grid.forceActiveFocus(); }
                                Keys.onEnterPressed: { files.rename(cell.path, text); win.renaming = ""; grid.forceActiveFocus(); }
                                Keys.onEscapePressed: { win.renaming = ""; grid.forceActiveFocus(); }
                                onActiveFocusChanged: if (!activeFocus && win.renaming === cell.path) { files.rename(cell.path, text); win.renaming = ""; }
                            }
                        }

                        MouseArea {
                            id: tileArea
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: mouse => {
                                grid.forceActiveFocus();
                                if (mouse.button === Qt.RightButton) {
                                    if (!cell.selected) win.select(cell.path, false);
                                    menu.popupFor(cell.path, mapToItem(frame, mouse.x, mouse.y));
                                } else {
                                    win.renaming = "";
                                    win.select(cell.path, mouse.modifiers & Qt.ControlModifier);
                                }
                            }
                            onDoubleClicked: mouse => {
                                if (mouse.button === Qt.LeftButton) files.open(cell.path);
                            }
                        }
                    }
                }

                // Dossier vide / aucun résultat
                Text {
                    anchors.centerIn: parent
                    visible: grid.count === 0
                    text: search.text !== "" ? "Aucun résultat pour « " + search.text + " »"
                        : (files.path === "recent:" ? "Aucun fichier récent" : "Ce dossier est vide")
                    color: "#6E6E6E"
                    font.family: win.grotesk
                    font.pixelSize: 14
                }
            }

            // Barre d'état : sélection, ou astuce
            Item {
                id: statusBar
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                anchors.leftMargin: 26
                anchors.rightMargin: 26
                height: 40
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.right: busyText.left
                    elide: Text.ElideRight
                    text: win.toast !== "" ? win.toast
                        : (win.selection.length ? files.describe(win.selection)
                           : "Double-clic pour ouvrir · clic droit pour les actions")
                    color: win.toast !== "" ? win.ink : "#9A9A9A"
                    font.family: win.grotesk
                    font.pixelSize: 12
                    font.letterSpacing: 0.72
                }
                Text {
                    id: busyText
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    visible: files.busy
                    text: "COPIE EN COURS…"
                    color: win.accent
                    font.family: win.grotesk
                    font.pixelSize: 11
                    font.letterSpacing: 1.2
                }
            }
        }

        // --- Menus du clic droit (comme l'Explorateur Windows) ---------------------
        // Chaque entrée : { label, hint, key, danger, enabled, sub: [...] } ou { sep: true }
        function menuEntries(target) {
            const inRecent = files.path === "recent:";
            const one = win.selection.length === 1;
            const e = [];
            if (target === "") {
                const sorts = [["name", "Nom"], ["date", "Date de modification"], ["type", "Type"], ["size", "Taille"]];
                e.push({ label: "Trier par", sub: sorts.map(t => ({ label: t[1], key: "sort:" + t[0], checked: files.sortMode === t[0] })) });
                e.push({ label: "Actualiser", hint: "F5", key: "reload" });
                if (!inRecent) {
                    e.push({ sep: true });
                    e.push({ label: "Coller", hint: "Ctrl+V", key: "paste", enabled: files.canPaste });
                    e.push({ sep: true });
                    const news = [{ label: "Dossier", hint: "Ctrl+Maj+N", key: "newfolder" }, { sep: true },
                                  { label: "Document texte", key: "new:text" },
                                  { label: "Document Markdown", key: "new:markdown" },
                                  { label: "Script shell", key: "new:script" }];
                    const tpl = files.templates();
                    if (tpl.length) {
                        news.push({ sep: true });
                        for (const t of tpl) news.push({ label: t.label, key: "new:" + t.path });
                    }
                    e.push({ label: "Nouveau", sub: news });
                }
                e.push({ sep: true });
                e.push({ label: "Ouvrir un terminal ici", key: "terminal" });
                e.push({ label: files.showHidden ? "Masquer les fichiers cachés" : "Afficher les fichiers cachés", hint: "Ctrl+H", key: "hidden" });
                if (!inRecent) {
                    e.push({ sep: true });
                    e.push({ label: "Propriétés", key: "props:" + files.path });
                }
                return e;
            }
            const dir = files.isDir(target);
            e.push({ label: "Ouvrir", hint: "Entrée", key: "open" });
            if (one && !dir) {
                const apps = files.appsFor(target).map(a => ({ label: a.label, key: "with:" + a.id }));
                e.push({ label: "Ouvrir avec", sub: apps.length ? apps : [{ label: "Aucune application trouvée", enabled: false }] });
            }
            if (one && dir)
                e.push({ label: "Ouvrir dans un terminal", key: "termat:" + target });
            e.push({ sep: true });
            if (!inRecent)
                e.push({ label: "Couper", hint: "Ctrl+X", key: "cut" });
            e.push({ label: "Copier", hint: "Ctrl+C", key: "copy" });
            if (!inRecent)
                e.push({ label: "Dupliquer", hint: "Ctrl+D", key: "duplicate" });
            e.push({ label: "Copier le chemin", hint: "Ctrl+Maj+C", key: "copypath" });
            e.push({ sep: true });
            if (!inRecent)
                e.push({ label: "Renommer", hint: "F2", key: "rename", enabled: one });
            e.push({ label: "Compresser en ZIP", key: "zip", enabled: !files.busy });
            if (one && files.isArchive(target))
                e.push({ label: "Extraire ici", key: "extract:" + target, enabled: !files.busy });
            if (!inRecent) {
                e.push({ sep: true });
                e.push({ label: "Mettre à la corbeille", hint: "Suppr", key: "trash", danger: true });
            }
            if (one) {
                e.push({ sep: true });
                e.push({ label: "Propriétés", hint: "Alt+Entrée", key: "props:" + target });
            }
            return e;
        }

        function runMenu(key) {
            const sel = win.selection;
            if (key === "open") win.openSelection();
            else if (key === "reload") files.reload();
            else if (key === "paste") files.paste();
            else if (key === "newfolder") files.newFolder();
            else if (key === "terminal") files.openTerminal();
            else if (key === "hidden") files.toggleHidden();
            else if (key === "cut") files.copy(sel, true);
            else if (key === "copy") files.copy(sel, false);
            else if (key === "duplicate") files.duplicate(sel);
            else if (key === "copypath") files.copyPath(sel);
            else if (key === "rename") win.startRename();
            else if (key === "zip") files.compress(sel);
            else if (key === "trash") files.trash(sel);
            else if (key.startsWith("sort:")) files.sortBy(key.slice(5));
            else if (key.startsWith("new:")) files.newFile(key.slice(4));
            else if (key.startsWith("with:")) files.openWith(key.slice(5), sel[0]);
            else if (key.startsWith("termat:")) files.openTerminalAt(key.slice(7));
            else if (key.startsWith("extract:")) files.extract(key.slice(8));
            else if (key.startsWith("props:")) propsDialog.show(key.slice(6));
        }

        MenuPopup {
            id: menu
            function popupFor(path, pos) {
                submenu.close();
                entries = frame.menuEntries(path || "");
                place(pos.x, pos.y);
                open();
            }
            onClosed: submenu.close()
        }

        MenuPopup {
            id: submenu
            property Item anchorRow: null
            isSub: true
            function showFor(row, list) {
                if (anchorRow === row && opened)
                    return;
                anchorRow = row;
                entries = list;
                const p = row.mapToItem(frame, 0, 0);
                // À droite du menu ; à gauche s'il n'y a pas la place
                const right = menu.x + menu.width - 4;
                place(right + width > frame.width - 8 ? menu.x - width + 4 : right, p.y - padding, true);
                open();
            }
            onClosed: anchorRow = null
        }

        // --- Propriétés -----------------------------------------------------------
        Popup {
            id: propsDialog
            property var info: ({ name: "", rows: [] })
            function show(path) {
                info = files.properties(path);
                open();
            }
            modal: true
            anchors.centerIn: parent
            width: 380
            padding: 22
            Overlay.modal: Rectangle { color: Qt.rgba(0, 0, 0, 0.35) }
            background: Rectangle {
                radius: 22
                color: Qt.rgba(28 / 255, 28 / 255, 28 / 255, 0.98)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.12)
            }
            contentItem: Column {
                spacing: 14
                Text {
                    text: "PROPRIÉTÉS"
                    color: "#9A9A9A"
                    font.family: win.grotesk
                    font.pixelSize: 11
                    font.letterSpacing: 1.32
                }
                Text {
                    width: parent.width
                    elide: Text.ElideMiddle
                    text: propsDialog.info.name
                    color: win.ink
                    font.family: win.doto
                    font.weight: Font.Black
                    font.pixelSize: 24
                    renderType: Text.QtRendering
                }
                Rectangle { width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.08) }
                Repeater {
                    model: propsDialog.info.rows
                    delegate: Row {
                        id: propRow
                        required property var modelData
                        spacing: 12
                        Text {
                            width: 100
                            text: propRow.modelData[0]
                            color: "#9A9A9A"
                            font.family: win.grotesk
                            font.pixelSize: 13
                        }
                        Text {
                            width: 230
                            wrapMode: Text.WrapAnywhere
                            text: propRow.modelData[1]
                            color: "#E6E6E6"
                            font.family: win.grotesk
                            font.pixelSize: 13
                        }
                    }
                }
                Item { width: 1; height: 4 }
                Rectangle {
                    anchors.right: parent.right
                    width: 96
                    height: 34
                    radius: 17
                    color: closeArea.containsMouse ? "#FFFFFF" : win.ink
                    Text {
                        anchors.centerIn: parent
                        text: "Fermer"
                        color: "#0C0C0C"
                        font.family: win.grotesk
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                    }
                    MouseArea { id: closeArea; anchors.fill: parent; hoverEnabled: true; onClicked: propsDialog.close() }
                }
            }
        }
    }

    // Redimensionnement par les bords (fenêtre sans cadre)
    Repeater {
        model: [
            { e: Qt.LeftEdge, x: 0, y: 8, w: 6, h: -16, c: Qt.SizeHorCursor },
            { e: Qt.RightEdge, x: -6, y: 8, w: 6, h: -16, c: Qt.SizeHorCursor },
            { e: Qt.TopEdge, x: 8, y: 0, w: -16, h: 4, c: Qt.SizeVerCursor },
            { e: Qt.BottomEdge, x: 8, y: -6, w: -16, h: 6, c: Qt.SizeVerCursor },
            { e: Qt.LeftEdge | Qt.TopEdge, x: 0, y: 0, w: 10, h: 10, c: Qt.SizeFDiagCursor },
            { e: Qt.RightEdge | Qt.BottomEdge, x: -10, y: -10, w: 10, h: 10, c: Qt.SizeFDiagCursor },
            { e: Qt.RightEdge | Qt.TopEdge, x: -10, y: 0, w: 10, h: 10, c: Qt.SizeBDiagCursor },
            { e: Qt.LeftEdge | Qt.BottomEdge, x: 0, y: -10, w: 10, h: 10, c: Qt.SizeBDiagCursor }
        ]
        delegate: MouseArea {
            required property var modelData
            enabled: !win.maximized
            x: modelData.x < 0 ? win.width + modelData.x : modelData.x
            y: modelData.y < 0 ? win.height + modelData.y : modelData.y
            width: modelData.w <= 0 ? win.width + modelData.w : modelData.w
            height: modelData.h <= 0 ? win.height + modelData.h : modelData.h
            cursorShape: modelData.c
            onPressed: win.startSystemResize(modelData.e)
        }
    }

    // --- Petits composants ------------------------------------------------------
    component Glyph: Canvas {
        id: g
        property string d
        property real size: 16
        property color color: win.ink
        property real stroke: 2
        width: size
        height: size
        onColorChanged: requestPaint()
        onDChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            ctx.scale(size / 24, size / 24);
            ctx.strokeStyle = color;
            ctx.lineWidth = stroke;
            ctx.lineCap = "round";
            ctx.lineJoin = "round";
            ctx.path = d;
            ctx.stroke();
        }
    }

    component WinButton: Rectangle {
        id: wb
        property bool filled: false
        property string glyph: ""
        property string tip: ""
        signal clicked()
        width: 14
        height: 14
        radius: 7
        color: wbArea.containsMouse ? (filled ? "#FF4A50" : win.ink) : (filled ? win.accent : "transparent")
        border.width: filled || wbArea.containsMouse ? 0 : 1.2
        border.color: "#8A8A8A"
        Accessible.role: Accessible.Button
        Accessible.name: tip
        // Symbole dessiné (et non une lettre) : exactement centré, comme sur les autres fenêtres
        Canvas {
            id: wbGlyph
            anchors.fill: parent
            visible: wbArea.containsMouse
            onVisibleChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                ctx.strokeStyle = "#0E0E0E";
                ctx.lineWidth = 1.4;
                ctx.lineCap = "round";
                const c = width / 2, r = width * 0.2;
                ctx.beginPath();
                if (wb.glyph === "x") {
                    ctx.moveTo(c - r, c - r); ctx.lineTo(c + r, c + r);
                    ctx.moveTo(c + r, c - r); ctx.lineTo(c - r, c + r);
                } else {
                    ctx.moveTo(c - r - 0.6, c); ctx.lineTo(c + r + 0.6, c);
                    if (wb.glyph === "+") {
                        ctx.moveTo(c, c - r - 0.6); ctx.lineTo(c, c + r + 0.6);
                    }
                }
                ctx.stroke();
            }
        }
        MouseArea { id: wbArea; anchors.fill: parent; anchors.margins: -3; hoverEnabled: true; onClicked: wb.clicked() }
    }

    component SideLabel: Text {
        leftPadding: 10
        bottomPadding: 8
        color: "#9A9A9A"
        font.family: win.grotesk
        font.pixelSize: 11
        font.letterSpacing: 1.32
    }

    // Menu (et sous-menu) au style Noth OS
    component MenuPopup: Popup {
        id: mp
        property var entries: []
        property bool isSub: false
        function menuHeight() {
            let h = 2 * padding;
            for (const e of entries) h += e.sep ? 9 + 2 : 32 + 2;
            return h;
        }
        function place(px, py, exact) {
            x = Math.max(8, Math.min(px, frame.width - width - 8));
            y = Math.max(8, Math.min(py, frame.height - menuHeight() - 8));
        }
        padding: 6
        width: 262
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        background: Rectangle {
            radius: 14
            color: Qt.rgba(28 / 255, 28 / 255, 28 / 255, 0.98)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.12)
        }
        contentItem: Column {
            spacing: 2
            Repeater {
                model: mp.entries
                delegate: Rectangle {
                    id: row
                    required property var modelData
                    readonly property bool isSep: modelData.sep === true
                    readonly property bool hasSub: modelData.sub !== undefined
                    readonly property bool usable: !isSep && modelData.enabled !== false
                    width: 250
                    height: isSep ? 9 : 32
                    radius: 8
                    opacity: isSep || usable ? 1 : 0.4
                    color: !isSep && usable && (rowArea.containsMouse || (hasSub && submenu.anchorRow === row)) ? "#2A2A2A" : "transparent"

                    Rectangle {
                        visible: row.isSep
                        anchors.centerIn: parent
                        width: parent.width - 16
                        height: 1
                        color: Qt.rgba(1, 1, 1, 0.08)
                    }
                    // Coche (tri choisi)
                    Rectangle {
                        visible: row.modelData.checked === true
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        width: 6
                        height: 6
                        radius: 3
                        color: win.accent
                    }
                    Text {
                        visible: !row.isSep
                        anchors.left: parent.left
                        anchors.leftMargin: row.modelData.checked !== undefined ? 24 : 10
                        anchors.right: hintText.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        elide: Text.ElideRight
                        text: row.modelData.label || ""
                        color: row.modelData.danger ? win.accent : win.ink
                        font.family: win.grotesk
                        font.pixelSize: 13
                    }
                    Text {
                        id: hintText
                        visible: !row.isSep
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.hasSub ? "›" : (row.modelData.hint || "")
                        color: row.hasSub ? "#C8C8C8" : "#6E6E6E"
                        font.family: win.grotesk
                        font.pixelSize: row.hasSub ? 16 : 11
                    }
                    MouseArea {
                        id: rowArea
                        anchors.fill: parent
                        enabled: row.usable
                        hoverEnabled: true
                        onContainsMouseChanged: {
                            if (!containsMouse || mp.isSub)
                                return;
                            if (row.hasSub)
                                submenu.showFor(row, row.modelData.sub);
                            else
                                submenu.close();
                        }
                        onClicked: {
                            if (row.hasSub) {
                                submenu.showFor(row, row.modelData.sub);
                                return;
                            }
                            const key = row.modelData.key;
                            submenu.close();
                            menu.close();
                            if (key)
                                frame.runMenu(key);
                        }
                    }
                }
            }
        }
    }
}
