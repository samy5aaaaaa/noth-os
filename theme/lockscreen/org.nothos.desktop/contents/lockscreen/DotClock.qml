pragma ComponentBehavior: Bound

/*
    Noth OS — grande horloge à points de l'écran de verrouillage
    Chiffres en matrice 5 × 7 (mêmes glyphes que le widget Horloge), deux-points rouges.
    Les points éteints des chiffres et du deux-points restent visibles en gris très sombre ;
    les colonnes d'espacement entre les chiffres n'ont pas de points (comme la maquette).
*/
import QtQuick

Item {
    id: clock

    property string text: "0000"   // « HHmm »
    property real pitch: 22         // distance entre deux points
    property real dot: 16.5         // diamètre d'un point

    readonly property color accent: "#E3242B"
    readonly property color ink: "#F2F2F2"
    readonly property color dotOff: "transparent"   // seuls les points de l'heure s'affichent

    // Glyphes 5 × 7 : « 1 » = point allumé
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

    // Colonnes : chiffre(5) espace chiffre(5) espace « : »(1) espace chiffre(5) espace chiffre(5) = 25
    readonly property int cols: 25
    readonly property int rows: 7
    readonly property var digitStarts: [0, 6, 14, 20]

    // -1 = pas de point, 0 = éteint, 1 = allumé, 2 = deux-points rouge
    function dotState(r, c) {
        if (c === 12)
            return (r === 2 || r === 4) ? 2 : 0;
        for (let i = 0; i < digitStarts.length; i++) {
            const start = digitStarts[i];
            if (c >= start && c < start + 5) {
                const g = glyphs[text.charAt(i)];
                return (g && g[r].charAt(c - start) === "1") ? 1 : 0;
            }
        }
        return -1;
    }

    width: cols * pitch
    height: rows * pitch

    Repeater {
        model: clock.cols * clock.rows

        delegate: Rectangle {
            required property int index
            readonly property int r: Math.floor(index / clock.cols)
            readonly property int c: index % clock.cols
            readonly property int st: clock.dotState(r, c)

            visible: st >= 0
            width: clock.dot
            height: clock.dot
            radius: width / 2
            x: c * clock.pitch + (clock.pitch - width) / 2
            y: r * clock.pitch + (clock.pitch - height) / 2
            color: st === 2 ? clock.accent : (st === 1 ? clock.ink : clock.dotOff)
            antialiasing: true

            Behavior on color {
                ColorAnimation { duration: 220 }
            }
        }
    }
}
