/*
    Noth OS — écran de verrouillage (maquette « Verrouillage »)

    Mise en page : date espacée, grande horloge à points (deux-points rouges), dernière notification
    du téléphone (contenu masqué), initiale de l'utilisateur, champ « Mot de passe » en pilule,
    liens « Veille · Redémarrer · Éteindre », Wi-Fi et batterie en haut à droite.

    La logique de déverrouillage (authentificateurs, délais PAM, mot de passe partagé entre écrans,
    déverrouillage sans mot de passe) est reprise telle quelle de Plasma 6.8 (org.kde.plasma.desktop).
    Les dimensions sont celles de la maquette (écran 1440 × 900), mises à l'échelle de l'écran.

    SPDX-FileCopyrightText: 2014 Aleix Pol Gonzalez <aleixpol@blue-systems.com>
    SPDX-FileCopyrightText: 2026 Kristen McWilliam <kristen@kde.org>
    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Window
import QtQuick.Effects
import QtQuick.Shapes

import org.kde.kscreenlocker as ScreenLocker
import org.kde.plasma.private.sessions
import org.kde.plasma.private.keyboardindicator as KeyboardIndicator
import org.kde.plasma.plasma5support as P5Support

Item {
    id: lockScreenUi

    // --- Logique de Plasma -------------------------------------------------
    // Un authentificateur sans saisie (empreinte, carte) ne demande rien : on saute l'écran « sans mot de passe »
    property bool expectingPrompt: false
    // Faut-il afficher le message de l'authentificateur
    property bool showPrompt: false
    // Le champ « Mot de passe » est-il utile pour l'authentificateur choisi
    property bool passwordInputVisible: true
    // Session sans mot de passe : un simple bouton « Déverrouiller »
    property bool noPasswordMode: false
    // Mot de passe envoyé et pas encore jugé par PAM. KDE ignore une réponse arrivée avant sa demande :
    // on le garde donc pour le renvoyer dès que PAM le demande, jusqu'au verdict (réussite ou échec).
    property string pendingPassword

    // Redémarrer / Éteindre demandent le mot de passe : action en attente (« reboot », « shutdown » ou « »)
    property string pendingAction: ""

    function askForAction(action) {
        pendingAction = pendingAction === action ? "" : action;
        root.notification = "";
        root.clearPassword();
        lockScreenRoot.uiVisible = true;
        passwordBox.forceActiveFocus();
    }

    function runPendingAction() {
        const action = pendingAction;
        // 0 = sans fenêtre de confirmation (elle resterait cachée derrière l'écran verrouillé)
        if (action === "reboot") {
            sessionManagement.requestReboot(0);
        } else if (action === "shutdown") {
            sessionManagement.requestShutdown(0);
        }
        // Filet de sécurité : si l'arrêt n'a pas lieu, la personne s'étant identifiée, on déverrouille
        actionFallback.start();
    }

    Timer {
        id: actionFallback
        interval: 20000
        onTriggered: Qt.quit()
    }

    // --- Charte Noth OS -----------------------------------------------------
    readonly property color accent: "#E3242B"
    readonly property color ink: "#F2F2F2"
    readonly property color dark: "#141414"
    readonly property string grotesk: "Space Grotesk"

    // Échelle : la maquette fait 1440 × 900 ; tout est placé dans ce repère puis agrandi ou réduit
    readonly property real s: Math.max(0.6, Math.min(1.6, Math.min(width / 1440, height / 900)))
    readonly property real oy: (height - 900 * s) / 2
    function px(v) { return v * s; }
    function cy(v) { return oy + v * s; }   // position verticale de la maquette → écran

    property date now: new Date()

    function handleMessage(msg) {
        if (!msg) {
            return;
        }
        if (!root.notification) {
            root.notification += msg;
        } else if (root.notification.includes(msg)) {
            root.notificationRepeated();
        } else {
            root.notification += "\n" + msg;
        }
        lockScreenRoot.uiVisible = true;
    }

    function startLogin() {
        const password = passwordBox.text;
        if (password.length === 0 && passwordInputVisible) {
            return;
        }
        lockScreenRoot.uiVisible = true;
        root.notification = "";
        pendingPassword = password;
        pendingTimeout.restart();
        // Envoi immédiat : accepté si PAM attend déjà le mot de passe (cas normal)…
        authenticator.respond(password);
        // …sinon il repartira tout seul dès que PAM le demandera (voir onPromptForSecretChanged)
        authenticator.startAuthenticating();
    }

    Timer {
        id: pendingTimeout
        // Filet de sécurité : sans verdict de PAM au bout de 15 s, on abandonne cet essai
        interval: 15000
        onTriggered: {
            if (lockScreenUi.pendingPassword.length > 0) {
                lockScreenUi.pendingPassword = "";
                lockScreenUi.handleMessage("Pas de réponse du système : réessaie");
                notificationRemoveTimer.restart();
                authenticator.startAuthenticating();
            }
        }
    }

    Connections {
        target: authenticator
        function onFailed(kind) {
            if (kind != 0) { // vient d'un authentificateur sans saisie
                return;
            }
            // Verdict : ce mot de passe ne doit pas être renvoyé à la prochaine demande
            lockScreenUi.pendingPassword = "";
            pendingTimeout.stop();
            lockScreenUi.handleMessage("Mot de passe incorrect");
            root.clearPassword();
            authenticator.startAuthenticating();
            notificationRemoveTimer.restart();
            shake.restart();
        }

        function onSucceeded() {
            lockScreenUi.pendingPassword = "";
            pendingTimeout.stop();
            // Arrête toutes les authentifications en cours (évite les délais d'attente)
            authenticator.stopAuthenticating();

            // Mot de passe demandé pour redémarrer / éteindre : on lance l'action au lieu de déverrouiller
            if (lockScreenUi.pendingAction !== "") {
                lockScreenUi.runPendingAction();
                return;
            }

            if (!lockScreenUi.expectingPrompt) {
                Qt.quit();
            }
            if (authenticator.hadPrompt) {
                Qt.quit();
            } else {
                lockScreenUi.noPasswordMode = true;
                unlockButton.forceActiveFocus();
            }
        }

        function onInfoMessageChanged() {
            lockScreenUi.handleMessage(authenticator.infoMessage);
        }

        function onErrorMessageChanged() {
            lockScreenUi.handleMessage(authenticator.errorMessage);
        }

        function onPromptChanged() {
            lockScreenUi.handleMessage(authenticator.prompt);
        }

        function onPromptForSecretChanged() {
            if (authenticator.promptForSecret === "") {
                return;
            }
            // PAM demande le mot de passe : s'il a déjà été tapé (envoyé trop tôt), on l'envoie maintenant
            if (lockScreenUi.pendingPassword.length > 0) {
                authenticator.respond(lockScreenUi.pendingPassword);
                return;
            }
            if (!lockScreenUi.noPasswordMode) {
                passwordBox.forceActiveFocus();
            }
            if (lockScreenUi.showPrompt) {
                lockScreenUi.handleMessage(authenticator.promptForSecret);
            }
        }

        function onNoninteractiveError(kind, failedAuthenticator) {
            lockScreenUi.handleMessage(failedAuthenticator.errorMessage);
            notificationRemoveTimer.restart();
        }
    }

    SessionManagement {
        id: sessionManagement
    }

    Connections {
        target: sessionManagement
        function onAboutToSuspend() {
            root.clearPassword();
        }
    }

    KeyboardIndicator.KeyState {
        id: capsLockState
        key: Qt.Key_CapsLock
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: lockScreenUi.now = new Date()
    }

    // --- Wi-Fi, batterie, notification du téléphone -------------------------
    property bool wifiOn: true
    property bool online: true
    readonly property var battery: pmSource.data["Battery"] || ({})
    readonly property bool hasBattery: battery["Has Battery"] === true
    readonly property int percent: Number(battery["Percent"] || 0)

    // Dernière notification du téléphone : [id, application, expéditeur, appareil]
    property var phoneNotif: null
    property var firstSeen: ({})
    readonly property string notifScript: decodeURIComponent(Qt.resolvedUrl("code/phone-notification.py").toString().replace("file://", ""))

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
            const out = (data["stdout"] || "").trim();
            if (source.indexOf("nmcli -t -f WIFI,STATE") === 0) {
                const p = out.split(":");
                lockScreenUi.wifiOn = p[0] === "enabled";
                lockScreenUi.online = (p[1] || "").indexOf("connected") === 0;
            } else if (source.indexOf("phone-notification.py") >= 0) {
                const f = out.split("\t");
                if (f.length >= 4 && f[0] !== "") {
                    if (!(f[0] in lockScreenUi.firstSeen)) {
                        const seen = lockScreenUi.firstSeen;
                        seen[f[0]] = Date.now();
                        lockScreenUi.firstSeen = seen;
                    }
                    lockScreenUi.phoneNotif = f;
                } else {
                    lockScreenUi.phoneNotif = null;
                }
            }
            disconnectSource(source);
        }
    }

    Timer {
        interval: 10000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            executable.connectSource("nmcli -t -f WIFI,STATE general");
            executable.connectSource("python3 -I '" + lockScreenUi.notifScript + "'");
        }
    }

    function since(id) {
        const t = firstSeen[id];
        if (!t) {
            return "";
        }
        const min = Math.floor((now.getTime() - t) / 60000);
        if (min < 1) {
            return "MAINTENANT";
        }
        if (min < 60) {
            return min + " MIN";
        }
        return Math.floor(min / 60) + " H";
    }

    // --- Petits composants ---------------------------------------------------
    component Glyph: Shape {
        id: glyph
        property string d
        property real size: 16
        property color color: lockScreenUi.ink
        property real stroke: 2
        width: size
        height: size
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            scale: Qt.size(glyph.size / 24, glyph.size / 24)
            fillColor: "transparent"
            strokeColor: glyph.color
            strokeWidth: glyph.stroke
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: glyph.d }
        }
    }

    component FooterLink: Text {
        id: link
        signal activated()
        property bool selected: false
        color: selected ? lockScreenUi.accent : (linkArea.containsMouse ? lockScreenUi.ink : "#A5A5A5")
        font.family: lockScreenUi.grotesk
        font.pixelSize: lockScreenUi.px(12.5)
        font.letterSpacing: lockScreenUi.px(1.6)
        renderType: Text.QtRendering
        Behavior on color { ColorAnimation { duration: 120 } }
        MouseArea {
            id: linkArea
            anchors.fill: parent
            anchors.margins: -lockScreenUi.px(8)
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: link.activated()
        }
    }

    // Flou du fond d'écran derrière un élément en verre fumé (comme « backdrop-filter: blur(20px) »)
    component GlassBlur: Item {
        id: glass
        required property Item target
        parent: target.parent
        x: target.x
        y: target.y
        width: target.width
        height: target.height
        z: target.z - 0.1
        readonly property point origin: target.parent ? target.parent.mapToItem(wallpaperHolder, target.x, target.y) : Qt.point(0, 0)

        ShaderEffectSource {
            id: glassSource
            anchors.fill: parent
            sourceItem: wallpaperHolder
            sourceRect: Qt.rect(glass.origin.x, glass.origin.y, glass.width, glass.height)
            visible: false
        }
        Rectangle {
            id: glassMask
            anchors.fill: parent
            radius: glass.target.radius
            visible: false
            layer.enabled: true
        }
        MultiEffect {
            anchors.fill: parent
            source: glassSource
            blurEnabled: true
            blur: 1.0
            blurMax: 40
            saturation: 0.5
            maskEnabled: true
            maskSource: glassMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }
    }

    component Sep: Rectangle {
        width: lockScreenUi.px(2.5)
        height: width
        radius: width / 2
        color: "#5A5A5A"
    }

    // --- Écran ----------------------------------------------------------------
    MouseArea {
        id: lockScreenRoot

        property bool uiVisible: false
        property bool seenPositionChange: false
        property bool blockUI: passwordBox.text.length > 0 || lockScreenUi.pendingPassword.length > 0

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: uiVisible ? Qt.ArrowCursor : Qt.BlankCursor
        drag.filterChildren: true
        onPressed: uiVisible = true
        onPositionChanged: {
            uiVisible = seenPositionChange;
            seenPositionChange = true;
        }
        onUiVisibleChanged: {
            if (uiVisible) {
                Window.window.requestActivate();
                if (!lockScreenUi.noPasswordMode) {
                    passwordBox.forceActiveFocus();
                }
            }
            if (blockUI) {
                fadeoutTimer.running = false;
            } else if (uiVisible) {
                fadeoutTimer.restart();
            }
            // L'authentification n'est jamais arrêtée à l'inactivité : la relancer prendrait du temps
            // (KDE redémarre alors son vérificateur) et le premier mot de passe tapé serait perdu
            if (uiVisible) {
                authenticator.startAuthenticating();
            }
        }

        Timer { // garde l'authentification active tant que l'écran est verrouillé (sans effet si elle tourne déjà)
            interval: 1000
            running: !authenticator.unlocked
            repeat: true
            triggeredOnStart: true
            onTriggered: authenticator.startAuthenticating()
        }

        onBlockUIChanged: {
            if (blockUI) {
                fadeoutTimer.running = false;
                uiVisible = true;
            } else {
                fadeoutTimer.restart();
            }
        }

        ScreenLocker.ActiveScreenMonitor {
            lockscreenState: ScreenLocker.LockscreenState
            window: lockScreenRoot.Window.window
            onActiveChanged: {
                if (!active) {
                    lockScreenRoot.uiVisible = false;
                }
            }
        }

        Keys.onEscapePressed: {
            // Échap : annule une demande de redémarrage / d'arrêt, sinon kscreenlocker éteint l'écran
            if (lockScreenUi.pendingAction !== "") {
                lockScreenUi.pendingAction = "";
                root.clearPassword();
                return;
            }
            if (uiVisible) {
                uiVisible = false;
                root.clearPassword();
            }
        }
        Keys.onPressed: event => {
            uiVisible = true;
            event.accepted = false;
        }

        Timer {
            id: fadeoutTimer
            interval: 10000
            onTriggered: {
                if (!lockScreenRoot.blockUI) {
                    lockScreenRoot.uiVisible = false;
                }
            }
        }
        Timer {
            id: notificationRemoveTimer
            interval: 3000
            onTriggered: root.notification = ""
        }

        // Fond d'écran : celui de Noth OS (points + halo rouge), lu dans le dossier où install.sh l'installe
        // (~/.local/share/wallpapers/NothOS). On ne passe pas par l'élément « wallpaper » de kscreenlocker :
        // il n'est pas affiché de façon fiable hors du thème Breeze.
        Rectangle {
            id: wallpaperHolder
            anchors.fill: parent
            color: "#0C0C0C"

            Image {
                anchors.fill: parent
                // Fond choisi dans Réglages (« Aussi pour l'écran de verrouillage ») : ~/.local/share/noth-os/lock-wallpaper ;
                // s'il n'existe pas, le fond Noth OS (contents/lockscreen → … → ~/.local/share/wallpapers/NothOS)
                readonly property url custom: Qt.resolvedUrl("../../../../../noth-os/lock-wallpaper")
                readonly property url noth: Qt.resolvedUrl("../../../../../wallpapers/NothOS/contents/images/3840x2160.png")
                source: custom
                onStatusChanged: if (status === Image.Error && source !== noth) source = noth
                sourceSize: Qt.size(Math.max(1, parent.width * Screen.devicePixelRatio), Math.max(1, parent.height * Screen.devicePixelRatio))
                fillMode: Image.PreserveAspectCrop
                asynchronous: false
                cache: true
                smooth: true
            }
        }

        Item {
            id: stage
            anchors.fill: parent
            opacity: 0
            Component.onCompleted: opacity = 1
            Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

            // Wi-Fi et batterie
            Row {
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.topMargin: lockScreenUi.px(18)
                anchors.rightMargin: lockScreenUi.px(28)
                spacing: lockScreenUi.px(16)

                Item {
                    width: lockScreenUi.px(16)
                    height: lockScreenUi.px(16)
                    anchors.verticalCenter: parent.verticalCenter
                    opacity: lockScreenUi.wifiOn && lockScreenUi.online ? 1 : 0.4
                    Glyph {
                        size: parent.width
                        stroke: 2
                        d: "M2 9a15 15 0 0 1 20 0M5.5 12.5a10 10 0 0 1 13 0M9 16a5 5 0 0 1 6 0"
                    }
                    Rectangle {
                        x: parent.width * 12 / 24 - width / 2
                        y: parent.height * 19.5 / 24 - height / 2
                        width: lockScreenUi.px(2.2)
                        height: width
                        radius: width / 2
                        color: lockScreenUi.ink
                    }
                }
                Text {
                    visible: lockScreenUi.hasBattery
                    anchors.verticalCenter: parent.verticalCenter
                    text: lockScreenUi.percent + " %"
                    color: lockScreenUi.hasBattery && lockScreenUi.percent <= 20 ? lockScreenUi.accent : "#E6E6E6"
                    font.family: lockScreenUi.grotesk
                    font.pixelSize: lockScreenUi.px(13)
                    renderType: Text.QtRendering
                }
            }

            // Date
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: lockScreenUi.cy(130) - height / 2
                text: lockScreenUi.now.toLocaleDateString(Qt.locale(), "dddd d MMMM").toUpperCase()
                color: "#C8C8C8"
                font.family: lockScreenUi.grotesk
                font.pixelSize: lockScreenUi.px(15)
                font.letterSpacing: lockScreenUi.px(2.7)
                renderType: Text.QtRendering
            }

            // Grande horloge à points : chiffres 5 × 7, deux-points rouges, pas de 22 px
            DotClock {
                anchors.horizontalCenter: parent.horizontalCenter
                y: lockScreenUi.cy(161)
                pitch: lockScreenUi.px(22)
                dot: lockScreenUi.px(16.8)
                text: Qt.formatTime(lockScreenUi.now, "HHmm")
            }

            // Dernière notification du téléphone (contenu masqué)
            GlassBlur {
                target: notifCard
                visible: notifCard.visible
            }
            Rectangle {
                id: notifCard
                visible: lockScreenUi.phoneNotif !== null
                anchors.horizontalCenter: parent.horizontalCenter
                y: lockScreenUi.cy(410)
                width: lockScreenUi.px(400)
                height: lockScreenUi.px(79)
                radius: lockScreenUi.px(22)
                color: Qt.rgba(40 / 255, 40 / 255, 40 / 255, 0.4)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.14)

                Rectangle {
                    id: appIcon
                    x: lockScreenUi.px(16)
                    anchors.verticalCenter: parent.verticalCenter
                    width: lockScreenUi.px(38)
                    height: width
                    radius: lockScreenUi.px(12)
                    color: lockScreenUi.ink
                    Glyph {
                        anchors.centerIn: parent
                        size: lockScreenUi.px(18)
                        stroke: 2
                        color: lockScreenUi.dark
                        d: "M21 12a8 8 0 0 1-11.6 7.1L4 20l1-4.6A8 8 0 1 1 21 12z"
                    }
                }

                Text {
                    id: notifApp
                    x: lockScreenUi.px(66)
                    y: lockScreenUi.px(14)
                    width: notifTime.x - x - lockScreenUi.px(12)
                    elide: Text.ElideRight
                    text: lockScreenUi.phoneNotif
                          ? (lockScreenUi.phoneNotif[1] + " · " + lockScreenUi.phoneNotif[3]).toUpperCase() : ""
                    color: "#A8A8A8"
                    font.family: lockScreenUi.grotesk
                    font.pixelSize: lockScreenUi.px(11)
                    font.letterSpacing: lockScreenUi.px(0.88)
                    renderType: Text.QtRendering
                }
                Text {
                    id: notifTime
                    anchors.right: parent.right
                    anchors.rightMargin: lockScreenUi.px(16)
                    y: notifApp.y
                    text: lockScreenUi.phoneNotif ? lockScreenUi.since(lockScreenUi.phoneNotif[0]) : ""
                    color: "#A8A8A8"
                    font: notifApp.font
                    renderType: Text.QtRendering
                }
                Text {
                    id: notifTitle
                    x: notifApp.x
                    y: lockScreenUi.px(31)
                    width: parent.width - x - lockScreenUi.px(16)
                    elide: Text.ElideRight
                    text: lockScreenUi.phoneNotif ? lockScreenUi.phoneNotif[2] : ""
                    color: lockScreenUi.ink
                    font.family: lockScreenUi.grotesk
                    font.pixelSize: lockScreenUi.px(14)
                    font.weight: Font.DemiBold
                    renderType: Text.QtRendering
                }
                Text {
                    x: notifApp.x
                    y: lockScreenUi.px(49)
                    text: "Contenu masqué jusqu’au déverrouillage"
                    color: "#C8C8C8"
                    font.family: lockScreenUi.grotesk
                    font.pixelSize: lockScreenUi.px(13)
                    renderType: Text.QtRendering
                }
            }

            // Initiale de l'utilisateur (ou sa photo si elle existe)
            Rectangle {
                id: avatar
                anchors.horizontalCenter: parent.horizontalCenter
                y: lockScreenUi.cy(646) - height / 2
                width: lockScreenUi.px(72)
                height: width
                radius: width / 2
                color: lockScreenUi.ink

                Text {
                    anchors.centerIn: parent
                    visible: userImage.status !== Image.Ready
                    text: (kscreenlocker_userName || "?").charAt(0).toUpperCase()
                    color: "#0C0C0C"
                    font.family: "Doto"
                    font.pixelSize: lockScreenUi.px(32)
                    font.weight: Font.Black
                    renderType: Text.QtRendering
                }
                Image {
                    id: userImage
                    visible: false
                    source: kscreenlocker_userImage !== ""
                            ? "file://" + kscreenlocker_userImage.split("/").map(encodeURIComponent).join("/") : ""
                    cache: false
                }
                // Photo découpée en rond et recadrée au centre
                Canvas {
                    id: photo
                    anchors.fill: parent
                    visible: userImage.status === Image.Ready
                    property string loaded: ""
                    Connections {
                        target: userImage
                        function onStatusChanged() {
                            if (userImage.status === Image.Ready) {
                                photo.loaded = userImage.source.toString();
                                photo.loadImage(photo.loaded);
                            }
                        }
                    }
                    onImageLoaded: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.reset();
                        if (loaded === "" || !isImageLoaded(loaded)) return;
                        const iw = userImage.implicitWidth, ih = userImage.implicitHeight;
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

            // Nom
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: lockScreenUi.cy(709) - height / 2
                text: kscreenlocker_userName
                color: lockScreenUi.ink
                font.family: lockScreenUi.grotesk
                font.pixelSize: lockScreenUi.px(17)
                font.weight: Font.DemiBold
                renderType: Text.QtRendering
            }

            // Champ « Mot de passe » en pilule, bouton rond blanc avec une flèche
            Item {
                id: form
                anchors.horizontalCenter: parent.horizontalCenter
                y: lockScreenUi.cy(736)
                width: lockScreenUi.px(280)
                height: lockScreenUi.px(44)

                SequentialAnimation {
                    id: shake
                    property real d: lockScreenUi.px(10)
                    NumberAnimation { target: formShift; property: "x"; to: -shake.d; duration: 50 }
                    NumberAnimation { target: formShift; property: "x"; to: shake.d; duration: 70 }
                    NumberAnimation { target: formShift; property: "x"; to: -shake.d * 0.6; duration: 70 }
                    NumberAnimation { target: formShift; property: "x"; to: shake.d * 0.3; duration: 60 }
                    NumberAnimation { target: formShift; property: "x"; to: 0; duration: 50 }
                }

                Item {
                    id: formShift
                    width: parent.width
                    height: parent.height

                    // Saisie du mot de passe
                    GlassBlur {
                        target: pill
                        visible: pill.visible
                    }
                    Rectangle {
                        id: pill
                        anchors.fill: parent
                        visible: !lockScreenUi.noPasswordMode && lockScreenUi.passwordInputVisible
                        radius: height / 2
                        color: Qt.rgba(40 / 255, 40 / 255, 40 / 255, 0.4)
                        border.width: 1
                        border.color: passwordBox.activeFocus ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.14)

                        TextInput {
                            id: passwordBox
                            objectName: "passwordBox"
                            anchors.left: parent.left
                            anchors.right: goButton.left
                            anchors.leftMargin: lockScreenUi.px(18)
                            anchors.rightMargin: lockScreenUi.px(10)
                            anchors.verticalCenter: parent.verticalCenter
                            echoMode: TextInput.Password
                            passwordCharacter: "●"
                            passwordMaskDelay: 0
                            color: lockScreenUi.ink
                            selectionColor: Qt.rgba(1, 1, 1, 0.25)
                            selectedTextColor: lockScreenUi.ink
                            font.family: lockScreenUi.grotesk
                            font.pixelSize: lockScreenUi.px(14)
                            font.letterSpacing: text.length > 0 ? lockScreenUi.px(2) : 0
                            renderType: Text.QtRendering
                            clip: true
                            focus: true
                            cursorVisible: activeFocus
                            text: PasswordSync.password
                            enabled: form.enabled

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: passwordBox.text.length === 0
                                text: lockScreenUi.pendingAction === "reboot" ? "Mot de passe pour redémarrer"
                                    : lockScreenUi.pendingAction === "shutdown" ? "Mot de passe pour éteindre"
                                    : "Mot de passe"
                                color: lockScreenUi.pendingAction !== "" ? "#B0B0B0" : "#7F7F7F"
                                font.family: lockScreenUi.grotesk
                                font.pixelSize: lockScreenUi.px(14)
                                renderType: Text.QtRendering
                            }

                            Keys.onPressed: event => {
                                lockScreenRoot.uiVisible = true;
                                if (!lockScreenRoot.blockUI) {
                                    fadeoutTimer.restart();
                                }
                                event.accepted = false;
                            }
                            onAccepted: lockScreenUi.startLogin()

                            Connections {
                                target: root
                                function onClearPassword() {
                                    passwordBox.forceActiveFocus();
                                    passwordBox.text = "";
                                    passwordBox.text = Qt.binding(() => PasswordSync.password);
                                }
                                function onNotificationRepeated() {
                                    shake.restart();
                                }
                            }
                        }
                        Binding {
                            target: PasswordSync
                            property: "password"
                            value: passwordBox.text
                        }

                        Rectangle {
                            id: goButton
                            anchors.right: parent.right
                            anchors.rightMargin: lockScreenUi.px(4)
                            anchors.verticalCenter: parent.verticalCenter
                            width: lockScreenUi.px(36)
                            height: width
                            radius: width / 2
                            color: goArea.pressed ? "#CFCFCF" : lockScreenUi.ink
                            Accessible.role: Accessible.Button
                            Accessible.name: "Déverrouiller"
                            Glyph {
                                anchors.centerIn: parent
                                size: lockScreenUi.px(16)
                                stroke: 2.4
                                color: "#0C0C0C"
                                d: "M5 12h14M13 6l6 6-6 6"
                            }
                            MouseArea {
                                id: goArea
                            objectName: "goArea"
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    lockScreenRoot.uiVisible = true;
                                    lockScreenUi.startLogin();
                                }
                            }
                        }
                    }

                    // Session sans mot de passe : bouton « Déverrouiller »
                    Rectangle {
                        id: unlockButton
                        objectName: "unlockButton"
                        anchors.fill: parent
                        visible: lockScreenUi.noPasswordMode
                        radius: height / 2
                        color: unlockButton.activeFocus || unlockArea.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.06)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.2)
                        activeFocusOnTab: true
                        Keys.onReturnPressed: Qt.quit()
                        Keys.onEnterPressed: Qt.quit()
                        Text {
                            anchors.centerIn: parent
                            text: "Déverrouiller"
                            color: lockScreenUi.ink
                            font.family: lockScreenUi.grotesk
                            font.pixelSize: lockScreenUi.px(14.5)
                            font.weight: Font.Medium
                            renderType: Text.QtRendering
                        }
                        MouseArea {
                            id: unlockArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Qt.quit()
                        }
                    }
                }
            }

            // Messages : erreur, Verr. Maj, empreinte…
            Text {
                id: message
                objectName: "message"
                anchors.horizontalCenter: parent.horizontalCenter
                y: lockScreenUi.cy(796)
                width: lockScreenUi.px(420)
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: {
                    const parts = [];
                    if (lockScreenUi.pendingAction !== "" && !root.notification) {
                        parts.push((lockScreenUi.pendingAction === "reboot" ? "Redémarrage" : "Arrêt")
                                   + " après ton mot de passe · Échap pour annuler");
                    }
                    if (capsLockState.locked) {
                        parts.push("Verr. Maj activé");
                    }
                    if (root.notification) {
                        parts.push(root.notification.replace(/\n/g, " · "));
                    }
                    if (parts.length === 0 && (authenticator.authenticatorTypes & ScreenLocker.Authenticator.Fingerprint)) {
                        parts.push("ou pose ton doigt sur le lecteur d’empreintes");
                    }
                    return parts.join(" · ");
                }
                color: root.notification ? lockScreenUi.accent : (lockScreenUi.pendingAction !== "" ? "#C8C8C8" : "#9A9A9A")
                font.family: lockScreenUi.grotesk
                font.pixelSize: lockScreenUi.px(12.5)
                renderType: Text.QtRendering
            }

            // Choix de la méthode (mot de passe, empreinte, carte) : visible seulement s'il y en a plusieurs.
            // Indispensable même invisible : il active l'authentificateur par défaut.
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                y: lockScreenUi.cy(690) - height / 2 - lockScreenUi.px(70)
                spacing: lockScreenUi.px(8)
                visible: authenticationTypeRepeater.count > 1
                z: 1

                Repeater {
                    id: authenticationTypeRepeater
                    model: ScreenLocker.AuthenticatorModel

                    delegate: Rectangle {
                        id: typeButton
                        required property int type
                        required property string iconName
                        required property bool passwordField
                        required property bool expectingPrompt
                        required property string tooltip
                        required property bool showPrompt
                        required property bool functional
                        readonly property bool checked: authenticator.authenticator === type

                        function choose() {
                            authenticator.authenticator = type;
                            root.notification = "";
                            lockScreenUi.passwordInputVisible = passwordField;
                            lockScreenUi.expectingPrompt = expectingPrompt;
                            lockScreenUi.showPrompt = showPrompt;
                        }

                        onFunctionalChanged: {
                            if (functional) {
                                return;
                            }
                            root.notification = "";
                            lockScreenUi.passwordInputVisible = false;
                            lockScreenUi.handleMessage("Cette méthode de déverrouillage ne fonctionne pas : essaie-en une autre.");
                        }

                        width: typeLabel.implicitWidth + lockScreenUi.px(24)
                        height: lockScreenUi.px(28)
                        radius: height / 2
                        opacity: functional ? 1 : 0.4
                        color: checked ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.04)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.16)
                        Text {
                            id: typeLabel
                            anchors.centerIn: parent
                            text: typeButton.tooltip
                            color: lockScreenUi.ink
                            font.family: lockScreenUi.grotesk
                            font.pixelSize: lockScreenUi.px(11.5)
                            renderType: Text.QtRendering
                        }
                        MouseArea {
                            anchors.fill: parent
                            enabled: typeButton.functional
                            onClicked: typeButton.choose()
                        }

                        Component.onCompleted: {
                            if (checked) {
                                choose();
                            }
                        }
                    }
                }
            }

            // Veille · Redémarrer · Éteindre
            Row {
                id: footer
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: lockScreenUi.px(34)
                spacing: lockScreenUi.px(12)

                FooterLink {
                    id: sleepLink
                    objectName: "sleepLink"
                    visible: sessionManagement.canSuspend
                    text: "VEILLE"
                    onActivated: sessionManagement.suspend()
                }
                Sep {
                    visible: sleepLink.visible && (rebootLink.visible || offLink.visible)
                    anchors.verticalCenter: parent.verticalCenter
                }
                FooterLink {
                    id: rebootLink
                    objectName: "rebootLink"
                    visible: sessionManagement.canReboot
                    text: "REDÉMARRER"
                    selected: lockScreenUi.pendingAction === "reboot"
                    // Demande d'abord le mot de passe (personne d'autre ne peut redémarrer le PC)
                    onActivated: lockScreenUi.noPasswordMode ? sessionManagement.requestReboot(0) : lockScreenUi.askForAction("reboot")
                }
                Sep {
                    visible: rebootLink.visible && offLink.visible
                    anchors.verticalCenter: parent.verticalCenter
                }
                FooterLink {
                    id: offLink
                    objectName: "offLink"
                    visible: sessionManagement.canShutdown
                    text: "ÉTEINDRE"
                    selected: lockScreenUi.pendingAction === "shutdown"
                    onActivated: lockScreenUi.noPasswordMode ? sessionManagement.requestShutdown(0) : lockScreenUi.askForAction("shutdown")
                }
            }
        }

        // Affichage du volume / de la luminosité pendant le verrouillage (Plasma)
        Loader {
            z: 2
            active: root.viewVisible
            source: "LockOsd.qml"
            anchors {
                horizontalCenter: parent.horizontalCenter
                bottom: parent.bottom
                bottomMargin: lockScreenUi.px(80)
            }
        }
    }
}
