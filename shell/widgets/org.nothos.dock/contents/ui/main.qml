pragma ComponentBehavior: Bound

/*
 * Noth OS — Dock façon macOS
 *  - applications épinglées + applications ouvertes (TaskManager de Plasma)
 *  - grossissement en vague sous la souris
 *  - point sous les applications ouvertes, rebond pendant le lancement
 *  - clic : ouvrir / passer au premier plan / réduire ; clic milieu : nouvelle fenêtre
 *  - clic droit : épingler, désépingler, nouvelle fenêtre, fermer
 *  - corbeille au bout
 */
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager

PlasmoidItem {
    id: root

    // Charte Noth OS
    readonly property color ink: "#F2F2F2"
    readonly property color accent: "#E3242B"

    // Géométrie (maquette) : verre arrondi de 24 px, 14 px au-dessus du bord de l'écran,
    // marges 10 px en haut et 18 px en bas (point des applis ouvertes). Les icônes grossies
    // dépassent au-dessus du verre, comme sur macOS (le panneau est plus haut que le verre).
    readonly property real maxScale: Plasmoid.configuration.magnification ? 1.4 : 1.0
    readonly property real glassBottom: 14
    readonly property real padTop: 10
    readonly property real padBottom: 18
    readonly property real padSide: 14
    readonly property real dotZone: glassBottom + padBottom
    readonly property real baseSize: Math.max(24, Math.min(54, Math.floor((height - glassBottom - padTop - padBottom) / maxScale)))
    readonly property real gap: 10
    readonly property int count: repeaterRef ? repeaterRef.count : 0
    readonly property real trashWidth: 1 + gap + baseSize
    // largeur au repos de toutes les icônes + séparateur + corbeille
    readonly property real restWidth: count * (baseSize + gap) + trashWidth
    property real areaWidth: 0
    // Survol : position brute de la souris, puis position lissée et intensité animée
    // (le grossissement apparaît / disparaît en douceur au lieu de sauter)
    property real hoverX: -1
    property real smoothX: 0
    property real intensity: hoverX >= 0 ? 1 : 0
    onHoverXChanged: if (hoverX >= 0) smoothX = hoverX
    Behavior on smoothX {
        // pas d'animation à l'entrée dans le dock : la vague naît directement sous la souris
        enabled: root.intensity > 0.05
        NumberAnimation { duration: 100; easing.type: Easing.OutQuad }
    }
    Behavior on intensity {
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }
    property Repeater repeaterRef: null

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    TaskManager.VirtualDesktopInfo { id: virtualDesktopInfo }
    TaskManager.ActivityInfo { id: activityInfo }

    TaskManager.TasksModel {
        id: tasksModel

        virtualDesktop: virtualDesktopInfo.currentDesktop
        activity: activityInfo.currentActivity
        screenGeometry: Plasmoid.containment.screenGeometry

        filterByVirtualDesktop: true
        filterByActivity: true
        filterByScreen: false
        filterNotMinimized: false

        groupMode: TaskManager.TasksModel.GroupApplications
        groupInline: false
        separateLaunchers: false
        launchInPlace: true
        hideActivatedLaunchers: true
        sortMode: TaskManager.TasksModel.SortManual

        launcherList: Plasmoid.configuration.launchers
        onLauncherListChanged: {
            if (Plasmoid.configuration.launchers.join("|") !== launcherList.join("|"))
                Plasmoid.configuration.launchers = launcherList;
        }
    }

    // Tuiles comme dans la maquette : blanc (Fichiers, Réglages), rouge (Musique),
    // noir (Terminal), verre (le reste). Applications inconnues : leur icône dans une tuile de verre.
    readonly property var glassBg: Qt.rgba(1, 1, 1, 0.08)
    function styleFor(appId) {
        const id = (appId || "").toLowerCase();
        const has = k => id.indexOf(k) !== -1;
        if (has("dolphin") || has("nautilus") || has("files"))
            return { bg: "#F2F2F2", fg: "#0C0C0C", border: false, d: "M3 6.5A1.5 1.5 0 0 1 4.5 5H9l2 2.5h8.5A1.5 1.5 0 0 1 21 9v9.5a1.5 1.5 0 0 1-1.5 1.5h-15A1.5 1.5 0 0 1 3 18.5z" };
        if (has("systemsettings") || has("settings"))
            return { bg: "#F2F2F2", fg: "#0C0C0C", border: false, d: "M9 12a3 3 0 1 0 6 0a3 3 0 1 0-6 0M12 2v3M12 19v3M2 12h3M19 12h3M4.9 4.9 7 7M17 17l2.1 2.1M4.9 19.1 7 17M17 7l2.1-2.1" };
        if (has("elisa") || has("spotify") || has("music") || has("rhythmbox") || has("amarok"))
            return { bg: root.accent, fg: "#FFFFFF", border: false, d: "M9 18V5l11-2v13M3 18a3 3 0 1 0 6 0a3 3 0 1 0-6 0M14 16a3 3 0 1 0 6 0a3 3 0 1 0-6 0" };
        if (has("konsole") || has("terminal") || has("kitty") || has("alacritty"))
            return { bg: "#0C0C0C", fg: "#F2F2F2", border: true, d: "m5 8 4 4-4 4M12 17h7" };
        if (has("firefox") || has("chrom") || has("browser") || has("brave") || has("epiphany") || has("falkon"))
            return { bg: root.glassBg, fg: "#F2F2F2", border: true, d: "M3 12a9 9 0 1 0 18 0a9 9 0 1 0-18 0M3 12h18M12 3c2.5 2.8 2.5 15.2 0 18M12 3c-2.5 2.8-2.5 15.2 0 18" };
        if (has("kate") || has("kwrite") || has("notes") || has("marknote") || has("gedit"))
            return { bg: root.glassBg, fg: "#F2F2F2", border: true, d: "M7 3h10a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2zM9 8h6M9 12h6M9 16h3" };
        if (has("kamoso") || has("camera") || has("snapshot") || has("cheese"))
            return { bg: root.glassBg, fg: "#F2F2F2", border: true, d: "M4 8h3l2-3h6l2 3h3v11H4zM8.5 13a3.5 3.5 0 1 0 7 0a3.5 3.5 0 1 0-7 0" };
        if (has("discover"))
            return { bg: root.glassBg, fg: "#F2F2F2", border: true, d: "M5 8h14l-1 12H6zM9 8V6a3 3 0 0 1 6 0v2" };
        // Même dessin que leur icône Noth OS (tools/gen_icons.py)
        if (has("gwenview") || has("image") || has("photo"))
            return { bg: root.glassBg, fg: "#F2F2F2", border: true, d: "M4 5h16v14H4zM4 16l5-5 4 4 2.5-2.5L20 17" };
        if (has("filelight"))
            return { bg: root.glassBg, fg: "#F2F2F2", border: true, d: "M4 12a8 8 0 1 0 16 0a8 8 0 1 0-16 0M12 4v8l6.5 4.5" };
        if (id === "ark" || has("org.kde.ark") || has("archiv"))
            return { bg: root.glassBg, fg: "#F2F2F2", border: true, d: "M4 8h16v12H4zM3 4h18v4H3zM10 12h4" };
        if (has("okular") || has("pdf"))
            return { bg: "#F2F2F2", fg: "#0C0C0C", border: false, d: "M7 3h10a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2zM9 8h6M9 12h6M9 16h3" };
        if (has("spectacle") || has("screenshot"))
            return { bg: root.glassBg, fg: "#F2F2F2", border: true, d: "M7 3v14h14M3 7h14v14" };
        if (has("kcalc") || has("calculator") || has("kalk"))
            return { bg: root.glassBg, fg: "#F2F2F2", border: true, d: "M6 3h12v18H6zM9 7h6M9 12h.01M12 12h.01M15 12h.01M9 16h.01M12 16h.01M15 16h.01" };
        if (has("kdeconnect"))
            return { bg: root.glassBg, fg: "#F2F2F2", border: true, d: "M8 2h8a2 2 0 0 1 2 2v16a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2zM11 18h2" };
        if (has("systemmonitor") || has("ksysguard") || has("system-monitor"))
            return { bg: root.glassBg, fg: "#F2F2F2", border: true, d: "M3 12h4l3-7 4 14 3-7h4" };
        if (has("kinfocenter"))
            return { bg: root.glassBg, fg: "#F2F2F2", border: true, d: "M3 12a9 9 0 1 0 18 0a9 9 0 1 0-18 0M12 11v6" };
        if (has("khelpcenter") || has("help"))
            return { bg: root.glassBg, fg: "#F2F2F2", border: true, d: "M3 12a9 9 0 1 0 18 0a9 9 0 1 0-18 0M9.5 9.5a2.5 2.5 0 1 1 3.5 2.3c-.7.3-1 .9-1 1.7" };
        if (has("dragon") || has("haruna") || has("vlc") || has("video"))
            return { bg: root.glassBg, fg: "#F2F2F2", border: true, d: "M3 6h13v12H3zM16 10l5-3v10l-5-3" };
        if (has("partitionmanager") || has("disks"))
            return { bg: root.glassBg, fg: "#F2F2F2", border: true, d: "M3 13l2.5-8h13L21 13v6H3zM3 13h18" };
        return null;
    }

    component Tile: Rectangle {
        id: tile
        property var style: null
        property var fallbackIcon
        property bool hovered: false
        radius: width * 0.31
        antialiasing: true
        smooth: true
        color: style ? style.bg : root.glassBg
        border.width: !style || style.border ? 1 : 0
        border.color: Qt.rgba(1, 1, 1, 0.14)

        Shape {
            visible: tile.style !== null
            anchors.centerIn: parent
            width: tile.width * 0.48
            height: width
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                scale: Qt.size(tile.width * 0.48 / 24, tile.width * 0.48 / 24)   // constant (tile drawn at base size)
                fillColor: "transparent"
                strokeColor: tile.style ? tile.style.fg : "#F2F2F2"
                strokeWidth: 1.8
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                PathSvg { path: tile.style ? tile.style.d : "" }
            }
        }
        Kirigami.Icon {
            visible: tile.style === null
            anchors.centerIn: parent
            width: tile.width * 0.62
            height: width
            source: tile.fallbackIcon
            active: tile.hovered
        }
    }

    // Taille d'une icône selon la distance à la souris, calculée sur la position au repos
    // (centre = position horizontale du centre de l'icône quand rien n'est grossi)
    function sizeAt(center) {
        if (intensity <= 0.001 || maxScale <= 1.0)
            return baseSize;
        const d = (smoothX - center) / (baseSize * 1.25);
        return baseSize * (1 + (maxScale - 1) * intensity * Math.exp(-d * d));
    }
    function restStart() {
        return (areaWidth - restWidth) / 2;
    }
    function sizeFor(i) {
        return sizeAt(restStart() + i * (baseSize + gap) + baseSize / 2);
    }
    function trashSize() {
        return sizeAt(restStart() + count * (baseSize + gap) + 1 + gap + baseSize / 2);
    }

    fullRepresentation: Item {
        id: dockArea

        readonly property real headroom: root.baseSize * (root.maxScale - 1) * 2
        Layout.minimumWidth: root.restWidth + headroom + root.padSide * 2 + 8
        Layout.preferredWidth: Layout.minimumWidth
        Layout.maximumWidth: Layout.minimumWidth
        Layout.fillHeight: true
        onWidthChanged: root.areaWidth = width
        Component.onCompleted: {
            root.areaWidth = width;
            root.repeaterRef = tasksRepeater;
        }

        // Une seule zone de survol pour tout le dock, en coordonnées fixes
        HoverHandler {
            id: dockHover
            onPointChanged: root.hoverX = hovered ? point.position.x : -1
            onHoveredChanged: if (!hovered) root.hoverX = -1
        }

        // Verre du dock (maquette : rgba(40,40,40,0.4), bordure blanche 14 %, rayon 24)
        Rectangle {
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.glassBottom
            anchors.horizontalCenter: row.horizontalCenter
            width: row.width + root.padSide * 2
            height: root.baseSize + root.padTop + root.padBottom
            radius: 24
            color: Qt.rgba(40 / 255, 40 / 255, 40 / 255, 0.40)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.14)
        }

        Row {
            id: row
            // La rangée est centrée : quand elle bouge, toutes les icônes bougent
            onXChanged: republishAll.restart()
            onYChanged: republishAll.restart()
            Timer {
                id: republishAll
                interval: 200
                onTriggered: {
                    for (let i = 0; i < tasksRepeater.count; ++i) {
                        const it = tasksRepeater.itemAt(i);
                        if (it)
                            it.publishGeometry();
                    }
                }
            }
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.dotZone
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: root.gap

            Repeater {
                id: tasksRepeater
                model: tasksModel

                delegate: Item {
                    id: task

                    required property int index
                    required property var model

                    readonly property real size: root.sizeFor(index)
                    readonly property bool isLauncher: model.IsLauncher === true
                    readonly property bool isStartup: model.IsStartup === true
                    property real bounce: 0

                    width: size
                    height: size
                    anchors.bottom: parent.bottom


                    function modelIndex() {
                        return tasksModel.makeModelIndex(index);
                    }

                    // Indique à KWin où se trouve l'icône : la fenêtre réduite « tombe » dedans
                    // (effet génie) et en ressort quand on la rouvre.
                    function publishGeometry() {
                        if (isLauncher || !task.Window.window)
                            return;
                        // Plasma ≤ 6.8 : (index, rectangle, icône) ; le rectangle n'est pas utilisé,
                        // KDE recalcule la position à partir de l'icône. Versions suivantes : (index, icône).
                        const p = task.mapToGlobal(0, 0);
                        const r = Qt.rect(Math.round(p.x), Math.round(p.y), Math.round(width), Math.round(height));
                        try {
                            tasksModel.requestPublishDelegateGeometry(modelIndex(), r, task);
                        } catch (e) {
                            tasksModel.requestPublishDelegateGeometry(modelIndex(), task);
                        }
                    }
                    Timer {
                        id: publishTimer
                        interval: 150
                        onTriggered: task.publishGeometry()
                    }
                    onXChanged: publishTimer.restart()
                    onWidthChanged: publishTimer.restart()
                    onIsLauncherChanged: publishTimer.restart()
                    Component.onCompleted: publishTimer.restart()

                    Tile {
                        width: root.baseSize
                        height: root.baseSize
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: task.bounce
                        scale: task.size / root.baseSize
                        transformOrigin: Item.Bottom
                        style: root.styleFor(task.model.AppId)
                        fallbackIcon: task.model.decoration
                        hovered: mouse.containsMouse
                    }

                    // Point sous les applications ouvertes
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.bottom
                        anchors.topMargin: 4
                        width: 5
                        height: 5
                        radius: 2.5
                        color: task.model.IsActive === true ? root.ink : Qt.rgba(1, 1, 1, 0.7)
                        visible: !task.isLauncher
                    }

                    // Rebond pendant le lancement
                    SequentialAnimation {
                        running: task.isStartup
                        loops: Animation.Infinite
                        alwaysRunToEnd: true
                        NumberAnimation { target: task; property: "bounce"; to: root.baseSize * 0.45; duration: 260; easing.type: Easing.OutQuad }
                        NumberAnimation { target: task; property: "bounce"; to: 0; duration: 260; easing.type: Easing.InQuad }
                    }

                    PlasmaCore.ToolTipArea {
                        anchors.fill: parent
                        mainText: task.model.AppName || task.model.display || ""
                        location: Plasmoid.location
                    }

                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                        onClicked: m => {
                            const idx = task.modelIndex();
                            if (m.button === Qt.MiddleButton) {
                                tasksModel.requestNewInstance(idx);
                            } else if (m.button === Qt.RightButton) {
                                contextMenu.openRelative();
                            } else if (task.isLauncher) {
                                tasksModel.requestActivate(idx);
                            } else if (task.model.IsActive === true) {
                                tasksModel.requestToggleMinimized(idx);
                            } else {
                                tasksModel.requestActivate(idx);
                            }
                        }
                    }

                    PlasmaExtras.Menu {
                        id: contextMenu
                        visualParent: task
                        placement: PlasmaExtras.Menu.TopPosedLeftAlignedPopup

                        PlasmaExtras.MenuItem {
                            text: task.isLauncher || tasksModel.launcherPosition(task.model.LauncherUrlWithoutIcon) !== -1
                                  ? "Retirer du dock" : "Garder dans le dock"
                            icon: "window-pin"
                            onClicked: {
                                const url = task.model.LauncherUrlWithoutIcon;
                                if (tasksModel.launcherPosition(url) !== -1)
                                    tasksModel.requestRemoveLauncher(url);
                                else
                                    tasksModel.requestAddLauncher(url);
                            }
                        }
                        PlasmaExtras.MenuItem {
                            text: "Nouvelle fenêtre"
                            icon: "window-new"
                            onClicked: tasksModel.requestNewInstance(task.modelIndex())
                        }
                        PlasmaExtras.MenuItem {
                            visible: !task.isLauncher
                            text: "Quitter"
                            icon: "window-close"
                            onClicked: tasksModel.requestClose(task.modelIndex())
                        }
                    }
                }
            }

            // Séparateur + corbeille
            Rectangle {
                width: 1
                height: root.baseSize * 0.75
                anchors.bottom: parent.bottom
                anchors.bottomMargin: root.baseSize * 0.125
                color: Qt.rgba(1, 1, 1, 0.2)
            }

            Item {
                id: trash
                readonly property real size: root.trashSize()
                width: size
                height: size
                anchors.bottom: parent.bottom

                Tile {
                    width: root.baseSize
                    height: root.baseSize
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    scale: trash.size / root.baseSize
                    transformOrigin: Item.Bottom
                    style: ({ bg: root.glassBg, fg: "#F2F2F2", border: true, d: "M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13" })
                }

                PlasmaCore.ToolTipArea {
                    anchors.fill: parent
                    mainText: "Corbeille"
                    location: Plasmoid.location
                }

                MouseArea {
                    id: trashMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: Qt.openUrlExternally("trash:/")
                }
            }
        }

    }
}
