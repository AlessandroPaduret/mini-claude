// Aspetto di un Claude della folla (corpo, gambe, occhi e i travestimenti).
// Non viene mostrato direttamente: shell.qml lo usa una volta all'avvio come
// "stampo" per renderizzare con la GPU tutte le pose in piccole texture, così
// ogni Claude sullo schermo diventa una sola immagine.
import QtQuick

Item {
    id: look
    width: 48; height: 28
    property color col: "#D97757"
    property string skin: ""
    property int frame: 0
    property bool blink: false
    property bool falling: false
    property bool held: false
    property bool squash: false     // appena atterrato: schiacciato
    property bool stretch: false    // in salita (salto, lancio, presa): allungato
    // skin disegnate come liste di rettangoli [x, y, w, h, colore, raggio, bordo]:
    // hanno occhi propri, quindi quelli base si nascondono
    readonly property var pixelSkins: ["catbbi", "dalring", "tatpung", "myngmyng", "woonbaby"]
    readonly property bool ownEyes: pixelSkins.indexOf(skin) >= 0 || skin === "312"
    // schiaccia/allunga dai piedi, come le mascotte dei cartoni
    transform: Scale {
        origin.x: 24; origin.y: 28
        xScale: look.squash ? 1.14 : look.stretch ? 0.88 : 1
        yScale: look.squash ? 0.74 : look.stretch ? 1.12 : 1
    }

    Rectangle { x: 4; y: 0; width: 40; height: 20; color: look.col }        // corpo
    Rectangle { x: 0; y: 8; width: 4; height: 8; color: look.col }          // braccia
    Rectangle { x: 44; y: 8; width: 4; height: 8; color: look.col }
    Repeater {                                                             // gambe
        model: [8, 16, 28, 36]
        Rectangle {
            required property int modelData
            required property int index
            x: modelData; y: 20; width: 4
            height: look.held ? ((index % 2 === 0) === (look.frame === 0) ? 9 : 5) : look.falling ? 8 : ((index % 2 === 0) === (look.frame === 0) ? 8 : 4)
            color: look.col
        }
    }
    Rectangle {                                                            // occhi
        visible: !look.ownEyes
        x: look.falling ? 15 : 16; y: look.blink ? 8 : (look.falling ? 3 : 4)
        width: look.falling ? 6 : 4; height: look.blink ? 2 : (look.falling ? 7 : 8)
        color: "#141413"
    }
    Rectangle {
        visible: !look.ownEyes
        x: look.falling ? 31 : 32; y: look.blink ? 8 : (look.falling ? 3 : 4)
        width: look.falling ? 6 : 4; height: look.blink ? 2 : (look.falling ? 7 : 8)
        color: "#141413"
    }
    // --- look di Keeho: cappuccio a righe, frangia, occhi azzurri, collana
    Item {
        visible: look.skin === "keeho"
        anchors.fill: parent
        // felpa a righe (parte bassa del corpo + braccia)
        Rectangle { x: 4; y: 12; width: 40; height: 8; color: "#E4E7EC" }
        Rectangle { x: 4; y: 13; width: 40; height: 2; color: "#7F8DA6" }
        Rectangle { x: 4; y: 17; width: 40; height: 2; color: "#7F8DA6" }
        Rectangle { x: 0; y: 8; width: 4; height: 8; color: "#E4E7EC" }
        Rectangle { x: 0; y: 10; width: 4; height: 2; color: "#7F8DA6" }
        Rectangle { x: 0; y: 14; width: 4; height: 2; color: "#7F8DA6" }
        Rectangle { x: 44; y: 8; width: 4; height: 8; color: "#E4E7EC" }
        Rectangle { x: 44; y: 10; width: 4; height: 2; color: "#7F8DA6" }
        Rectangle { x: 44; y: 14; width: 4; height: 2; color: "#7F8DA6" }
        // cappuccio sopra la testa
        Rectangle { x: 2; y: -6; width: 44; height: 7; radius: 2; color: "#E4E7EC" }
        Rectangle { x: 6; y: -4; width: 36; height: 2; color: "#7F8DA6" }
        Rectangle { x: 2; y: -2; width: 3; height: 14; color: "#E4E7EC" }
        Rectangle { x: 43; y: -2; width: 3; height: 14; color: "#E4E7EC" }
        Rectangle { x: 2; y: 3; width: 3; height: 2; color: "#7F8DA6" }
        Rectangle { x: 43; y: 3; width: 3; height: 2; color: "#7F8DA6" }
        // capelli castano scuro con frangia spettinata
        Rectangle { x: 5; y: 0; width: 38; height: 4; color: "#2A1A12" }
        Rectangle { x: 6; y: 4; width: 5; height: 3; color: "#2A1A12" }
        Rectangle { x: 13; y: 4; width: 8; height: 4; color: "#2A1A12" }
        Rectangle { x: 23; y: 4; width: 4; height: 2; color: "#3A2418" }
        Rectangle { x: 29; y: 4; width: 5; height: 3; color: "#2A1A12" }
        Rectangle { x: 37; y: 4; width: 5; height: 4; color: "#2A1A12" }
        // ombretto rosa
        Rectangle { x: 13; y: 8; width: 10; height: 5; radius: 2; color: "#EE8C9C"; opacity: 0.85 }
        Rectangle { x: 29; y: 7; width: 10; height: 6; radius: 2; color: "#EE8C9C"; opacity: 0.85 }
        // occhi azzurri (lenti a contatto)
        Rectangle {
            x: 16; y: look.blink ? 10 : 8; width: 4; height: look.blink ? 2 : 4
            color: look.blink ? "#141413" : "#6FB3EE"
            Rectangle { visible: !look.blink; x: 1; y: 1; width: 2; height: 2; color: "#141413" }
        }
        Rectangle {
            x: 32; y: look.blink ? 10 : 7; width: 4; height: look.blink ? 2 : 5
            color: look.blink ? "#141413" : "#6FB3EE"
            Rectangle { visible: !look.blink; x: 1; y: 2; width: 2; height: 2; color: "#141413" }
        }
        // collana d'argento con ciondolo rosa
        Rectangle { x: 17; y: 12; width: 14; height: 1; color: "#D5D9DF" }
        Rectangle { x: 22; y: 13; width: 4; height: 4; radius: 1; color: "#E58AA6"; border.color: "#9C4A63"; border.width: 1 }
    }
    // --- look di 312 (삼한이): antenne, ciuffo di foglie, coniglietto, occhioni
    Item {
        visible: look.skin === "312"
        anchors.fill: parent
        // antenne con le palline
        Rectangle { x: 10; y: -7; width: 2; height: 7; color: "#6FB33A" }
        Rectangle { x: 6; y: -12; width: 7; height: 7; radius: 3.5; color: "#9BDB5A"; border.color: "#3E6B22"; border.width: 1 }
        Rectangle { x: 36; y: -7; width: 2; height: 7; color: "#6FB33A" }
        Rectangle { x: 35; y: -12; width: 7; height: 7; radius: 3.5; color: "#9BDB5A"; border.color: "#3E6B22"; border.width: 1 }
        // ciuffo di foglie
        Rectangle { x: 15; y: -3; width: 18; height: 5; radius: 2.5; color: "#6FB33A" }
        Rectangle { x: 13; y: -1; width: 5; height: 3; radius: 1.5; color: "#6FB33A" }
        Rectangle { x: 30; y: -1; width: 5; height: 3; radius: 1.5; color: "#6FB33A" }
        // coniglietto bianco sulla testa
        Rectangle { x: 20; y: -16; width: 2; height: 6; radius: 1; color: "#FFFFFF"; border.color: "#555555"; border.width: 0.5 }
        Rectangle { x: 26; y: -16; width: 2; height: 6; radius: 1; color: "#FFFFFF"; border.color: "#555555"; border.width: 0.5 }
        Rectangle { x: 18; y: -11; width: 12; height: 8; radius: 4; color: "#FFFFFF"; border.color: "#555555"; border.width: 0.5 }
        Rectangle { x: 21; y: -8; width: 1; height: 1; color: "#222222" }
        Rectangle { x: 26; y: -8; width: 1; height: 1; color: "#222222" }
        // guancia gialla e cuore rosa
        Rectangle { x: 33; y: 11; width: 9; height: 7; radius: 3; color: "#F3F2A2" }
        Rectangle { x: 7; y: 12; width: 8; height: 7; radius: 3; color: "#F7C6CF" }
        // boccuccia a V tra gli occhi
        Repeater {
            model: [[22, 11], [26, 11], [23, 12], [25, 12], [24, 13]]
            Rectangle { required property var modelData; x: modelData[0]; y: modelData[1]; width: 1; height: 1; color: "#1E1B18" }
        }
        // sopracciglia
        Rectangle { x: 14; y: 1; width: 6; height: 2; radius: 1; color: "#4E8A2A" }
        Rectangle { x: 29; y: 1; width: 6; height: 2; radius: 1; color: "#4E8A2A" }
        // occhioni neri lucidi
        Rectangle {
            x: 14; y: look.blink ? 8 : 3; width: 7; height: look.blink ? 2 : 10; radius: look.blink ? 1 : 3.5
            color: "#141413"
            Rectangle { visible: !look.blink; x: 1; y: 2; width: 3; height: 3; radius: 1.5; color: "#FFFFFF" }
        }
        Rectangle {
            x: 29; y: look.blink ? 8 : 3; width: 7; height: look.blink ? 2 : 10; radius: look.blink ? 1 : 3.5
            color: "#141413"
            Rectangle { visible: !look.blink; x: 1; y: 2; width: 3; height: 3; radius: 1.5; color: "#FFFFFF" }
        }
    }

    // --- skin in pixel art (Catbbi, Dalring, Han Tatpung, Myngmyng, Woonbaby)
    // Ogni pixel è [x, y, w, h, colore, raggio?, bordo?]. Come 312: niente contorni e niente
    // che sporga ai lati (corpo x 4..44, braccia 0..48, y 0..20); gli accessori stanno sopra, fino a y -22.
    readonly property var skinPixels: ({
        // gattina crema: orecchie a punta (una arancione), macchie arancioni, guancia rosa, occhi a mandorla, bocca da gatto, baffi,
        // un solo sopracciglio (sull'occhio destro) e fiore sul petto
        catbbi: [
            [7, -2, 10, 2, "#F6E9D3"], [8, -4, 8, 2, "#F6E9D3"], [9, -6, 5, 2, "#F6E9D3"], [10, -8, 3, 2, "#F6E9D3"],
            [10, -3, 5, 2, "#F2A65A"], [11, -5, 2, 2, "#F2A65A"],
            [31, -2, 10, 2, "#F2A65A"], [32, -4, 8, 2, "#F2A65A"], [34, -6, 5, 2, "#F2A65A"], [35, -8, 3, 2, "#F2A65A"],
            [33, -3, 5, 2, "#F6E9D3"], [35, -5, 2, 2, "#F6E9D3"],
            [32, 0, 12, 5, "#F2A65A", 2.5], [4, 10, 8, 7, "#F2A65A", 3],
            [36, 12, 7, 5, "#F7C6CF", 2.5],
            [22, 12, 4, 2, "#2A2420", 1],
            [23, 14, 2, 1, "#2A2420"], [21, 15, 2, 1, "#2A2420"], [25, 15, 2, 1, "#2A2420"],
            [21, 18, 6, 2, "#F2A65A", 1], [22, 17, 4, 1, "#F2A65A"],
            [5, 12, 5, 1, "#2A2420"], [5, 14, 5, 1, "#2A2420"], [38, 12, 5, 1, "#2A2420"], [38, 14, 5, 1, "#2A2420"],
            [26, 2, 2, 1, "#2A2420"], [28, 1, 6, 1, "#2A2420"]
        ],
        // lontra assonnata: orecchie tonde, sotto crema, sopracciglia, neo, bocca a ω, baffi
        dalring: [
            [5, -3, 7, 6, "#A88768", 3], [7, -2, 3, 3, "#F6F0E2", 1.5],
            [36, -3, 7, 6, "#A88768", 3], [38, -2, 3, 3, "#F6F0E2", 1.5],
            [4, 10, 40, 10, "#F6F0E2"],
            [14, 2, 5, 2, "#7A5E46", 1], [29, 2, 5, 2, "#7A5E46", 1], [37, 8, 1, 1, "#5A4434"],
            [19, 8, 10, 6, "#F6F0E2", 3], [22, 9, 4, 2, "#3A2C22", 1],
            [23, 11, 2, 1, "#3A2C22"],
            [20, 12, 1, 1, "#3A2C22"], [23, 12, 2, 1, "#3A2C22"], [27, 12, 1, 1, "#3A2C22"],
            [21, 13, 2, 1, "#3A2C22"], [25, 13, 2, 1, "#3A2C22"],
            [5, 12, 5, 1, "#3A2C22"], [5, 14, 5, 1, "#3A2C22"], [38, 12, 5, 1, "#3A2C22"], [38, 14, 5, 1, "#3A2C22"]
        ],
        // gatto grigio imbronciato: occhialini da nuoto in fronte, nasino rosa, baffi, bandana azzurra
        tatpung: [
            [5, -2, 10, 2, "#5E5E63"], [6, -4, 7, 2, "#5E5E63"], [7, -6, 4, 2, "#5E5E63"], [8, -8, 2, 2, "#5E5E63"],
            [33, -2, 10, 2, "#5E5E63"], [35, -4, 7, 2, "#5E5E63"], [37, -6, 4, 2, "#5E5E63"], [38, -8, 2, 2, "#5E5E63"],
            [8, -3, 4, 2, "#E9A3AE"], [36, -3, 4, 2, "#E9A3AE"],
            [4, 0, 40, 2, "#8FC1E3"],
            [12, -3, 10, 7, "#8FC1E3", 3], [26, -3, 10, 7, "#8FC1E3", 3],
            [14, -1, 6, 3, "#3E5566", 1.5], [28, -1, 6, 3, "#3E5566", 1.5],
            [15, -1, 2, 1, "#FFFFFF"], [29, -1, 2, 1, "#FFFFFF"],
            [22, 12, 4, 1, "#F2A7B0"], [23, 13, 2, 1, "#F2A7B0"],
            [23, 14, 2, 1, "#2B2B2E"], [22, 15, 1, 1, "#2B2B2E"], [25, 15, 1, 1, "#2B2B2E"],
            [5, 12, 5, 1, "#2B2B2E"], [5, 14, 5, 1, "#2B2B2E"], [38, 12, 5, 1, "#2B2B2E"], [38, 14, 5, 1, "#2B2B2E"],
            [17, 17, 14, 1, "#9CC8E8"], [19, 18, 10, 1, "#9CC8E8"], [22, 19, 4, 1, "#9CC8E8"]
        ],
        // lupacchiotto grigio (da photos/myungmyung.jpeg): orecchie a punta rosa dentro, sopracciglia,
        // occhioni lucidi, muso e petto bianchi col nasone nero, manine bianche
        myngmyng: [
            [6, -2, 11, 2, "#B3AAA2"], [7, -4, 9, 2, "#B3AAA2"], [8, -6, 7, 2, "#B3AAA2"], [9, -8, 5, 2, "#B3AAA2"], [10, -10, 3, 2, "#B3AAA2"], [9, -3, 5, 1, "#F2C4CF"], [10, -5, 3, 2, "#F2C4CF"], [11, -7, 1, 2, "#F2C4CF"],
            [31, -2, 11, 2, "#B3AAA2"], [32, -4, 9, 2, "#B3AAA2"], [33, -6, 7, 2, "#B3AAA2"], [34, -8, 5, 2, "#B3AAA2"], [35, -10, 3, 2, "#B3AAA2"], [34, -3, 5, 1, "#F2C4CF"], [35, -5, 3, 2, "#F2C4CF"], [36, -7, 1, 2, "#F2C4CF"],
            [13, 1, 5, 1, "#3A3430"], [30, 1, 5, 1, "#3A3430"],
            [17, 10, 14, 8, "#FFFFFF", 3.5], [14, 15, 20, 5, "#FFFFFF", 1.5],
            [20, 10, 8, 2, "#1E1B18", 1], [21, 12, 6, 1, "#1E1B18"], [22, 13, 4, 1, "#1E1B18"], [23, 14, 2, 1, "#1E1B18"], [21, 10, 2, 1, "#5A5450"],
            [0, 13, 4, 3, "#FFFFFF", 1], [44, 13, 4, 3, "#FFFFFF", 1]
        ],
        // omino bianco tutto faccia: occhietti lontani, sorrisino al centro, guantoni rossi
        woonbaby: [
            [0, 8, 4, 8, "#C8202A", 1.5], [44, 8, 4, 8, "#C8202A", 1.5],
            [19, 13, 10, 1, "#1E1B18"], [18, 12, 1, 1, "#1E1B18"], [29, 12, 1, 1, "#1E1B18"]
        ]
    })
    // occhi: [x, y, w, h, colore, raggio] aperti, [x, y, w, h] chiusi, riflesso [x, y, lato] o null
    readonly property var skinEyes: ({
        dalring:  [[[14, 5, 5, 3, "#1E1B18", 1.5], [14, 6, 5, 1], null], [[29, 5, 5, 3, "#1E1B18", 1.5], [29, 6, 5, 1], null]],
        myngmyng: [[[12, 3, 7, 7, "#1E1B18", 3.5], [12, 6, 7, 2], [13, 4, 3]], [[29, 3, 7, 7, "#1E1B18", 3.5], [29, 6, 7, 2], [30, 4, 3]]],
        woonbaby: [[[11, 7, 3, 3, "#1E1B18", 1.5], [10, 8, 5, 1], null], [[34, 7, 3, 3, "#1E1B18", 1.5], [33, 8, 5, 1], null]]
    })
    Repeater {
        model: look.skinPixels[look.skin] || []
        Rectangle {
            required property var modelData
            x: modelData[0]; y: modelData[1]; width: modelData[2]; height: modelData[3]
            color: modelData[4]; radius: modelData[5] || 0
            border.width: modelData[6] ? 1 : 0; border.color: modelData[6] || "transparent"
        }
    }
    Repeater {
        model: look.skinEyes[look.skin] || []
        Rectangle {
            required property var modelData
            readonly property var e: look.blink ? modelData[1] : modelData[0]
            x: e[0]; y: e[1]; width: e[2]; height: e[3]
            color: "#1E1B18"; radius: look.blink ? 0.5 : modelData[0][5]
            Rectangle {
                visible: !look.blink && modelData[2] !== null
                x: modelData[2] ? modelData[2][0] - modelData[0][0] : 0
                y: modelData[2] ? modelData[2][1] - modelData[0][1] : 0
                width: modelData[2] ? modelData[2][2] : 0; height: width; radius: width / 2
                color: "#FFFFFF"
            }
        }
    }
    // Catbbi: occhi a mandorla bianchi con l'angolo esterno all'insù, contorno scuro e pupilla nera.
    // Righe [y, da x, a x] dell'occhio sinistro (il destro è lo specchio): forma e contorno.
    readonly property var catbbiEye: [[4, 14, 16], [5, 14, 19], [6, 14, 20], [7, 14, 21], [8, 14, 21], [9, 14, 21], [10, 15, 21], [11, 16, 20]]
    readonly property var catbbiLine: [[3, 14, 16], [4, 13, 13], [4, 17, 19], [5, 13, 13], [5, 20, 20], [6, 13, 13], [6, 21, 21],
        [7, 13, 13], [7, 22, 22], [8, 13, 13], [8, 22, 22], [9, 13, 13], [9, 22, 22], [10, 14, 14], [10, 22, 22],
        [11, 15, 15], [11, 21, 21], [12, 16, 20]]
    function bothEyes(rows) { return rows.concat(rows.map(r => [r[0], 48 - r[2] - 1, 48 - r[1] - 1])); }
    Item {
        visible: look.skin === "catbbi"
        Repeater {
            model: look.blink ? [] : look.bothEyes(look.catbbiLine)
            Rectangle { required property var modelData; x: modelData[1]; y: modelData[0]; width: modelData[2] - modelData[1] + 1; height: 1; color: "#1E1B18" }
        }
        Repeater {
            model: look.blink ? [] : look.bothEyes(look.catbbiEye)
            Rectangle { required property var modelData; x: modelData[1]; y: modelData[0]; width: modelData[2] - modelData[1] + 1; height: 1; color: "#FFFFFF" }
        }
        Rectangle { visible: !look.blink; x: 16; y: 5; width: 5; height: 6; radius: 2; color: "#1E1B18" }
        Rectangle { visible: !look.blink; x: 27; y: 5; width: 5; height: 6; radius: 2; color: "#1E1B18" }
        // chiusi: una curva che sale verso l'esterno
        Rectangle { visible: look.blink; x: 15; y: 9; width: 7; height: 1; color: "#1E1B18" }
        Rectangle { visible: look.blink; x: 14; y: 8; width: 1; height: 1; color: "#1E1B18" }
        Rectangle { visible: look.blink; x: 26; y: 9; width: 7; height: 1; color: "#1E1B18" }
        Rectangle { visible: look.blink; x: 33; y: 8; width: 1; height: 1; color: "#1E1B18" }
    }
    // Han Tatpung (da photos/hant.jpeg): occhi a mezz'asta con la palpebra dritta e spessa,
    // pupilla grande in basso, due ciglia sotto ogni occhio, nasino rosa e bocca all'ingiù
    Item {
        visible: look.skin === "tatpung"
        Rectangle { visible: !look.blink; x: 14; y: 8; width: 8; height: 4; radius: 1.5; color: "#F2F2F2" }
        Rectangle { visible: !look.blink; x: 26; y: 8; width: 8; height: 4; radius: 1.5; color: "#F2F2F2" }
        Rectangle { visible: !look.blink; x: 17; y: 8; width: 4; height: 4; radius: 1; color: "#1E1B18" }
        Rectangle { visible: !look.blink; x: 27; y: 8; width: 4; height: 4; radius: 1; color: "#1E1B18" }
        Rectangle { x: 13; y: look.blink ? 9 : 6; width: 10; height: 2; color: "#1E1B18" }   // palpebre
        Rectangle { x: 25; y: look.blink ? 9 : 6; width: 10; height: 2; color: "#1E1B18" }
        // due ciglia sotto ogni occhio, dal lato esterno
        Repeater {
            model: [14, 16, 31, 33]
            Rectangle { required property int modelData; x: modelData; y: look.blink ? 11 : 12; width: 1; height: 2; color: "#1E1B18" }
        }
    }
}
