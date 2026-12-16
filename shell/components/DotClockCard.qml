pragma ComponentBehavior: Bound

/*
 * Noth OS — (composant) Horloge à points
 * Heure en matrice de points 5x7, deux-points dans la couleur d'accent,
 * date en dessous, carte en verre fumé.
 */
import QtQuick
import QtQuick.Layouts

Item {
    id: root
    implicitWidth: 300
    implicitHeight: 155

    // Charte Noth OS
    readonly property color accent: "#E3242B"
    readonly property color ink: "#F2F2F2"
    readonly property color dotOff: "transparent"   // seuls les points de l'heure s'affichent
    readonly property color glass: Qt.rgba(40 / 255, 40 / 255, 40 / 255, 0.40)
    readonly property color glassBorder: Qt.rgba(1, 1, 1, 0.14)
    readonly property color muted: "#B4B4B4"

    property date now: new Date()
    readonly property string hm: Qt.formatTime(now, "HHmm")

    // Glyphes 5x7 : chaque ligne est une chaîne de 5 caractères ("1" = point allumé)
    readonly property var glyphs: ({
        "0": ["01110", "10001", "10011", "10101", "11001", "10001", "01110"],
        "1": ["00100", "01100", "00100", "00100", "00100", "00100", "01110"],
        "2": ["01110", "10001", "00001", "00010", "00100", "01000", "11111"],
        "3": ["11111", "00010", "00100", "00010", "00001", "10001", "01110"],
        "4": ["00010", "00110", "01010", "10010", "11111", "00010", "00010"],
        "5": ["11111", "10000", "11110", "00001", "00001", "10001", "01110"],
        "6": ["00110", "01000", "10000", "11110", "10001", "10001", "01110"],
        "7": ["11111", "00001", "00010", "00100", "01000", "01000", "01000"],
        "8": ["01110", "10001", "10001", "01110", "10001", "10001", "01110"],
        "9": ["01110", "10001", "10001", "01111", "00001", "00010", "01100"]
    })

    // Grille : chiffre(5) espace chiffre(5) espace « : »(1) espace chiffre(5) espace chiffre(5) = 25 colonnes
    readonly property int cols: 25
    readonly property int rows: 7
    readonly property var digitStarts: [0, 6, 14, 20]

    // 0 = éteint, 1 = allumé, 2 = deux-points (accent)
    function dotState(r, c, text) {
        if (c === 12)
            return (r === 2 || r === 4) ? 2 : 0;
        for (let i = 0; i < digitStarts.length; i++) {
            const start = digitStarts[i];
            if (c >= start && c < start + 5) {
                const g = glyphs[text.charAt(i)];
                return (g && g[r].charAt(c - start) === "1") ? 1 : 0;
            }
        }
        return 0;
    }


    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.now = new Date()
    }

    Item {
        anchors.fill: parent

        Rectangle {
            anchors.fill: parent
            radius: 28
            color: root.glass
            border.width: 1
            border.color: root.glassBorder

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 22
                spacing: 12

                Item {
                    id: matrix
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    readonly property real pitch: Math.min(width / root.cols, height / root.rows)
                    readonly property real dot: pitch * 0.78
                    readonly property real offsetX: (width - pitch * root.cols) / 2
                    readonly property real offsetY: (height - pitch * root.rows) / 2

                    Repeater {
                        model: root.cols * root.rows

                        delegate: Rectangle {
                            required property int index
                            readonly property int r: Math.floor(index / root.cols)
                            readonly property int c: index % root.cols
                            readonly property int state_: root.dotState(r, c, root.hm)

                            width: matrix.dot
                            height: matrix.dot
                            radius: width / 2
                            x: matrix.offsetX + c * matrix.pitch + (matrix.pitch - width) / 2
                            y: matrix.offsetY + r * matrix.pitch + (matrix.pitch - height) / 2
                            color: state_ === 2 ? root.accent : (state_ === 1 ? root.ink : root.dotOff)

                            Behavior on color {
                                ColorAnimation { duration: 180 }
                            }
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: root.now.toLocaleDateString(Qt.locale(), "dddd d MMMM").toUpperCase()
                    color: root.muted
                    font.family: "Space Grotesk"
                    font.pixelSize: 13
                    font.letterSpacing: 1.5
                    elide: Text.ElideRight
                }
            }
        }
    }
}
