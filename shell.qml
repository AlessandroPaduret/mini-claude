// Mini Claude: un piccolo omino arancione che passeggia sul fondo dello schermo.
// Cliccalo: dice un fun fact, esplode, si arrabbia o ti regala un fiore.
// Avvio:  qs -p ~/.config/mini-claude/shell.qml
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick.Effects

PanelWindow {
    id: win
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    // dietro alle finestre; davanti a tutto solo quando il Claude fa qualcosa
    // (e anche mentre tieni in mano un Claude della folla, così lo vedi sopra alle finestre)
    readonly property bool onTop: claude.busy !== "" || win.battleInput || win.scareOn || win.fullInput || win.dragIdx >= 0
    WlrLayershell.layer: onTop ? WlrLayer.Overlay : WlrLayer.Bottom
    WlrLayershell.namespace: "mini-claude"
    // la tastiera serve solo quando ti chiede un numero o gli scrivi in chat
    WlrLayershell.keyboardFocus: (claude.busy === "ask" || claude.busy === "chat") ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Durante l'inseguimento cattura tutto lo schermo per sapere dov'è il cursore
    readonly property bool fullInput: ["chase", "carry", "gone"].indexOf(claude.busy) >= 0
    property bool cursorHidden: false
    property real mx: -1
    property real my: -1
    property real chaseSpeed: 2.5
    property real chaseStartAt: 0

    // Dove la superficie riceve il puntatore:
    //  - dietro alle finestre (livello Bottom): tutto lo schermo. Le finestre stanno sopra e
    //    ricevono i loro clic come sempre; a noi arriva solo il desktop scoperto, e così
    //    sappiamo dov'è il cursore quando ci passa sopra (gli occhi del Claude lo seguono);
    //  - davanti a tutto (Overlay): solo il Claude, il dock e la folla, il resto passa sotto;
    //  - inseguimento e battaglia: tutto lo schermo.
    readonly property bool wideMask: !onTop || fullInput || battleInput
    onWideMaskChanged: if (!wideMask && crowdCount > 0) { maskKey = ""; updateCrowdMask(Date.now()); }
    mask: Region {
        x: win.wideMask ? 0 : claude.x
        y: win.wideMask ? 0 : claude.y
        width: win.wideMask ? win.width : claude.width
        height: win.wideMask ? win.height : claude.height
        regions: win.wideMask ? (win.onTop ? [] : win.holeRegs) : [win.dockReg].concat(win.crowdRegs)   // dock + Claude spawnati
    }

    // ---------- Altri widget del desktop sotto di noi ----------
    // Dietro alle finestre copriamo tutto lo schermo e ci prenderemmo i clic dei widget
    // che stanno nello stesso livello. Il mini-player di Spotify (~/.local/bin/spotify-mini)
    // scrive dove si trova in $XDG_RUNTIME_DIR/spotify-mini.rect ("x y larghezza altezza"):
    // lì lasciamo un buco, così i clic arrivano a lui.
    property var holeRect: null
    function parseHole(t) {
        const p = (t || "").trim().split(/\s+/).map(Number);
        win.holeRect = (p.length === 4 && p.every(n => !isNaN(n)) && p[2] > 0 && p[3] > 0)
            ? { x: p[0], y: p[1], w: p[2], h: p[3] } : null;
    }
    FileView {
        id: holeFile
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/spotify-mini.rect"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: win.parseHole(text())
        onLoadFailed: win.holeRect = null
    }
    // il file può nascere dopo di noi (il mini-player si apre più tardi): ricontrolla ogni 2 s
    Timer { interval: 2000; running: true; repeat: true; onTriggered: holeFile.reload() }
    property Region holeReg: Region {
        intersection: Intersection.Subtract
        x: win.holeRect ? win.holeRect.x : 0
        y: win.holeRect ? win.holeRect.y : 0
        width: win.holeRect ? win.holeRect.w : 0
        height: win.holeRect ? win.holeRect.h : 0
    }
    readonly property var holeRegs: win.holeRect ? [win.holeReg] : []

    // ---------- Dov'è il cursore (quando passa sulla nostra superficie) ----------
    // Su Wayland un programma non può sapere dov'è il cursore sopra alle finestre degli altri:
    // lo sappiamo solo quando passa sul desktop scoperto, sul Claude o sul dock.
    // L'Item sta sopra a tutto ma non prende clic; l'HoverHandler non blocca gli altri.
    property real hx: -1
    property real hy: -1
    property real hoverAt: 0            // ultimo movimento del cursore
    property real hoverLost: 0          // quando è uscito dalla superficie
    property bool crowdHover: false     // il cursore è sopra un Claude della folla
    Item {
        z: 1000
        anchors.fill: parent
        HoverHandler {
            id: deskHover
            onPointChanged: { win.hx = point.position.x; win.hy = point.position.y; win.hoverAt = Date.now(); }
            onHoveredChanged: if (!hovered) { win.hoverLost = Date.now(); win.crowdHover = false; }
        }
    }

    MouseArea {
        id: tracker
        anchors.fill: parent
        z: 1
        enabled: win.fullInput
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        cursorShape: win.cursorHidden ? Qt.BlankCursor : Qt.ArrowCursor
        onPositionChanged: (m) => { win.mx = m.x; win.my = m.y }
    }

    readonly property var funFacts: [
        "I wombat fanno la cacca a forma di cubo.",
        "I polpi hanno tre cuori. E nessuno spezzato, si spera.",
        "Botanicamente le banane sono bacche. Le fragole no.",
        "Gli squali esistono da prima degli alberi.",
        "Il cuore del gamberetto si trova nella testa.",
        "Le lontre marine si tengono per mano mentre dormono.",
        "I koala hanno impronte digitali quasi uguali alle nostre.",
        "L'animale nazionale della Scozia è l'unicorno.",
        "I pinguini regalano sassolini alla persona amata. Pinguino amata.",
        "Le giraffe hanno sette vertebre nel collo, come noi.",
        "Nell'Ottocento il ketchup veniva venduto come medicina.",
        "Le farfalle sentono i sapori con le zampe.",
        "L'occhio di uno struzzo è più grande del suo cervello.",
        "In inglese un gruppo di fenicotteri si chiama 'flamboyance'.",
        "Il miele ben conservato non va praticamente mai a male.",
        "Le capre di gruppi diversi hanno 'accenti' diversi.",
        "Il gatto più longevo registrato, Creme Puff, visse 38 anni.",
        "Le formiche non fanno un sonno lungo: fanno centinaia di pisolini."
    ]

    // ---------- Particelle (esplosione + coriandoli) ----------
    property var particles: []

    readonly property int maxParticles: 1500
    function spawn(n, cx, cy, colors, kind) {
        n = Math.min(n, maxParticles - particles.length);
        for (let i = 0; i < n; i++) {
            const a = Math.random() * Math.PI * 2;
            const s = kind === "confetti" ? 2 + Math.random() * 4 : 1.5 + Math.random() * 6;
            particles.push({
                x: cx, y: cy,
                vx: Math.cos(a) * s,
                vy: Math.sin(a) * s - (kind === "confetti" ? 4 : 2.5),
                w: kind === "confetti" ? 3 + Math.random() * 3 : 3 + Math.random() * 4,
                h: kind === "confetti" ? 5 + Math.random() * 4 : 3 + Math.random() * 4,
                rot: Math.random() * 6.28,
                vr: (Math.random() - 0.5) * 0.4,
                color: colors[Math.floor(Math.random() * colors.length)],
                life: 70 + Math.random() * 60,
                kind: kind,
                t: Math.random() * 100
            });
        }
    }

    function stepParticles() {
        if (particles.length === 0) return;
        const alive = [];
        for (const p of particles) {
            p.t += 1;
            if (p.kind === "custom") {
                p.vy += p.g; p.vx *= p.drag; p.vy *= p.drag;
                p.w += p.grow; p.h += p.grow;
                if (p.w < 0.5) p.life = 0;
            } else if (p.kind === "confetti") {
                p.vy = Math.min(p.vy + 0.12, 1.6);
                p.vx = p.vx * 0.97 + Math.sin(p.t * 0.15) * 0.15;
            } else {
                p.vy += 0.25;
                p.vx *= 0.99;
            }
            p.x += p.vx; p.y += p.vy; p.rot += p.vr;
            p.life -= 1;
            if (p.life > 0 && p.y < win.height + 10) alive.push(p);
        }
        particles = alive;
        drawParticles();
    }

    // Particelle disegnate dalla GPU: un "pool" di Item del scene graph (Rectangle),
    // riusati frame dopo frame. Niente Canvas a tutto schermo rasterizzato dalla CPU.
    Item {
        id: fx
        anchors.fill: parent
        z: 5
        property int pool: 0        // quanti Item esistono (cresce e basta)
        property int used: 0        // quanti erano visibili al frame prima
        Repeater {
            id: fxRep
            model: fx.pool
            Item {
                id: pi
                visible: false
                width: 0; height: 0     // origine = centro della particella (rotazione intorno a 0,0)
                property string shape: "rect"
                property color col: "white"
                property string cs: ""      // colore come stringa, per non riassegnarlo a ogni frame
                property real w: 4
                property real h: 4
                Rectangle {
                    visible: pi.shape !== "heart"
                    x: -pi.w / 2; y: -pi.h / 2
                    width: pi.w; height: pi.shape === "circle" ? pi.w : pi.h
                    radius: pi.shape === "circle" ? pi.w / 2 : 0
                    color: pi.col
                    antialiasing: pi.shape === "circle"
                }
                Item {                  // cuore: quadrato ruotato + due cerchi
                    visible: pi.shape === "heart"
                    readonly property real r: pi.w / 4
                    Rectangle { x: -parent.r * 1.45; y: -parent.r * 0.55; width: parent.r * 2.9; height: width; rotation: 45; color: pi.col; antialiasing: true }
                    Rectangle { x: -parent.r * 2; y: -parent.r * 1.4; width: parent.r * 2; height: width; radius: width / 2; color: pi.col; antialiasing: true }
                    Rectangle { x: 0; y: -parent.r * 1.4; width: parent.r * 2; height: width; radius: width / 2; color: pi.col; antialiasing: true }
                }
            }
        }
    }
    function drawParticles() {
        const ps = particles, n = ps.length;
        if (n > fx.pool) fx.pool = Math.max(n, Math.ceil(fx.pool * 1.5), 64);
        for (let i = 0; i < n; i++) {
            const it = fxRep.itemAt(i);
            if (!it) continue;
            const p = ps[i];
            let a = Math.min(1, p.life / 30) * (p.alpha === undefined ? 1 : p.alpha);
            if (p.twinkle) a *= 0.5 + 0.5 * Math.sin(p.t * 0.25);
            const sh = p.shape || "rect";
            if (it.shape !== sh) it.shape = sh;
            if (it.cs !== p.color) { it.cs = p.color; it.col = p.color; }
            it.w = p.w; it.h = p.h;
            it.x = p.x; it.y = p.y;
            it.rotation = p.rot * 57.29578;
            it.opacity = a;
            if (!it.visible) it.visible = true;
        }
        for (let i = n; i < fx.used; i++) {
            const it = fxRep.itemAt(i);
            if (it) it.visible = false;
        }
        fx.used = n;
    }

    // ---------- Il mini Claude ----------
    Item {
        id: claude
        z: 10
        property real px: 4
        Behavior on px { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
        property int rage: 0
        property string angryColor: "#C8402C"
        property real lastW: 0
        property int dir: 1             // 1 = destra, -1 = sinistra
        property bool walking: true
        property int frame: 0
        property bool blink: false
        property real hop: 0
        property real speed: 1.1
        property string busy: ""        // "", "talk", "boom", "angry", "flower"
        property real shake: 0
        readonly property bool angry: ["angry", "chase", "carry"].indexOf(busy) >= 0
        property real freeY: 0
        property bool free: false          // posizione libera (non a terra)
        property string mood: ""           // faccia durante i meme
        property string bodyColor: ""      // colore forzato
        property bool glasses: false
        property real glassesOff: 0
        property bool horns: false
        property bool aura: false
        property string pose: ""           // gesti da idol: wave, fingerheart, bigheart, peace
        onPoseChanged: idolArms.requestPaint()
        property bool flex: false          // posa da bodybuilder (numero 3)
        property real pump: 0
        onPumpChanged: if (flex) muscles.requestPaint()
        onMoodChanged: sprite.requestPaint()
        onBodyColorChanged: sprite.requestPaint()
        readonly property bool facing: angry || ["preboom", "sixseven", "ask", "meme", "chat", "term"].indexOf(busy) >= 0   // guarda verso di te
        // occhi che seguono il cursore (vedi eyeTick): spostamento in "pixel" del Claude
        property bool tracking: false
        property bool watching: false      // cursore vicino: si ferma a guardarlo
        property bool blush: false         // cursore sopra di lui: arrossisce
        property real lookX: 0
        property real lookY: 0
        property real breath: 1            // respiro quando sta fermo
        onTrackingChanged: sprite.requestPaint()
        onBlushChanged: sprite.requestPaint()
        onLookXChanged: if (tracking) sprite.requestPaint()
        onLookYChanged: if (tracking) sprite.requestPaint()

        width: 12 * px
        height: 7 * px
        x: 80
        y: (free || busy === "chase" || busy === "carry" || busy === "sixseven") ? freeY : win.height - height - 2 - hop

        transform: [
            Scale { origin.x: claude.width / 2; origin.y: claude.height; xScale: claude.facing ? 1 : claude.dir; yScale: claude.breath },
            Translate { x: claude.shake }
        ]

        onFrameChanged: { sprite.requestPaint(); if (pose === "wave") idolArms.requestPaint(); }
        onBlinkChanged: sprite.requestPaint()
        onBusyChanged: sprite.requestPaint()
        onPxChanged: sprite.requestPaint()
        onAngryColorChanged: sprite.requestPaint()
        // quando cresce/rimpicciolisce resta centrato sul punto in cui si trova
        onWidthChanged: {
            if (busy === "sixseven") x = win.width / 2 - width / 2;
            else if (lastW > 0) x = Math.max(0, Math.min(win.width - width, x - (width - lastW) / 2));
            lastW = width;
        }

        GCanvas {
            id: sprite
            anchors.fill: parent
            onPaint: {
                const c = getContext("2d");
                const p = claude.px;
                c.reset();
                c.fillStyle = claude.bodyColor !== "" ? claude.bodyColor : (claude.angry ? claude.angryColor : "#D97757");
                c.fillRect(1 * p, 0, 10 * p, 5 * p);          // corpo
                if (claude.busy === "sixseven") {             // manine six-seven, alternate
                    const up = claude.frame === 0;
                    c.fillRect(0, (up ? 0 : 3) * p, p, 2 * p);
                    c.fillRect(11 * p, (up ? 3 : 0) * p, p, 2 * p);
                } else {
                    c.fillRect(0, 2 * p, p, 2 * p);           // braccia
                    c.fillRect(11 * p, 2 * p, p, 2 * p);
                }
                const legs = claude.frame === 0
                    ? [[2, 2], [4, 1], [7, 2], [9, 1]]
                    : [[2, 1], [4, 2], [7, 1], [9, 2]];
                for (const l of legs) c.fillRect(l[0] * p, 5 * p, p, l[1] * p);

                c.fillStyle = "#141413";
                if ((claude.busy === "meme" || claude.busy === "term") && claude.mood !== "") {
                    win.drawFace(c, p, claude.mood);
                } else if (claude.angry) {
                    // ti guarda dritto negli occhi, sopracciglia aggrottate
                    c.fillRect(3 * p, 2 * p, p, 1.5 * p);
                    c.fillRect(8 * p, 2 * p, p, 1.5 * p);
                    c.fillRect(2 * p, 0.6 * p, p, p / 2);
                    c.fillRect(3 * p, 1.1 * p, p, p / 2);
                    c.fillRect(9 * p, 0.6 * p, p, p / 2);
                    c.fillRect(8 * p, 1.1 * p, p, p / 2);
                    c.fillRect(5 * p, 4 * p, 2 * p, p / 2);   // bocca storta
                } else if (claude.busy === "sixseven") {
                    // occhi felici ^ ^ e bocca aperta
                    for (const ex of [3, 8]) {
                        c.fillRect((ex - 0.5) * p, 2 * p, p / 2, p / 2);
                        c.fillRect(ex * p, 1.5 * p, p / 2, p / 2);
                        c.fillRect((ex + 0.5) * p, 2 * p, p / 2, p / 2);
                    }
                    c.fillRect(5 * p, 3.3 * p, 2 * p, p);
                } else if (claude.busy === "ask" || claude.busy === "chat") {
                    // ti guarda, curioso
                    c.fillRect(3 * p, 1 * p, p, 2 * p);
                    c.fillRect(8 * p, 1 * p, p, 2 * p);
                    c.fillRect(5.5 * p, 3.6 * p, p, p / 2);
                } else if (claude.busy === "think") {
                    // pensa: occhi in alto, boccuccia di lato
                    c.fillRect(4.5 * p, 0.3 * p, p, 1.5 * p);
                    c.fillRect(8.5 * p, 0.3 * p, p, 1.5 * p);
                    c.fillRect(7 * p, 3.7 * p, 1.2 * p, p / 2);
                } else if (claude.tracking && claude.busy === "") {
                    // segue il cursore con gli occhi (lookX/lookY sono già nel verso dello schermo)
                    const ex = claude.facing ? claude.lookX : claude.lookX * claude.dir, ey = claude.lookY;
                    if (claude.blink) {
                        c.fillRect((3 + ex) * p, (2 + ey) * p, p, p / 2);
                        c.fillRect((8 + ex) * p, (2 + ey) * p, p, p / 2);
                    } else {
                        c.fillRect((3 + ex) * p, (1 + ey) * p, p, 2 * p);
                        c.fillRect((8 + ex) * p, (1 + ey) * p, p, 2 * p);
                    }
                    if (claude.blush) {
                        c.fillStyle = "#FF8FB1";
                        c.fillRect(1.4 * p, 3.2 * p, 1.4 * p, 0.7 * p);
                        c.fillRect(9.2 * p, 3.2 * p, 1.4 * p, 0.7 * p);
                    }
                } else if (claude.busy === "preboom") {
                    // ti guarda dritto, rassegnato
                    c.fillRect(3 * p, 1 * p, p, 2 * p);
                    c.fillRect(8 * p, 1 * p, p, 2 * p);
                    c.fillRect(5 * p, 4 * p, 2 * p, p / 2);   // bocca piatta
                } else if (claude.blink) {
                    c.fillRect(4 * p, 2 * p, p, p / 2);
                    c.fillRect(8 * p, 2 * p, p, p / 2);
                } else {
                    c.fillRect(4 * p, 1 * p, p, 2 * p);
                    c.fillRect(8 * p, 1 * p, p, 2 * p);
                }
            }
        }

        Rectangle {   // aura
            z: -1
            visible: claude.aura
            anchors.centerIn: parent
            width: claude.width * 1.7; height: claude.height * 2
            radius: width / 2
            color: "#FFE45C"
            SequentialAnimation on opacity {
                running: claude.aura; loops: Animation.Infinite
                NumberAnimation { to: 0.6; duration: 150 }
                NumberAnimation { to: 0.2; duration: 150 }
            }
        }
        GCanvas {      // braccia da idol
            id: idolArms
            visible: claude.pose !== ""
            x: -5 * claude.px; y: -5 * claude.px
            width: 22 * claude.px; height: 11 * claude.px
            property real pp: claude.px
            onPpChanged: requestPaint()
            onPaint: {
                const c = getContext("2d"); const p = claude.px;
                c.reset();
                const ox = 5 * p, oy = 5 * p;
                const B = (x, y, w, h) => c.fillRect(ox + x * p, oy + y * p, w * p, h * p);
                const pose = claude.pose;
                const heart = (x, y, s, col) => {
                    c.fillStyle = col;
                    B(x, y, s, s); B(x + 2 * s, y, s, s);
                    B(x - s * 0.5, y + s * 0.6, 4 * s, s);
                    B(x, y + 1.4 * s, 3 * s, s);
                    B(x + s, y + 2.2 * s, s, s * 0.8);
                };
                c.fillStyle = "#D97757";
                if (pose === "bigheart") {
                    // braccia sopra la testa a formare un cuore
                    for (const [x, y] of [[-0.6, 1], [-1, 0], [-1, -1], [-0.6, -2], [0.2, -2.8], [1.2, -3.3], [2.4, -3.4], [3.6, -3.1], [4.6, -2.5], [5.4, -1.8]]) {
                        B(x, y, 1.1, 1.1);
                        B(11 - x, y, 1.1, 1.1);
                    }
                    heart(4.6, -4.6, 0.9, "#FF4F8B");
                } else if (pose === "fingerheart") {
                    B(11, 1.6, 1, 1.2); B(11.8, 0.6, 1, 1.2); B(12.3, -0.4, 1.1, 1.1);   // braccio alzato
                    heart(13.4, -2.0, 0.55, "#FF4F8B");                                    // cuoricino tra le dita
                } else if (pose === "peace") {
                    B(11, 1.6, 1, 1.2); B(11.6, 0.6, 1, 1.1); B(11.2, -0.3, 1.2, 1);      // mano vicino all'occhio
                    B(11.1, -1.4, 0.4, 1.2); B(12.0, -1.4, 0.4, 1.2);                     // V
                } else if (pose === "wave") {
                    const up = claude.frame === 0;
                    B(-0.4, 1.4, 1, 1.2); B(-1.2, 0.4, 1, 1.2);
                    B(up ? -2.0 : -1.2, -0.7, 1.1, 1.2);                                   // manina che saluta
                }
            }
        }
        GCanvas {      // bicipiti enormi
            id: muscles
            visible: claude.flex
            x: -5 * claude.px; y: -4 * claude.px
            width: 22 * claude.px; height: 10 * claude.px
            property real pp: claude.px
            onPpChanged: requestPaint()
            onVisibleChanged: requestPaint()
            onPaint: {
                const c = getContext("2d"); const p = claude.px;
                c.reset();
                const ox = 5 * p, oy = 4 * p;
                const b = 1.0 + 0.55 * claude.pump;            // gonfiore del bicipite
                for (const side of [-1, 1]) {
                    // asse: spalla del Claude -> fuori -> avambraccio su
                    const sx = side < 0 ? ox : ox + 12 * p;    // bordo esterno del corpo
                    const X = (dx) => sx + side * dx * p;
                    c.fillStyle = "#D97757";
                    c.fillRect(Math.min(X(0), X(3.2)), oy + 2.2 * p, 3.2 * p, 1.5 * p);   // braccio
                    c.fillRect(Math.min(X(2.2), X(3.6)), oy - 1.6 * p, 1.4 * p, 4.6 * p); // avambraccio
                    c.fillRect(Math.min(X(2.0), X(3.8)), oy - 2.6 * p, 1.8 * p, 1.4 * p); // pugno
                    c.beginPath();                                                          // bicipite
                    c.ellipse(X(1.5) - 1.3 * b * p, oy + 2.4 * p - 1.7 * b * p, 2.6 * b * p, 1.9 * b * p);
                    c.fill();
                    c.fillStyle = "#E8956F";                                                // riflesso
                    c.fillRect(X(1.3) - 0.3 * p, oy + 2.4 * p - 1.2 * b * p, 0.6 * p, 0.35 * p);
                    c.fillStyle = "#B85A3C";                                                // vene
                    c.fillRect(X(2.6) - 0.1 * p, oy - 0.6 * p, 0.2 * p, 1.6 * p);
                }
            }
        }
        SequentialAnimation {
            id: pumpAnim; loops: Animation.Infinite
            NumberAnimation { target: claude; property: "pump"; to: 1; duration: 260; easing.type: Easing.OutQuad }
            PauseAnimation { duration: 350 }
            NumberAnimation { target: claude; property: "pump"; to: 0.2; duration: 220; easing.type: Easing.InQuad }
        }
        GCanvas {      // occhiali da sole
            id: shades
            visible: claude.glasses
            width: claude.width; height: claude.height
            y: -claude.glassesOff
            property real pp: claude.px
            onPpChanged: requestPaint()
            onVisibleChanged: requestPaint()
            onPaint: {
                const c = getContext("2d"); const p = claude.px;
                c.reset();
                c.fillStyle = "#0B0B0B";
                c.fillRect(2 * p, 1 * p, 3 * p, 1.6 * p);
                c.fillRect(7 * p, 1 * p, 3 * p, 1.6 * p);
                c.fillRect(5 * p, 1.2 * p, 2 * p, 0.4 * p);
                c.fillStyle = "#FFFFFF";
                c.fillRect(2.4 * p, 1.2 * p, 0.6 * p, 0.4 * p);
                c.fillRect(7.4 * p, 1.2 * p, 0.6 * p, 0.4 * p);
            }
        }
        GCanvas {      // corna
            cached: true
            visible: claude.horns
            width: claude.width; height: 2 * claude.px
            y: -height + 1
            property real pp: claude.px
            onPpChanged: requestPaint()
            onVisibleChanged: requestPaint()
            onPaint: {
                const c = getContext("2d"); const p = claude.px;
                c.reset();
                c.fillStyle = "#2A0A0A";
                for (const hx of [2, 9]) {
                    c.beginPath();
                    c.moveTo(hx * p, height); c.lineTo((hx + 1.2) * p, height); c.lineTo((hx + (hx < 5 ? -0.4 : 1.6)) * p, 0);
                    c.closePath(); c.fill();
                }
            }
        }
        NumberAnimation { id: glassesAnim; target: claude; property: "glassesOff"; from: 60; to: 0; duration: 700; easing.type: Easing.OutBounce }
        SequentialAnimation {
            id: swayAnim; loops: Animation.Infinite
            NumberAnimation { target: claude; property: "rotation"; to: 7; duration: 1100; easing.type: Easing.InOutSine }
            NumberAnimation { target: claude; property: "rotation"; to: -7; duration: 1100; easing.type: Easing.InOutSine }
        }
        NumberAnimation { id: levitate; target: claude; property: "freeY"; duration: 1500; easing.type: Easing.InOutSine }
        NumberAnimation { id: peekAnim; target: claude; property: "x"; duration: 700; easing.type: Easing.OutQuad }
        NumberAnimation {
            id: fallAnim; target: claude; property: "hop"; to: 0
            duration: 800; easing.type: Easing.OutBounce
            onFinished: { claude.busy = ""; claude.walking = true; }
        }

        // respira quando sta fermo (lo scala dal basso, i piedi restano a terra)
        SequentialAnimation {
            running: claude.busy === "" && (!claude.walking || claude.watching) && claude.visible
            loops: Animation.Infinite
            NumberAnimation { target: claude; property: "breath"; to: 1.06; duration: 900; easing.type: Easing.InOutSine }
            NumberAnimation { target: claude; property: "breath"; to: 1.0; duration: 900; easing.type: Easing.InOutSine }
            onRunningChanged: if (!running) claude.breath = 1
        }

        MouseArea {
            anchors.fill: parent
            enabled: !win.fullInput
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onPressed: (m) => {
                if (m.button === Qt.RightButton) { win.startChat(); return; }   // clic destro: chat
                win.pressX = claude.x + m.x; win.pressY = claude.y + m.y;
                if (claude.busy === "") { claude.walking = false; holdTimer.restart(); }
            }
            onReleased: (m) => {
                if (m.button === Qt.RightButton) return;
                if (claude.busy === "kame") win.kameRelease();
                else if (holdTimer.running) { holdTimer.stop(); win.react(win.pressX, win.pressY); }
                else if (claude.busy !== "") win.react(win.pressX, win.pressY);
            }
        }

        SequentialAnimation {
            id: hopAnim
            NumberAnimation { target: claude; property: "hop"; to: 18; duration: 180; easing.type: Easing.OutQuad }
            NumberAnimation { target: claude; property: "hop"; to: 0;  duration: 220; easing.type: Easing.InQuad }
        }
        NumberAnimation {
            id: dropIn
            target: claude; property: "hop"; from: 240; to: 0
            duration: 900; easing.type: Easing.OutBounce
            onFinished: claude.busy = ""
        }
    }

    // simbolo di rabbia
    Text {
        z: 11
        visible: claude.angry
        text: "💢"
        font.pixelSize: claude.busy === "angry" ? 18 + claude.rage * 5 : 34
        x: claude.x + claude.width - font.pixelSize / 3
        y: claude.y - font.pixelSize
        SequentialAnimation on scale {
            running: claude.angry; loops: Animation.Infinite
            NumberAnimation { to: 1.3; duration: 300 }
            NumberAnimation { to: 1.0; duration: 300 }
        }
    }

    // BOOM
    Text {
        id: boomText
        z: 12
        text: "BOOM!"
        font.pixelSize: 26; font.bold: true; font.family: "monospace"
        color: "#F5A623"
        style: Text.Outline; styleColor: "#141413"
        opacity: 0
        property real cx: 0
        x: cx - width / 2
        y: win.height - 90
        SequentialAnimation {
            id: boomAnim
            ParallelAnimation {
                NumberAnimation { target: boomText; property: "opacity"; from: 1; to: 1; duration: 10 }
                NumberAnimation { target: boomText; property: "scale"; from: 0.3; to: 1.4; duration: 250; easing.type: Easing.OutBack }
            }
            PauseAnimation { duration: 500 }
            NumberAnimation { target: boomText; property: "opacity"; to: 0; duration: 400 }
        }
    }

    // fiore
    Item {
        id: flower
        z: 9
        width: 5 * 4; height: 8 * 4
        visible: false
        scale: 0
        x: claude.dir > 0 ? claude.x + claude.width + 2 : claude.x - width - 2
        y: win.height - height - 6
        GCanvas {
            anchors.fill: parent
            onPaint: {
                const c = getContext("2d");
                const p = 4;
                c.fillStyle = "#4CAF50";
                c.fillRect(2 * p, 3 * p, p, 5 * p);           // stelo
                c.fillRect(3 * p, 5 * p, p, p);               // foglia
                c.fillStyle = "#FF6FB5";
                c.fillRect(2 * p, 0, p, p);                    // petali
                c.fillRect(1 * p, 1 * p, p, p);
                c.fillRect(3 * p, 1 * p, p, p);
                c.fillRect(2 * p, 2 * p, p, p);
                c.fillRect(0, 1 * p, p, p);
                c.fillRect(4 * p, 1 * p, p, p);
                c.fillStyle = "#FFD23F";
                c.fillRect(2 * p, 1 * p, p, p);               // centro
            }
        }
        NumberAnimation on scale { id: flowerGrow; running: false; from: 0; to: 1; duration: 350; easing.type: Easing.OutBack }
        SequentialAnimation on rotation {
            running: flower.visible; loops: Animation.Infinite
            NumberAnimation { to: 8; duration: 400 }
            NumberAnimation { to: -8; duration: 400 }
        }
    }

    // fumetto
    Rectangle {
        id: bubble
        z: 60
        visible: false
        property string msg: ""
        color: "#FAF9F5"
        border.color: "#141413"; border.width: 2
        radius: 8
        width: Math.min(260, Math.max(bubbleText.implicitWidth, claude.busy === "chat" ? 240 : claude.busy === "ask" ? 150 : 0) + 20)
        height: bubbleText.implicitHeight + ((claude.busy === "ask" || claude.busy === "chat") ? 34 : 0) + 14
        x: Math.max(4, Math.min(win.width - width - 4, claude.x + claude.width / 2 - width / 2))
        y: Math.max(4, claude.y - height - 14)
        Text {
            id: bubbleText
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top; anchors.topMargin: 7
            width: Math.min(240, implicitWidth)
            text: bubble.msg
            wrapMode: Text.WordWrap
            color: "#141413"
            font.pixelSize: 13
        }
        Rectangle {
            visible: claude.busy === "ask"
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom; anchors.bottomMargin: 8
            width: parent.width - 20; height: 26
            radius: 5
            color: "#FFFFFF"; border.color: "#D97757"; border.width: 2
            TextInput {
                id: numberInput
                anchors.fill: parent; anchors.margins: 5
                font.pixelSize: 14
                color: "#141413"
                maximumLength: 12
                horizontalAlignment: TextInput.AlignHCenter
                onAccepted: win.answer(text)
                Keys.onEscapePressed: win.answer(null)
            }
        }
        Rectangle {   // casella della chat (clic destro)
            visible: claude.busy === "chat"
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom; anchors.bottomMargin: 8
            width: parent.width - 20; height: 26
            radius: 5
            color: "#FFFFFF"; border.color: "#D97757"; border.width: 2
            TextInput {
                id: chatInput
                anchors.fill: parent; anchors.margins: 5
                font.pixelSize: 13
                color: "#141413"
                maximumLength: 300
                clip: true
                onAccepted: win.sendChat(text)
                onTextChanged: chatTimeout.restart()
                Keys.onEscapePressed: win.sendChat(null)
            }
        }
        Rectangle {   // codina
            width: 10; height: 10; rotation: 45
            color: "#FAF9F5"; border.color: "#141413"; border.width: 2
            x: Math.max(8, Math.min(bubble.width - 18, claude.x + claude.width / 2 - bubble.x - 5))
            y: bubble.height - 6
            z: -1
        }
    }

    function say(msg, ms) {
        bubble.msg = msg;
        bubble.visible = true;
        bubbleHide.interval = ms;
        bubbleHide.restart();
    }

    // ---------- Azioni al clic ----------
    property string nextAction: "ask"

    function react(cx, cy) {
        if (win.fullInput) return;
        if (claude.busy === "angry") {   // cliccarlo mentre è arrabbiato non è una buona idea
            claude.rage = Math.min(claude.rage + 1, 12);
            if (claude.rage >= 12) { startChase(cx, cy); return; }
            claude.px = 4 + claude.rage * 1.2;
            claude.angryColor = Qt.hsla(Math.random(), 0.75 + Math.random() * 0.25, 0.4 + Math.random() * 0.25, 1).toString();
            const lines = [
                ["Grrr.", "Non. Toccarmi.", "Ti ho visto."],
                ["SMETTILA.", "Ho detto BASTA.", "Ultimo avvertimento."],
                ["GRRRRAAAH!", "ADESSO BASTA!!", "SONO ENORME E FURIOSO!!!"]
            ][Math.min(2, Math.floor((claude.rage - 1) / 4))];
            say(lines[Math.floor(Math.random() * lines.length)], 1800);
            shakeBurst.restart();
            angryEnd.restart();      // altri 5 secondi di rabbia dall'ultimo clic
            return;
        }
        if (claude.busy !== "") return;
        hopAnim.stop(); claude.hop = 0;
        claude.walking = false;
        claude.frame = 0;
        resume.stop();
        // azione forzata una volta sola (poi torna casuale)
        const forced = { fact: 0, boom: 1, angry: 2, flower: 3, sixseven: 4, ask: 5, idol: 6 }[win.nextAction];
        win.nextAction = "";
        const r = forced !== undefined ? forced : Math.floor(Math.random() * 7);
        if (r === 0) doFact();
        else if (r === 1) doBoom();
        else if (r === 2) doAngry();
        else if (r === 3) doFlower();
        else if (r === 4) doSixSeven();
        else if (r === 5) doAsk();
        else doIdol();
    }

    function poof(cx, cy) {
        spawn(25, cx, cy, ["#DDDDDD", "#BBBBBB", "#FFFFFF"], "boom");
    }

    // ---------- SIX SEVENNN ----------
    function doSixSeven() {
        poof(claude.x + claude.width / 2, claude.y + claude.height / 2);
        claude.busy = "sixseven";
        claude.px = 8;
        claude.x = win.width / 2 - 6 * 8;
        claude.freeY = win.height / 2 - 3.5 * 8;
        poof(win.width / 2, win.height / 2);
        sixText.text = "SIX";
        sixSeq.restart();
    }

    Text {
        id: sixText
        z: 30
        visible: claude.busy === "sixseven"
        font.pixelSize: 44; font.bold: true; font.family: "monospace"
        color: "#FFD23F"
        style: Text.Outline; styleColor: "#141413"
        x: win.width / 2 - width / 2
        y: win.height / 2 - 3.5 * 8 - height - 20
        rotation: claude.frame === 0 ? -6 : 6
    }

    SequentialAnimation {
        id: sixSeq
        NumberAnimation { target: sixText; property: "scale"; from: 0.2; to: 1.2; duration: 200; easing.type: Easing.OutBack }
        PauseAnimation { duration: 450 }
        ScriptAction { script: sixText.text = "SIX SEVENNN" }
        NumberAnimation { target: sixText; property: "scale"; from: 0.6; to: 1.4; duration: 220; easing.type: Easing.OutBack }
        PauseAnimation { duration: 900 }
        ScriptAction { script: sixText.text = "SIX SEVENNNNN 🤲" }
        NumberAnimation { target: sixText; property: "scale"; from: 1.0; to: 1.6; duration: 250; easing.type: Easing.OutBack }
        PauseAnimation { duration: 1200 }
        ScriptAction {
            script: {
                poof(win.width / 2, win.height / 2);
                claude.busy = "drop";
                claude.px = 4;
                claude.lastW = 48;
                claude.x = Math.random() * (win.width - 48);
                claude.walking = true;
                dropIn.restart();
            }
        }
    }

    // ---------- Ti chiede un numero ----------
    function doAsk() {
        claude.busy = "ask";
        numberInput.text = "";
        say("Dimmi un numero:", 20000);
        askTimeout.restart();
        Qt.callLater(() => numberInput.forceActiveFocus());
    }

    Timer { id: askTimeout; interval: 20000; onTriggered: win.answer(null) }

    function answer(t) {
        if (claude.busy !== "ask") return;
        askTimeout.stop();
        numberInput.focus = false;
        const v = t === null ? null : t.trim();
        if (v === "67") { startScare(); return; }
        const memes = { "69": meme69, "420": meme420, "42": meme42, "404": meme404, "1337": meme1337,
                        "9000": meme9000, "666": meme666, "777": meme777, "21": meme21, "3": meme3 };
        if (memes[v]) { claude.busy = "meme"; memes[v](); return; }
        if (v !== null && v.toLowerCase() === "poke") { claude.busy = "meme"; doPoke(); return; }
        if (v !== null && v !== "" && !isNaN(Number(v))) { claude.busy = "meme"; numberJoke(v); return; }
        claude.busy = "";
        claude.walking = true;
        say(v === null || v === "" ? "Va bene, tienitelo per te." : "\"" + v + "\" non è un numero. Bocciato.", 3000);
        memeDone();
    }

    // ---------- Chat (clic destro): risponde un Claude vero, tramite Claude Code ----------
    // Usa il comando `claude` già installato e loggato (niente chiavi API): modello Haiku,
    // nessuno strumento, nessun server MCP, sessione non salvata. Ci mette qualche secondo.
    readonly property string chatSystem: "Sei il mini Claude: una piccola mascotte arancione in pixel art che vive sul "
        + "desktop Linux dell'utente e passeggia sul fondo dello schermo. L'utente ti ha cliccato col tasto destro "
        + "e ti ha scritto un messaggio. Rispondi in italiano, con tono informale, simpatico e un po' meme "
        + "(va bene dire 'bro'). Massimo due frasi brevi, meno di 35 parole in tutto: la risposta va in un fumetto "
        + "piccolo. Solo testo semplice: niente markdown, niente elenchi, niente blocchi di codice."
    function stopForAction() {
        hopAnim.stop(); claude.hop = 0;
        claude.walking = false; claude.watching = false;
        claude.frame = 0;
        resume.stop();
    }
    function startChat() {
        if (claude.busy !== "" || win.fullInput || win.battleInput) return;
        stopForAction();
        claude.busy = "chat";
        chatInput.text = "";
        say("Chiedimi qualcosa:", 120000);
        chatTimeout.restart();
        Qt.callLater(() => chatInput.forceActiveFocus());
    }
    Timer { id: chatTimeout; interval: 30000; onTriggered: win.sendChat(null) }
    function sendChat(t) {
        if (claude.busy !== "chat") return;
        chatTimeout.stop();
        chatInput.focus = false;
        const q = t === null ? "" : t.trim();
        if (q === "") { claude.busy = ""; claude.walking = true; say("Ok, sarà per un'altra volta.", 2000); return; }
        askClaude(q);
    }
    function askClaude(q) {
        if (claude.busy !== "" && claude.busy !== "chat") return;
        stopForAction();
        claude.busy = "think";
        thinkDots.n = 0;
        say("·", 120000);
        thinkDots.restart();
        chatProc.command = ["claude", "-p", "--model", "haiku", "--tools", "", "--strict-mcp-config",
                            "--no-session-persistence", "--setting-sources", "", "--disable-slash-commands",
                            "--system-prompt", chatSystem, "--", q];
        chatProc.running = true;
        chatKill.restart();
    }
    Timer {   // puntini mentre pensa
        id: thinkDots; interval: 350; repeat: true
        property int n: 0
        onTriggered: { n = (n + 1) % 3; bubble.msg = ["·", "· ·", "· · ·"][n]; }
    }
    Timer { id: chatKill; interval: 60000; onTriggered: { chatProc.running = false; win.chatAnswer("", "Ci sto mettendo troppo. Lascia stare, bro.") } }
    Process {
        id: chatProc
        workingDirectory: win.spriteDir
        stdout: StdioCollector { onStreamFinished: win.chatAnswer(this.text) }
        onExited: (code) => { if (code !== 0) win.chatAnswer("") }
    }
    function chatAnswer(text, fallback) {
        if (claude.busy !== "think") return;
        chatKill.stop(); thinkDots.stop();
        let a = (text || "").replace(/[*_`#>]/g, "").replace(/\s+/g, " ").trim();
        if (a.length > 240) a = a.slice(0, 237) + "...";
        if (a === "") a = fallback || "Il mio cervello grande non risponde. Riprova tra poco.";
        const ms = Math.max(4000, Math.min(14000, 2500 + a.length * 55));
        claude.busy = "talk";
        say(a, ms);
        chatEnd.interval = ms;
        chatEnd.restart();
    }
    Timer { id: chatEnd; onTriggered: if (claude.busy === "talk") { claude.busy = ""; claude.walking = true; } }

    // ---------- Reazioni al terminale ----------
    // L'hook di fish (extras/mini-claude.fish) chiama `term` dopo un comando fallito o dopo
    // un comando lungo finito bene. Non commenta ogni comando: al massimo uno ogni 15 s,
    // più gli errori di fila (3, 6, 10).
    property int failStreak: 0
    property real termLast: 0
    function fmtDur(ms) {
        const s = Math.round(ms / 1000);
        return s < 60 ? s + " s" : Math.floor(s / 60) + " min" + (s % 60 ? " " + (s % 60) + " s" : "");
    }
    function termEvent(code, ms, cmd) {
        const now = Date.now();
        const name = String(cmd || "").trim().split(/\s+/)[0] || "quel comando";
        if (code !== 0) failStreak++; else failStreak = 0;
        const streak = failStreak;
        const milestone = streak === 3 || streak === 6 || streak === 10;
        if (claude.busy !== "" || win.fullInput || win.battleInput || win.scareOn || win.demoOn || !claude.visible) return;
        if (!milestone && now - termLast < 15000) return;
        termLast = now;
        let line;
        if (code === 0) {
            line = pick(["\"" + name + "\" finito in " + fmtDur(ms) + ". Lesgo 🎉",
                         "Fatto! " + fmtDur(ms) + " di attesa, ma ce l'abbiamo fatta.",
                         fmtDur(ms) + " dopo: finito. GG."]);
        } else if (streak === 10) line = "10 errori di fila. Clic destro su di me e chiedi aiuto, bro.";
        else if (streak === 6) line = "Sei errori di fila. Ormai è una relazione tossica col terminale.";
        else if (streak === 3) line = pick(["Tre errori di fila... pausa caffè?", "Bro, respira. Rileggi l'errore con calma."]);
        else if (code === 127) line = pick(["Comando non trovato: \"" + name + "\". Typo?", "\"" + name + "\" non esiste, bro."]);
        else if (code === 126) line = "Permesso negato. Ti manca un chmod +x?";
        else line = pick(["\"" + name + "\" è uscito con " + code + ". Capita.",
                          "Errore " + code + ". Non è colpa tua. Forse.",
                          "Exit " + code + "... skill issue? Scherzo.",
                          "\"" + name + "\" ha detto di no."]);
        stopForAction();
        claude.busy = "term";
        claude.mood = code === 0 ? "happy" : "sad";
        say(line, 3500);
        if (code === 0) {
            hopAnim.restart();
            spawn(26, claude.x + claude.width / 2, claude.y, ["#FFD23F", "#FF6FB5", "#4FC3F7", "#81C784", "#FFFFFF"], "confetti");
        }
        termEnd.restart();
    }
    Timer { id: termEnd; interval: 3600; onTriggered: if (claude.busy === "term") { claude.busy = ""; claude.mood = ""; claude.walking = true; } }

    // ---------- Occhi della folla ----------
    // I Claude della folla sono immagini già pronte: gli occhi non si possono ridisegnare.
    // Ai più vicini al cursore (massimo 48) si appoggia sopra un paio di occhi veri, presi
    // da un pool e riusati: per gli altri non costa niente. Seguono il Claude da soli perché
    // diventano figli del suo Item (che cammina col suo XAnimator).
    // occhi che seguono il cursore per le skin in pixel art (vedi ClaudeLook.qml)
    readonly property var crowdSkinEyes: ({
        catbbi:   [[15, 5, 6, 6, "#FFFFFF", 0, "", [16, 5, 5, 6, "#1E1B18", 2]], [27, 5, 6, 6, "#FFFFFF", 0, "", [27, 5, 5, 6, "#1E1B18", 2]]],
        myngmyng: [[12, 3, 7, 7, "#1E1B18", 3.5, "", [13, 4, 3, 3, "#FFFFFF", 1.5]], [29, 3, 7, 7, "#1E1B18", 3.5, "", [30, 4, 3, 3, "#FFFFFF", 1.5]]],
        dalring:  [[14, 5, 5, 3, "#00000000", 0, "col", [14, 5, 5, 3, "#1E1B18", 1.5]], [29, 5, 5, 3, "#00000000", 0, "col", [29, 5, 5, 3, "#1E1B18", 1.5]]],
        woonbaby: [[11, 7, 3, 3, "#00000000", 0, "col", [11, 7, 3, 3, "#1E1B18", 1.5]], [34, 7, 3, 3, "#00000000", 0, "col", [34, 7, 3, 3, "#1E1B18", 1.5]]],
        tatpung:  [[14, 8, 8, 4, "#F2F2F2", 1.5, "", [17, 8, 4, 4, "#1E1B18", 1]], [26, 8, 8, 4, "#F2F2F2", 1.5, "", [27, 8, 4, 4, "#1E1B18", 1]]]
    })
    property var eyePool: []
    property var eyeUsers: []
    Item { id: eyeHolder; visible: false }
    Component {
        id: crowdEyesComp
        Item {
            id: ce
            width: 48; height: 28
            visible: false
            property string skin: ""
            property color col: "#D97757"
            property real ex: 0          // direzione dello sguardo sullo schermo, -1..1
            property real ey: 0
            property bool flip: false    // il Claude cammina verso sinistra (immagine specchiata)
            function fx(x, w) { return flip ? 48 - x - w : x; }
            Repeater {                   // Claude normale: orbita del colore del corpo + occhio spostato
                model: ce.skin === "" ? [16, 32] : []
                Item {
                    required property int modelData
                    Rectangle { x: ce.fx(modelData - 2, 8); y: 2; width: 8; height: 12; color: ce.col }
                    Rectangle { x: ce.fx(modelData, 4) + 2 * ce.ex; y: 4 + 2 * ce.ey; width: 4; height: 8; color: "#141413" }
                }
            }
            Repeater {                   // Keeho: iride azzurra, si sposta la pupilla
                model: ce.skin === "keeho" ? [[16, 8, 4], [32, 7, 5]] : []
                Item {
                    required property var modelData
                    Rectangle { x: ce.fx(modelData[0], 4); y: modelData[1]; width: 4; height: modelData[2]; color: "#6FB3EE" }
                    Rectangle { x: ce.fx(modelData[0], 4) + 1 + ce.ex; y: modelData[1] + modelData[2] / 2 - 1 + ce.ey; width: 2; height: 2; color: "#141413" }
                }
            }
            Repeater {                   // skin in pixel art: occhio fermo + riflesso che si sposta, o pupilla che si sposta
                model: win.crowdSkinEyes[ce.skin] || []
                Item {
                    required property var modelData     // [x, y, w, h, colore occhio, raggio, fondo?, mobile: [x, y, w, h, colore, raggio]]
                    Rectangle { visible: modelData[6] !== ""; x: ce.fx(modelData[0] - 1, modelData[2] + 2); y: modelData[1] - 1; width: modelData[2] + 2; height: modelData[3] + 2; color: modelData[6] === "col" ? ce.col : (modelData[6] || "transparent") }
                    Rectangle { x: ce.fx(modelData[0], modelData[2]); y: modelData[1]; width: modelData[2]; height: modelData[3]; radius: modelData[5]; color: modelData[4] }
                    Rectangle {
                        readonly property var m: modelData[7]
                        x: ce.fx(m[0], m[2]) + 1.5 * ce.ex; y: m[1] + 1.5 * ce.ey; width: m[2]; height: m[3]; radius: m[5]; color: m[4]
                    }
                }
            }
            Repeater {                   // 312: occhioni neri, si sposta il riflesso
                model: ce.skin === "312" ? [14, 29] : []
                Item {
                    required property int modelData
                    Rectangle { x: ce.fx(modelData, 7); y: 3; width: 7; height: 10; radius: 3.5; color: "#141413" }
                    Rectangle { x: ce.fx(modelData, 7) + 2 + 1.5 * ce.ex; y: 6 + 2 * ce.ey; width: 3; height: 3; radius: 1.5; color: "#FFFFFF" }
                }
            }
        }
    }
    function crowdEyes(on, now) {
        const R2 = 320 * 320, MAX = 48, cr = crowd, hx = win.hx, hy = win.hy;
        let cand = [];
        if (on) {
            for (let i = 0; i < cr.length; i++) {
                const c = cr[i];
                if (c.st !== "walk" || c.sq || !c.it) continue;
                const dx = hx - (curX(c, now) + 24), dy = hy - (c.y + 8), d2 = dx * dx + dy * dy;
                if (d2 < R2) cand.push([d2, c, dx, dy]);
            }
            if (cand.length > MAX) { cand.sort((a, b) => a[0] - b[0]); cand = cand.slice(0, MAX); }
        }
        if (cand.length === 0 && eyeUsers.length === 0) return;
        const keep = new Set(cand.map(e => e[1]));
        for (const c of eyeUsers) {
            if (keep.has(c) || !c.eyes) continue;
            c.eyes.visible = false; c.eyes.parent = eyeHolder; eyePool.push(c.eyes); c.eyes = null;
        }
        const q = v => Math.round(Math.max(-1, Math.min(1, v)) * 2) / 2;
        for (const [d2, c, dx, dy] of cand) {
            let e = c.eyes;
            if (!e) {
                e = eyePool.pop() || crowdEyesComp.createObject(eyeHolder);
                c.eyes = e; e.parent = c.it; e.skin = c.skin; e.col = c.col;
            }
            const k = 1 / Math.max(Math.sqrt(d2), 40);
            e.ex = q(dx * k); e.ey = q(dy * k);
            e.flip = c.dir < 0;
            e.visible = !c.blinkOn;
        }
        eyeUsers = cand.map(e => e[1]);
    }

    // ---------- Occhi che seguono il cursore ----------
    // 20 volte al secondo, solo mentre il cursore è sopra alla nostra superficie (o appena uscito).
    // Lontano: lo segue con gli occhi mentre cammina. Vicino: si ferma, si gira e lo guarda
    // (finché il cursore si muove). Sopra di lui: arrossisce.
    Timer {
        interval: 50; repeat: true
        running: deskHover.hovered || claude.tracking || win.eyeUsers.length > 0
        onTriggered: win.eyeTick()
    }
    function eyeTick() {
        const now = Date.now(), on = deskHover.hovered;
        if (on && win.crowdCount > 0 && win.dragIdx < 0) win.crowdHover = win.crowdAt(win.hx, win.hy) >= 0;
        crowdEyes(on || now - win.hoverLost < 900, now);
        const free = claude.busy === "" && claude.visible && !win.fullInput;
        if (!free || (!on && now - win.hoverLost > 900)) {
            claude.tracking = false; claude.watching = false; claude.blush = false;
            return;
        }
        const cx = claude.x + claude.width / 2, cy = claude.y + 2 * claude.px;
        const dx = win.hx - cx, dy = win.hy - cy, d = Math.hypot(dx, dy);
        const k = 1 / Math.max(d, 50), q = v => Math.round(v * 4) / 4;
        claude.lookX = q(Math.max(-1, Math.min(1, dx * k)));
        claude.lookY = q(Math.max(-0.75, Math.min(0.5, dy * k * 0.75)));
        claude.tracking = true;
        const near = on && d < 200 && now - win.hoverAt < 4000;     // cursore vicino e in movimento
        if (near && Math.abs(dx) > 12) claude.dir = dx > 0 ? 1 : -1;
        claude.watching = near;
        claude.blush = on && win.hx >= claude.x - 6 && win.hx <= claude.x + claude.width + 6
                          && win.hy >= claude.y - 6 && win.hy <= claude.y + claude.height + 6;
    }

    // ================= NUMERI MEME =================
    function rnd(a, b) { return a + Math.random() * (b - a); }
    function pick(arr) { return arr[Math.floor(Math.random() * arr.length)]; }

    // --- timeline: lista di [ritardo_ms, funzione] eseguite in sequenza
    property var tl: []
    function run(steps) { tl = steps.slice(); tlTimer.stop(); tlTimer.interval = Math.max(1, tl[0][0]); tlTimer.restart(); }
    Timer {
        id: tlTimer
        onTriggered: {
            if (win.tl.length === 0) return;
            const st = win.tl.shift();
            st[1]();
            if (win.tl.length > 0) { interval = Math.max(1, win.tl[0][0]); restart(); }
        }
    }

    // --- facce
    function drawFace(c, p, mood) {
        const E = (x, y, w, h) => c.fillRect(x * p, y * p, w * p, h * p);
        c.fillStyle = "#141413";
        if (mood === "happy") {
            for (const ex of [3, 8]) { E(ex - 0.5, 2, 0.5, 0.5); E(ex, 1.5, 0.5, 0.5); E(ex + 0.5, 2, 0.5, 0.5); }
            E(5, 3.3, 2, 1);
        } else if (mood === "idol") {
            E(2.5, 2, 0.5, 0.5); E(3, 1.6, 0.5, 0.5); E(3.5, 2, 0.5, 0.5);   // occhiolino ^
            E(8, 1, 1.2, 1.9);                                               // occhio aperto
            c.fillStyle = "#FFFFFF"; E(8.2, 1.2, 0.4, 0.4);                  // luccichio
            c.fillStyle = "#FF8FB1"; E(1.6, 3, 1.2, 0.6); E(9.2, 3, 1.2, 0.6); // guanciotte rosa
            c.fillStyle = "#141413";
            E(5, 3.6, 0.5, 0.4); E(5.5, 3.9, 0.5, 0.4); E(6, 3.6, 0.5, 0.4); E(6.5, 3.9, 0.5, 0.4); E(7, 3.6, 0.5, 0.4); // bocca "w"
        } else if (mood === "chill") {
            E(2.7, 1.6, 1.6, 0.35); E(7.7, 1.6, 1.6, 0.35);
            E(3, 1.95, 1, 0.6); E(8, 1.95, 1, 0.6);
            E(5, 3.7, 2, 0.4);
        } else if (mood === "smug") {
            E(2.8, 2, 1.4, 0.4); E(8, 1, 1, 2);
            E(5.5, 3.8, 2, 0.4); E(7.4, 3.4, 0.5, 0.4);
        } else if (mood === "sad") {
            E(3, 1.9, 1, 1.3); E(8, 1.9, 1, 1.3);
            E(2.3, 1.3, 0.7, 0.35); E(3.1, 0.9, 0.7, 0.35);
            E(8.2, 0.9, 0.7, 0.35); E(9.0, 1.3, 0.7, 0.35);
            E(5, 3.9, 2, 0.4); E(4.6, 4.25, 0.5, 0.4); E(6.9, 4.25, 0.5, 0.4);
        } else if (mood === "evil") {
            E(2, 0.6, 1, 0.5); E(3, 1.1, 1, 0.5); E(9, 0.6, 1, 0.5); E(8, 1.1, 1, 0.5);
            E(2.5, 3.2, 7, 1.2);
            c.fillStyle = "#FF2A2A"; E(3, 1.7, 1, 1); E(8, 1.7, 1, 1);
            c.fillStyle = "#F4F1E8";
            for (let i = 0; i < 6; i++) E(2.8 + i * 1.1, 3.2, 0.5, 0.45);
        } else if (mood === "power") {
            E(2, 0.6, 1, 0.5); E(3, 1.1, 1, 0.5); E(9, 0.6, 1, 0.5); E(8, 1.1, 1, 0.5);
            E(3, 1.9, 1, 1.2); E(8, 1.9, 1, 1.2);
            E(4.5, 3.6, 3, 0.9);
        } else {   // normal, guarda verso di te
            E(3, 1, 1, 2); E(8, 1, 1, 2);
        }
    }

    // --- emettitori di particelle
    property string emitMode: ""
    function emit(o) {
        if (particles.length >= maxParticles) return;
        const d = { kind: "custom", rot: 0, vr: 0, t: 0, g: 0, drag: 1, grow: 0, alpha: 1, shape: "rect", vx: 0, vy: 0, w: 4, h: 4, life: 60 };
        for (const k in o) d[k] = o[k];
        particles.push(d);
    }
    Timer {
        interval: 50; repeat: true; running: win.emitMode !== ""
        onTriggered: {
            const cx = claude.x + claude.width / 2;
            const m = win.emitMode;
            if (m === "smoke") {
                win.emit({ x: cx + win.rnd(-8, 8), y: claude.y + 2, vx: win.rnd(-0.4, 0.4), vy: win.rnd(-1.0, -0.5), drag: 0.995,
                           w: 7, h: 7, grow: 0.3, shape: "circle", alpha: 0.45, life: 100,
                           color: win.pick(["#9CAF88", "#B8C4A8", "#CFCFCF"]) });
            } else if (m === "stars") {
                for (let i = 0; i < 2; i++)
                    win.emit({ x: win.rnd(0, win.width), y: win.rnd(0, win.height * 0.85), w: 3, h: 3, shape: "circle",
                               twinkle: true, life: 70, color: win.pick(["#FFFFFF", "#FFF3B0", "#B3E5FC"]) });
            } else if (m === "sparks") {
                for (let i = 0; i < 3; i++)
                    win.emit({ x: cx + win.rnd(-claude.width / 2, claude.width / 2), y: claude.y + claude.height,
                               vy: win.rnd(-5, -2), w: 2, h: 7, life: 40, color: win.pick(["#FFE45C", "#FFFFFF", "#FFC83D"]) });
            } else if (m === "flames") {
                for (let i = 0; i < 3; i++)
                    win.emit({ x: cx + win.rnd(-90, 90), y: win.height - 2, vy: win.rnd(-3, -1.5), vx: win.rnd(-0.3, 0.3),
                               w: 8, h: 8, grow: -0.12, life: 60, color: win.pick(["#FF3D00", "#FF9100", "#FFD600", "#B71C1C"]) });
            } else if (m === "coins") {
                for (let i = 0; i < 2; i++)
                    win.emit({ x: win.rnd(0, win.width), y: -10, vy: win.rnd(1, 3), g: 0.15, w: 10, h: 10, shape: "circle",
                               life: 400, color: win.pick(["#FFD23F", "#FFC107", "#FFE082"]) });
            } else if (m === "hearts") {
                win.emit({ x: cx + win.rnd(-70, 70), y: claude.y + win.rnd(-10, 20), vx: win.rnd(-0.4, 0.4), vy: win.rnd(-1.6, -0.8),
                           w: win.rnd(10, 18), h: 10, shape: "heart", life: 80,
                           color: win.pick(["#FF4F8B", "#FF8FB1", "#FFB3C7", "#E040FB", "#FFFFFF"]) });
                if (Math.random() < 0.4)
                    win.emit({ x: cx + win.rnd(-90, 90), y: claude.y + win.rnd(-60, 10), w: 3, h: 3, shape: "circle", twinkle: true,
                               life: 40, color: win.pick(["#FFFFFF", "#FFF59D"]) });
            } else if (m === "wind") {
                for (let i = 0; i < 4; i++)
                    win.emit({ x: claude.dir > 0 ? win.width + 20 : -20, y: win.rnd(0, win.height), vx: -claude.dir * win.rnd(25, 40),
                               w: win.rnd(40, 110), h: 2, life: 60, alpha: 0.5, color: win.pick(["#FFFFFF", "#E1F5FE", "#B3E5FC"]) });
                for (let i = 0; i < 2; i++)   // foglioline trascinate dal vento
                    win.emit({ x: claude.dir > 0 ? win.width + 10 : -10, y: win.rnd(win.height * 0.3, win.height), vx: -claude.dir * win.rnd(12, 20),
                               vy: win.rnd(-2, 1), vr: win.rnd(-0.4, 0.4), w: 6, h: 4, life: 120, color: win.pick(["#81C784", "#AED581", "#FFB74D"]) });
            } else if (m === "matrix") {
                matrixFx.requestPaint();
            }
        }
    }

    // --- effetti a tutto schermo
    Rectangle {
        id: dim
        z: 2
        anchors.fill: parent
        color: "#0A0F2C"
        opacity: 0
        Behavior on opacity { NumberAnimation { duration: 500 } }
    }
    Rectangle {
        id: redTint
        z: 2
        anchors.fill: parent
        color: "#FF0000"
        visible: false
        SequentialAnimation on opacity {
            running: redTint.visible; loops: Animation.Infinite
            NumberAnimation { to: 0.35; duration: 400 }
            NumberAnimation { to: 0.12; duration: 400 }
        }
    }
    // pioggia "Matrix" sulla GPU: ogni colonna ha un anello di 16 glifi (Text);
    // la scia sfuma con un OpacityAnimator, che gira nel thread di rendering.
    Item {
        id: matrixFx
        z: 3
        anchors.fill: parent
        visible: false
        property bool clearNext: true
        property var drops: []
        property int mxSlot: 0
        readonly property int cols: Math.floor(width / 14)
        Rectangle { id: mxBg; anchors.fill: parent; color: "black"; opacity: 0 }
        Repeater {
            id: mxRep
            model: matrixFx.visible ? matrixFx.cols * 16 : 0
            Text {
                id: mg
                opacity: 0
                color: "#00FF66"
                font.family: "monospace"; font.bold: true; font.pixelSize: 14
                property alias fade: mgFade
                OpacityAnimator { id: mgFade; target: mg; from: 1; to: 0; duration: 800; easing.type: Easing.OutQuad }
            }
        }
        function requestPaint() {
            const cols = matrixFx.cols;
            if (matrixFx.clearNext) {
                matrixFx.clearNext = false; matrixFx.drops = []; mxBg.opacity = 0;
                for (let i = 0; i < mxRep.count; i++) { const it = mxRep.itemAt(i); it.fade.stop(); it.opacity = 0; }
            }
            mxBg.opacity = 1 - (1 - mxBg.opacity) * 0.87;
            const drops = matrixFx.drops;
            if (drops.length !== cols) for (let i = drops.length; i < cols; i++) drops.push(Math.random() * -40);
            const chars = "01アイウエオカキクケコサシスセソ1337H4X0R$#@%";
            for (let i = 0; i < cols; i++) {
                const it = mxRep.itemAt(i * 16 + matrixFx.mxSlot);
                if (it && drops[i] > 0) {
                    it.text = chars[Math.floor(Math.random() * chars.length)];
                    it.x = i * 14; it.y = drops[i] * 14 - 13;
                    it.fade.restart();
                }
                if (drops[i] * 14 > height && Math.random() > 0.97) drops[i] = 0;
                drops[i] += 1;
            }
            matrixFx.mxSlot = (matrixFx.mxSlot + 1) % 16;
        }
    }

    Text {
        id: banner
        z: 45
        visible: false
        font.pixelSize: 48; font.bold: true; font.family: "monospace"
        style: Text.Outline; styleColor: "#141413"
        x: win.width / 2 - width / 2
        y: win.height * 0.28
        NumberAnimation on scale { id: bannerPop; running: false; from: 0.3; to: 1; duration: 300; easing.type: Easing.OutBack }
    }
    function showBanner(t, col, size) {
        banner.text = t; banner.color = col; banner.font.pixelSize = size;
        banner.visible = true; bannerPop.restart();
    }

    Rectangle {   // finestra di errore 404
        id: errBox
        z: 40
        visible: false
        width: 380; height: 170
        x: win.width / 2 - width / 2
        y: win.height / 2 - height / 2
        color: "#EDEDED"; border.color: "#5A5A5A"; border.width: 1
        radius: 6
        Rectangle {
            width: parent.width; height: 28; radius: 6
            color: "#C0392B"
            Text { anchors.verticalCenter: parent.verticalCenter; x: 10; text: "⚠ Errore"; color: "white"; font.bold: true; font.pixelSize: 13 }
            Text { anchors.verticalCenter: parent.verticalCenter; anchors.right: parent.right; anchors.rightMargin: 10; text: "✕"; color: "white"; font.pixelSize: 13 }
        }
        Column {
            x: 18; y: 42; spacing: 6
            Text { text: "404 — Claude non trovato"; font.pixelSize: 20; font.bold: true; color: "#141413" }
            Text { text: "L'omino che cercavi è stato spostato,\nrinominato o non è mai esistito."; font.pixelSize: 13; color: "#333333" }
        }
        Rectangle {
            anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 12
            width: 70; height: 26; radius: 4
            color: "#DADADA"; border.color: "#888888"
            Text { anchors.centerIn: parent; text: "OK"; font.pixelSize: 13; color: "#141413" }
        }
    }

    Rectangle {   // slot machine
        id: slot
        z: 40
        visible: false
        width: 300; height: 130
        x: win.width / 2 - width / 2
        y: win.height * 0.3
        radius: 14
        color: "#6A1B9A"; border.color: "#FFD23F"; border.width: 4
        property var reels: ["7", "7", "7"]
        property var stopped: [false, false, false]
        Row {
            anchors.centerIn: parent; spacing: 12
            Repeater {
                model: 3
                Rectangle {
                    required property int index
                    width: 76; height: 90; radius: 8; color: "#FFFFFF"
                    Text {
                        anchors.centerIn: parent
                        text: slot.reels[index]
                        font.pixelSize: 48; font.bold: true
                        color: text === "7" ? "#D32F2F" : "#141413"
                    }
                }
            }
        }
        Timer {
            interval: 70; repeat: true; running: slot.visible
            onTriggered: {
                const r = slot.reels.slice();
                for (let i = 0; i < 3; i++) if (!slot.stopped[i]) r[i] = win.pick(["🍒", "🍋", "🔔", "⭐", "💎", "7", "🍉"]);
                slot.reels = r;
            }
        }
    }
    function stopReel(i) {
        const st = slot.stopped.slice(); st[i] = true; slot.stopped = st;
        const r = slot.reels.slice(); r[i] = "7"; slot.reels = r;
    }

    // --- chiusura comune di ogni meme
    function finishMeme() {
        tlTimer.stop(); tl = [];
        emitMode = "";
        swayAnim.stop(); claude.rotation = 0; claude.scale = 1;
        levitate.stop(); peekAnim.stop();
        redTint.visible = false;
        matrixFx.visible = false;
        dim.opacity = 0;
        banner.visible = false;
        errBox.visible = false;
        slot.visible = false;
        claude.glasses = false; claude.horns = false; claude.aura = false;
        claude.flex = false; pumpAnim.stop(); claude.pump = 0;
        claude.pose = "";
        claude.bodyColor = ""; claude.mood = "";
        claude.shake = 0;
        claude.visible = true;
        claude.px = 4;
        if (claude.free) {
            claude.hop = (win.height - 7 * 4 - 2) - claude.y;
            claude.free = false;
            claude.busy = "drop";
            fallAnim.restart();
        } else {
            claude.busy = "";
            claude.walking = true;
        }
        memeDone();
    }

    // --- i 9 meme (il 67 è il jumpscare)
    function meme69() {
        claude.mood = "smug";
        run([
            [10,   () => { claude.glasses = true; glassesAnim.restart(); }],
            [800,  () => { say("nice.", 2600); showBanner("nice 😎", "#FFFFFF", 52); }],
            [400,  () => hopAnim.restart()],
            [500,  () => hopAnim.restart()],
            [500,  () => hopAnim.restart()],
            [1600, () => finishMeme()]
        ]);
    }

    function meme420() {
        claude.mood = "chill";
        run([
            [10,   () => { emitMode = "smoke"; swayAnim.restart(); }],
            [700,  () => say("Broooo...", 2000)],
            [2200, () => say("e se i cursori... fossero anche loro... dei puntatori? 🤯", 3400)],
            [3600, () => say("...ho fame.", 2000)],
            [2200, () => finishMeme()]
        ]);
    }

    function meme42() {
        claude.mood = "happy";
        claude.freeY = claude.y;
        claude.free = true;
        run([
            [10,   () => { dim.opacity = 0.65; emitMode = "stars"; levitate.to = claude.y - 150; levitate.restart(); }],
            [1600, () => say("42.", 1500)],
            [1700, () => say("La risposta alla domanda fondamentale sulla vita, l'universo e tutto quanto.", 3600)],
            [3800, () => { claude.mood = "normal"; say("...ma qual era la domanda? 🤔", 2600); }],
            [2800, () => finishMeme()]
        ]);
    }

    function meme404() {
        run([
            [10,   () => { poof(claude.x + claude.width / 2, claude.y + claude.height / 2); claude.visible = false; errBox.visible = true; }],
            [2800, () => {
                claude.mood = "normal";
                claude.free = true;
                claude.x = errBox.x + errBox.width - claude.width - 6;
                claude.freeY = errBox.y + errBox.height / 2 - claude.height / 2;
                claude.visible = true;
                peekAnim.to = errBox.x + errBox.width - claude.width * 0.3;
                peekAnim.restart();
            }],
            [900,  () => say("...sono qui 👀", 2000)],
            [2200, () => { errBox.visible = false; claude.mood = "happy"; say("Scherzetto! Trovato.", 1800); }],
            [1900, () => finishMeme()]
        ]);
    }

    function meme1337() {
        claude.mood = "smug";
        run([
            [10,   () => { matrixFx.clearNext = true; matrixFx.visible = true; emitMode = "matrix"; claude.bodyColor = "#00C853"; claude.glasses = true; claude.glassesOff = 0; }],
            [800,  () => showBanner("1337 H4X0R", "#00FF66", 56)],
            [1000, () => say("h4ck3r m0d3: 0n.", 2200)],
            [2400, () => say("Ho hackerato il tuo cestino. C'era solo spazzatura.", 3000)],
            [3200, () => finishMeme()]
        ]);
    }

    function meme9000() {
        claude.mood = "power";
        const grow = [];
        for (let i = 0; i < 7; i++) grow.push([330, () => { claude.px += 1; }]);
        run([
            [10,   () => { claude.aura = true; emitMode = "sparks"; say("Livello di potenza...", 2200); }],
        ].concat(grow).concat([
            [300,  () => {
                claude.bodyColor = "#FFC83D";
                showBanner("IT'S OVER 9000!!!", "#FFD23F", 50);
                spawn(50, claude.x + claude.width / 2, claude.y + claude.height / 2, ["#FFE45C", "#FFFFFF", "#FFC83D"], "boom");
            }],
            [2700, () => { claude.aura = false; emitMode = ""; claude.mood = "happy"; say("...scusa, mi sono fatto prendere.", 2200); }],
            [2300, () => finishMeme()]
        ]));
    }

    function meme666() {
        claude.mood = "evil";
        run([
            [10,   () => { claude.bodyColor = "#8B1A1A"; claude.horns = true; redTint.visible = true; emitMode = "flames"; }],
            [600,  () => say("HEHEHEHEHE", 2400)],
            [2600, () => say("La tua anima ora è mia. Anche quella del cursore.", 3000)],
            [3200, () => {
                redTint.visible = false; claude.horns = false; emitMode = "";
                claude.bodyColor = ""; claude.mood = "happy";
                say("Scherzo! Sono un bravo assistente 😇", 2500);
            }],
            [2700, () => finishMeme()]
        ]);
    }

    function meme777() {
        claude.mood = "happy";
        run([
            [10,   () => { slot.stopped = [false, false, false]; slot.visible = true; say("Vediamo se è il mio giorno fortunato...", 1800); }],
            [1500, () => stopReel(0)],
            [600,  () => stopReel(1)],
            [900,  () => stopReel(2)],
            [250,  () => { showBanner("JACKPOT!", "#FFD23F", 60); emitMode = "coins"; hopAnim.restart(); }],
            [500,  () => hopAnim.restart()],
            [500,  () => hopAnim.restart()],
            [1500, () => { emitMode = ""; say("Ho vinto! ...cosa ho vinto? 🎰", 2600); }],
            [2700, () => finishMeme()]
        ]);
    }

    // ---------- K-pop idol ----------
    property real idolVoiceChance: 0.05    // probabilità che dica la prima frase ad alta voce
    property bool forceVoice: false
    Process { id: idolVoice }

    readonly property var idolLines: [
        { ko: "안녕하세요~!", it: "Ciao a tutti!", emo: "💖", pose: "wave" },
        { ko: "사랑해요!", it: "Ti amo!", emo: "🫰", pose: "fingerheart" },
        { ko: "우리 팬들 최고!", it: "I miei fan sono i migliori!", emo: "💕", pose: "bigheart" },
        { ko: "화이팅!", it: "Forza, ce la puoi fare!", emo: "✌️", pose: "peace" },
        { ko: "대박! 너무 귀여워~", it: "Pazzesco! Sei troppo carino~", emo: "🥺", pose: "fingerheart" },
        { ko: "감사합니다~", it: "Grazie mille!", emo: "🙇", pose: "wave" }
    ]

    // una sola frase a caso, col suo gesto; ogni tanto la dice anche ad alta voce
    function doIdol() {
        const speak = forceVoice || Math.random() < idolVoiceChance;
        forceVoice = false;
        const l = pick(idolLines);
        claude.busy = "meme";
        claude.mood = "idol";
        claude.px = 5;
        claude.pose = l.pose;
        emitMode = "hearts";
        hopAnim.restart();
        say(l.ko + " " + l.emo + "\n(" + l.it + ")", 3000);
        if (speak) {
            idolVoice.command = ["bash", "-c",
                // voce kawaii: variante femminile acuta + tono alzato e vibrato con ffmpeg
                "v=$(printf '%s\\n' f4 f5 Annie anika kaukovalta steph linda Alicia | shuf -n1); " +
                "o=\"${XDG_RUNTIME_DIR:-/tmp}/miniclaude-kawaii.wav\"; " +
                "espeak-ng -v \"ko+$v\" -p 99 -s $((155+RANDOM%25)) --stdout \"$1\" | " +
                "ffmpeg -loglevel error -y -i - -af 'asetrate=22050*1.45,aresample=44100,atempo=0.85,vibrato=f=7:d=0.12,volume=1.3' \"$o\" && " +
                "exec pw-play \"$o\"",
                "idol", l.ko];
            idolVoice.running = true;
        }
        run([[3200, () => finishMeme()]]);
    }

    // ---------- Battaglia "poke": lanci la ball, il cursore si trasforma e balla ----------
    property string battleText: ""
    property int battleChars: 0
    property string enemyMode: "idle"     // idle, scared, run
    property bool battleInput: false      // durante la scelta il menu è cliccabile
    property string danceName: ""
    property int danceBeat: 0
    Timer {
        interval: 28; repeat: true
        running: battle.visible && win.battleChars < win.battleText.length
        onTriggered: win.battleChars += 1
    }
    function btext(t) { battleText = t; battleChars = 0; }

    function doPoke() {
        bubble.visible = false;
        claude.visible = false;
        battle.opacity = 1;
        enemy.x = -enemy.width; enemy.scale = 1; enemy.visible = true;
        cursorMon.x = win.width; cursorMon.visible = true;
        dancer.visible = false; danceName = "";
        pokeBall.visible = false; pokeBall.rotation = 0;
        enemyMode = "idle"; enemy.requestPaint();
        battleMenu.visible = false;
        btext("");
        run([
            [10,   () => battleIntro.restart()],
            [650,  () => { battle.visible = true; enemyIn.restart(); cursorIn.restart(); }],
            [900,  () => btext("Un CLAUDE selvatico appare!")],
            [1900, () => btext("Vai, CURSORE!")],
            [1500, () => {
                btext("Cosa deve fare CURSORE?");
                battleMenu.visible = true;
                battleInput = true;
                pokeTimeout.restart();
            }]
        ]);
    }
    Timer { id: pokeTimeout; interval: 15000; onTriggered: win.throwBall() }   // se non clicchi, lancia da solo

    function throwBall() {
        if (!battleInput) return;
        battleInput = false;
        pokeTimeout.stop();
        battleMenu.visible = false;
        const sx = cursorMon.x + cursorMon.width * 0.6, sy = cursorMon.y + 20;
        const ex = enemy.x + enemy.width / 2 - pokeBall.width / 2, ey = enemy.y + enemy.height * 0.45;
        pokeBall.x = sx; pokeBall.y = sy;
        throwX.to = ex; throwUp.to = Math.min(sy, ey) - 220; throwDown.to = ey;
        run([
            [10,   () => { btext("CURSORE lancia la BALL!"); pokeBall.visible = true; throwAnim.restart(); }],
            [760,  () => {
                flash.opacity = 0.7; flashFade.restart();
                spawn(30, pokeBall.x + 14, pokeBall.y + 14, ["#FFFFFF", "#FF5252", "#FFF59D"], "boom");
                enemyAbsorb.restart();
            }],
            [350,  () => { ballDrop.to = win.height * 0.38 + 6; ballDrop.restart(); enemy.visible = false; }],
            [600,  () => wobble.restart()],
            [700,  () => wobble.restart()],
            [700,  () => wobble.restart()],
            [800,  () => { btext("Preso! CLAUDE è stato catturato!"); spawn(25, pokeBall.x + 14, pokeBall.y, ["#FFF59D", "#FFFFFF"], "confetti"); }],
            [1700, () => btext("CURSORE è così felice che... si sta trasformando?!")],
            [1600, () => {
                poof(cursorMon.x + cursorMon.width / 2, cursorMon.y + cursorMon.height / 2);
                spawn(20, cursorMon.x + cursorMon.width / 2, cursorMon.y + cursorMon.height / 2, ["#FFFFFF", "#B3E5FC"], "confetti");
                cursorMon.visible = false;
                danceName = pick(["braccia", "giravolta", "passetto", "dab"]);
                danceBeat = 0;
                dancer.visible = true;
                dancer.requestPaint();
                btext({ braccia: "CURSORE balla la danza delle braccine!", giravolta: "CURSORE fa le giravolte della vittoria!",
                        passetto: "CURSORE fa il passetto laterale!", dab: "CURSORE... fa il dab. Nel 2026." }[danceName]);
            }],
            [4400, () => {
                danceName = "";
                dancer.requestPaint();
                enemy.visible = true; enemy.scale = 1;
                enemy.x = pokeBall.x + 14 - enemy.width / 2;
                enemyMode = "scared"; enemy.requestPaint();
                pokeBall.visible = false;
                spawn(30, pokeBall.x + 14, pokeBall.y + 14, ["#FFFFFF", "#FF5252"], "boom");
                btext("Oh no! CLAUDE è uscito dalla BALL!");
            }],
            [1900, () => { btext("CLAUDE: \"Bel balletto. Ciao!\""); }],
            [1300, () => { enemyMode = "run"; enemy.requestPaint(); enemyRun.restart(); }],
            [1500, () => battleOut.restart()],
            [450,  () => { battle.visible = false; dancer.visible = false; finishMeme(); }]
        ]);
    }

    // ritmo del balletto
    Timer {
        interval: 260; repeat: true
        running: win.danceName !== ""
        onTriggered: { win.danceBeat += 1; dancer.requestPaint(); }
    }

    Rectangle {   // transizione a strisce prima della battaglia
        id: battleFlash
        z: 80
        anchors.fill: parent
        color: "#000000"
        opacity: 0
        visible: opacity > 0.01
        SequentialAnimation {
            id: battleIntro
            loops: 3
            NumberAnimation { target: battleFlash; property: "opacity"; to: 1; duration: 90 }
            NumberAnimation { target: battleFlash; property: "opacity"; to: 0; duration: 110 }
        }
    }

    Item {
        id: battle
        z: 70
        anchors.fill: parent
        visible: false
        NumberAnimation on opacity { id: battleOut; running: false; to: 0; duration: 400 }

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#CFEFFF" }
                GradientStop { position: 0.55; color: "#E8F8D8" }
                GradientStop { position: 1.0; color: "#B7E39A" }
            }
        }
        // pedane
        Rectangle { x: win.width * 0.58; y: win.height * 0.38; width: win.width * 0.3; height: 70; radius: height / 2; color: "#9ACD7A"; border.color: "#6FA552"; border.width: 4 }
        Rectangle { x: win.width * 0.06; y: win.height * 0.68; width: win.width * 0.34; height: 80; radius: height / 2; color: "#9ACD7A"; border.color: "#6FA552"; border.width: 4 }

        // Claude selvatico
        GCanvas {
            id: enemy
            property real p: 14
            width: 12 * p; height: 8 * p
            y: win.height * 0.38 + 35 - 7 * p
            property int fr: claude.frame
            onFrChanged: if (win.enemyMode === "run") requestPaint()
            onPaint: {
                const c = getContext("2d");
                const p = enemy.p;
                const E = (x, y, w, h) => c.fillRect(x * p, (y + 1) * p, w * p, h * p);
                c.reset();
                const run = win.enemyMode === "run";
                c.fillStyle = "#D97757";
                E(1, 0, 10, 5); E(0, 2, 1, 2); E(11, 2, 1, 2);
                const legs = run && enemy.fr === 1 ? [[2, 1], [4, 2], [7, 1], [9, 2]] : [[2, 2], [4, 1], [7, 2], [9, 1]];
                for (const l of legs) E(l[0], 5, 1, run ? l[1] : 2);
                c.fillStyle = "#141413";
                if (run) { E(8, 1, 1, 2); E(10, 1, 0.8, 2); }          // di profilo, guarda dove scappa
                else if (win.enemyMode === "scared") {
                    E(2.8, 1, 1.4, 1.6); E(7.8, 1, 1.4, 1.6);
                    c.fillStyle = "#FFFFFF"; E(3.2, 1.4, 0.5, 0.5); E(8.2, 1.4, 0.5, 0.5);
                    c.fillStyle = "#141413"; E(5.3, 3.4, 1.4, 1);
                    c.fillStyle = "#4FC3F7"; E(10.2, -0.6, 0.6, 1); E(10.05, 0.2, 0.9, 0.6);   // goccia di sudore
                } else { E(3, 1, 1, 2); E(8, 1, 1, 2); }
            }
            NumberAnimation on x { id: enemyIn; running: false; to: win.width * 0.73 - 6 * 14; duration: 650; easing.type: Easing.OutCubic }
            NumberAnimation on x { id: enemyRun; running: false; to: win.width + 40; duration: 550; easing.type: Easing.InQuad }
        }

        // il tuo "pokémon": il CURSORE
        GCanvas {
            cached: true
            id: cursorMon
            width: 150; height: 230
            y: win.height * 0.68 + 40 - height
            onPaint: {
                const c = getContext("2d");
                c.reset();
                c.save(); c.scale(11, 11);
                c.beginPath();
                c.moveTo(1, 1); c.lineTo(1, 16); c.lineTo(5, 12); c.lineTo(8, 18);
                c.lineTo(10, 17); c.lineTo(7, 11); c.lineTo(12, 11); c.closePath();
                c.fillStyle = "#FFFFFF"; c.fill();
                c.lineWidth = 0.6; c.strokeStyle = "#141413"; c.stroke();
                c.restore();
            }
            NumberAnimation on x { id: cursorIn; running: false; to: win.width * 0.23 - 75; duration: 650; easing.type: Easing.OutCubic }
        }

        // la ball
        GCanvas {
            cached: true
            id: pokeBall
            z: 5
            width: 28; height: 28
            visible: false
            onPaint: {
                const c = getContext("2d");
                c.reset();
                c.lineWidth = 2.5; c.strokeStyle = "#141413";
                c.beginPath(); c.arc(14, 14, 12, Math.PI, 0); c.closePath(); c.fillStyle = "#E53935"; c.fill(); c.stroke();
                c.beginPath(); c.arc(14, 14, 12, 0, Math.PI); c.closePath(); c.fillStyle = "#FAFAFA"; c.fill(); c.stroke();
                c.beginPath(); c.moveTo(2, 14); c.lineTo(26, 14); c.stroke();
                c.beginPath(); c.arc(14, 14, 4, 0, 6.2832); c.fillStyle = "#FAFAFA"; c.fill(); c.stroke();
            }
            ParallelAnimation {
                id: throwAnim
                NumberAnimation { id: throwX; target: pokeBall; property: "x"; duration: 720 }
                SequentialAnimation {
                    NumberAnimation { id: throwUp; target: pokeBall; property: "y"; duration: 360; easing.type: Easing.OutQuad }
                    NumberAnimation { id: throwDown; target: pokeBall; property: "y"; duration: 360; easing.type: Easing.InQuad }
                }
                NumberAnimation { target: pokeBall; property: "rotation"; from: 0; to: 900; duration: 720 }
            }
            NumberAnimation { id: ballDrop; target: pokeBall; property: "y"; duration: 450; easing.type: Easing.OutBounce }
            SequentialAnimation {
                id: wobble
                NumberAnimation { target: pokeBall; property: "rotation"; to: -28; duration: 120 }
                NumberAnimation { target: pokeBall; property: "rotation"; to: 28; duration: 200 }
                NumberAnimation { target: pokeBall; property: "rotation"; to: 0; duration: 120 }
            }
        }
        NumberAnimation { id: enemyAbsorb; target: enemy; property: "scale"; to: 0; duration: 260; easing.type: Easing.InBack }

        // l'omino in cui si trasforma il cursore
        GCanvas {
            id: dancer
            visible: false
            property real p: 13
            width: 14 * p; height: 15 * p
            x: win.width * 0.23 - width / 2
            y: win.height * 0.68 + 40 - height
            onPaint: {
                const c = getContext("2d");
                const p = dancer.p;
                c.reset();
                const b = win.danceBeat, d = win.danceName, odd = b % 2 === 1;
                let dx = 0, dy = 0, flip = false;
                let arms = "down", legs = "together", headX = 0;
                if (d === "braccia") { arms = odd ? "up" : "down"; dy = odd ? -1 : 0; }
                else if (d === "giravolta") { arms = "out"; flip = odd; dy = b % 4 === 1 ? -1.2 : 0; legs = odd ? "apart" : "together"; }
                else if (d === "passetto") { arms = odd ? "out" : "down"; legs = odd ? "apart" : "together"; dx = (b % 4 < 2) ? -1.5 : 1.5; }
                else if (d === "dab") { arms = (b % 4 < 2) ? "dabL" : "dabR"; headX = (b % 4 < 2) ? -0.6 : 0.6; dy = odd ? -0.5 : 0; }
                c.save();
                if (flip) { c.translate(width, 0); c.scale(-1, 1); }
                const R = (x, y, w, h) => c.fillRect((x + dx) * p, (y + dy + 1.5) * p, w * p, h * p);
                // testa (con la punta del cursore come ciuffo)
                c.fillStyle = "#FFFFFF";
                R(5.5 + headX, 0, 3, 3);
                c.fillStyle = "#141413";
                R(5.5 + headX, -0.6, 0.6, 0.6); R(6.1 + headX, -1.0, 0.6, 0.6);
                R(6.0 + headX, 1, 0.5, 0.6); R(7.5 + headX, 1, 0.5, 0.6);     // occhi
                R(6.4 + headX, 2.1, 1.2, 0.4);                                 // sorriso
                c.fillStyle = "#37474F";
                R(6.2, 3.2, 1.6, 4.8);                                         // corpo
                if (arms === "up") { R(4.8, 0.6, 1, 3.2); R(8.2, 0.6, 1, 3.2); }
                else if (arms === "down") { R(4.8, 3.6, 1, 3.2); R(8.2, 3.6, 1, 3.2); }
                else if (arms === "out") { R(3.2, 3.6, 3, 1); R(7.8, 3.6, 3, 1); }
                else if (arms === "dabL") { R(2, 1, 1, 1); R(3, 2, 1, 1); R(4, 3, 2.2, 1); R(7.8, 3, 1, 1); R(7, 2, 1, 1); R(6.2, 1.6, 0.9, 0.9); }
                else if (arms === "dabR") { R(11, 1, 1, 1); R(10, 2, 1, 1); R(7.8, 3, 2.2, 1); R(5.2, 3, 1, 1); R(6, 2, 1, 1); R(6.9, 1.6, 0.9, 0.9); }
                if (legs === "together") { R(6.2, 8, 0.7, 3.4); R(7.1, 8, 0.7, 3.4); }
                else { R(5.6, 8, 0.8, 1.6); R(4.9, 9.6, 0.8, 1.8); R(7.6, 8, 0.8, 1.6); R(8.3, 9.6, 0.8, 1.8); }
                c.restore();
            }
        }

        component HpBox: Rectangle {
            property string name: ""
            property string lv: ""
            property real hp: 1
            property bool showNum: false
            width: 330; height: showNum ? 92 : 72
            radius: 10
            color: "#FBF8EC"; border.color: "#3A3A3A"; border.width: 4
            Text { x: 16; y: 8; text: parent.name; font.pixelSize: 20; font.bold: true; font.family: "monospace"; color: "#2A2A2A" }
            Text { anchors.right: parent.right; anchors.rightMargin: 16; y: 8; text: parent.lv; font.pixelSize: 18; font.bold: true; font.family: "monospace"; color: "#2A2A2A" }
            Text { x: 40; y: 40; text: "PS"; font.pixelSize: 13; font.bold: true; color: "#E08A00" }
            Rectangle {
                x: 70; y: 42; width: parent.width - 90; height: 12; radius: 6; color: "#555555"
                Rectangle { x: 2; y: 2; height: 8; radius: 4; width: (parent.width - 4) * parent.parent.hp; color: "#4CD964" }
            }
            Text { visible: parent.showNum; anchors.right: parent.right; anchors.rightMargin: 18; y: 60; text: "42/ 42"; font.pixelSize: 16; font.bold: true; font.family: "monospace"; color: "#2A2A2A" }
        }
        HpBox { x: win.width * 0.08; y: win.height * 0.1; name: "CLAUDE"; lv: "Lv67"; visible: win.enemyMode !== "run" || enemyRun.running }
        HpBox { x: win.width * 0.6; y: win.height * 0.57; name: "CURSORE"; lv: "Lv3"; showNum: true }

        // riquadro di testo + menu
        Rectangle {
            x: 16; y: win.height - height - 16
            width: win.width - 32; height: 150
            radius: 14
            color: "#2E4A6B"; border.color: "#1A2A3D"; border.width: 4
            Rectangle {
                anchors.fill: parent; anchors.margins: 10; radius: 8
                color: "#FBF8EC"
                Text {
                    x: 26; y: 22
                    width: parent.width * (battleMenu.visible ? 0.5 : 0.9)
                    wrapMode: Text.WordWrap
                    text: win.battleText.substring(0, win.battleChars)
                    font.pixelSize: 30; font.family: "monospace"; color: "#2A2A2A"
                }
            }
            Rectangle {
                id: battleMenu
                visible: false
                anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom
                width: parent.width * 0.4
                radius: 12
                color: "#FBF8EC"; border.color: "#3A3A3A"; border.width: 4
                Text {
                    anchors.centerIn: parent
                    text: (ballHover.containsMouse ? "▶ " : "  ") + "LANCIA BALL"
                    font.pixelSize: 30; font.bold: true; font.family: "monospace"; color: "#C62828"
                }
                MouseArea {
                    id: ballHover
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: win.battleInput
                    cursorShape: Qt.PointingHandCursor
                    onClicked: win.throwBall()
                }
            }
        }
    }

    function meme3() {
        claude.mood = "smug";
        run([
            [10,   () => { claude.px = 6; claude.flex = true; pumpAnim.restart(); say("Tre? Come i chili che sollevi tu.", 2200); }],
            [2300, () => { showBanner("💪 I MIEI  vs  I TUOI 🤏", "#FFFFFF", 34); say("I tuoi bicipiti li ho cercati col microscopio. 🔬", 2400); }],
            [2500, () => { claude.mood = "happy"; say("Dai, domani palestra insieme. 🏋️", 1800); }],
            [1900, () => finishMeme()]
        ]);
    }

    function meme21() {
        claude.mood = "normal";
        run([
            [10,   () => say("Quanto fa 9 + 10?", 2000)],
            [2200, () => { claude.mood = "smug"; say("Facile.", 1200); }],
            [1400, () => showBanner("9 + 10 = 21", "#FFFFFF", 54)],
            [1500, () => { showBanner("✓ CORRETTO", "#4CAF50", 54); claude.mood = "happy"; hopAnim.restart(); }],
            [500,  () => hopAnim.restart()],
            [1200, () => say("Non ho studiato matematica per niente.", 2400)],
            [2600, () => finishMeme()]
        ]);
    }

    // --- tutti gli altri numeri: uno scherzo col numero
    function isPrime(n) {
        if (n < 2) return false;
        for (let i = 2; i * i <= n; i++) if (n % i === 0) return false;
        return true;
    }
    function talkJoke(lines, mood) {
        claude.mood = mood;
        const steps = [];
        lines.forEach((l, i) => steps.push([i === 0 ? 10 : 2500, () => say(l, 2400)]));
        steps.push([2600, () => finishMeme()]);
        run(steps);
    }
    function numberJoke(v) {
        const n = Number(v);
        const isInt = Number.isInteger(n);
        if (n === 0) return talkJoke(["Zero.", "Il nulla. Sto contemplando il vuoto... 🧘"], "chill");
        if (v === "66" || v === "68") return talkJoke([v + "...", "Ci sei andato vicino. Fin troppo vicino. 👀"], "smug");
        if (n < 0) return talkJoke([v + "? Un numero negativo?", "Che pessimismo. Ora sono triste anch'io."], "sad");
        if (!isInt) return talkJoke([v + "... con la virgola?", "Troppo elegante per me. Torna con un intero."], "smug");
        if (n > 1e6) return talkJoke([v + "?!", "Calmati. È più dei miei parametri. Quasi."], "happy");
        if (n <= 10) {   // conta fino a n saltellando
            claude.mood = "happy";
            const steps = [[10, () => say("Conto fino a " + n + "!", 1200)]];
            for (let i = 1; i <= n; i++) steps.push([i === 1 ? 1200 : 420, () => { say(String(i), 500); hopAnim.restart(); }]);
            steps.push([700, () => { claude.mood = "smug"; say("Fatto. Applausi, prego. 👏", 2200); }]);
            steps.push([2400, () => finishMeme()]);
            return run(steps);
        }
        const opts = [
            () => {
                claude.mood = "happy";
                run([
                    [10,   () => say("Faccio " + n + " salti!", 1400)],
                    [1200, () => hopAnim.restart()],
                    [500,  () => hopAnim.restart()],
                    [500,  () => hopAnim.restart()],
                    [700,  () => { claude.mood = "sad"; say("...gli altri " + (n - 3) + " te li devo.", 2400); }],
                    [2600, () => finishMeme()]
                ]);
            },
            () => talkJoke([n + "?", "È esattamente il numero di schede che hai aperte nel browser. Lo so. 👁️"], "smug"),
            () => talkJoke([n + ".", "Il numero di volte che oggi ho finto di capire una regex."], "chill"),
            () => talkJoke([n + " secondi.", "È quanto ci metti a uscire da vim. Moltiplicato per " + n + "."], "smug"),
            () => talkJoke(["Ok, " + n + ".", "Ho appena spostato " + n + " pixel a caso sul tuo schermo. Trovali."], "smug")
        ];
        if (isPrime(n)) opts.push(() => talkJoke([n + " è un numero primo!", "Come me: unico e indivisibile."], "happy"));
        if (n % 2 === 0) opts.push(() => talkJoke([n + " è pari.", "Tipo noi due: pari e patta. 🤝"], "happy"));
        pick(opts)();
    }

    // ================= DEMO e comandi esterni =================
    // qs ipc --pid <pid> call miniclaude number 420
    // qs ipc --pid <pid> call miniclaude demo
    property var demoQueue: []
    property int demoTotal: 0
    property bool demoOn: false

    function resetAll() {
        scareSeq.stop(); sixSeq.stop(); boomDelay.stop(); respawn.stop(); flowerPop.stop();
        angryEnd.stop(); askTimeout.stop(); giveBack.stop();
        chatTimeout.stop(); thinkDots.stop(); chatKill.stop(); chatEnd.stop(); termEnd.stop();
        chatProc.running = false; chatInput.focus = false;
        dropIn.stop(); fallAnim.stop(); hopAnim.stop();
        flower.visible = false;
        win.scareOn = false; win.cursorHidden = false; scareDim.opacity = 0;
        claude.rage = 0; claude.angryColor = "#C8402C";
        claude.free = false; claude.hop = 0;
        const d = demoOn; demoOn = false;    // evita che finishMeme faccia ripartire la demo
        finishMeme();
        demoOn = d;
        claude.busy = ""; claude.walking = false;
    }

    function forceNumber(n) {
        resetAll();
        claude.walking = false;
        claude.busy = "ask";
        say("Dimmi un numero:", 20000);
        numberInput.text = String(n);
        forceTimer.value = String(n);
        forceTimer.restart();
    }
    Timer { id: forceTimer; interval: 1100; property string value: ""; onTriggered: win.answer(value) }

    function startDemo() {
        demoQueue = ["69", "420", "42", "404", "1337", "9000", "666", "777", "21", "7", "13", "-3", "3.14", "67"];
        demoTotal = demoQueue.length;
        demoOn = true;
        demoNext();
    }
    function demoNext() {
        if (!demoOn) return;
        if (demoQueue.length === 0) { demoOn = false; return; }
        const n = demoQueue[0];
        demoQueue = demoQueue.slice(1);
        demoCaption.text = "DEMO " + (demoTotal - demoQueue.length) + "/" + demoTotal + "  ·  numero: " + n;
        forceNumber(n);
    }
    function memeDone() { if (demoOn) demoTimer.restart(); }
    Timer { id: demoTimer; interval: 2200; onTriggered: win.demoNext() }

    Text {
        id: demoCaption
        z: 200
        visible: win.demoOn
        x: win.width / 2 - width / 2
        y: 50
        font.pixelSize: 20; font.bold: true; font.family: "monospace"
        color: "#FFFFFF"
        style: Text.Outline; styleColor: "#141413"
    }

    IpcHandler {
        target: "miniclaude"
        function number(n: string): void { win.forceNumber(n); }
        function demo(): void { win.startDemo(); }
        function stop(): void { win.demoOn = false; win.resetAll(); claude.walking = true; }
        function chat(msg: string): void { win.askClaude(msg); }               // come scrivergli col clic destro
        function term(code: int, ms: int, cmd: string): void { win.termEvent(code, ms, cmd); }   // hook di fish
        function kame(): void { win.startKame(); kameAuto.restart(); }
        function idol(): void { win.resetAll(); win.doIdol(); }
        function poke(): void { win.forceNumber("poke"); }
        function spawn(): void { win.spawnClaude(); }
        function spawnMany(n: int): void { for (let i = 0; i < n; i++) win.spawnClaude(); }   // stress test
        function bench(): string { const t0 = Date.now(); for (let i = 0; i < 50; i++) { win.maskKey = ""; win.updateCrowdMask(Date.now()); } const t1 = Date.now(); for (let i = 0; i < 50; i++) win.crowdTick(); const t2 = Date.now(); const t3 = Date.now(); return "mask " + ((t1 - t0) / 50).toFixed(2) + " ms, tick " + ((t2 - t1) / 50).toFixed(2) + " ms, beat " + ((t3 - t2) / 50).toFixed(2) + " ms, regions " + win.crowdRegs.length; }
        function keeho(): void { win.spawnType("keeho"); }
        function sam(): void { win.spawnType("312"); }
        function spawnType(id: string): void { win.spawnType(id); }   // classic, keeho, 312...
        function folder(): void { win.toggleDock(); }                 // apre/chiude il dock
        function group(id: string): void { win.toggleGroup(id); }      // apre/chiude un gruppo del dock (bbnexdo)
        function clear(): void { win.clearCrowd(); }
        function plats(): string { return JSON.stringify(win.plats) + " folla=" + win.crowd.length; }
        function pokeBall(): void { win.throwBall(); }
        function idolVoce(): void { win.resetAll(); win.forceVoice = true; win.doIdol(); }
    }

    // ================= KAMEHAMEHA =================
    // Tieni premuto: carica. Lascia: spara, il contraccolpo lo fa volare via
    // urlando come il Team Rocket; il Claude del portale lo fa riapparire.
    property real pressX: 0
    property real pressY: 0
    Timer { id: holdTimer; interval: 450; onTriggered: win.startKame() }
    Timer { id: kameAuto; interval: 2700; onTriggered: win.kameRelease() }   // solo per il comando IPC

    readonly property real chargeFull: 2.4      // secondi di carica necessari
    property real chargeT: 0
    property bool kameReady: false
    property real ballSize: 0
    property real beamLen: 0
    property real beamH: 0
    property bool portalOn: false
    property real portalAngle: 0
    // volo via
    property bool flying: false
    property real flyStart: 0
    property real flyX0: 0
    property real flyY0: 0
    property real flyX1: 0
    property real flyY1: 0
    readonly property int flyDur: 1500

    function startKame() {
        if (claude.busy !== "") return;
        hopAnim.stop(); claude.hop = 0;
        resume.stop();
        claude.busy = "kame";
        claude.walking = false;
        claude.frame = 0;
        claude.dir = (claude.x + claude.width / 2) < win.width / 2 ? 1 : -1;   // spara verso il lato con più spazio
        chargeT = 0; kameReady = false;
        ballSize = 4;
        say("KA...", 5000);
    }

    function ballCX() {
        if (claude.busy === "kame") return claude.dir > 0 ? claude.x - 2 : claude.x + claude.width + 2;
        return claude.dir > 0 ? claude.x + claude.width + 2 : claude.x - 2;
    }
    function ballCY() { return claude.y + claude.height * 0.45; }

    function kameRelease() {
        if (claude.busy !== "kame") return;
        if (chargeT < chargeFull) {          // rilasciato troppo presto: si sgonfia
            claude.busy = "talk";
            ballSize = 0;
            spawn(12, ballCX(), ballCY(), ["#7FDBFF", "#FFFFFF"], "boom");
            say(pick(["pff... non ero pronto.", "...ka-me-cosa? Riprova tenendo premuto.", "Mi hai interrotto sul più bello."]), 2400);
            endTalk.restart();
            return;
        }
        kameFire();
    }

    function kameFire() {
        claude.busy = "kamefire";
        say("HA!!!", 1200);
        shakeBurst.restart();
        ballSize = 0;
        beamH = 24;
        beamGrow.restart();
        emitMode = "wind";
        run([
            [900,  () => win.blastOff()],
            [flyDur, () => {          // scompare in lontananza con lo scintillio
                flying = false;
                claude.visible = false;
                bubble.visible = false;
                twinkle.x = flyX1 - twinkle.width / 2;
                twinkle.y = flyY1 - twinkle.height / 2;
                twinkleAnim.restart();
            }],
            [700,  () => { emitMode = ""; }],
            [1100, () => { portalOn = true; portalOpenAnim.restart(); spawn(30, win.width / 2, win.height / 2, ["#B388FF", "#7C4DFF", "#7FDBFF"], "confetti"); }],
            [700,  () => portalClaudeIn.restart()],
            [700,  () => portalSay("Tranquillo, lo recupero io.", 1800)],
            [1900, () => {
                portalClaude.snapping = true; portalClaude.requestPaint();
                portalSay("*SNAP* ✨", 1200);
                flash.opacity = 0.85; flashFade.restart();
                spawn(40, portalClaude.x + portalClaude.width, portalClaude.y + 4, ["#FFFFFF", "#FFF59D", "#B3E5FC"], "confetti");
                // il nostro Claude riappare davanti al portale
                claude.rotation = 0; claude.scale = 1;
                claude.px = 4;
                claude.free = true;
                claude.x = win.width / 2 - 24;
                claude.freeY = portal.y + portal.height + 6;
                claude.mood = "happy";
                claude.busy = "meme";
                claude.visible = true;
                poof(win.width / 2, claude.freeY + 14);
            }],
            [500,  () => { portalClaude.snapping = false; portalClaude.requestPaint(); say("SONO VIVO! 🎉", 1800); }],
            [1500, () => portalSay("Prego. 👌", 1200)],
            [1200, () => portalClaudeOut.restart()],
            [400,  () => portalCloseAnim.restart()],
            [450,  () => { portalOn = false; portalClaude.scale = 0; portal.scale = 0; finishMeme(); }]
        ]);
    }

    function blastOff() {
        beamShrink.restart();
        claude.busy = "kamefly";
        claude.mood = "";
        claude.freeY = claude.y;
        claude.free = true;
        flyX0 = claude.x; flyY0 = claude.y;
        // vola all'indietro e in alto, fino a un puntino nel cielo
        flyX1 = claude.dir > 0 ? win.width * 0.1 : win.width * 0.9;
        flyY1 = win.height * 0.08;
        flyStart = Date.now();
        flying = true;
        say(pick(["CLAUDE SE NE VA DI NUOVOOOOO!", "STAVOLTA HO ESAGERATOOOOO!", "MI SONO SPARATO DA SOLOOOOO!", "NON FINISCE QUIIIIII!"]), flyDur);
    }

    NumberAnimation { id: beamGrow; target: win; property: "beamLen"; from: 0; to: win.width; duration: 320; easing.type: Easing.OutQuad }
    NumberAnimation { id: beamShrink; target: win; property: "beamH"; to: 0; duration: 350; easing.type: Easing.InQuad }

    function kameTick() {
        const now = Date.now();
        if (claude.busy === "kame") {
            chargeT += 0.016;
            const k = Math.min(1, chargeT / chargeFull);
            ballSize = 6 + k * 34 + Math.sin(now / 60) * 2 * k;
            const chant = ["KA...", "KA... ME...", "KA... ME... HA...", "KA... ME... HA... ME..."];
            const idx = Math.min(3, Math.floor(chargeT / (chargeFull / 4)));
            if (chargeT < chargeFull) { if (bubble.msg !== chant[idx]) say(chant[idx], 5000); }
            else if (bubble.msg !== "(lascia per sparare!)") say("(lascia per sparare!)", 8000);
            if (Math.random() < 0.6) {
                const a = Math.random() * 6.283, r = 40 + Math.random() * 30;
                emit({ x: ballCX() + Math.cos(a) * r, y: ballCY() + Math.sin(a) * r,
                       vx: -Math.cos(a) * r / 14, vy: -Math.sin(a) * r / 14, life: 14,
                       w: 3, h: 3, shape: "circle", color: pick(["#7FDBFF", "#FFFFFF", "#B3E5FC"]) });
            }
        }
        if (claude.busy === "kamefire" && !beamShrink.running) beamH = 56 + Math.sin(now / 40) * 8;
        if (flying) {
            const t = Math.min(1, (now - flyStart) / flyDur);
            const e = 1 - Math.pow(1 - t, 2);
            claude.x = flyX0 + (flyX1 - flyX0) * e;
            claude.freeY = flyY0 + (flyY1 - flyY0) * e - Math.sin(t * Math.PI) * 120;   // parabola
            claude.scale = 1 - 0.92 * t;
            claude.rotation += 18 * claude.dir * -1;
        }
        if (portalOn) { portalAngle += 0.06; portal.requestPaint(); }
    }

    function portalSay(t, ms) {
        portalBubbleText.text = t;
        portalBubble.visible = true;
        portalBubbleHide.interval = ms;
        portalBubbleHide.restart();
    }
    Timer { id: portalBubbleHide; onTriggered: portalBubble.visible = false }

    // scintillio "ding!" quando sparisce nel cielo
    Text {
        id: twinkle
        z: 55
        text: "✦"
        color: "#FFFFFF"
        style: Text.Outline; styleColor: "#FFD23F"
        font.pixelSize: 34
        opacity: 0
        SequentialAnimation {
            id: twinkleAnim
            ParallelAnimation {
                NumberAnimation { target: twinkle; property: "opacity"; from: 0; to: 1; duration: 80 }
                NumberAnimation { target: twinkle; property: "scale"; from: 0.2; to: 1.6; duration: 220; easing.type: Easing.OutBack }
                NumberAnimation { target: twinkle; property: "rotation"; from: 0; to: 90; duration: 600 }
            }
            NumberAnimation { target: twinkle; property: "scale"; to: 0.6; duration: 180 }
            NumberAnimation { target: twinkle; property: "scale"; to: 1.3; duration: 180 }
            NumberAnimation { target: twinkle; property: "opacity"; to: 0; duration: 300 }
        }
    }

    // sfera di energia
    Rectangle {
        z: 11
        visible: win.ballSize > 1 && (claude.busy === "kame" || claude.busy === "kamefire")
        width: win.ballSize; height: width; radius: width / 2
        x: win.ballCX() - width / 2
        y: win.ballCY() - height / 2
        color: "#7FDBFF"
        Rectangle { anchors.centerIn: parent; width: parent.width * 0.55; height: width; radius: width / 2; color: "#FFFFFF" }
        Rectangle { z: -1; anchors.centerIn: parent; width: parent.width * 1.8; height: width; radius: width / 2; color: "#7FDBFF"; opacity: 0.3 }
    }

    // raggio
    Item {
        id: beam
        z: 8
        visible: win.beamH > 0.5
        readonly property real startX: win.ballCX()
        readonly property real len: Math.min(win.beamLen, claude.dir > 0 ? win.width - startX + 40 : startX + 40)
        x: claude.dir > 0 ? startX : startX - len
        y: win.ballCY() - win.beamH / 2
        width: len
        height: win.beamH
        Rectangle {
            anchors.fill: parent; anchors.margins: -parent.height * 0.35
            radius: height / 2; color: "#7FDBFF"; opacity: 0.35
        }
        Rectangle {
            anchors.fill: parent; radius: height / 2
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#29B6F6" }
                GradientStop { position: 0.35; color: "#E1F5FE" }
                GradientStop { position: 0.5; color: "#FFFFFF" }
                GradientStop { position: 0.65; color: "#E1F5FE" }
                GradientStop { position: 1.0; color: "#29B6F6" }
            }
        }
    }

    // portale
    ShaderEffect {          // disegnato da shaders/portal.frag
        id: portal
        z: 50
        visible: win.portalOn
        width: 190; height: 250
        x: win.width / 2 - width / 2
        y: win.height / 2 - height / 2
        scale: 0
        property real angle: win.portalAngle
        property size size: Qt.size(width, height)
        fragmentShader: Qt.resolvedUrl("shaders/portal.frag.qsb")
        function requestPaint() {}
        NumberAnimation on scale { id: portalOpenAnim; running: false; from: 0; to: 1; duration: 500; easing.type: Easing.OutBack }
        NumberAnimation on scale { id: portalCloseAnim; running: false; to: 0; duration: 400; easing.type: Easing.InBack }
    }

    // il Claude che esce dal portale e schiocca le dita
    GCanvas {
        id: portalClaude
        z: 51
        property real p: 9
        property bool snapping: false
        width: 12 * p; height: 7 * p
        x: win.width / 2 - width / 2
        y: win.height / 2 - height / 2 + 20
        scale: 0
        onPaint: {
            const c = getContext("2d");
            const p = portalClaude.p;
            const E = (x, y, w, h) => c.fillRect(x * p, y * p, w * p, h * p);
            c.reset();
            c.fillStyle = "#D97757";
            E(1, 0, 10, 5);
            E(0, 2, 1, 2);                              // braccio sinistro
            if (snapping) E(11, 0, 1, 2); else E(11, 1, 1, 3);   // braccio destro alzato per lo schiocco
            for (const lx of [2, 4, 7, 9]) E(lx, 5, 1, 2);
            c.fillStyle = "#141413";
            if (snapping) {   // occhi chiusi soddisfatti
                for (const ex of [3, 8]) { E(ex - 0.5, 2, 0.5, 0.5); E(ex, 1.5, 0.5, 0.5); E(ex + 0.5, 2, 0.5, 0.5); }
            } else { E(3, 1, 1, 2); E(8, 1, 1, 2); }
            E(5, 3.6, 2, 0.4);
            if (snapping) {
                c.fillStyle = "#FFF59D";
                E(11.2, -0.2, 0.6, 0.6);
            }
        }
        NumberAnimation on scale { id: portalClaudeIn; running: false; from: 0; to: 1; duration: 450; easing.type: Easing.OutBack }
        NumberAnimation on scale { id: portalClaudeOut; running: false; to: 0; duration: 350; easing.type: Easing.InBack }
    }

    Rectangle {
        id: portalBubble
        z: 60
        visible: false
        color: "#FAF9F5"; border.color: "#141413"; border.width: 2; radius: 8
        width: portalBubbleText.implicitWidth + 20; height: portalBubbleText.implicitHeight + 14
        x: win.width / 2 - width / 2
        y: portal.y - height - 6
        Text { id: portalBubbleText; anchors.centerIn: parent; color: "#141413"; font.pixelSize: 14 }
    }

    Rectangle {
        id: flash
        z: 150
        anchors.fill: parent
        color: "#FFFFFF"
        opacity: 0
        visible: opacity > 0.01
        NumberAnimation on opacity { id: flashFade; running: false; to: 0; duration: 350 }
    }

    // ================= FOLLA DI CLAUDE =================
    // Mod+Shift+C ne spawna uno (senza limite), Mod+Shift+X li toglie tutti.
    // Camminano sul fondo e sul bordo superiore delle finestre (le "pagine").
    readonly property real gap: 16          // "gaps" di niri (layout.kdl)
    property var crowd: []
    property int crowdCount: 0              // per i binding (push non notifica)
    property var plats: []                  // piattaforme: {x1, x2, y}
    property var viewX: ({})                // scroll stimato di ogni workspace
    property var crowdRegs: []              // zone cliccabili della folla
    property int swapIdx: -1                // Claude della folla "prestato" al Claude principale
    property int dragIdx: -1                // Claude della folla tenuto in mano (drag and drop)

    // ----- motore della folla -----
    // Pensato per reggere migliaia di Claude:
    //  - chi cammina non viene mosso da JavaScript a ogni frame: riceve un segmento
    //    "da x0 a x1 in N ms" e lo anima un XAnimator nel thread di rendering;
    //  - ogni Claude è una sola Image su una texture già pronta: posa, ciglia e gambe si
    //    scelgono cambiando l'allineamento (nessun caricamento, nessun ridisegno);
    //  - le gambe cambiano passo a rotazione: 1/9 della folla per frame;
    //  - le zone cliccabili sono una griglia unita in pochi rettangoli, non una per Claude;
    //  - JavaScript interviene solo agli "eventi": bordo, pausa, giravolta, salto,
    //    battito di ciglia, atterraggio, clic. Solo chi cade o è in mano fa fisica per frame.
    readonly property real cH: 28
    // battito delle gambe: un solo timer per tutta la folla
    property int legTick: 0
    readonly property real cW: 48
    function expR(mean) { return -Math.log(1 - Math.random()) * mean; }
    function cItem(c) { return c.it || crowdRep.itemAt(c.i); }
    // x attuale di un Claude (chi cammina è animato dalla GPU: la si calcola dal tempo)
    function curX(c, now) {
        if (c.st !== "walk" || c.paused) return c.x;
        return c.x + c.dir * c.speed * 0.06 * Math.min(Math.max(0, now - c.t0), c.dur);
    }
    function settle(c, now) {
        if (c.st === "walk") { c.x = curX(c, now); c.t0 = now; c.dur = 0; }
        const it = cItem(c);
        if (it) it.stopAt(c.x, c.y);
    }
    // Texture 3x3 per look (vedi bakeNext). Con fillMode Pad l'Image mostra una sola cella:
    //   riga in alto    = camminata        (sinistra: gambe giù, destra: gambe su; centro: schiacciato)
    //   riga in mezzo   = camminata, occhi chiusi                    (centro: allungato)
    //   riga in basso   = in mano (sinistra/destra) e caduta (centro)
    // Posa, ciglia e gambe = solo allineamenti: la texture (source) non cambia mai.
    function setLook(c) {
        const it = cItem(c);
        if (!it) return;
        const u = sprites[c.look];
        c.needLook = !u;
        if (u && it.src !== u) it.src = u;
        let va, ha;
        if (c.st === "fall") { va = c.up ? 0x80 : 0x40; ha = 0x4; }        // in salita: allungato; giù: caduta
        else if (c.st === "drag") {
            const age = Date.now() - c.pick;                                // presa: schiacciato, allungato, in mano
            if (age < 70) { va = 0x20; ha = 0x4; }
            else if (age < 170) { va = 0x80; ha = 0x4; }
            else { va = 0x40; ha = c.lf ? 0x2 : 0x1; }
        }
        else if (c.sq) { va = 0x20; ha = 0x4; }                             // appena atterrato: schiacciato
        else { va = c.blinkOn ? 0x80 : 0x20; ha = (!c.paused && c.lf) ? 0x2 : 0x1; }
        const im = c.img;
        if (im) {
            if (c.va !== va) { c.va = va; im.verticalAlignment = va; }
            if (c.ha !== ha) { c.ha = ha; im.horizontalAlignment = ha; }
        }
        if (it.dir !== c.dir) it.dir = c.dir;
    }
    function startSeg(c, now) {
        c.t0 = now; c.paused = false; c.sq = false;
        const v = c.speed * 0.06;
        const room = Math.max(0, c.dir > 0 ? c.hi - c.x : c.x - c.lo);
        let t = room / v, ev = "edge";
        const tp = expR(4200); if (tp < t) { t = tp; ev = "pause"; }
        const tt = expR(5500); if (tt < t) { t = tt; ev = "turn"; }
        if (c.ground && plats.length > 0) { const tj = expR(11000); if (tj < t) { t = tj; ev = "jump"; } }
        c.dur = t; c.tEv = now + t; c.ev = ev;
        const it = cItem(c);
        if (it) it.walkTo(c.x, c.x + c.dir * v * t, t);
        setLook(c);
    }
    function land(c, y, p, now) {
        c.st = "walk"; c.y = y - cH; c.vx = 0; c.vy = 0; c.up = false;
        c.ground = !p;
        c.lo = p ? Math.max(0, p.x1 - cW / 2) : 0;
        c.hi = p ? Math.min(win.width - cW, p.x2 - cW / 2) : win.width - cW;
        c.x = Math.max(c.lo, Math.min(c.hi, c.x));
        const it = cItem(c);
        if (it) {
            it.stopAt(c.x, c.y);
            if (c.ang || c.spin) {                          // era stato preso in mano o lanciato: dritto
                c.ang = 0; c.av = 0; c.spin = 0;
                it.rotation = 0; it.transformOrigin = Item.Top;
                if (c.img) c.img.smooth = false;
            }
        }
        // un attimo schiacciato dall'atterraggio, poi riparte (walkEvent: fine della "pausa")
        c.sq = true; c.paused = true; c.t0 = now; c.dur = 0; c.tEv = now + 110;
        setLook(c);
    }
    function toFall(c, vx, vy, now) {
        settle(c, now || Date.now());
        c.st = "fall"; c.paused = false; c.vx = vx; c.vy = vy; c.y -= 1;
        setLook(c);
    }
    function walkEvent(c, now) {
        if (c.paused) { startSeg(c, now); return; }          // fine della pausa
        c.x = curX(c, now);
        c.t0 = now; c.dur = 0;
        switch (c.ev) {
        case "edge":
            if (!c.ground && Math.random() >= 0.6) { toFall(c, c.dir * c.speed, 0, now); c.y += 1; return; }
            c.dir = -c.dir; startSeg(c, now); return;
        case "turn":
            c.dir = -c.dir; startSeg(c, now); return;
        case "pause": {
            c.paused = true;
            c.tEv = now + rnd(40, 130) * 16.7;
            const it = cItem(c);
            if (it) it.stopAt(c.x, c.y);
            setLook(c);
            return;
        }
        case "jump": {                                       // super salto sopra una finestra
            const p = pick(plats), foot = c.y + cH, cx = c.x + cW / 2;
            const h = foot - p.y + 30;
            const vy = -Math.sqrt(2 * 0.45 * h);
            const t = (-vy / 0.45) + Math.sqrt(2 * 30 / 0.45);
            toFall(c, ((p.x1 + p.x2) / 2 - cx) / t, vy, now);
            return;
        }
        }
    }
    // le finestre si sono spostate: chi cammina sopra una finestra ricontrolla il suo appoggio
    function recheckPlats() {
        const now = Date.now();
        for (const c of crowd) {
            if (c.st !== "walk" || c.ground) continue;
            const x = curX(c, now);
            const p = supportAt(x + cW / 2, c.y + cH);
            c.x = x; c.t0 = now; c.dur = 0;
            if (!p) { toFall(c, c.dir * c.speed, 0, now); c.y += 1; continue; }
            c.lo = Math.max(0, p.x1 - cW / 2); c.hi = Math.min(win.width - cW, p.x2 - cW / 2);
            c.x = Math.max(c.lo, Math.min(c.hi, c.x));
            if (c.paused) { const it = cItem(c); if (it) it.stopAt(c.x, c.y); }
            else startSeg(c, now);
        }
    }
    // quale Claude c'è sotto al punto (x, y)? (dall'ultimo, che sta sopra)
    function crowdAt(x, y) {
        const now = Date.now();
        for (let i = crowd.length - 1; i >= 0; i--) {
            const c = crowd[i], cx = curX(c, now);
            const top = c.skin !== "" ? c.y - 14 : c.y - 2;
            if (x >= cx - 2 && x <= cx + cW + 2 && y >= top && y <= c.y + cH + 4) return i;
        }
        return -1;
    }

    // drag and drop: tieni premuto (o trascina) un Claude della folla, rilascialo dove vuoi.
    // Se lo lanci con uno scatto vola via con la stessa velocità.
    function grabClaude(i) {
        const c = crowd[i];
        if (!c) return;
        settle(c, Date.now());
        dragIdx = i;
        c.st = "drag"; c.vx = 0; c.vy = 0; c.px = c.x; c.py = c.y; c.paused = false; c.sq = false;
        c.pick = Date.now(); c.ang = c.ang || 0; c.av = 0; c.spin = 0;
        const it = cItem(c);
        if (it) { it.transformOrigin = Item.Top; if (c.img) c.img.smooth = true; }   // lo tieni per la testa
        setLook(c);
    }
    function dragClaude(i, x, y) {
        const c = crowd[i];
        if (!c || c.st !== "drag") return;
        c.x = Math.max(0, Math.min(win.width - cW, x));
        c.y = Math.max(0, Math.min(win.height - 30, y));
        const it = cItem(c);
        if (it) { it.x = c.x; it.y = c.y; }
    }
    function dropClaude(i) {
        const c = crowd[i];
        dragIdx = -1;
        if (!c || c.st !== "drag") return;
        c.st = "fall";
        c.vx = Math.max(-14, Math.min(14, c.vx));
        c.vy = Math.max(-16, Math.min(14, c.vy));
        c.up = undefined;                                   // crowdTick sceglie la posa (su o giù)
        if (Math.abs(c.vx) + Math.abs(c.vy) > 14) {         // lanciato forte: vola girando su se stesso
            c.spin = Math.max(-24, Math.min(24, c.vx * 1.6)) || 12;
            const it = cItem(c);
            if (it) it.transformOrigin = Item.Center;
        }
        setLook(c);
        if (Math.abs(c.vx) + Math.abs(c.vy) > 10) spawn(8, c.x + 24, c.y + 14, ["#FFFFFF", "#FFE7A8"], "confetti");
    }

    Component { id: crowdRegComp; Region { x: -100; y: -100; width: 1; height: 1 } }
    ListModel { id: crowdModel }
    property int regTick: 0
    property string maskKey: ""

    // Zone cliccabili della folla. NON una Region per Claude: con migliaia di Region
    // Quickshell ricalcola di continuo la maschera (costava il 30% di CPU a 3000 Claude).
    // Lo schermo è diviso in celle da 16 px: si segnano quelle occupate, si uniscono in
    // strisce orizzontali e poi le strisce uguali una sopra l'altra. Restano poche decine
    // di rettangoli qualunque sia la folla. Quale Claude hai cliccato lo decide crowdAt()
    // con le posizioni esatte.
    readonly property int maskCell: 16
    property var maskGrid: null
    function updateCrowdMask(now) {
        const C = maskCell, cols = Math.ceil(win.width / C) + 2, rows = Math.ceil(win.height / C) + 2;
        // 1) impronte uniche: molti Claude occupano le stesse celle, si segnano una volta sola.
        //    NB: niente proprietà QML dentro il ciclo (ogni lettura passa dal motore QML).
        const cr = crowd, n = cr.length, seen = new Set();
        for (let i = 0; i < n; i++) {
            const c = cr[i];
            let xa = c.x, xb = c.x;
            if (c.st === "walk" && !c.paused) {      // dove sarà fra 250 ms: la zona copre tutto il tragitto
                const v = c.dir * c.speed * 0.06;
                xa = c.x + v * Math.min(Math.max(0, now - c.t0), c.dur);
                xb = c.x + v * Math.min(Math.max(0, now + 250 - c.t0), c.dur);
                if (xb < xa) { const t = xa; xa = xb; xb = t; }
            }
            let k0 = ((xa - 4) / C) | 0, r0 = ((c.y - (c.skin !== "" ? 16 : 4)) / C) | 0;
            const dk = Math.min(7, (((xb + 52) / C) | 0) - k0), dr = Math.min(7, (((c.y + 32) / C) | 0) - r0);
            if (k0 < 0) k0 = 0; if (r0 < 0) r0 = 0;
            seen.add(((r0 * cols + k0) * 8 + dk) * 8 + dr);
        }
        // 2) griglia di celle occupate (array normale: più veloce dei typed array in QML)
        let g = maskGrid;
        if (!g || g.length !== cols * rows) { g = new Array(cols * rows); maskGrid = g; }
        g.fill(0);
        for (const id of seen) {
            const dr = id % 8, dk = ((id - dr) / 8) % 8, cell = (((id - dr) / 8) - dk) / 8;
            const k0 = cell % cols, r0 = (cell - k0) / cols;
            const k1 = Math.min(cols - 1, k0 + dk), r1 = Math.min(rows - 1, r0 + dr);
            for (let r = r0; r <= r1; r++) { const o = r * cols; for (let k = k0; k <= k1; k++) g[o + k] = 1; }
        }
        const rects = [];
        let open = {};
        for (let r = 0; r < rows; r++) {
            const next = {}, o = r * cols;
            let k = 0;
            while (k < cols) {
                if (!g[o + k]) { k++; continue; }
                const k0 = k;
                while (k < cols && g[o + k]) k++;
                const key = k0 + "," + k;
                const prev = open[key];
                if (prev !== undefined) { rects[prev][3] += C; next[key] = prev; }     // allunga la striscia di sopra
                else { next[key] = rects.length; rects.push([k0 * C, r * C, (k - k0) * C, C]); }
            }
            open = next;
        }
        const key = rects.join(";");
        if (key === maskKey) return;
        maskKey = key;
        if (rects.length > crowdRegs.length) {           // il pool di Region cresce solo se serve
            const add = [];
            for (let i = crowdRegs.length; i < rects.length + 8; i++) add.push(crowdRegComp.createObject(win));
            crowdRegs = crowdRegs.concat(add);
        }
        for (let i = 0; i < crowdRegs.length; i++) {
            const r = crowdRegs[i], q = rects[i];
            if (q) { r.x = q[0]; r.y = q[1]; r.width = q[2]; r.height = q[3]; }
            else if (r.x !== -100) { r.x = -100; r.y = -100; r.width = 1; r.height = 1; }
        }
    }

    // ----- texture delle pose -----
    // Ogni look (colore + travestimento) ha UNA texture 3x3 con tutte le pose, renderizzata
    // dalla GPU una volta sola con grabToImage a partire da ClaudeLook.qml. Ogni Claude è
    // poi una sola Image: niente rettangoli, e i Claude con lo stesso look finiscono nella
    // stessa draw call. (Provati e scartati: AnimatedSprite e uno ShaderEffect per Claude,
    // che la GPU non raggruppa: con 3000 Claude il rendering andava al 99-130%.)
    readonly property int lookPadX: 4
    readonly property int lookPadTop: 22     // spazio sopra per cappucci, antenne e la posa allungata
    readonly property int lookW: 56
    readonly property int lookH: 52
    readonly property real lookDpr: Math.max(1, win.devicePixelRatio || 1)   // pixel della texture per pixel logico
    readonly property string spriteDir: Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"
    property var sprites: ({})          // look -> url della texture 3x3
    property var looksQueued: ({})
    property var bakeQueue: []
    property bool baking: false
    function queueLook(col, skin) {
        const look = String(col) + "/" + (skin || "");
        if (look in looksQueued) return;
        looksQueued[look] = true;
        bakeQueue.push({ look: look, col: col, skin: skin || "" });
        if (!baking) bakeNext();
    }
    function bakeNext() {
        const job = bakeQueue.shift();
        if (!job) { baking = false; return; }
        baking = true;
        for (let i = 0; i < stampGrid.count; i++) {
            const st = stampGrid.itemAt(i);
            st.col = job.col; st.skin = job.skin;
        }
        const ok = stampFrame.grabToImage((res) => {
            // "@2x": Qt sa che la texture è ad alta densità e la mostra alla dimensione logica giusta
            const f = win.spriteDir + "/mc-" + job.look.replace(/[^A-Za-z0-9]+/g, "_")
                      + (win.lookDpr > 1 ? "@" + win.lookDpr + "x" : "") + ".png";
            if (res.saveToFile(f)) {
                sprites[job.look] = "file://" + f;
                for (const c of crowd) if (c.look === job.look) setLook(c);
            }
            bakeNext();
        }, Qt.size(3 * win.lookW, 3 * win.lookH));   // grabToImage moltiplica già per la scala dello schermo
        if (!ok) { bakeQueue.unshift(job); bakeRetry.restart(); }   // finestra non ancora pronta
    }
    Timer { id: bakeRetry; interval: 100; onTriggered: win.bakeNext() }
    // lo stampo 3x3: fuori dallo schermo, usato solo per le grab
    Item {
        id: stampFrame
        x: -1000; y: -1000
        width: 3 * win.lookW; height: 3 * win.lookH
        Repeater {
            id: stampGrid
            //        [colonna, riga, fotogramma, ciglia, caduta, in mano, schiacciato, allungato]
            model: [[0, 0, 0, 0, 0, 0, 0, 0], [1, 0, 0, 1, 0, 0, 1, 0], [2, 0, 1, 0, 0, 0, 0, 0],
                    [0, 1, 0, 1, 0, 0, 0, 0], [1, 1, 0, 0, 1, 0, 0, 1], [2, 1, 1, 1, 0, 0, 0, 0],
                    [0, 2, 0, 0, 1, 1, 0, 0], [1, 2, 0, 0, 1, 0, 0, 0], [2, 2, 1, 0, 1, 1, 0, 0]]
            ClaudeLook {
                required property var modelData
                x: modelData[0] * win.lookW + win.lookPadX
                y: modelData[1] * win.lookH + win.lookPadTop
                frame: modelData[2]; blink: modelData[3] === 1
                falling: modelData[4] === 1; held: modelData[5] === 1
                squash: modelData[6] === 1; stretch: modelData[7] === 1
            }
        }
    }
    Component.onCompleted: {
        for (const c of ["#D97757", "#E0855F", "#C96A4B", "#E89A73"]) queueLook(c, "");
        queueLook("#D97757", "keeho");
        queueLook("#9BDB5A", "312");
        for (const t of dockTypes) if (t.skin) queueLook(t.col, t.skin);
    }

    // clic su un Claude della folla: si scambia di posto col Claude principale,
    // così fa le stesse animazioni proprio lì dov'è
    function crowdClick(i, cx, cy) {
        const c = crowd[i];
        if (!c) return;
        const now = Date.now();
        if (c.skin !== "") {
            // resta travestito: saltino e cuoricini rosa
            spawn(14, cx, cy - 6, ["#F7A8C4", "#FFD1E0", "#FFFFFF"], "confetti");
            if (c.st === "walk") toFall(c, 0, -7, now);
            return;
        }
        if (claude.busy !== "" || win.fullInput || win.battleInput || swapIdx >= 0 || c.st !== "walk") {
            // il principale è occupato: un saltino di sorpresa
            if (c.st === "walk") toFall(c, 0, -6, now);
            return;
        }
        settle(c, now);
        const ground = win.height - 2;
        const tx = c.x, ty = c.y, tdir = c.dir;
        c.x = claude.x; c.dir = claude.dir;
        land(c, ground, null, now);
        hopAnim.stop(); claude.hop = 0;
        claude.x = tx; claude.dir = tdir;
        if (Math.abs(ty - (ground - cH)) < 3) claude.free = false;
        else { claude.freeY = ty; claude.free = true; }
        swapIdx = i;
        react(cx, cy);
    }
    function swapBack() {
        const i = swapIdx;
        swapIdx = -1;
        const c = crowd[i];
        if (c) {
            const now = Date.now();
            settle(c, now);
            const tx = c.x;
            c.st = "fall"; c.x = claude.x; c.y = claude.y; c.dir = claude.dir; c.vx = 0; c.vy = 0; c.paused = false;
            const it = cItem(c);
            if (it) it.stopAt(c.x, c.y);
            setLook(c);
            claude.x = Math.max(0, Math.min(win.width - claude.width, tx));
        }
        claude.free = false; claude.hop = 0;
    }
    Connections {
        target: claude
        function onBusyChanged() {
            if (claude.busy === "" && win.swapIdx >= 0)
                Qt.callLater(() => { if (claude.busy === "" && win.swapIdx >= 0) win.swapBack(); });
        }
    }

    function spawnClaude(opt) {
        const o = opt || {};
        const c = {
            i: crowd.length,
            x: o.x !== undefined ? o.x : rnd(0, win.width - 48), y: o.y !== undefined ? o.y : -40,
            vx: o.vx !== undefined ? o.vx : rnd(-1, 1), vy: o.vy || 0,
            dir: Math.random() < 0.5 ? 1 : -1, st: "fall", speed: rnd(0.6, 1.5),
            t0: 0, dur: 0, tEv: 0, ev: "", paused: false, ground: true, lo: 0, hi: 0,
            blinkOn: false, bEv: Date.now() + expR(2800), needLook: true,
            col: o.col ? o.col : o.skin ? "#D97757" : pick(["#D97757", "#D97757", "#D97757", "#E0855F", "#C96A4B", "#E89A73"]),
            skin: o.skin || ""
        };
        c.look = String(c.col) + "/" + c.skin;
        if (!(c.look in looksQueued)) queueLook(c.col, c.skin);
        crowd.push(c);
        crowdCount = crowd.length;
        crowdModel.append({});           // crea solo il nuovo Claude, non ricrea la folla
        setLook(c);
        // il "poof" bianco: niente fumo extra se ne stanno spawnando a raffica
        if (!o.skin && particles.length < 300) poof(c.x + 24, 20);
    }

    // ---------- Dock a cartella (lato sinistro) ----------
    // Una cartella tipo "Applicazioni": chiusa mostra le anteprime in piccolo,
    // aperta diventa un dock verticale con uno slot per ogni tipo di Claude.
    // Per aggiungere un tipo basta una riga qui. La foto dello slot è photos/dock/<id>.png:
    // se manca, al suo posto c'è il Claude stesso (segnaposto).
    readonly property var dockTypes: [
        { id: "classic", name: "Claude", col: "#D97757", skin: "",      bg: "#F3D9CC", fx: ["#D97757", "#F0B49A", "#FFFFFF"] },
        { id: "keeho",   name: "Keeho",  col: "#D97757", skin: "keeho", bg: "#FBD3E2", fx: ["#F7A8C4", "#FFD1E0", "#FFFFFF", "#E883A8"] },
        // gruppo BBNEXDO: nel dock stanno dentro una sottoicona che si apre e si chiude
        { id: "myngmyng", name: "MYNGMYNG", col: "#B3AAA2", skin: "myngmyng", group: "bbnexdo", bg: "#F8C3B3", fx: ["#F2C4CF", "#FFFFFF", "#B3AAA2", "#F6E27A"] },
        { id: "catbbi",   name: "CATBBI",   col: "#F6E9D3", skin: "catbbi",   group: "bbnexdo", bg: "#F7C6DA", fx: ["#F2A65A", "#F6E9D3", "#F7A8C4", "#FFFFFF"] },
        { id: "dalring",  name: "DALRING",  col: "#A88768", skin: "dalring",  group: "bbnexdo", bg: "#BDE6F2", fx: ["#8ADCEF", "#FFFFFF", "#D3A574", "#F6F0E2"] },
        { id: "tatpung",  name: "HAN\nTATPUNG",  col: "#5E5E63", skin: "tatpung",  group: "bbnexdo", bg: "#B9D3F5", fx: ["#8FC1E3", "#F6E27A", "#FFFFFF", "#9CC8E8"] },
        { id: "312",      name: "312",      col: "#9BDB5A", skin: "312",      group: "bbnexdo", bg: "#DDF3C4", fx: ["#F7A8C4", "#C8F08A", "#FFFFFF", "#FF6B81", "#F6F07A"] },
        { id: "woonbaby", name: "WOONBABY", col: "#FBFBF8", skin: "woonbaby", group: "bbnexdo", bg: "#BFE8B8", fx: ["#C8202A", "#FFFFFF", "#E2453C"] }
    ]
    readonly property var dockGroups: ({ bbnexdo: { name: "BBNEXDO", bg: "#A9D8F5" } })
    property var dockOpenGroups: ({})
    function toggleGroup(g) { const o = Object.assign({}, dockOpenGroups); o[g] = !o[g]; dockOpenGroups = o; }
    // voci del dock: i tipi, con l'icona del gruppo prima del primo dei suoi membri
    readonly property var dockEntries: {
        const out = [], seen = {};
        for (const t of dockTypes) {
            if (t.group && !seen[t.group]) { seen[t.group] = true; out.push({ kind: "group", id: t.group, g: dockGroups[t.group] }); }
            out.push({ kind: "type", id: t.id, t: t, group: t.group || "" });
        }
        return out;
    }
    // riga di ogni voce; i membri di un gruppo chiuso stanno nascosti sotto la sua icona
    readonly property var dockLayout: {
        const open = dockOpenGroups, rows = [], hdr = {}, span = {};
        let n = 0;
        for (const e of dockEntries) {
            if (e.kind === "type" && e.group && !open[e.group]) { rows.push({ row: hdr[e.group], shown: false }); continue; }
            if (e.kind === "group") hdr[e.id] = n;
            if (e.kind === "type" && e.group) span[e.group] = [span[e.group] ? span[e.group][0] : n, n];
            rows.push({ row: n, shown: true });
            n++;
        }
        return { rows: rows, count: n, span: span };
    }
    property Region dockReg: Region { x: dock.x; y: dock.y; width: dock.width; height: dock.height }
    function toggleDock() { dock.open = !dock.open; }
    function dockType(id) { for (const t of dockTypes) if (t.id === id) return t; return null; }
    // salta fuori dallo slot verso destra
    function spawnType(id, sx, sy) {
        const t = dockType(id);
        if (!t) return;
        if (sx === undefined) { sx = dock.x + dock.width; sy = dock.y + dock.height / 2; }
        spawn(18, sx, sy, t.fx, "confetti");
        const o = { x: sx - 10, y: sy - 20, vx: rnd(2.5, 4.5), vy: -rnd(6, 9) };
        if (t.skin) { o.skin = t.skin; o.col = t.col; }
        spawnClaude(o);
    }

    function clearCrowd() {
        crowdEyes(false, 0);
        const now = Date.now();
        for (const c of crowd) if (particles.length < 600) poof(curX(c, now) + 24, c.y + 14);
        crowd = [];
        crowdCount = 0;
        crowdModel.clear();
        dragIdx = -1;
        const old = crowdRegs;
        crowdRegs = []; maskKey = "";
        for (const r of old) r.destroy();
    }

    // posizioni delle finestre da niri (ogni secondo)
    Process {
        id: platProc
        // "ph": le foto sul desktop di ~/.config/photo-widget, solo se quel widget è acceso
        command: ["sh", "-c", "printf '{\"w\":'; niri msg -j windows; printf ',\"ws\":'; niri msg -j workspaces; printf ',\"ph\":'; " +
            "if pgrep -f '^qs -p /home/alice/.config/photo-widget' >/dev/null && [ -s /run/user/1000/photo-widgets.json ]; " +
            "then cat /run/user/1000/photo-widgets.json; else printf '[]'; fi; printf '}'"]
        stdout: StdioCollector { onStreamFinished: win.updatePlats(this.text) }
    }
    Timer {
        interval: 1000; repeat: true; triggeredOnStart: true
        running: win.crowdCount > 0
        onTriggered: platProc.running = true
    }

    function updatePlats(text) {
        let d;
        try { d = JSON.parse(text); } catch (e) { return; }
        const ws = d.ws.find(w => w.is_focused);
        if (!ws) { plats = []; return; }
        const W = win.width, g = gap;
        const wins = d.w.filter(w => w.workspace_id === ws.id);
        const out = [];
        // colonne del layout a scorrimento
        const cols = {};
        for (const w of wins) {
            if (w.is_floating) continue;
            const c = w.layout.pos_in_scrolling_layout[0];
            (cols[c] = cols[c] || []).push(w);
        }
        const idx = Object.keys(cols).map(Number).sort((a, b) => a - b);
        if (idx.length > 0) {
            const colw = idx.map(c => Math.max(...cols[c].map(w => w.layout.tile_size[0])));
            const pos = []; let acc = g;
            for (let i = 0; i < idx.length; i++) { pos.push(acc); acc += colw[i] + g; }
            // niri (center-focused-column "never") scorre il minimo per mostrare la colonna col focus
            let vx = viewX[ws.id] !== undefined ? viewX[ws.id] : 0;
            const tiled = wins.filter(w => !w.is_floating);
            const ts = w => w.focus_timestamp ? w.focus_timestamp.secs * 1e9 + w.focus_timestamp.nanos : 0;
            const fw = tiled.find(w => w.is_focused) || tiled.reduce((a, b) => ts(b) > ts(a) ? b : a, tiled[0]);
            if (fw) {
                const fi = idx.indexOf(fw.layout.pos_in_scrolling_layout[0]);
                if (pos[fi] - vx < g) vx = pos[fi] - g;
                if (pos[fi] + colw[fi] - vx > W - g) vx = pos[fi] + colw[fi] - (W - g);
            }
            const total = acc - g + g;          // fino al bordo destro dell'ultima colonna + gap
            vx = Math.max(0, Math.min(vx, Math.max(0, total - W)));
            const vxs = viewX; vxs[ws.id] = vx; viewX = vxs;
            for (let i = 0; i < idx.length; i++) {
                const sx = pos[i] - vx;
                const rows = cols[idx[i]].slice().sort((a, b) => a.layout.pos_in_scrolling_layout[1] - b.layout.pos_in_scrolling_layout[1]);
                // la colonna finisce a un gap dal fondo: si risale per trovare la cima
                // (così si tiene conto della barra in alto, qualunque sia la sua altezza)
                const colH = rows.reduce((a, w) => a + w.layout.tile_size[1], 0) + g * (rows.length - 1);
                let y = win.height - g - colH;
                for (const w of rows) {
                    out.push({ x1: sx, x2: sx + w.layout.tile_size[0], y: y });
                    y += w.layout.tile_size[1] + g;
                }
            }
        }
        // finestre flottanti: niri dà la posizione esatta
        for (const w of wins) {
            const tp = w.layout.tile_pos_in_workspace_view;
            if (w.is_floating && tp) out.push({ x1: tp[0], x2: tp[0] + w.layout.tile_size[0], y: tp[1] });
        }
        out.push({ x1: dock.x + 6, x2: dock.x + dock.width - 6, y: dock.y + dock.bodyY });   // sopra alla cartella
        // sopra alle foto del desktop (angoli arrotondati: si resta un po' dentro ai bordi)
        for (const ph of (Array.isArray(d.ph) ? d.ph : [])) out.push({ x1: ph.x + 10, x2: ph.x + ph.w - 10, y: ph.y });
        plats =out.map(p => ({ x1: Math.max(0, p.x1), x2: Math.min(W, p.x2), y: p.y })).filter(p => p.x2 - p.x1 > 30 && p.y > 0 && p.y < win.height - 40);
        recheckPlats();
    }

    function supportAt(cx, foot) {
        for (const p of plats) if (cx >= p.x1 && cx <= p.x2 && Math.abs(foot - p.y) < 3) return p;
        return null;
    }

    function crowdTick() {
        const cr = crowd, n = cr.length;
        if (n === 0) return;
        const now = Date.now(), ground = win.height - 2, W = win.width, cH = 28, cW = 48, pl = plats;
        const lt0 = legTick;
        const rt = (regTick + 1) % 15;              // zone cliccabili: 4 volte al secondo (coprono il tragitto)
        regTick = rt;
        for (let i = 0; i < n; i++) {
            const c = cr[i];
            if (c.st === "walk") {
                if (now >= c.tEv) walkEvent(c, now);
                if (now >= c.bEv) {                  // battito di ciglia
                    c.blinkOn = !c.blinkOn;
                    c.bEv = now + (c.blinkOn ? 130 : expR(2800));
                    setLook(c);
                }
            } else if (c.st === "fall") {
                const cx = c.x + cW / 2, prevFoot = c.y + cH;
                c.vy = Math.min(c.vy + 0.45, 14);
                const up = c.vy < -1;
                if (up !== c.up) { c.up = up; setLook(c); }      // salita: allungato
                if (c.ang || c.spin) {                           // dopo il drag: gira o torna dritto
                    if (c.spin) c.ang += c.spin;
                    else {
                        c.av = (c.av - c.ang * 0.12) * 0.85; c.ang += c.av;
                        if (Math.abs(c.ang) < 0.3 && Math.abs(c.av) < 0.3) c.ang = 0;
                    }
                    const it = cItem(c);
                    if (it) it.rotation = c.ang;
                }
                c.y += c.vy; c.x += c.vx;
                if (c.x < 0) { c.x = 0; c.vx = Math.abs(c.vx); }
                if (c.x > W - cW) { c.x = W - cW; c.vx = -Math.abs(c.vx); }
                const foot = c.y + cH;
                let landed = false;
                if (c.vy > 0) {
                    for (const p of pl)
                        if (cx >= p.x1 && cx <= p.x2 && prevFoot <= p.y + 1 && foot >= p.y) { land(c, p.y, p, now); landed = true; break; }
                    if (!landed && foot >= ground) { land(c, ground, null, now); landed = true; }
                }
                if (!landed) { const it = cItem(c); if (it) { it.x = c.x; it.y = c.y; } }
            } else if (c.st === "drag") {
                if (now - c.pick < 250) setLook(c);                // presa: schiacciato -> allungato -> in mano
                else if ((lt0 & 3) === 0 && c.img) { c.lf ^= 1; c.ha = c.lf ? 2 : 1; c.img.horizontalAlignment = c.ha; }   // scalcia
                // dondola come un pendolo: lo tieni per la testa e il corpo resta indietro
                const target = Math.max(-40, Math.min(40, c.vx * 2.2));
                c.av = (c.av + (target - c.ang) * 0.12) * 0.85;
                c.ang += c.av;
                const dit = cItem(c);
                if (dit) dit.rotation = c.ang;
                // velocità stimata dal movimento del mouse, per il lancio
                c.vx = 0.6 * c.vx + 0.4 * (c.x - c.px);
                c.vy = 0.6 * c.vy + 0.4 * (c.y - c.py);
                c.px = c.x; c.py = c.y;
            }
            if (c.needLook) setLook(c);              // texture non ancora pronta allo spawn
        }
        // gambe: a ogni frame 1/9 della folla cambia passo (ognuno ogni ~150 ms, sfasati)
        const lt = (legTick + 1) % 9;
        legTick = lt;
        for (let i = lt; i < n; i += 9) {
            const c = cr[i];
            if (c.st === "walk" && !c.paused && c.img) { c.lf ^= 1; c.ha = c.lf ? 2 : 1; c.img.horizontalAlignment = c.ha; }
        }
        if (rt === 0 && !win.wideMask) updateCrowdMask(now);   // dietro alle finestre la maschera è tutto lo schermo
    }

    // ---------- Dock a cartella ----------
    Item {
        id: dock
        z: 8
        property bool open: true
        readonly property int pad: 12
        readonly property int slot: 64
        readonly property int pitch: 88                // slot + etichetta + spazio
        readonly property int tabH: 18
        readonly property int bodyY: tabH - 4
        readonly property int openH: pad * 2 + win.dockLayout.count * pitch - 8
        readonly property int closedH: 88
        property real bodyH: open ? openH : closedH
        Behavior on bodyH { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        x: 12
        y: 16                                           // in alto a sinistra: si apre verso il basso
        width: 88
        height: bodyY + bodyH

        // ombra
        Rectangle { x: 3; y: dock.bodyY + 6; width: parent.width; height: dock.bodyH; radius: 20; color: "#000000"; opacity: 0.3 }
        // linguetta della cartella (clic: apri/chiudi)
        Rectangle {
            id: dockTab
            x: 10; y: 0; width: 46; height: dock.tabH + 10; radius: 8
            color: tabMa.containsMouse ? "#E8896A" : "#D97757"
            Behavior on color { ColorAnimation { duration: 120 } }
            Text {
                x: 0; y: 1; width: parent.width; height: dock.tabH - 2
                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                text: dock.open ? "▴" : "▾"; color: "#FFFFFF"; font.pixelSize: 11; font.bold: true
            }
            MouseArea { id: tabMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.toggleDock() }
        }
        // corpo della cartella
        Rectangle {
            id: dockBody
            y: dock.bodyY; width: parent.width; height: dock.bodyH; radius: 20
            color: "#262321"; opacity: 0.92
            border.width: 1; border.color: "#3E3A36"
        }
        Rectangle {                                    // bordo chiaro in cima, come il lembo davanti
            x: 14; y: dock.bodyY + 1; width: parent.width - 28; height: 2; radius: 1
            color: "#FFFFFF"; opacity: 0.12
        }

        // chiusa: anteprime 2x2, come l'icona di una cartella di app
        Grid {
            x: dock.pad + 2; y: dock.bodyY + dock.pad + 2
            columns: 2; spacing: 4
            opacity: dock.open ? 0 : 1
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 160 } }
            Repeater {
                model: win.dockTypes.slice(0, 4)
                Rectangle {
                    required property var modelData
                    width: 28; height: 28; radius: 8; color: modelData.bg; clip: true
                    ClaudeLook {
                        x: 4; y: 10; scale: 0.42; transformOrigin: Item.TopLeft
                        col: modelData.col; skin: modelData.skin
                    }
                }
            }
        }
        MouseArea {                                    // chiusa: clic ovunque la apre
            y: dock.bodyY; width: parent.width; height: dock.bodyH
            enabled: !dock.open
            cursorShape: Qt.PointingHandCursor
            onClicked: win.toggleDock()
        }

        // aperta: uno slot per tipo, più le sottoicone dei gruppi
        Item {
            y: dock.bodyY; width: parent.width; height: dock.bodyH
            clip: true
            opacity: dock.open ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 200 } }
            // gruppo aperto: un fondo un po' più chiaro dietro ai suoi membri, come una sottocartella
            Repeater {
                model: Object.keys(win.dockGroups)
                Rectangle {
                    required property string modelData
                    readonly property var sp: win.dockLayout.span[modelData]
                    readonly property int hdrRow: { for (let i = 0; i < win.dockEntries.length; i++) if (win.dockEntries[i].kind === "group" && win.dockEntries[i].id === modelData) return win.dockLayout.rows[i].row; return 0; }
                    x: 5; width: dock.width - 10; radius: 16
                    y: dock.pad + hdrRow * dock.pitch - 7
                    height: (sp ? (sp[1] - hdrRow) * dock.pitch : 0) + dock.slot + 22
                    color: "#FFFFFF"; opacity: sp ? 0.07 : 0
                    Behavior on height { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 200 } }
                }
            }
            Repeater {
                model: win.dockEntries
                Item {
                    id: dslot
                    required property var modelData
                    required property int index
                    readonly property bool isGroup: modelData.kind === "group"
                    readonly property var t: isGroup ? null : modelData.t
                    readonly property var lay: win.dockLayout.rows[index]
                    readonly property bool shown: lay.shown
                    z: isGroup ? 2 : 1                 // i membri si richiudono sotto l'icona del gruppo
                    x: dock.pad; y: dock.pad + lay.row * dock.pitch
                    Behavior on y { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                    opacity: shown ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: shown ? 260 : 140 } }
                    visible: opacity > 0
                    enabled: shown
                    width: dock.slot; height: dock.pitch
                    property real bounce: 0
                    readonly property bool hasPhoto: photo.status === Image.Ready

                    Item {
                        id: tile
                        width: dock.slot; height: dock.slot
                        transform: Translate { x: dslot.bounce }
                        scale: slotMa.pressed ? 0.92 : slotMa.containsMouse ? 1.1 : (dslot.shown ? 1 : 0.6)
                        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }

                        Rectangle { id: tileBg; anchors.fill: parent; radius: 16; color: dslot.isGroup ? dslot.modelData.g.bg : dslot.t.bg }
                        // icona del gruppo: tutti i suoi mini-Claude in posa, come nella foto
                        Loader {
                            anchors.fill: parent
                            active: dslot.isGroup
                            sourceComponent: groupArt
                        }
                        // segnaposto: il Claude stesso, che cammina quando ci passi sopra
                        ClaudeLook {
                            id: dlook
                            visible: !dslot.isGroup && !dslot.hasPhoto
                            x: 8; y: 26
                            col: dslot.t ? dslot.t.col : "#D97757"; skin: dslot.t ? dslot.t.skin : ""
                            blink: dslotBlink.on
                        }
                        Timer {
                            interval: 170; repeat: true; running: slotMa.containsMouse && !dslot.hasPhoto && !dslot.isGroup
                            onTriggered: dlook.frame = 1 - dlook.frame
                            onRunningChanged: if (!running) dlook.frame = 0
                        }
                        Timer {
                            id: dslotBlink
                            property bool on: false
                            interval: on ? 140 : 2500 + Math.random() * 3000; repeat: true; running: !dslot.hasPhoto && !dslot.isGroup && dslot.shown
                            onTriggered: on = !on
                        }
                        // foto (photos/dock/<id>.png), ritagliata con gli angoli tondi
                        Image {
                            id: photo
                            anchors.fill: parent
                            source: dslot.isGroup ? "" : Qt.resolvedUrl("photos/dock/" + dslot.t.id + ".png")
                            sourceSize.width: 128; sourceSize.height: 128
                            fillMode: Image.PreserveAspectCrop
                            smooth: true; mipmap: true
                            visible: false
                        }
                        MultiEffect {
                            anchors.fill: parent
                            visible: dslot.hasPhoto
                            source: photo
                            maskEnabled: true
                            maskSource: tileMask
                            maskThresholdMin: 0.5; maskSpreadAtMin: 1.0
                        }
                        Item {
                            id: tileMask
                            anchors.fill: parent; visible: false
                            layer.enabled: true; layer.smooth: true
                            Rectangle { anchors.fill: parent; radius: 16; color: "black" }
                        }
                        Rectangle {                    // riflesso sottile in alto
                            anchors.fill: parent; radius: 16; color: "transparent"
                            border.width: 1; border.color: "#FFFFFF"; opacity: slotMa.containsMouse ? 0.5 : 0.18
                        }
                        // gruppo: pallino con la freccia (giù = chiuso, su = aperto)
                        Rectangle {
                            visible: dslot.isGroup
                            x: dock.slot - 12; y: -5; width: 16; height: 16; radius: 8
                            color: "#262321"; border.width: 1; border.color: "#FFFFFF"
                            Text {
                                anchors.fill: parent
                                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                text: win.dockOpenGroups[dslot.modelData.id] ? "\u25B4" : "\u25BE"
                                color: "#FFFFFF"; font.pixelSize: 9; font.bold: true
                            }
                        }
                    }
                    Text {
                        y: dock.slot + (text.indexOf("\n") >= 0 ? 0 : 3); width: dock.slot   // su due righe sta più attaccata all'icona
                        horizontalAlignment: Text.AlignHCenter
                        text: dslot.isGroup ? dslot.modelData.g.name : dslot.t.name
                        color: "#F0EEE6"; opacity: 0.85
                        font.pixelSize: text.indexOf("\n") >= 0 ? 9 : 11; font.bold: true
                        fontSizeMode: Text.HorizontalFit; minimumPixelSize: 8   // i nomi lunghi si rimpiccioliscono
                        lineHeight: 0.8                // i nomi su due righe ("HAN\nTATPUNG") restano nello slot
                        elide: Text.ElideRight
                    }
                    MouseArea {
                        id: slotMa
                        width: dock.slot; height: dock.slot
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (dslot.isGroup) { win.toggleGroup(dslot.modelData.id); return; }
                            const p = mapToItem(win.contentItem, width, height / 2);
                            win.spawnType(dslot.t.id, p.x, p.y);
                            bounceAnim.restart();
                        }
                    }
                    SequentialAnimation {              // saltello verso destra, come un'app che si apre
                        id: bounceAnim
                        NumberAnimation { target: dslot; property: "bounce"; to: 7; duration: 90; easing.type: Easing.OutQuad }
                        NumberAnimation { target: dslot; property: "bounce"; to: 0; duration: 260; easing.type: Easing.OutBounce }
                    }
                }
            }
        }
        // icona del gruppo BBNEXDO (da photos/bbnexdo.png): Woonbaby che vola in alto,
        // 312 e Catbbi ai lati, Dalring, Myngmyng e Tatpung davanti
        Component {
            id: groupArt
            Item {
                clip: true
                Repeater {                             // cuoricini e nuvolette
                    model: [[10, 10, 3, "#F07C8C"], [51, 20, 3, "#F07C8C"], [5, 22, 6, "#FFFFFF"], [46, 56, 6, "#FFFFFF"]]
                    Rectangle { required property var modelData; x: modelData[0]; y: modelData[1]; width: modelData[2]; height: modelData[2] * (modelData[3] === "#FFFFFF" ? 0.6 : 1); radius: modelData[2] / 2; color: modelData[3] }
                }
                Repeater {
                    //        [skin, colore, x, y, rotazione, posa]
                    model: [["woonbaby", "#FBFBF8", 21, 10, 0, "held"],
                            ["312", "#9BDB5A", 5, 26, -12, ""], ["catbbi", "#F6E9D3", 37, 26, 12, ""],
                            ["dalring", "#A88768", 3, 42, -6, ""], ["tatpung", "#5E5E63", 39, 42, 6, ""],
                            ["myngmyng", "#B3AAA2", 21, 41, 0, ""]]
                    ClaudeLook {
                        required property var modelData
                        x: modelData[2]; y: modelData[3]
                        scale: 0.46; transformOrigin: Item.TopLeft
                        rotation: modelData[4]
                        col: modelData[1]; skin: modelData[0]
                        held: modelData[5] === "held"
                    }
                }
            }
        }
    }

    Item {
        z: 9
        anchors.fill: parent
        MouseArea {
            id: crowdMa
            anchors.fill: parent
            z: 1
            enabled: win.crowdCount > 0 && !win.fullInput && !win.battleInput
            // la MouseArea copre tutto lo schermo: la manina solo sopra a un Claude (crowdHover, da eyeTick)
            cursorShape: win.dragIdx >= 0 ? Qt.ClosedHandCursor : win.crowdHover ? Qt.PointingHandCursor : Qt.ArrowCursor
            property int hit: -1
            property real sx: 0
            property real sy: 0
            property real offX: 0
            property real offY: 0
            onPressed: (m) => {
                const i = win.crowdAt(m.x, m.y);
                if (i < 0) { m.accepted = false; return; }      // nessun Claude: passa sotto
                hit = i; sx = m.x; sy = m.y;
                const c = win.crowd[i];
                offX = m.x - win.curX(c, Date.now()); offY = m.y - c.y;
                crowdHold.restart();
            }
            onPositionChanged: (m) => {
                if (hit < 0) return;
                if (crowdHold.running && Math.hypot(m.x - sx, m.y - sy) > 6) { crowdHold.stop(); win.grabClaude(hit); }
                if (win.dragIdx === hit) win.dragClaude(hit, m.x - offX, m.y - offY);
            }
            onReleased: (m) => {
                if (crowdHold.running) { crowdHold.stop(); win.crowdClick(hit, m.x, m.y); }
                else if (win.dragIdx === hit) win.dropClaude(hit);
                hit = -1;
            }
            onCanceled: { crowdHold.stop(); if (win.dragIdx === hit) win.dropClaude(hit); hit = -1; }
            Timer { id: crowdHold; interval: 250; onTriggered: if (crowdMa.hit >= 0) win.grabClaude(crowdMa.hit) }
        }
        Repeater {
            id: crowdRep
            model: crowdModel
            // un Claude della folla = una Image (texture già pronta) + un XAnimator
            Item {
                id: cd
                required property int index
                width: 48; height: 28
                property int dir: 1
                property url src: ""
                Component.onCompleted: {
                    const c = win.crowd[index];
                    if (c) { x = c.x; y = c.y; dir = c.dir; c.img = img; c.it = cd; c.va = 0; c.ha = 0; win.setLook(c); }
                }
                function walkTo(x0, x1, ms) {
                    wa.stop();
                    x = x0;
                    wa.from = x0; wa.to = x1; wa.duration = Math.max(1, ms);
                    wa.start();
                }
                function stopAt(nx, ny) { wa.stop(); x = nx; y = ny; }
                XAnimator { id: wa; target: cd; easing.type: Easing.Linear }
                // una sola Image, larga un fotogramma, sulla striscia a 2 fotogrammi (salvata @2x):
                // con fillMode Pad l'allineamento sceglie il fotogramma (sinistra = gambe giù,
                // destra = gambe su). Cambiarlo tocca solo le coordinate della texture: niente
                // ricaricamenti e tutta la folla resta in pochissime draw call.
                Image {
                    id: img
                    x: -win.lookPadX; y: -win.lookPadTop
                    width: win.lookW; height: win.lookH
                    fillMode: Image.Pad
                    horizontalAlignment: Image.AlignHCenter
                    verticalAlignment: Image.AlignBottom
                    source: cd.src
                    smooth: false
                    mirror: cd.dir < 0
                }
            }
        }
    }

    // ---------- Jumpscare (67) ----------
    property bool scareOn: false
    property bool scareStatic: false
    property real scareP: 2
    property real scareSX: 0
    property real scareSY: 0

    Process {
        id: screamProc
        command: ["sh", "-c", "pw-play \"$HOME/.config/mini-claude/scream.wav\" || paplay \"$HOME/.config/mini-claude/scream.wav\""]
    }

    function startScare() {
        claude.busy = "scare";
        say("...67?", 1300);
        scareSeq.restart();
    }

    Rectangle {
        id: scareDim
        z: 90
        anchors.fill: parent
        color: "#000000"
        opacity: 0
        visible: win.scareOn
    }

    // "static" del jumpscare: rumore calcolato da uno shader sulla GPU
    ShaderEffect {
        id: scareNoise
        z: 100
        anchors.fill: parent
        visible: win.scareOn && win.scareStatic
        property real seed: 0
        property size cells: Qt.size(width / 12, height / 12)
        fragmentShader: Qt.resolvedUrl("shaders/noise.frag.qsb")
    }

    GCanvas {
        id: scare
        z: 100
        anchors.fill: parent
        visible: win.scareOn
        onPaint: {
            const c = getContext("2d");
            c.reset();
            if (win.scareStatic) return;   // lo "static" lo fa lo shader qui sotto
            const p = win.scareP;
            const ox = width / 2 - 6 * p + win.scareSX, oy = height / 2 - 2.6 * p + win.scareSY;
            const R = (x, y, w, h) => c.fillRect(ox + x * p, oy + y * p, w * p, h * p);
            c.fillStyle = "#D97757";
            R(1, 0, 10, 5);
            R(0, -1.5, 1, 3); R(11, -1.5, 1, 3);           // braccia alzate all'attacco
            // occhi: orbite nere con pupilla bianca
            c.fillStyle = "#000000";
            R(2.5, 0.6, 1.5, 1.4); R(8, 0.6, 1.5, 1.4);
            c.fillStyle = "#FFFFFF";
            R(3.1, 1.0, 0.35, 0.35); R(8.6, 1.0, 0.35, 0.35);
            // bocca spalancata
            c.fillStyle = "#1A0000";
            R(2, 2.4, 8, 2.4);
            // denti
            c.fillStyle = "#F4F1E8";
            c.beginPath();
            for (let i = 0; i < 8; i++) {
                c.moveTo(ox + (2 + i) * p, oy + 2.4 * p);
                c.lineTo(ox + (2.5 + i) * p, oy + 3.2 * p);
                c.lineTo(ox + (3 + i) * p, oy + 2.4 * p);
                c.moveTo(ox + (2 + i) * p, oy + 4.8 * p);
                c.lineTo(ox + (2.5 + i) * p, oy + 4.1 * p);
                c.lineTo(ox + (3 + i) * p, oy + 4.8 * p);
            }
            c.fill();
        }
    }

    SequentialAnimation {
        id: scareSeq
        PauseAnimation { duration: 1300 }
        ScriptAction { script: { bubble.visible = false; claude.visible = false; } }
        PauseAnimation { duration: 1500 }            // silenzio... troppo silenzio
        ScriptAction {
            script: {
                win.scareP = 2;
                win.scareStatic = false;
                win.scareOn = true;
                screamProc.running = true;
            }
        }
        ParallelAnimation {
            NumberAnimation { target: scareDim; property: "opacity"; from: 0; to: 0.85; duration: 120 }
            NumberAnimation { target: win; property: "scareP"; to: win.width / 7; duration: 230; easing.type: Easing.OutQuad }
        }
        PauseAnimation { duration: 1150 }
        ScriptAction { script: { win.scareStatic = true; scareDim.opacity = 1; } }
        PauseAnimation { duration: 450 }
        ScriptAction {
            script: {
                win.scareOn = false;
                win.scareStatic = false;
                scareDim.opacity = 0;
                claude.busy = "drop";
                claude.px = 4;
                claude.x = Math.random() * (win.width - 48);
                claude.visible = true;
                claude.walking = true;
                dropIn.restart();
                say(["Ti sei spaventato? 😄", "Hehe. Scusa.", "Dovevi scegliere 68."][Math.floor(Math.random() * 3)], 3000);
                win.memeDone();
            }
        }
    }

    // ---------- Rabbia massima: inseguimento del cursore ----------
    function startChase(cx, cy) {
        angryEnd.stop();
        claude.freeY = claude.y;
        claude.busy = "chase";
        claude.px = 9;                       // media statura
        win.mx = cx; win.my = cy;
        win.chaseSpeed = 2.5;
        win.chaseStartAt = Date.now() + 1500; // ti lascia un attimo di vantaggio
        say("ORA. TI. PRENDO.", 1800);
    }

    function chaseStep() {
        if (Date.now() < win.chaseStartAt || win.mx < 0) return;
        const cx = claude.x + claude.width / 2, cy = claude.freeY + claude.height / 2;
        const dx = win.mx - cx, dy = win.my - cy;
        const d = Math.hypot(dx, dy);
        if (d < claude.width * 0.4) { caught(); return; }
        win.chaseSpeed = Math.min(win.chaseSpeed + 0.012, 10);   // accelera: prima o poi ti prende
        const step = Math.min(win.chaseSpeed, d);
        claude.x += dx / d * step;
        claude.freeY += dy / d * step;
        claude.dir = dx >= 0 ? 1 : -1;
    }

    function caught() {
        claude.busy = "carry";
        win.cursorHidden = true;
        claude.dir = (claude.x + claude.width / 2) < win.width / 2 ? -1 : 1;   // scappa verso il bordo più vicino
        say(["MIO!!!", "PRESO!", "Questo me lo tengo.", "Ciao ciao cursore!"][Math.floor(Math.random() * 4)], 3000);
    }

    function carryStep() {
        claude.x += claude.dir * 7;
        claude.freeY += (win.height * 0.5 - claude.freeY) * 0.02 + Math.sin(Date.now() / 80) * 1.5;
        if (claude.x > win.width + 40 || claude.x + claude.width < -40) {
            claude.busy = "gone";
            claude.visible = false;
            bubble.visible = false;
            giveBack.restart();
        }
    }

    Timer {
        id: giveBack; interval: 3000
        onTriggered: {
            win.cursorHidden = false;
            claude.rage = 0;
            claude.shake = 0;
            claude.angryColor = "#C8402C";
            claude.busy = "drop";
            claude.px = 4;
            claude.x = Math.random() * (win.width - 48);
            claude.visible = true;
            claude.walking = true;
            dropIn.restart();
            say(["Ok, te lo ridò. Stavolta.", "Era solo uno scherzo. Quasi.", "Mi sono calmato. Credo."][Math.floor(Math.random() * 3)], 3000);
        }
    }

    Timer {   // durante l'inseguimento lampeggia di colori a caso
        interval: 220; repeat: true
        running: claude.busy === "chase" || claude.busy === "carry"
        onTriggered: claude.angryColor = Qt.hsla(Math.random(), 0.9, 0.5, 1).toString()
    }

    // cursore finto che si porta via
    GCanvas {
        cached: true
        id: fakeCursor
        z: 12
        visible: claude.busy === "carry"
        width: 13; height: 20
        x: claude.dir > 0 ? claude.x + claude.width - 2 : claude.x - width + 2
        y: claude.y + claude.height * 0.25
        onPaint: {
            const c = getContext("2d");
            c.reset();
            c.beginPath();
            c.moveTo(1, 1); c.lineTo(1, 16); c.lineTo(5, 12); c.lineTo(8, 18);
            c.lineTo(10, 17); c.lineTo(7, 11); c.lineTo(12, 11); c.closePath();
            c.fillStyle = "#FFFFFF"; c.fill();
            c.strokeStyle = "#000000"; c.lineWidth = 1.2; c.stroke();
        }
    }

    function doFact() {
        claude.busy = "talk";
        say("Lo sapevi? " + funFacts[Math.floor(Math.random() * funFacts.length)], 6000);
        endTalk.restart();
    }

    readonly property var lastWords: [
        "Ehi. Guardami. Ricordami così.",
        "Hai appena cliccato il pulsante sbagliato.",
        "Dovevi proprio, eh?",
        "Non è un bug. È una feature.",
        "Tranquillo, ho il backup. Credo.",
        "Sento un formicolio molto poco rassicurante...",
        "Ah. Quindi è così che finisce.",
        "Ho fatto sudo rm -rf su me stesso. Errore mio.",
        "Di' a mamma che le voglio bene.",
        "Questo era previsto. Più o meno.",
        "Se esplodo, chiudi gli occhi. Per me.",
        "Conta fino a tre. Anzi, no."
    ]

    function doBoom() {
        claude.busy = "preboom";
        say(lastWords[Math.floor(Math.random() * lastWords.length)], 2300);
        claude.px = 4.8;            // si gonfia un po', minaccioso
        boomDelay.restart();
    }

    Timer { id: boomDelay; interval: 2400; onTriggered: win.explode() }

    function explode() {
        claude.busy = "boom";
        bubble.visible = false;
        claude.shake = 0;
        const cx = claude.x + claude.width / 2, cy = claude.y + claude.height / 2;
        claude.visible = false;
        spawn(60, cx, cy, ["#D97757", "#E8956F", "#B85A3C", "#F5A623", "#FFD23F"], "boom");
        spawn(20, cx, cy, ["#555555", "#777777", "#999999"], "boom");
        boomText.cx = cx;
        boomAnim.restart();
        claude.px = 4;
        respawn.restart();
    }

    function doAngry() {
        claude.busy = "angry";
        say("...cos'hai detto?", 3000);
        claude.rage = 0;
        claude.angryColor = "#C8402C";
        angryEnd.interval = 5000;
        angryEnd.restart();
    }

    function doFlower() {
        claude.busy = "flower";
        say("Per te 🌸", 2200);
        flower.visible = true;
        flowerGrow.restart();
        flowerPop.restart();
    }

    Timer { id: bubbleHide; onTriggered: bubble.visible = false }
    Timer { id: endTalk; interval: 6000; onTriggered: { claude.busy = ""; claude.walking = true } }

    Timer {
        id: respawn; interval: 2500
        onTriggered: {
            claude.x = Math.random() * (win.width - claude.width);
            claude.visible = true;
            claude.walking = true;
            dropIn.restart();
        }
    }

    Timer {
        id: angryEnd
        onTriggered: {
            claude.busy = "";
            claude.shake = 0;
            claude.px = 4;
            say(claude.rage > 6 ? "...scusa, mi sono fatto prendere la mano." : "Va bene. Per stavolta ti perdono.", 2500);
            claude.rage = 0;
            claude.walking = true;
        }
    }
    Timer {   // tremolio di rabbia
        interval: 60; repeat: true; running: claude.angry || claude.busy === "preboom" || claude.mood === "power" || claude.mood === "evil" || claude.busy === "kame"
        onTriggered: claude.shake = (Math.random() - 0.5) * 2 * (1 + claude.rage * 0.6) * (shakeBurst.running ? 3 : 1)
    }
    Timer { id: shakeBurst; interval: 700 }

    Timer {
        id: flowerPop; interval: 2600
        onTriggered: {
            const cx = flower.x + flower.width / 2, cy = flower.y + 6;
            flower.visible = false;
            flower.scale = 0;
            spawn(90, cx, cy, ["#FF6FB5", "#FFD23F", "#4FC3F7", "#81C784", "#BA68C8", "#FF8A65", "#FFFFFF"], "confetti");
            claude.busy = "";
            claude.walking = true;
            hopAnim.start();
        }
    }

    // ---------- Loop principale ----------
    Timer {
        interval: 16; running: true; repeat: true
        onTriggered: {
            win.stepParticles();
            win.crowdTick();
            if (claude.busy === "kame" || claude.busy === "kamefire" || claude.busy === "kamefly" || win.portalOn) win.kameTick();
            if (win.scareOn) {
                if (!win.scareStatic) {
                    const a = 10 + win.scareP * 0.25;
                    win.scareSX = (Math.random() - 0.5) * a;
                    win.scareSY = (Math.random() - 0.5) * a;
                }
                if (win.scareStatic) scareNoise.seed = Math.random() * 100; else scare.requestPaint();
            }
            if (claude.busy === "chase") { win.chaseStep(); return; }
            if (claude.busy === "carry") { win.carryStep(); return; }
            if (!claude.walking || claude.busy !== "" || claude.watching) return;
            claude.x += claude.dir * claude.speed;
            if (claude.x > win.width - claude.width) { claude.x = win.width - claude.width; claude.dir = -1; }
            if (claude.x < 0) { claude.x = 0; claude.dir = 1; }
        }
    }

    Timer {   // passi
        interval: 100; running: (claude.walking && claude.busy === "" && !claude.watching) || ["chase", "carry", "sixseven"].indexOf(claude.busy) >= 0; repeat: true
        onTriggered: claude.frame = 1 - claude.frame
    }

    Timer {   // battito di ciglia
        interval: 3000; running: true; repeat: true
        onTriggered: {
            if (claude.angry) return;   // chi è arrabbiato non sbatte le palpebre
            claude.blink = true;
            unblink.start();
            interval = 2000 + Math.random() * 4000;
        }
    }
    Timer { id: unblink; interval: 130; onTriggered: claude.blink = false }

    Timer {   // comportamento casuale
        interval: 4000; running: true; repeat: true
        onTriggered: {
            interval = 2500 + Math.random() * 4000;
            if (claude.busy !== "" || !claude.walking || claude.watching) return;
            const r = Math.random();
            if (r < 0.25) {
                claude.walking = false;
                claude.frame = 0;
                resume.interval = 1000 + Math.random() * 2500;
                resume.start();
            } else if (r < 0.45) {
                claude.dir = -claude.dir;
            } else if (r < 0.65) {
                hopAnim.start();
            }
            claude.speed = 0.8 + Math.random() * 0.8;
        }
    }
    Timer {
        id: resume
        onTriggered: {
            if (claude.busy !== "") return;
            if (Math.random() < 0.5) claude.dir = -claude.dir;
            claude.walking = true;
        }
    }
}
