/*
 * Noth OS — Appareil photo (maquette « 09 · Appareil photo »)
 * Viseur (grille, carré de mise au point rouge), Flash et Minuteur en haut, choix de la caméra en bas,
 * modes PHOTO / VIDÉO / PORTRAIT, déclencheur et galerie à droite.
 */
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import QtQuick.Window
import QtMultimedia

Window {
    id: win
    width: 1180
    height: 760
    minimumWidth: 760
    minimumHeight: 500
    visible: true
    title: "Appareil photo"
    color: "transparent"
    flags: Qt.Window | Qt.FramelessWindowHint

    readonly property color accent: "#E3242B"
    readonly property color ink: "#F2F2F2"
    readonly property color dim: "#9A9A9A"
    readonly property string grotesk: "Space Grotesk"
    readonly property string mono: "Space Mono"
    readonly property bool maximized: visibility === Window.Maximized || visibility === Window.FullScreen
    readonly property bool phone: camera.sourceKind === "phone"
    property string toast: ""

    Connections {
        target: camera
        function onToast(text) { win.toast = text; toastTimer.restart(); }
        function onFlashRequested() { flashOverlay.opacity = 1; }
        function onFlashDone() { flashFade.restart(); }
        function onCaptured(path) { shotBlink.restart(); }
    }
    Timer { id: toastTimer; interval: 2600; onTriggered: win.toast = "" }

    Shortcut { sequences: ["Space", "Return", "Enter"]; onActivated: camera.shutter() }
    Shortcut { sequence: "Escape"; onActivated: if (camera.countdown || camera.recording) camera.shutter() }
    Shortcut { sequences: [StandardKey.Close]; onActivated: win.close() }

    // Dessin au trait sur une grille de 24 px (comme le dock)
    component Glyph: Shape {
        id: g
        property string d: ""
        property color stroke: win.ink
        property real size: 16
        property real lineWidth: 1.8
        width: size
        height: size
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            scale: Qt.size(g.size / 24, g.size / 24)
            fillColor: "transparent"
            strokeColor: g.stroke
            strokeWidth: g.lineWidth
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: g.d }
        }
    }

    // Pastille de la maquette (Flash, Minuteur, choix de la caméra)
    component Pill: Rectangle {
        id: pill
        property string text: ""
        property string icon: ""
        property bool on: false
        property bool enabledPill: true
        signal clicked()
        height: 38
        width: row.implicitWidth + 30
        radius: height / 2
        color: on ? "#F2F2F2" : (pillArea.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(20 / 255, 20 / 255, 20 / 255, 0.55))
        border.width: on ? 0 : 1
        border.color: Qt.rgba(1, 1, 1, 0.16)
        opacity: enabledPill ? 1 : 0.4
        Behavior on color { ColorAnimation { duration: 120 } }
        Row {
            id: row
            anchors.centerIn: parent
            spacing: 8
            Glyph {
                visible: pill.icon !== ""
                anchors.verticalCenter: parent.verticalCenter
                d: pill.icon
                size: 16
                stroke: pill.on ? "#0C0C0C" : win.ink
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: pill.text
                color: pill.on ? "#0C0C0C" : win.ink
                font.family: win.grotesk
                font.weight: Font.DemiBold
                font.pixelSize: 15
            }
        }
        MouseArea {
            id: pillArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: pill.enabledPill ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: if (pill.enabledPill) pill.clicked()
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
        border.color: "#B0B0B0"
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

    Rectangle {
        id: frame
        anchors.fill: parent
        radius: win.maximized ? 0 : 18
        color: Qt.rgba(20 / 255, 20 / 255, 20 / 255, 0.96)
        border.width: win.maximized ? 0 : 1
        border.color: Qt.rgba(1, 1, 1, 0.12)
        clip: true

        // Reflet rouge en bas à droite (maquette)
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.7; color: "transparent" }
                GradientStop { position: 1.0; color: Qt.rgba(227 / 255, 36 / 255, 43 / 255, 0.07) }
            }
        }

        // Déplacer la fenêtre en tirant la colonne de droite
        MouseArea {
            anchors.fill: controls
            onPressed: win.startSystemMove()
            onDoubleClicked: win.maximized ? win.showNormal() : win.showMaximized()
        }

        // --- Viseur ------------------------------------------------------------------------------
        Rectangle {
            id: finder
            x: 16
            y: 16
            width: parent.width - 16 - controls.width
            height: parent.height - 32
            radius: 14
            color: "#141414"
            clip: true

            // Points de fond (quand il n'y a pas d'image)
            Canvas {
                anchors.fill: parent
                visible: !camera.live
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    ctx.fillStyle = "rgba(255,255,255,0.07)";
                    for (let y = 12; y < height; y += 24)
                        for (let x = 12; x < width; x += 24) {
                            ctx.beginPath();
                            ctx.arc(x, y, 1.1, 0, Math.PI * 2);
                            ctx.fill();
                        }
                }
            }

            // Image de la caméra, en miroir comme un vrai miroir (la photo enregistrée ne l'est pas)
            Item {
                id: mirrorBox
                anchors.fill: parent
                visible: camera.live && !win.phone
                transform: Scale { origin.x: mirrorBox.width / 2; xScale: camera.mirror ? -1 : 1 }

                // Masque : opaque au centre (le sujet reste net), transparent vers les bords
                Canvas {
                    id: portraitMask
                    anchors.fill: parent
                    // Dessiné sous l'image (un Canvas caché ne se dessine pas) : invisible, mais utilisable
                    visible: camera.mode === "portrait"
                    layer.enabled: true
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    onVisibleChanged: if (visible) requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.reset();
                        const cx = width / 2, cy = height * 0.46;
                        const r = Math.min(width, height) * 0.46;
                        const g = ctx.createRadialGradient(cx, cy, 0, cx, cy, r);
                        g.addColorStop(0.0, "rgba(255,255,255,1)");
                        g.addColorStop(0.55, "rgba(255,255,255,1)");
                        g.addColorStop(1.0, "rgba(255,255,255,0)");
                        ctx.fillStyle = g;
                        ctx.fillRect(0, 0, width, height);
                    }
                }

                VideoOutput {
                    id: viewfinder
                    objectName: "viewfinder"
                    anchors.fill: parent
                    fillMode: VideoOutput.PreserveAspectCrop
                }

                // Portrait : arrière-plan flouté autour du sujet (aperçu de la photo)
                MultiEffect {
                    anchors.fill: parent
                    visible: camera.mode === "portrait"
                    source: viewfinder
                    blurEnabled: true
                    blur: 1.0
                    blurMax: 48
                    maskEnabled: true
                    maskInverted: true
                    maskSource: portraitMask
                }
            }

            // Portrait : cadre 4:5 (ce qui sera dans la photo), le reste assombri
            Item {
                id: portraitGuide
                anchors.fill: parent
                visible: camera.mode === "portrait" && camera.live && !win.phone
                readonly property real gh: height - 40
                readonly property real gw: Math.min(width - 40, gh * 4 / 5)
                Rectangle { x: 0; y: 0; width: (parent.width - parent.gw) / 2; height: parent.height; color: Qt.rgba(0, 0, 0, 0.5) }
                Rectangle { x: (parent.width + parent.gw) / 2; y: 0; width: (parent.width - parent.gw) / 2; height: parent.height; color: Qt.rgba(0, 0, 0, 0.5) }
                Rectangle {
                    x: (parent.width - parent.gw) / 2
                    y: 20
                    width: parent.gw
                    height: parent.gh
                    color: "transparent"
                    radius: 10
                    border.color: Qt.rgba(1, 1, 1, 0.35)
                    border.width: 1
                }
            }

            // Grille des tiers
            Repeater {
                model: 2
                Rectangle { required property int index; x: finder.width * (index + 1) / 3; width: 1; height: finder.height; color: Qt.rgba(1, 1, 1, 0.13) }
            }
            Repeater {
                model: 2
                Rectangle { required property int index; y: finder.height * (index + 1) / 3; height: 1; width: finder.width; color: Qt.rgba(1, 1, 1, 0.13) }
            }

            // Carré de mise au point : au centre, se déplace là où l'on clique
            Rectangle {
                id: focusBox
                width: 102
                height: 102
                radius: 12
                color: "transparent"
                border.color: win.accent
                border.width: 1.5
                visible: !win.phone && camera.live
                x: (finder.width - width) / 2
                y: (finder.height - height) / 2
                Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                SequentialAnimation {
                    id: focusPulse
                    NumberAnimation { target: focusBox; property: "scale"; to: 1.18; duration: 90 }
                    NumberAnimation { target: focusBox; property: "scale"; to: 1.0; duration: 220; easing.type: Easing.OutBack }
                }
            }
            MouseArea {
                anchors.fill: parent
                enabled: camera.live && !win.phone
                onClicked: (m) => {
                    focusBox.x = Math.max(0, Math.min(finder.width - focusBox.width, m.x - focusBox.width / 2));
                    focusBox.y = Math.max(0, Math.min(finder.height - focusBox.height, m.y - focusBox.height / 2));
                    focusPulse.restart();
                }
                onDoubleClicked: { focusBox.x = (finder.width - focusBox.width) / 2; focusBox.y = (finder.height - focusBox.height) / 2; }
            }

            // Pas d'image : téléphone, pas de caméra, caméra qui démarre
            Column {
                anchors.centerIn: parent
                spacing: 10
                visible: !camera.live || win.phone
                width: Math.min(parent.width - 80, 460)
                Glyph {
                    anchors.horizontalCenter: parent.horizontalCenter
                    size: 34
                    lineWidth: 1.6
                    stroke: win.dim
                    d: win.phone ? "M8 2h8a2 2 0 0 1 2 2v16a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2zM11 18h2"
                                 : "M4 8h3l2-3h6l2 3h3v11H4zM8.5 13a3.5 3.5 0 1 0 7 0a3.5 3.5 0 1 0-7 0"
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    color: win.ink
                    font.family: win.grotesk
                    font.weight: Font.DemiBold
                    font.pixelSize: 17
                    text: win.phone ? (camera.busy ? "En attente de la photo du téléphone…" : "Photo avec " + (camera.sources[camera.source] ? camera.sources[camera.source].name : "le téléphone"))
                        : (camera.error !== "" ? camera.error : "Démarrage de la caméra…")
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    color: win.dim
                    font.family: win.grotesk
                    font.pixelSize: 13
                    lineHeight: 1.2
                    text: win.phone ? "Appuie sur le déclencheur : ton téléphone ouvre son appareil photo, et la photo prise arrive ici."
                        : (camera.sources.length === 0
                           ? "Branche une webcam. Dans une machine virtuelle VMware : menu VM › Appareils amovibles › ta caméra › Connecter."
                           : (camera.error !== "" ? "Ferme les autres applis qui l'utilisent, puis choisis-la à nouveau en bas." : ""))
                }
            }

            // Boutons de fenêtre et infos de la caméra
            Row {
                x: 18
                y: 18
                spacing: 8
                WinButton { filled: true; glyph: "x"; onClicked: win.close() }
                WinButton { glyph: "-"; onClicked: win.showMinimized() }
                WinButton { glyph: "+"; onClicked: win.maximized ? win.showNormal() : win.showMaximized() }
            }
            MouseArea {   // déplacer la fenêtre par le haut du viseur
                x: 90
                width: parent.width - 180
                height: 14
                onPressed: win.startSystemMove()
            }
            Text {
                x: 20
                y: 60
                text: camera.info
                color: win.ink
                opacity: 0.9
                font.family: win.mono
                font.weight: Font.Bold
                font.pixelSize: 14
                font.letterSpacing: 1.6
                style: Text.Raised
                styleColor: Qt.rgba(0, 0, 0, 0.35)
            }

            // Flash et minuteur, ou la durée de la vidéo en cours
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 14
                spacing: 10
                visible: !camera.recording
                Pill {
                    text: "Flash"
                    on: camera.flash
                    enabledPill: camera.mode !== "video" && !win.phone
                    icon: "M13 3 5 13.5h6L10 21l8-10.5h-6z"
                    onClicked: camera.toggleFlash()
                }
                Pill {
                    text: camera.timer ? "Minuteur · " + camera.timer + " s" : "Minuteur"
                    on: camera.timer > 0
                    enabledPill: !win.phone
                    icon: "M12 21a8 8 0 1 0 0-16a8 8 0 1 0 0 16M12 9v4l2.5 2M10 2h4"
                    onClicked: camera.cycleTimer()
                }
            }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 14
                visible: camera.recording
                height: 38
                width: recRow.implicitWidth + 30
                radius: 19
                color: Qt.rgba(20 / 255, 20 / 255, 20 / 255, 0.7)
                border.color: Qt.rgba(227 / 255, 36 / 255, 43 / 255, 0.6)
                Row {
                    id: recRow
                    anchors.centerIn: parent
                    spacing: 10
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 10; height: 10; radius: 5
                        color: win.accent
                        SequentialAnimation on opacity {
                            running: camera.recording
                            loops: Animation.Infinite
                            NumberAnimation { to: 0.25; duration: 600 }
                            NumberAnimation { to: 1; duration: 600 }
                        }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: camera.duration
                        color: win.ink
                        font.family: "Doto"
                        font.variableAxes: { "ROND": 100 }   // points ronds (comme l'horloge)
                        font.weight: Font.Black
                        font.pixelSize: 20
                        renderType: Text.QtRendering
                    }
                }
            }

            // Compte à rebours du minuteur
            Text {
                anchors.centerIn: parent
                visible: camera.countdown > 0
                text: camera.countdown
                color: win.ink
                font.family: "Doto"
                font.variableAxes: { "ROND": 100 }   // points ronds (comme l'horloge)
                font.weight: Font.Black
                font.pixelSize: Math.min(finder.height * 0.42, 260)
                renderType: Text.QtRendering
                style: Text.Raised
                styleColor: Qt.rgba(0, 0, 0, 0.4)
            }

            // Choix de la caméra
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 16
                visible: camera.sources.length > 0
                height: 50
                width: sourcesRow.implicitWidth + 12
                radius: 25
                color: Qt.rgba(20 / 255, 20 / 255, 20 / 255, 0.6)
                border.color: Qt.rgba(1, 1, 1, 0.14)
                Row {
                    id: sourcesRow
                    anchors.centerIn: parent
                    spacing: 4
                    Repeater {
                        model: camera.sources
                        Pill {
                            required property var modelData
                            required property int index
                            text: modelData.name
                            on: index === camera.source
                            border.width: 0
                            color: on ? "#F2F2F2" : "transparent"
                            enabledPill: !camera.recording
                            icon: modelData.kind === "phone" ? "M8 2h8a2 2 0 0 1 2 2v16a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2zM11 18h2"
                                                             : "M3 5h18v11H3zM9 20h6M12 16v4"
                            onClicked: camera.setSource(index)
                        }
                    }
                }
            }

            // Message
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 80
                visible: win.toast !== ""
                height: 36
                width: toastText.implicitWidth + 32
                radius: 18
                color: Qt.rgba(28 / 255, 28 / 255, 28 / 255, 0.92)
                border.color: Qt.rgba(1, 1, 1, 0.14)
                Text { id: toastText; anchors.centerIn: parent; text: win.toast; color: win.ink; font.family: win.grotesk; font.pixelSize: 14 }
            }

            // Éclair de la prise de vue
            Rectangle {
                id: shotFlash
                anchors.fill: parent
                color: "white"
                opacity: 0
                SequentialAnimation {
                    id: shotBlink
                    NumberAnimation { target: shotFlash; property: "opacity"; to: 0.5; duration: 60 }
                    NumberAnimation { target: shotFlash; property: "opacity"; to: 0; duration: 260 }
                }
            }
        }

        // --- Colonne de droite : modes, déclencheur, galerie --------------------------------------
        Item {
            id: controls
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: 200

            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 34
                spacing: 8
                Repeater {
                    model: [{ id: "photo", label: "PHOTO" }, { id: "video", label: "VIDÉO" }, { id: "portrait", label: "PORTRAIT" }]
                    Rectangle {
                        required property var modelData
                        readonly property bool selected: camera.mode === modelData.id
                        readonly property bool allowed: !win.phone || modelData.id === "photo"
                        anchors.horizontalCenter: parent ? parent.horizontalCenter : undefined
                        width: modeText.implicitWidth + 36
                        height: 40
                        radius: 20
                        color: selected ? "#F2F2F2" : "transparent"
                        opacity: allowed ? 1 : 0.35
                        Text {
                            id: modeText
                            anchors.centerIn: parent
                            text: modelData.label
                            color: parent.selected ? "#0C0C0C" : "#B5B5B5"
                            font.family: win.mono
                            font.weight: Font.Bold
                            font.pixelSize: 16
                            font.letterSpacing: 1.6
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: camera.setMode(modelData.id)
                        }
                    }
                }
            }

            // Déclencheur : rond blanc (photo), rond rouge (vidéo), carré rouge (enregistrement)
            Item {
                id: shutterBox
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                width: 94
                height: 94
                opacity: (camera.live || win.phone) && !camera.busy ? 1 : 0.45
                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: "transparent"
                    border.color: win.ink
                    border.width: 3
                }
                Rectangle {
                    id: shutterCore
                    anchors.centerIn: parent
                    readonly property bool rec: camera.recording
                    width: rec ? 34 : 76
                    height: width
                    radius: rec ? 8 : width / 2
                    color: camera.mode === "video" ? win.accent : win.ink
                    scale: shutterArea.pressed ? 0.9 : 1
                    Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Behavior on radius { NumberAnimation { duration: 180 } }
                    Behavior on scale { NumberAnimation { duration: 90 } }
                    Behavior on color { ColorAnimation { duration: 150 } }
                }
                MouseArea {
                    id: shutterArea
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: camera.shutter()
                }
            }

            // Galerie : nombre de photos et vidéos, dernière prise en fond
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 34
                spacing: 10
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 68
                    height: 68
                    radius: 16
                    color: Qt.rgba(1, 1, 1, 0.06)
                    border.color: Qt.rgba(1, 1, 1, 0.16)
                    clip: true
                    Image {
                        anchors.fill: parent
                        visible: camera.lastShot !== "" && !camera.lastIsVideo
                        source: visible ? camera.lastShot : ""
                        sourceSize: Qt.size(160, 160)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        opacity: 0.45
                    }
                    Text {
                        anchors.centerIn: parent
                        text: camera.galleryCount
                        color: win.ink
                        font.family: win.grotesk
                        font.weight: Font.Bold
                        font.pixelSize: 25
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: camera.openGallery()
                    }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "GALERIE"
                    color: win.dim
                    font.family: win.grotesk
                    font.weight: Font.Medium
                    font.pixelSize: 12
                    font.letterSpacing: 1.4
                }
            }
        }

        // Flash : l'écran devient blanc le temps de la prise de vue
        Rectangle {
            id: flashOverlay
            anchors.fill: parent
            radius: parent.radius
            color: "white"
            opacity: 0
            visible: opacity > 0
            NumberAnimation on opacity { id: flashFade; running: false; to: 0; duration: 300 }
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
}
