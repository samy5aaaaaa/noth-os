pragma ComponentBehavior: Bound

/*
 * Noth OS — Icônes de la barre du haut : Wi-Fi, recherche, batterie (comme la maquette)
 *  - Wi-Fi : état réel (nmcli) ; clic : réglages réseau
 *  - Recherche : ouvre le lanceur Noth OS (KRunner s'il manque)
 *  - Batterie : niveau réel ; clic : réglages d'énergie
 */
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root

    property bool wifiOn: true
    property bool online: true
    readonly property var battery: pmSource.data["Battery"] || ({})
    readonly property bool hasBattery: battery["Has Battery"] === true
    readonly property int percent: hasBattery ? Number(battery["Percent"] || 0) : 100

    function run(cmd) {
        executable.connectSource(cmd);
    }

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    P5Support.DataSource {
        id: pmSource
        engine: "powermanagement"
        connectedSources: ["Battery"]
        interval: 30000
    }

    P5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            if (source.indexOf("nmcli -t -f WIFI,STATE") === 0) {
                const p = (data["stdout"] || "").trim().split(":");
                root.wifiOn = p[0] === "enabled";
                root.online = (p[1] || "").indexOf("connected") === 0;
            }
            disconnectSource(source);
        }
    }

    Timer {
        interval: 10000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.run("nmcli -t -f WIFI,STATE general")
    }

    component Glyph: Shape {
        id: glyph
        property string d
        property real w: 16
        property real h: 16
        property real vw: 24
        property real vh: 24
        property real stroke: 2
        width: w
        height: h
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            scale: Qt.size(glyph.w / glyph.vw, glyph.h / glyph.vh)
            fillColor: "transparent"
            strokeColor: "#E6E6E6"
            strokeWidth: glyph.stroke
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: glyph.d }
        }
    }

    fullRepresentation: Item {
        Layout.minimumWidth: icons.implicitWidth + 18
        Layout.preferredWidth: Layout.minimumWidth
        Layout.fillHeight: true

        Row {
            id: icons
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            spacing: 18

            // Wi-Fi
            Item {
                width: 16
                height: 16
                anchors.verticalCenter: parent.verticalCenter
                opacity: root.wifiOn && root.online ? 1 : 0.45
                Glyph { d: "M2 9a15 15 0 0 1 20 0M5.5 12.5a10 10 0 0 1 13 0M9 16a5 5 0 0 1 6 0" }
                Rectangle { x: 16 * 12 / 24 - 1; y: 16 * 19.5 / 24 - 1; width: 2; height: 2; radius: 1; color: "#E6E6E6" }
                MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: root.run("systemsettings kcm_networkmanagement") }
            }

            // Recherche
            Item {
                width: 16
                height: 16
                anchors.verticalCenter: parent.verticalCenter
                Glyph { d: "M4 11a7 7 0 1 0 14 0a7 7 0 1 0-14 0M20 20l-3.5-3.5" }
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -6
                    onClicked: root.run("if [ -x \"$HOME/.local/bin/noth-launcher\" ]; then \"$HOME/.local/bin/noth-launcher\"; else gdbus call --session --dest org.kde.krunner --object-path /App --method org.kde.krunner.App.display; fi")
                }
            }

            // Batterie
            Item {
                width: 24
                height: 14
                anchors.verticalCenter: parent.verticalCenter
                Glyph { w: 24; h: 14; vw: 26; vh: 14; stroke: 1.6; d: "M4.5 1h14a3.5 3.5 0 0 1 3.5 3.5v5a3.5 3.5 0 0 1-3.5 3.5h-14A3.5 3.5 0 0 1 1 9.5v-5A3.5 3.5 0 0 1 4.5 1zM24.5 5v4" }
                Rectangle {
                    x: 3.5 * 24 / 26
                    y: 3.5
                    height: 7
                    radius: 1.5
                    width: Math.max(1.5, 13 * 24 / 26 * root.percent / 100)
                    color: root.hasBattery && root.percent <= 20 ? "#E3242B" : "#E6E6E6"
                }
                MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: root.run("systemsettings kcm_powerdevilprofilesconfig") }
            }
        }
    }
}
