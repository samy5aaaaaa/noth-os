/*
 * Noth OS — Logo à points (barre du haut) avec le menu système, comme le menu Pomme de macOS
 */
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root

    function run(cmd) {
        executable.connectSource(cmd);
    }
    function logout(method) {
        run("gdbus call --session --dest org.kde.LogoutPrompt --object-path /LogoutPrompt --method org.kde.LogoutPrompt." + method);
    }

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    P5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []
        onNewData: source => disconnectSource(source)
    }

    fullRepresentation: Item {
        Layout.minimumWidth: 36
        Layout.preferredWidth: 36
        Layout.fillHeight: true

        // Logo : 8 points blancs autour d'un point rouge (18 px, comme la maquette)
        Item {
            id: logo
            width: 18
            height: 18
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: 14
            opacity: area.containsMouse ? 1 : 0.92

            Repeater {
                model: [[3, 3], [9, 3], [15, 3], [3, 9], [15, 9], [3, 15], [9, 15], [15, 15]]
                delegate: Rectangle {
                    required property var modelData
                    x: modelData[0] - 1.5
                    y: modelData[1] - 1.5
                    width: 3
                    height: 3
                    radius: 1.5
                    antialiasing: true
                    color: "#F2F2F2"
                }
            }
            Rectangle { x: 9 - 1.7; y: 9 - 1.7; width: 3.4; height: 3.4; radius: 1.7; antialiasing: true; color: "#E3242B" }
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            onClicked: menu.openRelative()
        }

        PlasmaExtras.Menu {
            id: menu
            visualParent: logo
            placement: PlasmaExtras.Menu.BottomPosedLeftAlignedPopup

            PlasmaExtras.MenuItem {
                text: "À propos de Noth OS"
                icon: "help-about"
                onClicked: root.run("\"$HOME/.local/bin/noth-settings\" system")
            }
            PlasmaExtras.MenuItem { separator: true }
            PlasmaExtras.MenuItem {
                text: "Réglages du système…"
                icon: "configure"
                onClicked: root.run("\"$HOME/.local/bin/noth-settings\"")
            }
            PlasmaExtras.MenuItem {
                text: "Rechercher une application…"
                icon: "search"
                onClicked: root.run("if [ -x \"$HOME/.local/bin/noth-launcher\" ]; then \"$HOME/.local/bin/noth-launcher\"; else gdbus call --session --dest org.kde.krunner --object-path /App --method org.kde.krunner.App.display; fi")
            }
            PlasmaExtras.MenuItem { separator: true }
            PlasmaExtras.MenuItem {
                text: "Suspendre"
                icon: "system-suspend"
                onClicked: root.run("systemctl suspend")
            }
            PlasmaExtras.MenuItem {
                text: "Redémarrer…"
                icon: "system-reboot"
                onClicked: root.logout("promptReboot")
            }
            PlasmaExtras.MenuItem {
                text: "Éteindre…"
                icon: "system-shutdown"
                onClicked: root.logout("promptShutDown")
            }
            PlasmaExtras.MenuItem { separator: true }
            PlasmaExtras.MenuItem {
                text: "Verrouiller l’écran"
                icon: "system-lock-screen"
                onClicked: root.run("loginctl lock-session")
            }
            PlasmaExtras.MenuItem {
                text: "Se déconnecter…"
                icon: "system-log-out"
                onClicked: root.logout("promptLogout")
            }
        }
    }
}
