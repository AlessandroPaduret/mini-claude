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
        x: look.falling ? 15 : 16; y: look.blink ? 8 : (look.falling ? 3 : 4)
        width: look.falling ? 6 : 4; height: look.blink ? 2 : (look.falling ? 7 : 8)
        color: "#141413"
    }
    Rectangle {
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
}
