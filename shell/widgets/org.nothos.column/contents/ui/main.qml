/*
 * Noth OS — Colonne de widgets du bureau
 * Reproduit exactement les colonnes de la maquette (largeur 300, écart 14 px) et les met
 * à l'échelle quand l'écran est plus petit que 1440 × 900, sans jamais les déformer.
 *  - side = "left"  : horloge, météo + batterie, musique, téléphone
 *  - side = "right" : réglages rapides, agenda, écouteurs (alignée à droite)
 */
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root

    readonly property bool isRight: Plasmoid.configuration.side === "right"
    // Hauteur de la colonne de gauche dans la maquette (62 → 774) : même échelle pour les deux colonnes
    readonly property real designHeight: 712
    readonly property real designWidth: 300

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    // --- Remise en place automatique -----------------------------------------------------------
    // Plasma retient une position par résolution d'écran : quand la résolution change (fenêtre de la VM,
    // autre écran…), il déplace les widgets comme il peut et les colonnes se chevauchent ou sortent
    // de l'écran. Chaque colonne vérifie sa place et, si elle est fausse, demande à noth-style de
    // reposer les deux colonnes (32 px des bords, sous la barre du haut).
    P5Support.DataSource {
        id: shell
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => disconnectSource(source)
    }

    function checkPlace() {
        const item = root.fullRepresentationItem;
        if (!item || !item.Window.window)
            return;
        const p = item.mapToItem(null, 0, 0);
        const W = item.Window.window.width, H = item.Window.window.height;
        if (W < 400 || H < 300)
            return;
        const right = p.x + item.width;
        const wrong = p.x < -2 || right > W + 2 || p.y < -2 || p.y + item.height > H + 2
            || (root.isRight ? right < W - 110 : p.x > 110);
        if (wrong)
            shell.connectSource('"$HOME/.local/bin/noth-style" relayout ' + Math.round(W) + " " + Math.round(H));
    }

    Timer {
        id: placeTimer
        interval: 4000
        onTriggered: root.checkPlace()
    }
    Connections {
        target: root.fullRepresentationItem
        ignoreUnknownSignals: true
        function onXChanged() { placeTimer.restart(); }
        function onYChanged() { placeTimer.restart(); }
        function onWidthChanged() { placeTimer.restart(); }
        function onHeightChanged() { placeTimer.restart(); }
    }
    Connections {
        target: root.fullRepresentationItem ? root.fullRepresentationItem.Window.window : null
        ignoreUnknownSignals: true
        function onWidthChanged() { placeTimer.restart(); }
        function onHeightChanged() { placeTimer.restart(); }
    }
    Component.onCompleted: placeTimer.start()

    Component {
        id: leftColumn
        Column {
            spacing: 14
            DotClockCard { width: 300; height: 155 }
            Row {
                spacing: 14
                WeatherCard {
                    width: 143
                    height: 143
                    city: Plasmoid.configuration.city
                    latitude: Plasmoid.configuration.latitude
                    longitude: Plasmoid.configuration.longitude
                }
                BatteryCard { width: 143; height: 143 }
            }
            MusicCard { width: 300; height: 164 }
            PhoneCard { width: 300; height: 208 }
        }
    }

    Component {
        id: rightColumn
        Column {
            spacing: 14
            QuickSettingsCard { width: 300; height: 251 }
            AgendaCard { width: 300; height: 89 }
            EarbudsCard { width: 300; height: 278 }
        }
    }

    fullRepresentation: Item {
        id: area
        Layout.minimumWidth: 150
        Layout.minimumHeight: 300
        Layout.preferredWidth: root.designWidth
        Layout.preferredHeight: root.designHeight

        readonly property real s: Math.min(1, width / root.designWidth, height / root.designHeight)

        Loader {
            width: root.designWidth
            height: root.designHeight
            scale: area.s
            transformOrigin: Item.TopLeft
            x: root.isRight ? area.width - root.designWidth * area.s : 0
            sourceComponent: root.isRight ? rightColumn : leftColumn
        }
    }
}
