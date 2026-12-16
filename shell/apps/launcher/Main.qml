/*
 * Noth OS — Lanceur (maquette « 03 · Lanceur »)
 * Recherche au centre de l'écran : applications, réglages, fichiers, calculs, web.
 * Entrée ouvre, ↑ ↓ naviguent, Échap ou un clic à côté ferme.
 */
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Shapes
import QtQuick.Window

Window {
    id: win
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
    color: "transparent"
    title: "Lanceur"
    visible: false

    readonly property color ink: "#F2F2F2"
    readonly property color dim: "#8E8E8E"
    readonly property color accent: "#E3242B"
    readonly property string grotesk: "Space Grotesk"
    // Échelle de la maquette (1440 × 900)
    readonly property real s: Math.max(0.72, Math.min(1.25, Math.min(width / 1440, height / 900)))

    property int current: -1

    function firstItem(from, step) {
        const list = launcher.results;
        for (let i = from; i >= 0 && i < list.length; i += step)
            if (list[i].type === "item")
                return i;
        return -1;
    }
    function move(step) {
        const next = firstItem(current + step, step);
        if (next >= 0) {
            current = next;
            results.positionViewAtIndex(current, ListView.Contain);
        }
    }
    function open() {
        launcher.prepare();
        search.text = "";
        current = firstItem(0, 1);
        showFullScreen();
        raise();
        requestActivate();
        search.forceActiveFocus();
        appear.restart();
    }
    function close() {
        hide();
    }

    Connections {
        target: launcher
        function onShowRequested() {
            if (win.visible) win.close(); else win.open();
        }
        function onHideRequested() { win.close(); }
        function onResultsChanged() { win.current = win.firstItem(0, 1); }
    }
    onActiveChanged: if (!active && visible) close()

    // Clic à côté du panneau : on ferme
    MouseArea {
        anchors.fill: parent
        onClicked: win.close()
    }

    // --- Panneau --------------------------------------------------------------------------------
    Rectangle {
        id: panel
        width: 680 * win.s
        x: (win.width - width) / 2
        y: 160 * win.s
        height: header.height + divider.height + 8 * win.s + results.height + 10 * win.s + footer.height
        radius: 26 * win.s
        color: Qt.rgba(28 / 255, 28 / 255, 28 / 255, 0.96)
        border.color: Qt.rgba(1, 1, 1, 0.12)
        border.width: 1
        clip: true
        opacity: 0
        transform: Translate { id: lift; y: 0 }

        // Reflet rouge discret en bas à droite (comme la maquette)
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.55; color: "transparent" }
                GradientStop { position: 1.0; color: Qt.rgba(227 / 255, 36 / 255, 43 / 255, 0.06) }
            }
        }

        MouseArea { anchors.fill: parent }   // les clics dans le panneau ne le ferment pas

        ParallelAnimation {
            id: appear
            NumberAnimation { target: panel; property: "opacity"; from: 0; to: 1; duration: 140; easing.type: Easing.OutCubic }
            NumberAnimation { target: lift; property: "y"; from: -8 * win.s; to: 0; duration: 180; easing.type: Easing.OutCubic }
        }

        // En-tête : loupe, champ, NOTH
        Item {
            id: header
            width: parent.width
            height: 70 * win.s

            Shape {
                x: 22 * win.s
                anchors.verticalCenter: parent.verticalCenter
                width: 22 * win.s
                height: width
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    scale: Qt.size(22 * win.s / 24, 22 * win.s / 24)
                    fillColor: "transparent"
                    strokeColor: "#CFCFCF"
                    strokeWidth: 1.8
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    PathSvg { path: "M4 11a7 7 0 1 0 14 0a7 7 0 1 0-14 0M20 20l-4-4" }
                }
            }

            TextField {
                id: search
                objectName: "search"
                x: 58 * win.s
                width: parent.width - x - noth.width - 44 * win.s
                anchors.verticalCenter: parent.verticalCenter
                placeholderText: "Rechercher une app, un fichier, un calcul…"
                placeholderTextColor: "#6F6F6F"
                color: win.ink
                font.family: win.grotesk
                font.pixelSize: 20 * win.s
                selectionColor: Qt.rgba(227 / 255, 36 / 255, 43 / 255, 0.55)
                selectedTextColor: "#FFFFFF"
                background: null
                leftPadding: 0
                onTextChanged: launcher.search(text)
                Keys.onUpPressed: win.move(-1)
                Keys.onDownPressed: win.move(1)
                Keys.onTabPressed: win.move(1)
                Keys.onBacktabPressed: win.move(-1)
                Keys.onReturnPressed: launcher.activate(win.current)
                Keys.onEnterPressed: launcher.activate(win.current)
                Keys.onEscapePressed: {
                    if (text !== "") text = ""; else win.close();
                }
            }

            Text {
                id: noth
                anchors.right: parent.right
                anchors.rightMargin: 22 * win.s
                anchors.verticalCenter: parent.verticalCenter
                text: "NOTH"
                color: "#9A9A9A"
                font.family: "Doto"
                font.weight: Font.Black
                font.pixelSize: 15 * win.s
                font.letterSpacing: 1.5 * win.s
                renderType: Text.QtRendering
            }
        }

        Rectangle {
            id: divider
            anchors.top: header.bottom
            width: parent.width
            height: 1
            color: Qt.rgba(1, 1, 1, 0.08)
        }

        // Résultats
        ListView {
            id: results
            anchors.top: divider.bottom
            anchors.topMargin: 8 * win.s
            x: 10 * win.s
            width: parent.width - 20 * win.s
            height: Math.min(contentHeight, 560 * win.s, win.height - 160 * win.s - 160 * win.s)
            clip: true
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            model: launcher.results
            currentIndex: win.current
            highlightFollowsCurrentItem: false

            delegate: Item {
                id: row
                required property var modelData
                required property int index
                readonly property bool header: modelData.type === "header"
                readonly property bool selected: index === win.current
                readonly property bool small: modelData.kind === "file"
                width: ListView.view.width
                height: header ? 34 * win.s : (small ? 44 * win.s : 47 * win.s)

                // Titre de section : APPLICATIONS, FICHIERS…
                Text {
                    visible: row.header
                    x: 12 * win.s
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 7 * win.s
                    text: row.modelData.title || ""
                    color: "#8A8A8A"
                    font.family: win.grotesk
                    font.weight: Font.Medium
                    font.pixelSize: 11 * win.s
                    font.letterSpacing: 1.3 * win.s
                }

                Rectangle {
                    visible: !row.header
                    anchors.fill: parent
                    radius: 12 * win.s
                    color: row.selected ? Qt.rgba(1, 1, 1, 0.085) : "transparent"
                    Behavior on color { ColorAnimation { duration: 90 } }
                }

                // Icône : tuile dessinée comme le dock, sinon l'icône de l'appli
                Rectangle {
                    id: iconTile
                    visible: !row.header
                    x: 12 * win.s
                    anchors.verticalCenter: parent.verticalCenter
                    width: 34 * win.s
                    height: width
                    radius: 10 * win.s
                    readonly property var st: row.modelData.style || null
                    color: st ? st.bg : "transparent"
                    border.width: st && st.border ? 1 : 0
                    border.color: Qt.rgba(1, 1, 1, 0.12)
                    Shape {
                        visible: iconTile.st !== null
                        anchors.centerIn: parent
                        width: 17 * win.s
                        height: width
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath {
                            scale: Qt.size(17 * win.s / 24, 17 * win.s / 24)
                            fillColor: "transparent"
                            strokeColor: iconTile.st ? iconTile.st.fg : win.ink
                            strokeWidth: 1.9
                            capStyle: ShapePath.RoundCap
                            joinStyle: ShapePath.RoundJoin
                            PathSvg { path: iconTile.st ? iconTile.st.d : "" }
                        }
                    }
                    Image {
                        visible: iconTile.st === null && !row.header
                        anchors.fill: parent
                        source: iconTile.st === null && row.modelData.icon ? "image://icon/" + row.modelData.icon : ""
                        sourceSize: Qt.size(68, 68)
                        smooth: true
                        mipmap: true
                    }
                }

                Text {
                    visible: !row.header
                    anchors.left: iconTile.right
                    anchors.leftMargin: 14 * win.s
                    anchors.right: subtitle.left
                    anchors.rightMargin: 12 * win.s
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.title || ""
                    elide: Text.ElideRight
                    color: win.ink
                    font.family: win.grotesk
                    font.weight: row.small ? Font.Normal : Font.DemiBold
                    font.pixelSize: (row.small ? 14 : 15.5) * win.s
                }

                Text {
                    id: subtitle
                    visible: !row.header
                    anchors.right: parent.right
                    anchors.rightMargin: 12 * win.s
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, 240 * win.s)
                    elide: Text.ElideLeft
                    horizontalAlignment: Text.AlignRight
                    text: row.modelData.subtitle || ""
                    color: "#8E8E8E"
                    font.family: win.grotesk
                    font.pixelSize: 12.5 * win.s
                }

                MouseArea {
                    enabled: !row.header
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: win.current = row.index
                    onClicked: launcher.activate(row.index)
                }
            }
        }

        // Pied : raccourcis
        Item {
            id: footer
            anchors.bottom: parent.bottom
            width: parent.width
            height: 42 * win.s
            Rectangle { width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.08) }
            Text {
                x: 20 * win.s
                anchors.verticalCenter: parent.verticalCenter
                readonly property var item: win.current >= 0 ? launcher.results[win.current] : null
                text: (item && item.kind === "calc" ? "Copier" : "Ouvrir") + " : Entrée"
                color: "#9A9A9A"
                font.family: win.grotesk
                font.pixelSize: 12.5 * win.s
            }
            Text {
                anchors.right: parent.right
                anchors.rightMargin: 20 * win.s
                anchors.verticalCenter: parent.verticalCenter
                text: "Naviguer : ↑ ↓      Fermer : Échap"
                color: "#9A9A9A"
                font.family: win.grotesk
                font.pixelSize: 12.5 * win.s
            }
        }
    }
}
