/*
    Noth OS — icône en points (maquette « Fichiers » : 6 × 5 points de rayon 2,2 px, pas de 7 px)
    Une silhouette par type : dossier, document, image, audio, vidéo, archive.
*/
import QtQuick

Canvas {
    id: icon

    property string kind: "folder"
    property color color: "#F2F2F2"

    readonly property var shapes: ({
        "folder":  ["111000", "111111", "111111", "111111", "111111"],
        "doc":     ["111100", "111110", "111111", "111111", "111111"],
        "image":   ["111111", "100001", "100101", "101111", "111111"],
        "audio":   ["000111", "000101", "000100", "011100", "011100"],
        "video":   ["110000", "111100", "111111", "111100", "110000"],
        "archive": ["111111", "110011", "111111", "110011", "111111"]
    })

    width: 46
    height: 38
    onKindChanged: requestPaint()
    onColorChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        ctx.fillStyle = color;
        const rows = shapes[kind] || shapes["doc"];
        for (let r = 0; r < rows.length; r++) {
            for (let c = 0; c < rows[r].length; c++) {
                if (rows[r].charAt(c) !== "1")
                    continue;
                ctx.beginPath();
                ctx.arc(4 + c * 7, 4 + r * 7, 2.2, 0, 2 * Math.PI);
                ctx.fill();
            }
        }
    }
}
