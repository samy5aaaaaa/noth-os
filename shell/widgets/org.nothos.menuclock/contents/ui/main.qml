/*
 * Noth OS — Date et heure de la barre du haut, en police à points (Doto)
 * Exemple : LUN. 14 DÉC. 21:51
 */
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore

PlasmoidItem {
    id: root

    property date now: new Date()
    // Sans les points des abréviations (« MAR. », « DÉC. ») : « MAR 15 DÉC 11:56 »
    readonly property string label: (now.toLocaleDateString(Qt.locale(), "ddd d MMM").replace(/\./g, "") + " " + Qt.formatTime(now, "HH:mm")).toUpperCase()
    // Affiché en deux morceaux : « MER 16 DÉC 22 » · deux points rouges · « 23 »
    readonly property string labelStart: (now.toLocaleDateString(Qt.locale(), "ddd d MMM").replace(/\./g, "") + " " + Qt.formatTime(now, "HH")).toUpperCase()
    readonly property string labelEnd: Qt.formatTime(now, "mm")

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation
    toolTipMainText: now.toLocaleDateString(Qt.locale(), "dddd d MMMM yyyy")
    toolTipSubText: Qt.formatTime(now, "HH:mm")

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.now = new Date()
    }

    fullRepresentation: Item {
        Layout.minimumWidth: clockRow.implicitWidth + 32
        Layout.preferredWidth: Layout.minimumWidth
        Layout.fillHeight: true

        component ClockText: Text {
            color: "#F2F2F2"
            font.family: "Doto"
            font.weight: Font.Black
            font.pixelSize: 15
            font.letterSpacing: 0.6
            // Rendu Qt en niveaux de gris : pas de franges colorées sur les points (lissage sous-pixel)
            renderType: Text.QtRendering
            font.hintingPreference: Font.PreferNoHinting
        }

        FontMetrics {
            id: fm
            font.family: "Doto"
            font.weight: Font.Black
            font.pixelSize: 15
        }

        Row {
            id: clockRow
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            anchors.rightMargin: 14
            spacing: 0

            ClockText { id: startText; text: root.labelStart }

            // Les deux points de l'heure, en rouge (comme l'horloge du bureau)
            Item {
                width: 9
                height: startText.height
                Repeater {
                    model: 2
                    Rectangle {
                        required property int index
                        // Centrés sur les chiffres : milieu de leur contour réel, mesuré depuis la ligne de base
                        readonly property rect digits: fm.tightBoundingRect("0123456789")
                        readonly property real mid: fm.ascent + digits.y + digits.height / 2
                        x: (parent.width - width) / 2
                        y: mid + (index === 0 ? -3.2 : 3.2) - height / 2
                        width: 3
                        height: 3
                        radius: 1.5
                        antialiasing: true
                        color: "#E3242B"
                    }
                }
            }

            ClockText { text: root.labelEnd }
        }
    }
}
