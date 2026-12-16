pragma ComponentBehavior: Bound

/*
    Noth OS — Réglages (maquette « Réglages »)
    Barre latérale : boutons ronds, recherche, compte, sections (point rouge sur la section ouverte).
    Panneau : titre en police à points, cartes arrondies en verre fumé, interrupteurs blancs.
    Logique : noth-settings.py (objet « settings »).
*/
import QtQuick
import QtQuick.Window
import QtQuick.Controls.Basic

Window {
    id: win
    width: 1080
    height: 700
    minimumWidth: 820
    minimumHeight: 520
    visible: true
    title: "Réglages — " + currentLabel
    color: "transparent"
    flags: Qt.Window | Qt.FramelessWindowHint

    readonly property color accent: settings.style.accent || "#E3242B"
    readonly property color ink: "#F2F2F2"
    readonly property color dim: "#9A9A9A"
    readonly property string grotesk: "Space Grotesk"
    readonly property string doto: "Doto"
    readonly property bool maximized: visibility === Window.Maximized || visibility === Window.FullScreen

    property string current: settings.startSection
    readonly property var st: settings.state[current] || ({})
    readonly property string currentLabel: {
        if (current === "account") return "Compte";
        for (const s of settings.sections) if (s.id === current) return s.label;
        return "";
    }
    property string toast: ""

    function show(id) {
        current = id;
        settings.load(id);
        panel.contentY = 0;
    }
    Component.onCompleted: settings.load(current)

    Connections {
        target: settings
        function onMessage(text) {
            win.toast = text;
            toastTimer.restart();
        }
    }
    Timer { id: toastTimer; interval: 2800; onTriggered: win.toast = "" }

    // Actualisation des sections qui bougent toutes seules
    Timer {
        interval: 4000
        repeat: true
        running: ["wifi", "bluetooth", "devices", "sound", "battery"].indexOf(win.current) >= 0
        onTriggered: if (settings.busy === "") settings.load(win.current)
    }

    Shortcut { sequences: [StandardKey.Find]; onActivated: search.forceActiveFocus() }
    Shortcut { sequences: [StandardKey.Close]; onActivated: win.close() }

    Rectangle {
        id: frame
        anchors.fill: parent
        radius: win.maximized ? 0 : 18   // même rayon que toutes les fenêtres
        color: Qt.rgba(20 / 255, 20 / 255, 20 / 255, 0.94)
        border.width: win.maximized ? 0 : 1
        border.color: Qt.rgba(1, 1, 1, 0.12)
        clip: true

        // --- Barre latérale (260 px) ---------------------------------------------
        Item {
            id: sidebar
            anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
            width: 260

            MouseArea {
                anchors.left: parent.left
                anchors.right: parent.right
                height: 46
                onPressed: win.startSystemMove()
                onDoubleClicked: win.maximized ? win.showNormal() : win.showMaximized()
            }

            Column {
                id: sideTop
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.topMargin: 16
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                spacing: 14

                Row {
                    leftPadding: 2
                    spacing: 8
                    WinButton { filled: true; glyph: "x"; onClicked: win.close() }
                    WinButton { glyph: "-"; onClicked: win.showMinimized() }
                    WinButton { glyph: "+"; onClicked: win.maximized ? win.showNormal() : win.showMaximized() }
                }

                // Recherche d'un réglage
                Rectangle {
                    width: parent.width
                    height: 34
                    radius: 17
                    color: Qt.rgba(1, 1, 1, 0.07)
                    border.width: search.activeFocus ? 1 : 0
                    border.color: Qt.rgba(1, 1, 1, 0.18)
                    Glyph { id: lens; x: 12; anchors.verticalCenter: parent.verticalCenter; size: 14; color: win.dim; d: "M18 11 A7 7 0 1 1 4 11 A7 7 0 1 1 18 11 M20 20 L16.5 16.5" }
                    TextInput {
                        id: search
                        anchors.left: lens.right
                        anchors.leftMargin: 8
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        color: win.ink
                        font.family: win.grotesk
                        font.pixelSize: 13
                        clip: true
                        selectionColor: Qt.rgba(1, 1, 1, 0.25)
                        Keys.onReturnPressed: { if (navList.firstMatch !== "") win.show(navList.firstMatch); }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: search.text === ""
                            text: "Rechercher un réglage"
                            color: win.dim
                            font: search.font
                        }
                    }
                }

                // Compte
                Rectangle {
                    width: parent.width
                    height: 60
                    radius: 16
                    color: win.current === "account" ? Qt.rgba(1, 1, 1, 0.1) : (accountArea.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.05))
                    border.width: win.current === "account" ? 1 : 0
                    border.color: Qt.rgba(1, 1, 1, 0.14)
                    Rectangle {
                        id: avatar
                        x: 10
                        anchors.verticalCenter: parent.verticalCenter
                        width: 40
                        height: 40
                        radius: 20
                        color: win.ink
                        Text {
                            anchors.centerIn: parent
                            visible: !settings.account.icon
                            text: (settings.account.name || "?").charAt(0).toUpperCase()
                            color: "#0C0C0C"
                            font.family: win.doto
                            font.weight: Font.Black
                            font.pixelSize: 18
                        }
                        RoundPhoto { anchors.fill: parent; source: settings.account.icon }
                    }
                    Column {
                        anchors.left: avatar.right
                        anchors.leftMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        Text { text: settings.account.name; color: win.ink; font.family: win.grotesk; font.pixelSize: 14; font.weight: Font.DemiBold }
                        Text { text: "Compte local"; color: win.dim; font.family: win.grotesk; font.pixelSize: 12 }
                    }
                    MouseArea { id: accountArea; anchors.fill: parent; hoverEnabled: true; onClicked: win.show("account") }
                }

            }

            // Liste des sections : défile à la molette, avec une barre de défilement
            Flickable {
                id: navFlick
                objectName: "navFlick"
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: sideTop.bottom
                anchors.bottom: parent.bottom
                anchors.topMargin: 14
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                anchors.bottomMargin: 10
                contentHeight: navList.height
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                WheelScroll { flick: navFlick }
                ScrollBar.vertical: ScrollBar {
                    policy: navFlick.contentHeight > navFlick.height ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
                    contentItem: Rectangle { implicitWidth: 3; radius: 1.5; color: Qt.rgba(1, 1, 1, 0.22) }
                }

                Column {
                    id: navList
                    width: navFlick.width
                    spacing: 2
                    readonly property string q: search.text.toLowerCase().trim()
                    readonly property string firstMatch: {
                        for (const s of settings.sections)
                            if (q === "" || (s.label + " " + s.keywords).toLowerCase().indexOf(q) >= 0) return s.id;
                        return "";
                    }
                    Repeater {
                        model: settings.sections
                        delegate: Rectangle {
                            id: navItem
                            required property var modelData
                            readonly property bool on: win.current === modelData.id
                            readonly property bool match: navList.q === "" || (modelData.label + " " + modelData.keywords).toLowerCase().indexOf(navList.q) >= 0
                            visible: match
                            width: parent.width
                            height: match ? 36 : 0
                            radius: 10
                            color: on ? Qt.rgba(1, 1, 1, 0.08) : (navArea.containsMouse ? Qt.rgba(1, 1, 1, 0.04) : "transparent")
                            Rectangle {
                                x: 10
                                anchors.verticalCenter: parent.verticalCenter
                                width: 7
                                height: 7
                                radius: 3.5
                                color: navItem.on ? win.accent : "#5A5A5A"
                            }
                            Text {
                                x: 29
                                anchors.verticalCenter: parent.verticalCenter
                                text: navItem.modelData.label
                                color: navItem.on ? win.ink : "#C8C8C8"
                                font.family: win.grotesk
                                font.pixelSize: 14
                                font.weight: navItem.on ? Font.DemiBold : Font.Normal
                            }
                            MouseArea { id: navArea; anchors.fill: parent; hoverEnabled: true; onClicked: win.show(navItem.modelData.id) }
                        }
                    }
                }
            }

            Rectangle { anchors { right: parent.right; top: parent.top; bottom: parent.bottom } width: 1; color: Qt.rgba(1, 1, 1, 0.08) }
        }

        // --- Panneau principal ----------------------------------------------------
        Flickable {
            id: panel
            anchors { left: sidebar.right; right: parent.right; top: parent.top; bottom: parent.bottom }
            contentHeight: page.height + 60
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            WheelScroll { flick: panel }
            ScrollBar.vertical: ScrollBar { contentItem: Rectangle { implicitWidth: 4; radius: 2; color: Qt.rgba(1, 1, 1, 0.2) } }

            MouseArea { // déplacer la fenêtre par le haut du panneau
                width: panel.width
                height: 26
                onPressed: win.startSystemMove()
            }

            Column {
                id: page
                x: 36
                y: 30
                width: panel.width - 72
                spacing: 18

                Item {
                    width: parent.width
                    height: 46
                    Text {
                        anchors.left: parent.left
                        anchors.bottom: parent.bottom
                        text: win.currentLabel
                        color: win.ink
                        font.family: win.doto
                        font.weight: Font.Black
                        font.pixelSize: 40
                        renderType: Text.QtRendering
                    }
                    Text {
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 6
                        visible: settings.busy !== ""
                        text: "EN COURS…"
                        color: win.accent
                        font.family: win.grotesk
                        font.pixelSize: 11
                        font.letterSpacing: 1.3
                    }
                }

                Loader {
                    width: parent.width
                    sourceComponent: ({
                        wifi: wifiPage, bluetooth: btPage, devices: devicesPage, display: displayPage,
                        sound: soundPage, wallpaper: wallpaperPage, appearance: appearancePage, dock: dockPage,
                        notifications: notifPage, battery: batteryPage, privacy: privacyPage, system: systemPage,
                        account: accountPage
                    })[win.current]
                }
            }
        }

        // Message (en bas)
        Rectangle {
            anchors.horizontalCenter: panel.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 18
            visible: win.toast !== ""
            width: toastText.implicitWidth + 36
            height: 36
            radius: 18
            color: Qt.rgba(36 / 255, 36 / 255, 36 / 255, 0.97)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.14)
            Text { id: toastText; anchors.centerIn: parent; text: win.toast; color: win.ink; font.family: win.grotesk; font.pixelSize: 13 }
        }
    }

    // Redimensionnement par les bords (fenêtre sans cadre)
    Repeater {
        model: [
            { e: Qt.LeftEdge, x: 0, y: 8, w: 6, h: -16, c: Qt.SizeHorCursor },
            { e: Qt.RightEdge, x: -6, y: 8, w: 6, h: -16, c: Qt.SizeHorCursor },
            { e: Qt.TopEdge, x: 8, y: 0, w: -16, h: 4, c: Qt.SizeVerCursor },
            { e: Qt.BottomEdge, x: 8, y: -6, w: -16, h: 6, c: Qt.SizeVerCursor },
            { e: Qt.RightEdge | Qt.BottomEdge, x: -10, y: -10, w: 10, h: 10, c: Qt.SizeFDiagCursor },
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

    // ================================ Sections =====================================

    Component {
        id: wifiPage
        Column {
            spacing: 18
            readonly property var s: win.st
            Unavailable { show: s.available === false; text: "Le Wi-Fi n'est pas disponible (NetworkManager introuvable)." }
            Card {
                visible: s.available !== false
                Row2 {
                    label: "Wi-Fi"
                    hint: s.enabled ? (s.current ? "Connecté à « " + s.current + " »" : "Activé, non connecté") : "Désactivé"
                    last: !s.wired
                    Toggle { checked: s.enabled === true; onToggled: v => settings.wifiPower(v) }
                }
                Row2 {
                    visible: !!s.wired
                    label: "Réseau filaire"
                    hint: "Connecté (" + (s.wired || "") + ")"
                    last: true
                    Dot { on: true }
                }
            }
            Card {
                visible: s.enabled === true
                header: "RÉSEAUX À PROXIMITÉ"
                headerAction: "Rechercher"
                onHeaderClicked: settings.wifiScan()
                Repeater {
                    model: s.networks || []
                    delegate: NetworkRow { }
                }
                Hint { visible: (s.networks || []).length === 0; text: "Aucun réseau trouvé. Clique sur « Rechercher »." }
            }
        }
    }

    component NetworkRow: Column {
        id: net
        required property var modelData
        required property int index
        width: parent ? parent.width : 0
        property bool askPassword: false
        Row2 {
            label: net.modelData.ssid
            hint: (net.modelData.active ? "Connecté · " : "") + (net.modelData.secure ? "Sécurisé" : "Ouvert") + " · signal " + net.modelData.signal + " %"
            last: !net.askPassword && net.index === (win.st.networks || []).length - 1
            SignalBars { level: net.modelData.signal }
            Pill {
                text: net.modelData.active ? "Déconnecter" : "Se connecter"
                onClicked: {
                    if (net.modelData.active) settings.wifiDisconnect();
                    else if (net.modelData.secure) net.askPassword = !net.askPassword;
                    else settings.wifiConnect(net.modelData.ssid, "");
                }
            }
        }
        Row {
            visible: net.askPassword
            spacing: 10
            bottomPadding: 12
            Field { id: wifiPw; width: 260; placeholder: "Mot de passe du réseau"; secret: true; onAccepted: go.clicked() }
            Pill { id: go; text: "Rejoindre"; primary: true; onClicked: { settings.wifiConnect(net.modelData.ssid, wifiPw.text); net.askPassword = false; } }
            Pill { text: "Se connecter sans mot de passe"; onClicked: { settings.wifiConnect(net.modelData.ssid, ""); net.askPassword = false; } }
        }
    }

    Component {
        id: btPage
        Column {
            spacing: 18
            readonly property var s: win.st
            Unavailable { show: s.available === false; text: "Aucun adaptateur Bluetooth détecté sur cet ordinateur." }
            Card {
                visible: s.available !== false
                Row2 {
                    label: "Bluetooth"
                    hint: s.enabled ? "Activé · visible pour tes appareils associés" : "Désactivé"
                    last: true
                    Toggle { checked: s.enabled === true; onToggled: v => settings.btPower(v) }
                }
            }
            Card {
                visible: s.enabled === true
                header: "MES APPAREILS"
                Repeater {
                    model: s.paired || []
                    delegate: Row2 {
                        id: btRow
                        required property var modelData
                        required property int index
                        label: modelData.name
                        hint: modelData.connected ? "Connecté" : "Non connecté"
                        last: index === (win.st.paired || []).length - 1
                        Dot { on: btRow.modelData.connected }
                        Pill { text: btRow.modelData.connected ? "Déconnecter" : "Connecter"; onClicked: settings.btConnect(btRow.modelData.mac, !btRow.modelData.connected) }
                        Pill { text: "Oublier"; onClicked: settings.btRemove(btRow.modelData.mac) }
                    }
                }
                Hint { visible: (s.paired || []).length === 0; text: "Aucun appareil associé." }
            }
            Card {
                visible: s.enabled === true
                header: "AUTRES APPAREILS"
                headerAction: "Rechercher"
                onHeaderClicked: settings.btScan()
                Repeater {
                    model: s.found || []
                    delegate: Row2 {
                        id: foundRow
                        required property var modelData
                        required property int index
                        label: modelData.name
                        hint: modelData.mac
                        last: index === (win.st.found || []).length - 1
                        Pill { text: "Associer"; primary: true; onClicked: settings.btPair(foundRow.modelData.mac) }
                    }
                }
                Hint { visible: (s.found || []).length === 0; text: "Mets ton appareil en mode appairage, puis clique sur « Rechercher » (10 s)." }
            }
        }
    }

    Component {
        id: devicesPage
        Column {
            spacing: 18
            readonly property var s: win.st
            Unavailable { show: s.available === false; text: "KDE Connect n'est pas installé." }
            Card {
                visible: s.available !== false
                header: "TÉLÉPHONES ET TABLETTES (KDE CONNECT)"
                Repeater {
                    model: s.devices || []
                    delegate: Row2 {
                        id: devRow
                        required property var modelData
                        required property int index
                        label: modelData.name
                        hint: (modelData.paired ? (modelData.reachable ? "Connecté" : "Hors de portée") : "Non associé")
                              + (modelData.battery >= 0 ? " · batterie " + modelData.battery + " %" : "")
                        last: index === (win.st.devices || []).length - 1
                        Dot { on: devRow.modelData.reachable && devRow.modelData.paired }
                        Pill { visible: devRow.modelData.paired && devRow.modelData.reachable; text: "Faire sonner"; onClicked: settings.deviceAction(devRow.modelData.id, "ring") }
                        Pill { visible: !devRow.modelData.paired && devRow.modelData.reachable; text: "Associer"; primary: true; onClicked: settings.deviceAction(devRow.modelData.id, "pair") }
                        Pill { visible: devRow.modelData.paired; text: "Dissocier"; onClicked: settings.deviceAction(devRow.modelData.id, "unpair") }
                    }
                }
                Hint { visible: (s.devices || []).length === 0; text: "Installe KDE Connect sur ton téléphone et connecte-le au même réseau Wi-Fi." }
            }
            Card {
                visible: s.available !== false
                Row2 { label: "Plus d'options"; hint: "Partage de fichiers, notifications, presse-papiers…"; last: true; Pill { text: "Ouvrir KDE Connect"; onClicked: settings.openTool("kdeconnect") } }
            }
        }
    }

    Component {
        id: displayPage
        Column {
            spacing: 18
            readonly property var s: win.st
            Repeater {
                model: s.outputs || []
                delegate: Card {
                    id: outCard
                    required property var modelData
                    header: "ÉCRAN " + modelData.name.toUpperCase()
                    Row2 {
                        label: "Résolution"
                        hint: "Taille de l'image affichée"
                        Flow {
                            width: Math.min(420, outCard.width * 0.55)
                            spacing: 8
                            layoutDirection: Qt.RightToLeft
                            Repeater {
                                model: outCard.modelData.modes
                                delegate: Chip {
                                    required property var modelData
                                    text: modelData.label
                                    selected: modelData.current
                                    onClicked: settings.setMode(outCard.modelData.name, modelData.id)
                                }
                            }
                        }
                    }
                    Row2 {
                        label: "Échelle"
                        hint: "Taille du texte et des éléments"
                        last: true
                        Repeater {
                            model: [100, 125, 150, 175, 200]
                            delegate: Chip {
                                required property int modelData
                                text: modelData + " %"
                                selected: outCard.modelData.scale === modelData
                                onClicked: settings.setScale(outCard.modelData.name, modelData)
                            }
                        }
                    }
                }
            }
            Card {
                Row2 {
                    visible: (s.brightness ?? -1) >= 0
                    label: "Luminosité"
                    hint: "Rétroéclairage de l'écran"
                    NSlider { value: s.brightness || 50; from: 1; to: 100; onMoved: v => settings.setBrightness(v) }
                }
                Row2 {
                    label: "Veilleuse"
                    hint: "Couleurs plus chaudes pour reposer les yeux"
                    last: true
                    Toggle { checked: s.night === true; onToggled: v => settings.setNight(v) }
                }
            }
        }
    }

    Component {
        id: soundPage
        Column {
            spacing: 18
            readonly property var s: win.st
            Unavailable { show: s.available === false; text: "Le service audio n'est pas disponible." }
            Card {
                visible: s.available !== false
                header: "SORTIE"
                Row2 {
                    label: "Volume"
                    hint: s.outMuted ? "Coupé" : "Haut-parleurs ou casque"
                    BigValue { text: (s.out ?? 0) + "%" }
                    NSlider { value: s.out ?? 50; from: 0; to: 100; onMoved: v => settings.setVolume("sink", v) }
                    Toggle { checked: !s.outMuted; onToggled: settings.toggleMute("sink") }
                }
                Repeater {
                    model: s.sinks || []
                    delegate: Row2 {
                        id: sinkRow
                        required property var modelData
                        required property int index
                        label: modelData.label
                        hint: modelData.current ? "Sortie utilisée" : ""
                        last: index === (win.st.sinks || []).length - 1
                        Chip { text: sinkRow.modelData.current ? "Utilisée" : "Utiliser"; selected: sinkRow.modelData.current; onClicked: settings.setDefault("sink", sinkRow.modelData.name) }
                    }
                }
            }
            Card {
                visible: s.available !== false
                header: "ENTRÉE"
                Row2 {
                    label: "Micro"
                    hint: s.inMuted ? "Coupé" : "Niveau d'entrée"
                    last: (s.sources || []).length === 0
                    BigValue { text: (s.in ?? 0) + "%" }
                    NSlider { value: s.in ?? 50; from: 0; to: 100; onMoved: v => settings.setVolume("source", v) }
                    Toggle { checked: !s.inMuted; onToggled: settings.toggleMute("source") }
                }
                Repeater {
                    model: s.sources || []
                    delegate: Row2 {
                        id: srcRow
                        required property var modelData
                        required property int index
                        label: modelData.label
                        hint: modelData.current ? "Entrée utilisée" : ""
                        last: index === (win.st.sources || []).length - 1
                        Chip { text: srcRow.modelData.current ? "Utilisée" : "Utiliser"; selected: srcRow.modelData.current; onClicked: settings.setDefault("source", srcRow.modelData.name) }
                    }
                }
            }
        }
    }

    Component {
        id: wallpaperPage
        Column {
            spacing: 18
            readonly property var s: win.st
            Card {
                header: "CHOISIR UN FOND"
                Flow {
                    width: parent.width
                    spacing: 14
                    bottomPadding: 6
                    Repeater {
                        model: s.items || []
                        delegate: Column {
                            id: wp
                            required property var modelData
                            spacing: 8
                            width: 188
                            Rectangle {
                                width: 188
                                height: 112
                                radius: 14
                                color: "#101010"
                                border.width: wp.modelData.current ? 2 : 1
                                border.color: wp.modelData.current ? win.ink : Qt.rgba(1, 1, 1, 0.1)
                                clip: true
                                Image {
                                    anchors.fill: parent
                                    anchors.margins: 2
                                    source: "file://" + wp.modelData.path
                                    sourceSize: Qt.size(376, 224)
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                }
                                Rectangle { visible: wp.modelData.current; x: parent.width - 20; y: 12; width: 8; height: 8; radius: 4; color: win.accent }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: settings.setWallpaper(wp.modelData.path) }
                            }
                            Text { width: 188; elide: Text.ElideRight; text: wp.modelData.label; color: win.ink; font.family: win.grotesk; font.pixelSize: 13; font.weight: Font.DemiBold }
                        }
                    }
                }
                Hint { text: "Ajoute tes propres images dans le dossier Images : elles apparaîtront ici." }
            }
            Card {
                Row2 {
                    label: "Aussi pour l'écran de verrouillage"
                    hint: "Sinon l'écran de verrouillage garde le fond Noth OS"
                    last: true
                    Toggle { checked: s.lock === true; onToggled: v => settings.setLockWallpaper(v) }
                }
            }
        }
    }

    Component {
        id: appearancePage
        Column {
            spacing: 18
            readonly property var s: win.st
            Card {
                header: "THÈME"
                Row {
                    width: parent.width
                    spacing: 14
                    bottomPadding: 4
                    Repeater {
                        model: [{ id: "dark", label: "Sombre" }, { id: "light", label: "Clair" }, { id: "auto", label: "Automatique" }]
                        delegate: ThemeCard {
                            required property var modelData
                            width: (parent.width - 28) / 3
                            kind: modelData.id
                            label: modelData.label
                            selected: settings.style.theme === modelData.id
                            onClicked: settings.setTheme(modelData.id)
                        }
                    }
                }
                Hint { text: "« Clair » s'applique aux applications ; le bureau, le dock et les widgets restent en verre fumé. « Automatique » : clair de 7 h à 19 h." }
            }
            Card {
                Row2 {
                    label: "Couleur d’accent"
                    hint: "Utilisée avec parcimonie : notifications, boutons actifs"
                    Repeater {
                        model: settings.accents
                        delegate: Rectangle {
                            id: sw
                            required property var modelData
                            readonly property bool on: settings.style.accent.toUpperCase() === modelData.color.toUpperCase()
                            width: 28
                            height: 28
                            radius: 14
                            color: modelData.color
                            border.width: on ? 2 : 0
                            border.color: win.ink
                            Rectangle { visible: sw.on; anchors.centerIn: parent; width: 22; height: 22; radius: 11; color: "transparent"; border.width: 2; border.color: "#141414" }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (!sw.on) settings.setAccent(sw.modelData.color) }
                            ToolTip.visible: swHover.hovered
                            ToolTip.text: modelData.name
                            HoverHandler { id: swHover }
                        }
                    }
                }
                Row2 {
                    label: "Transparence des widgets"
                    hint: "Verre fumé derrière les widgets, le dock et les notifications"
                    BigValue { id: glassValue; text: Math.round(glassSlider.value) + "%" }
                    NSlider { id: glassSlider; value: settings.style.glass; from: 10; to: 90; onMoved: v => settings.setGlass(v) }
                }
                Row2 {
                    label: "Police à points pour l’heure"
                    hint: "Horloge de la barre du haut en matrice de points"
                    Toggle { checked: settings.style.dotClock; onToggled: v => settings.setDotClock(v) }
                }
                Row2 {
                    label: "Grossissement du dock"
                    hint: "Les icônes grossissent sous le curseur"
                    Toggle { checked: (settings.style.dock || {}).magnification !== false; onToggled: v => settings.setMagnification(v) }
                }
                Row2 {
                    label: "Animations des fenêtres"
                    hint: "Effet de réduction vers le dock"
                    last: true
                    Toggle { checked: s.animations !== false; onToggled: v => settings.setAnimations(v) }
                }
            }
            Hint { text: "La couleur d'accent, la transparence et la police de l'horloge redémarrent le bureau quelques secondes pour s'appliquer partout." }
        }
    }

    Component {
        id: dockPage
        Column {
            spacing: 18
            readonly property var s: win.st
            Card {
                header: "DOCK"
                Row2 {
                    label: "Grossissement"
                    hint: "Les icônes grossissent sous le curseur, comme sur Mac"
                    Toggle { checked: s.magnification !== false; onToggled: v => settings.setMagnification(v) }
                }
                Row2 {
                    label: "Masquer automatiquement"
                    hint: "Le dock s'efface quand une fenêtre le recouvre"
                    last: true
                    Toggle { checked: s.autohide === true; onToggled: v => settings.setAutohide(v) }
                }
            }
            Card {
                header: "BUREAU"
                Row2 {
                    label: "Widgets du bureau"
                    hint: "Horloge, météo, musique, téléphone, réglages rapides…"
                    Toggle { checked: s.widgets !== false; onToggled: v => settings.setDesktopWidgets(v) }
                }
                Row2 {
                    label: "Ville de la météo"
                    hint: "Actuellement : " + (s.city || "Paris")
                    last: true
                    Field { id: cityField; width: 200; placeholder: "Nom de la ville"; onAccepted: settings.setCity(text) }
                    Pill { text: "Valider"; primary: true; onClicked: settings.setCity(cityField.text) }
                }
            }
        }
    }

    Component {
        id: notifPage
        Column {
            spacing: 18
            readonly property var s: win.st
            Card {
                Row2 {
                    label: "Ne pas déranger"
                    hint: "Plus aucune bulle de notification jusqu'à ce que tu le désactives"
                    Toggle { checked: s.dnd === true; onToggled: v => settings.setDnd(v) }
                }
                Row2 {
                    label: "Position des notifications"
                    hint: "Où apparaissent les bulles"
                    Repeater {
                        model: [{ v: 3, t: "Haut droite" }, { v: 1, t: "Haut gauche" }, { v: 6, t: "Bas droite" }, { v: 4, t: "Bas gauche" }]
                        delegate: Chip { required property var modelData; text: modelData.t; selected: win.st.position === modelData.v; onClicked: settings.setPopupPosition(modelData.v) }
                    }
                }
                Row2 {
                    label: "Durée d'affichage"
                    hint: "Temps avant qu'une bulle disparaisse"
                    last: true
                    Repeater {
                        model: [3, 5, 8, 12]
                        delegate: Chip { required property int modelData; text: modelData + " s"; selected: win.st.timeout === modelData; onClicked: settings.setPopupTimeout(modelData) }
                    }
                }
            }
        }
    }

    Component {
        id: batteryPage
        Column {
            spacing: 18
            readonly property var s: win.st
            Card {
                Row2 {
                    label: s.present ? "Batterie" : "Alimentation"
                    hint: s.present ? (s.state + (s.time ? " · " + s.time : "")) : "Cet ordinateur fonctionne sur secteur (pas de batterie)"
                    last: true
                    BigValue { visible: s.present === true; text: (s.percent ?? 0) + "%"; color: (s.percent ?? 100) <= 20 ? win.accent : win.ink }
                }
            }
            Card {
                visible: (s.profiles || []).length > 0
                header: "MODE D'ÉNERGIE"
                Row2 {
                    label: "Profil"
                    hint: "Économie : plus d'autonomie · Performance : plus de puissance"
                    last: true
                    Repeater {
                        model: s.profiles || []
                        delegate: Chip { required property var modelData; text: modelData.label; selected: win.st.profile === modelData.id; onClicked: settings.setProfile(modelData.id) }
                    }
                }
            }
        }
    }

    Component {
        id: privacyPage
        Column {
            spacing: 18
            readonly property var s: win.st
            Card {
                header: "VERROUILLAGE"
                Row2 {
                    label: "Verrouiller automatiquement"
                    hint: "Après une période d'inactivité"
                    Toggle { checked: s.autolock === true; onToggled: v => settings.setAutolock(v) }
                }
                Row2 {
                    visible: s.autolock === true
                    label: "Délai"
                    hint: "Minutes sans activité"
                    Repeater {
                        model: [1, 5, 10, 15, 30]
                        delegate: Chip { required property int modelData; text: modelData + " min"; selected: win.st.timeout === modelData; onClicked: settings.setLockTimeout(modelData) }
                    }
                }
                Row2 {
                    label: "Verrouiller au réveil"
                    hint: "Demander le mot de passe après la mise en veille"
                    Toggle { checked: s.lockOnResume === true; onToggled: v => settings.setLockOnResume(v) }
                }
                Row2 {
                    label: "Éteindre depuis l'écran verrouillé"
                    hint: "Redémarrer et Éteindre demandent toujours ton mot de passe"
                    last: true
                    Dot { on: true }
                }
            }
            Card {
                header: "HISTORIQUE"
                Row2 {
                    label: "Fichiers récents"
                    hint: "Liste « Récents » de l'appli Fichiers et des applis"
                    last: true
                    Pill { text: "Effacer l'historique"; danger: true; onClicked: settings.clearRecent() }
                }
            }
        }
    }

    Component {
        id: systemPage
        Column {
            spacing: 18
            readonly property var s: win.st
            Card {
                header: "À PROPOS"
                Repeater {
                    model: s.rows || []
                    delegate: Row2 {
                        required property var modelData
                        required property int index
                        label: modelData[0]
                        last: index === (win.st.rows || []).length - 1
                        Text {
                            text: modelData[1]
                            width: Math.min(implicitWidth, 420)
                            elide: Text.ElideRight
                            color: "#C8C8C8"
                            font.family: win.grotesk
                            font.pixelSize: 14
                        }
                    }
                }
            }
            Card {
                Row2 {
                    label: "Nom de l'ordinateur"
                    hint: "Actuellement : " + (s.hostname || "")
                    Field { id: hostField; width: 180; placeholder: "Nouveau nom"; onAccepted: settings.setHostname(text) }
                    Pill { text: "Renommer"; primary: true; onClicked: settings.setHostname(hostField.text) }
                }
                Row2 { label: "Mettre à jour Noth OS"; hint: "Télécharge la dernière version depuis GitHub et l'installe"; Pill { text: "Mettre à jour"; onClicked: settings.openTool("update-noth") } }
                Row2 { label: "Mises à jour du système"; hint: "Fedora et applications"; Pill { text: "Ouvrir"; onClicked: settings.openTool("updates") } }
                Row2 { label: "Date et heure"; hint: "Fuseau horaire, format"; Pill { text: "Ouvrir"; onClicked: settings.openTool("datetime") } }
                Row2 { label: "Clavier"; hint: "Disposition, raccourcis"; Pill { text: "Ouvrir"; onClicked: settings.openTool("keyboard") } }
                Row2 { label: "Imprimantes"; hint: "Ajouter ou gérer une imprimante"; Pill { text: "Ouvrir"; onClicked: settings.openTool("printers") } }
                Row2 { label: "Paramètres avancés"; hint: "Tous les réglages de KDE Plasma"; last: true; Pill { text: "Ouvrir"; onClicked: settings.openTool("advanced") } }
            }
        }
    }

    Component {
        id: accountPage
        Column {
            spacing: 18
            readonly property var s: win.st
            Card {
                Item {
                    width: parent.width
                    height: 124
                    Rectangle {
                        id: bigAvatar
                        anchors.verticalCenter: parent.verticalCenter
                        width: 88
                        height: 88
                        radius: 44
                        color: win.ink
                        Text {
                            anchors.centerIn: parent
                            visible: !settings.account.icon
                            text: (settings.account.name || "?").charAt(0).toUpperCase()
                            color: "#0C0C0C"
                            font.family: win.doto
                            font.weight: Font.Black
                            font.pixelSize: 40
                        }
                        RoundPhoto { anchors.fill: parent; source: settings.account.icon }
                    }
                    Column {
                        anchors.left: bigAvatar.right
                        anchors.leftMargin: 20
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4
                        Text { text: settings.account.name; color: win.ink; font.family: win.doto; font.weight: Font.Black; font.pixelSize: 28; renderType: Text.QtRendering }
                        Text { text: "Compte local · " + (s.admin ? "Administrateur" : "Standard"); color: win.dim; font.family: win.grotesk; font.pixelSize: 13 }
                        Text { text: (s.login || "") + " · " + (s.home || ""); color: "#6E6E6E"; font.family: win.grotesk; font.pixelSize: 12 }
                    }
                }
            }
            Card {
                header: "PROFIL"
                Row2 {
                    label: "Nom affiché"
                    hint: "Sur l'écran de verrouillage et dans les Réglages"
                    Field { id: nameField; width: 200; placeholder: settings.account.name; onAccepted: settings.setRealName(text) }
                    Pill { text: "Enregistrer"; primary: true; onClicked: settings.setRealName(nameField.text) }
                }
                Row2 {
                    label: "Adresse e-mail"
                    hint: s.email ? s.email : "Facultative"
                    Field { id: mailField; width: 200; placeholder: "nom@exemple.fr"; onAccepted: settings.setEmail(text) }
                    Pill { text: "Enregistrer"; primary: true; onClicked: settings.setEmail(mailField.text) }
                }
                Row2 {
                    label: "Nom d'utilisateur"
                    hint: "Identifiant de connexion, il ne se change pas"
                    Text { text: s.login || ""; color: "#C8C8C8"; font.family: win.grotesk; font.pixelSize: 14 }
                }
                Row2 {
                    label: "Type de compte"
                    hint: s.admin ? "Peut installer des logiciels et changer les réglages du système" : "Ne peut pas modifier le système"
                    Chip { text: s.admin ? "Administrateur" : "Standard"; selected: true }
                }
                Row2 {
                    label: "Photo"
                    hint: "Choisis une image de ton dossier Images, ou garde l'initiale"
                    last: true
                    Pill { text: "Initiale"; onClicked: settings.setAvatar("") }
                }
                Flow {
                    width: parent.width
                    spacing: 12
                    bottomPadding: 14
                    Repeater {
                        model: s.photos || []
                        delegate: Item {
                            id: ph
                            required property string modelData
                            width: 64
                            height: 64
                            Rectangle {
                                anchors.fill: parent
                                radius: 32
                                color: "#1E1E1E"
                                border.width: settings.account.icon !== "" && ph.modelData === settings.account.icon ? 2 : 0
                                border.color: win.ink
                            }
                            RoundPhoto { anchors.fill: parent; anchors.margins: 3; source: ph.modelData; thumb: true }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: settings.setAvatar(ph.modelData) }
                        }
                    }
                }
                Hint { visible: (s.photos || []).length === 0; bottomPadding: 14; text: "Aucune image dans le dossier Images." }
            }
            Card {
                header: "MOT DE PASSE"
                Row2 {
                    label: "Mot de passe actuel"
                    Field { id: pwCurrent; width: 240; placeholder: "Mot de passe actuel"; secret: true }
                }
                Row2 {
                    label: "Nouveau mot de passe"
                    hint: "Au moins 8 caractères, avec des chiffres ou des symboles"
                    Field { id: pwNew; width: 240; placeholder: "Nouveau mot de passe"; secret: true }
                }
                Row2 {
                    label: "Confirmer"
                    last: true
                    Field { id: pwConfirm; width: 240; placeholder: "Retape le nouveau mot de passe"; secret: true; onAccepted: pwGo.clicked() }
                    Pill {
                        id: pwGo
                        text: "Changer"
                        primary: true
                        onClicked: {
                            settings.changePassword(pwCurrent.text, pwNew.text, pwConfirm.text);
                            pwCurrent.text = ""; pwNew.text = ""; pwConfirm.text = "";
                        }
                    }
                }
            }
            Card {
                header: "AUTRES UTILISATEURS"
                Repeater {
                    model: s.others || []
                    delegate: Column {
                        id: other
                        required property var modelData
                        required property int index
                        width: parent ? parent.width : 0
                        property bool confirm: false
                        Row2 {
                            label: other.modelData.name
                            hint: other.modelData.login + " · " + (other.modelData.admin ? "Administrateur" : "Standard")
                            last: !other.confirm && other.index === (win.st.others || []).length - 1
                            Chip { text: "Administrateur"; selected: other.modelData.admin; onClicked: settings.setAccountType(other.modelData.path, !other.modelData.admin) }
                            Pill { text: "Supprimer"; danger: true; onClicked: other.confirm = !other.confirm }
                        }
                        Row {
                            visible: other.confirm
                            spacing: 10
                            bottomPadding: 12
                            Text { anchors.verticalCenter: parent.verticalCenter; text: "Supprimer « " + other.modelData.login + " » ?"; color: win.ink; font.family: win.grotesk; font.pixelSize: 13 }
                            Pill { text: "Garder ses fichiers"; onClicked: { settings.deleteUser(other.modelData.uid, false); other.confirm = false; } }
                            Pill { text: "Tout supprimer"; danger: true; onClicked: { settings.deleteUser(other.modelData.uid, true); other.confirm = false; } }
                            Pill { text: "Annuler"; onClicked: other.confirm = false }
                        }
                    }
                }
                Hint { visible: (s.others || []).length === 0; bottomPadding: 14; text: "Tu es le seul utilisateur de cet ordinateur." }
            }
            Card {
                header: "AJOUTER UN UTILISATEUR"
                Row2 {
                    label: "Nom complet"
                    Field {
                        id: newName
                        width: 240
                        placeholder: "Prénom Nom"
                        // Propose un identifiant à partir du nom (minuscules, sans accent ni espace)
                        onTextChanged: {
                            if (newLogin.text !== "" && newLogin.text !== newLogin.suggested)
                                return;   // identifiant tapé à la main : on n'y touche pas
                            newLogin.suggested = text.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/[^a-z0-9]+/g, "").slice(0, 32);
                            newLogin.text = newLogin.suggested;
                        }
                    }
                }
                Row2 {
                    label: "Nom d'utilisateur"
                    hint: "Minuscules et chiffres, sans espace"
                    Field { id: newLogin; width: 240; placeholder: "identifiant"; property string suggested: "" }
                }
                Row2 {
                    label: "Mot de passe"
                    hint: "8 caractères au moins"
                    Field { id: newPw; width: 240; placeholder: "Mot de passe"; secret: true }
                }
                Row2 {
                    label: "Confirmer"
                    Field { id: newPw2; width: 240; placeholder: "Retape le mot de passe"; secret: true }
                }
                Row2 {
                    label: "Administrateur"
                    hint: "Pourra installer des logiciels et changer les réglages du système"
                    last: true
                    Toggle { id: newAdmin; checked: false }
                    Pill {
                        text: "Créer"
                        primary: true
                        onClicked: {
                            settings.createUser(newName.text, newLogin.text, newPw.text, newPw2.text, newAdmin.checked);
                            newPw.text = ""; newPw2.text = "";
                        }
                    }
                }
            }
            Hint { visible: s.accounts === false; text: "Le service des comptes (AccountsService) est indisponible : le nom et la photo ne peuvent pas être changés ici." }
        }
    }

    // ============================= Petits composants ================================

    // Défilement à la molette, cran par cran, jusqu'au bout de la liste (à placer dans un Flickable)
    component WheelScroll: WheelHandler {
        id: wh
        required property Flickable flick
        target: null
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            if (!flick) return;
            const dy = event.pixelDelta.y !== 0 ? event.pixelDelta.y : event.angleDelta.y / 120 * 60;
            const maxY = Math.max(0, flick.contentHeight - flick.height);
            flick.contentY = Math.max(0, Math.min(maxY, flick.contentY - dy));
            event.accepted = true;
        }
    }

    // Photo ronde (photo de profil) : dessinée dans un cercle, recadrée au centre
    component RoundPhoto: Item {
        id: rp
        property string source: ""
        property bool thumb: false
        readonly property string url: source !== "" ? "file://" + source.split("/").map(encodeURIComponent).join("/") : ""
        visible: url !== "" && probe.status === Image.Ready
        // Sert seulement à connaître la taille de l'image (pour la recadrer en carré)
        Image { id: probe; visible: false; source: rp.url; asynchronous: rp.thumb; cache: false }
        Canvas {
            id: canvas
            anchors.fill: parent
            property string loaded: ""
            onWidthChanged: requestPaint()
            Connections {
                target: probe
                function onStatusChanged() {
                    if (probe.status === Image.Ready) {
                        if (canvas.loaded !== "") canvas.unloadImage(canvas.loaded);
                        canvas.loaded = rp.url;
                        canvas.loadImage(rp.url);
                    }
                }
            }
            onImageLoaded: requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                if (loaded === "" || !isImageLoaded(loaded)) return;
                const iw = probe.implicitWidth, ih = probe.implicitHeight;
                const side = Math.min(iw, ih);
                ctx.save();
                ctx.beginPath();
                ctx.arc(width / 2, height / 2, width / 2, 0, 2 * Math.PI);
                ctx.closePath();
                ctx.clip();
                ctx.drawImage(loaded, (iw - side) / 2, (ih - side) / 2, side, side, 0, 0, width, height);
                ctx.restore();
            }
        }
    }

    component Card: Rectangle {
        id: card
        default property alias content: inner.data
        property string header: ""
        property string headerAction: ""
        signal headerClicked()
        width: parent ? parent.width : 0
        height: inner.implicitHeight + (header !== "" ? 18 + 14 : 6) + (header !== "" ? 14 : 6)
        radius: 20
        color: Qt.rgba(1, 1, 1, 0.05)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.08)
        Text {
            visible: card.header !== ""
            x: 20
            y: 18
            text: card.header
            color: win.dim
            font.family: win.grotesk
            font.pixelSize: 11
            font.letterSpacing: 1.32
        }
        Text {
            visible: card.headerAction !== ""
            anchors.right: parent.right
            anchors.rightMargin: 20
            y: 16
            text: card.headerAction
            color: actionArea.containsMouse ? win.ink : "#C8C8C8"
            font.family: win.grotesk
            font.pixelSize: 12
            font.weight: Font.DemiBold
            MouseArea { id: actionArea; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; onClicked: card.headerClicked() }
        }
        Column {
            id: inner
            x: 20
            y: card.header !== "" ? 18 + 14 + 14 : 6
            width: card.width - 40
            spacing: 0
        }
    }

    component Row2: Item {
        id: row
        default property alias controls: rightSide.data
        property string label
        property string hint
        property bool last: false
        width: parent ? parent.width : 0
        height: visible ? Math.max(58, texts.implicitHeight + 20, rightSide.implicitHeight + 16) : 0
        Column {
            id: texts
            anchors.left: parent.left
            anchors.right: rightSide.left
            anchors.rightMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            Text { width: parent.width; elide: Text.ElideRight; text: row.label; color: win.ink; font.family: win.grotesk; font.pixelSize: 14; font.weight: Font.DemiBold }
            Text { visible: row.hint !== ""; width: parent.width; elide: Text.ElideRight; text: row.hint; color: win.dim; font.family: win.grotesk; font.pixelSize: 12 }
        }
        Row {
            id: rightSide
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10
        }
        Rectangle { visible: !row.last; anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.07) }
    }

    component Toggle: Rectangle {
        id: tg
        property bool checked: false
        signal toggled(bool value)
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        width: 48
        height: 28
        radius: 14
        color: checked ? win.ink : Qt.rgba(1, 1, 1, 0.12)
        Behavior on color { ColorAnimation { duration: 200 } }
        Rectangle {
            y: 3
            x: tg.checked ? tg.width - width - 3 : 3
            width: 22
            height: 22
            radius: 11
            color: tg.checked ? "#0C0C0C" : "#8A8A8A"
            Behavior on x { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { tg.checked = !tg.checked; tg.toggled(tg.checked); } }
        Accessible.role: Accessible.CheckBox
        Accessible.checked: checked
    }

    component NSlider: Item {
        id: sl
        property real from: 0
        property real to: 100
        property real value: 50
        signal moved(int value)
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        width: 180
        height: 28
        readonly property real ratio: Math.max(0, Math.min(1, (value - from) / (to - from)))
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 6; radius: 3; color: "#2A2A2A"
            Rectangle { width: Math.max(6, parent.width * sl.ratio); height: 6; radius: 3; color: win.ink } }
        Rectangle { anchors.verticalCenter: parent.verticalCenter; x: sl.ratio * (sl.width - width); width: 18; height: 18; radius: 9; color: win.ink; border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.3) }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            function setFrom(mx) { sl.value = sl.from + Math.max(0, Math.min(1, mx / sl.width)) * (sl.to - sl.from); }
            onPressed: mouse => setFrom(mouse.x)
            onPositionChanged: mouse => { if (pressed) setFrom(mouse.x); }
            onReleased: sl.moved(Math.round(sl.value))
        }
    }

    component Chip: Rectangle {
        id: chip
        property string text
        property bool selected: false
        signal clicked()
        width: chipText.implicitWidth + 26
        height: 32
        radius: 16
        color: selected ? win.ink : (chipArea.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.07))
        Text { id: chipText; anchors.centerIn: parent; text: chip.text; color: chip.selected ? "#0C0C0C" : win.ink; font.family: win.grotesk; font.pixelSize: 13; font.weight: chip.selected ? Font.DemiBold : Font.Normal }
        MouseArea { id: chipArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: chip.clicked() }
    }

    component Pill: Rectangle {
        id: pill
        property string text
        property bool primary: false
        property bool danger: false
        signal clicked()
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        width: pillText.implicitWidth + 30
        height: 32
        radius: 16
        color: primary ? (pillArea.containsMouse ? "#FFFFFF" : win.ink) : (pillArea.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.08))
        border.width: primary ? 0 : 1
        border.color: Qt.rgba(1, 1, 1, 0.1)
        Text { id: pillText; anchors.centerIn: parent; text: pill.text; color: pill.primary ? "#0C0C0C" : (pill.danger ? win.accent : win.ink); font.family: win.grotesk; font.pixelSize: 13; font.weight: Font.DemiBold }
        MouseArea { id: pillArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; enabled: settings.busy === ""; onClicked: pill.clicked() }
        opacity: settings.busy === "" ? 1 : 0.5
    }

    component Field: Rectangle {
        id: field
        property string placeholder
        property bool secret: false
        property alias text: input.text
        signal accepted()
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        height: 34
        radius: 17
        color: Qt.rgba(1, 1, 1, 0.07)
        border.width: input.activeFocus ? 1 : 0
        border.color: Qt.rgba(1, 1, 1, 0.2)
        TextInput {
            id: input
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            verticalAlignment: TextInput.AlignVCenter
            echoMode: field.secret ? TextInput.Password : TextInput.Normal
            color: win.ink
            font.family: win.grotesk
            font.pixelSize: 13
            clip: true
            selectionColor: Qt.rgba(1, 1, 1, 0.25)
            onAccepted: field.accepted()
            Text { anchors.verticalCenter: parent.verticalCenter; visible: input.text === ""; text: field.placeholder; color: win.dim; font: input.font }
        }
    }

    component BigValue: Text {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        width: 56
        horizontalAlignment: Text.AlignRight
        color: win.ink
        font.family: win.doto
        font.weight: Font.Black
        font.pixelSize: 18
        renderType: Text.QtRendering
    }

    component Dot: Rectangle {
        property bool on: false
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        width: 8
        height: 8
        radius: 4
        color: on ? win.ink : "#4A4A4A"
    }

    component SignalBars: Row {
        id: bars
        property int level: 0
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        spacing: 3
        Repeater {
            model: 4
            delegate: Rectangle {
                required property int index
                anchors.bottom: parent.bottom
                width: 4
                height: 5 + index * 4
                radius: 2
                color: bars.level >= (index + 1) * 22 ? win.ink : Qt.rgba(1, 1, 1, 0.15)
            }
        }
    }

    component Hint: Text {
        width: parent ? parent.width : 0
        topPadding: 6
        bottomPadding: 6
        wrapMode: Text.Wrap
        color: "#7A7A7A"
        font.family: win.grotesk
        font.pixelSize: 12
    }

    component Unavailable: Rectangle {
        property bool show: false
        property alias text: unText.text
        visible: show
        width: parent ? parent.width : 0
        height: visible ? 64 : 0
        radius: 20
        color: Qt.rgba(1, 1, 1, 0.05)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.08)
        Text { id: unText; anchors.left: parent.left; anchors.leftMargin: 20; anchors.verticalCenter: parent.verticalCenter; color: "#C8C8C8"; font.family: win.grotesk; font.pixelSize: 14 }
    }

    component ThemeCard: Column {
        id: tc
        property string kind
        property string label
        property bool selected: false
        signal clicked()
        spacing: 10
        Rectangle {
            width: tc.width
            height: 104
            radius: 14
            clip: true
            color: tc.kind === "light" ? "#E8E8E8" : "#0C0C0C"
            border.width: tc.selected ? 2 : 0
            border.color: win.ink
            // Moitié claire pour « Automatique »
            Rectangle { visible: tc.kind === "auto"; x: parent.width / 2; width: parent.width / 2; height: parent.height; color: "#E8E8E8" }
            readonly property color cardColor: tc.kind === "light" ? "#C9C9C9" : "#2E2E2E"
            Rectangle { x: 12; y: 12; width: 54; height: 36; radius: 8; color: parent.cardColor }
            Rectangle { x: 74; y: 12; width: 70; height: 70; radius: 10; color: tc.kind === "auto" ? "#7A7A7A" : parent.cardColor }
            Rectangle { x: 12; y: 56; width: 54; height: 26; radius: 8; color: parent.cardColor }
            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 8; width: 64; height: 10; radius: 5; color: tc.kind === "auto" ? "#7A7A7A" : parent.cardColor }
            Rectangle { x: parent.width - 20; y: 12; width: 8; height: 8; radius: 4; color: win.accent }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: tc.clicked() }
        }
        Text { text: tc.label; color: win.ink; font.family: win.grotesk; font.pixelSize: 14; font.weight: Font.DemiBold }
    }

    component Glyph: Canvas {
        id: g
        property string d
        property real size: 16
        property color color: win.ink
        width: size
        height: size
        onColorChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            ctx.scale(size / 24, size / 24);
            ctx.strokeStyle = color;
            ctx.lineWidth = 2;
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
        signal clicked()
        width: 14
        height: 14
        radius: 7
        color: wbArea.containsMouse ? (filled ? "#FF4A50" : win.ink) : (filled ? win.accent : "transparent")
        border.width: filled || wbArea.containsMouse ? 0 : 1.2
        border.color: "#8A8A8A"
        Canvas {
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
                    if (wb.glyph === "+") { ctx.moveTo(c, c - r - 0.6); ctx.lineTo(c, c + r + 0.6); }
                }
                ctx.stroke();
            }
        }
        MouseArea { id: wbArea; anchors.fill: parent; anchors.margins: -3; hoverEnabled: true; onClicked: wb.clicked() }
    }
}
