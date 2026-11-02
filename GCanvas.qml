// GCanvas: sostituto del Canvas di QML che disegna con la GPU.
//
// Il Canvas di Qt 6 rasterizza con la CPU (QPainter) e poi carica l'immagine
// come texture. GCanvas espone la stessa API 2D (getContext("2d"), fillRect,
// arc, moveTo/lineTo, fill, stroke, save/restore, translate/scale/rotate,
// fillText, gradienti radiali...), ma invece di disegnare pixel registra le
// operazioni e le trasforma in oggetti del scene graph:
//   - rettangoli allineati agli assi  -> Rectangle  (batch della GPU)
//   - tracciati (poligoni, archi...)  -> Shape con CurveRenderer
//                                        (antialiasing calcolato nello shader)
//   - testo                           -> Text (glifi distance-field sulla GPU)
// Gli oggetti stanno in pool riusati da un disegno all'altro.
import QtQuick
import QtQuick.Shapes

Item {
    id: root
    signal paint(var region)

    // cached: true = disegno statico o quasi (photocard, cursori, ball...).
    // Il contenuto viene renderizzato dalla GPU una volta in una texture (layer)
    // e poi disegnato come un solo quadrato, invece di centinaia di forme a ogni frame.
    property bool cached: false
    layer.enabled: cached
    layer.smooth: true

    property bool _pending: false
    property int _nr: 0     // dimensione dei pool (crescono e basta)
    property int _ns: 0
    property int _nt: 0
    property int _ur: 0     // elementi usati al disegno precedente
    property int _us: 0
    property int _ut: 0
    property var _ctx: null

    function requestPaint() {
        if (_pending) return;
        _pending = true;
        Qt.callLater(_doPaint);
    }
    function markDirty() { requestPaint(); }
    function getContext(kind) {
        if (!_ctx) _ctx = _makeCtx();
        return _ctx;
    }

    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    Component.onCompleted: requestPaint()

    function _doPaint() {
        _pending = false;
        if (width <= 0 || height <= 0) return;
        const c = getContext("2d");
        c._ops = [];
        c._resetState();
        root.paint(Qt.rect(0, 0, width, height));
        _commit(c._ops);
    }

    // ---------- colori CSS -> colori QML ----------
    function _col(s) {
        if (typeof s !== "string") return s;
        const m = s.match(/^\s*rgba?\(\s*([\d.]+)\s*,\s*([\d.]+)\s*,\s*([\d.]+)\s*(?:,\s*([\d.]+)\s*)?\)\s*$/);
        if (m) return Qt.rgba(m[1] / 255, m[2] / 255, m[3] / 255, m[4] === undefined ? 1 : +m[4]);
        return s;
    }

    // ---------- il finto contesto 2D ----------
    function _makeCtx() {
        const R = root;
        const ctx = {
            _ops: [], _path: [], _sub: null, _stack: [],
            _m: [1, 0, 0, 1, 0, 0],
            fillStyle: "#000000", strokeStyle: "#000000", lineWidth: 1, globalAlpha: 1,
            font: "10px sans-serif", textAlign: "start", textBaseline: "alphabetic", _dash: [],
            _resetState() {
                this._m = [1, 0, 0, 1, 0, 0]; this._stack = []; this._path = []; this._sub = null;
                this.fillStyle = "#000000"; this.strokeStyle = "#000000"; this.lineWidth = 1;
                this.globalAlpha = 1; this._dash = []; this.font = "10px sans-serif";
                this.textAlign = "start"; this.textBaseline = "alphabetic";
            },
            reset() { this._ops = []; this._resetState(); },
            save() {
                this._stack.push({ m: this._m.slice(), fs: this.fillStyle, ss: this.strokeStyle, lw: this.lineWidth,
                                   ga: this.globalAlpha, d: this._dash, f: this.font, ta: this.textAlign, tb: this.textBaseline });
            },
            restore() {
                const s = this._stack.pop();
                if (!s) return;
                this._m = s.m; this.fillStyle = s.fs; this.strokeStyle = s.ss; this.lineWidth = s.lw;
                this.globalAlpha = s.ga; this._dash = s.d; this.font = s.f; this.textAlign = s.ta; this.textBaseline = s.tb;
            },
            translate(x, y) { const m = this._m; m[4] += m[0] * x + m[2] * y; m[5] += m[1] * x + m[3] * y; },
            scale(x, y) { const m = this._m; m[0] *= x; m[1] *= x; m[2] *= y; m[3] *= y; },
            rotate(t) {
                const m = this._m, co = Math.cos(t), si = Math.sin(t);
                const a = m[0] * co + m[2] * si, b = m[1] * co + m[3] * si;
                const c = -m[0] * si + m[2] * co, d = -m[1] * si + m[3] * co;
                m[0] = a; m[1] = b; m[2] = c; m[3] = d;
            },
            setTransform(a, b, c, d, e, f) { this._m = [a, b, c, d, e, f]; },
            resetTransform() { this._m = [1, 0, 0, 1, 0, 0]; },
            setLineDash(d) { this._dash = d ? d.slice() : []; },
            getLineDash() { return this._dash.slice(); },
            _pt(x, y) { const m = this._m; return Qt.point(m[0] * x + m[2] * y + m[4], m[1] * x + m[3] * y + m[5]); },
            _scaleLen() { const m = this._m; return Math.sqrt(Math.abs(m[0] * m[3] - m[1] * m[2])); },

            // --- tracciati ---
            beginPath() { this._path = []; this._sub = null; },
            moveTo(x, y) { this._sub = { pts: [this._pt(x, y)], closed: false }; this._path.push(this._sub); },
            lineTo(x, y) {
                if (!this._sub) { this.moveTo(x, y); return; }
                this._sub.pts.push(this._pt(x, y));
            },
            closePath() {
                if (!this._sub) return;
                this._sub.closed = true;
                const p0 = this._sub.pts[0];
                this._sub = { pts: [p0], closed: false, implicit: true };
                this._path.push(this._sub);
            },
            rect(x, y, w, h) {
                this.moveTo(x, y); this.lineTo(x + w, y); this.lineTo(x + w, y + h); this.lineTo(x, y + h); this.closePath();
            },
            arc(x, y, r, a0, a1, acw) {
                let da = a1 - a0;
                const TAU = Math.PI * 2;
                if (!acw) { if (da >= TAU) da = TAU; else { da = ((da % TAU) + TAU) % TAU; if (da === 0 && a1 !== a0) da = TAU; } }
                else { if (-da >= TAU) da = -TAU; else { da = -((((-da) % TAU) + TAU) % TAU); if (da === 0 && a1 !== a0) da = -TAU; } }
                const rr = r * this._scaleLen();
                const n = Math.max(6, Math.min(96, Math.ceil(Math.abs(da) * Math.max(rr, 1) / 2.5)));
                for (let i = 0; i <= n; i++) {
                    const t = a0 + da * i / n;
                    const px = x + Math.cos(t) * r, py = y + Math.sin(t) * r;
                    if (i === 0 && (!this._sub || this._sub.implicit && this._sub.pts.length === 1)) {
                        if (this._sub && this._sub.implicit) this._sub.pts[0] = this._pt(px, py);
                        else this.moveTo(px, py);
                    } else this.lineTo(px, py);
                }
                if (this._sub) this._sub.implicit = false;
            },
            ellipse(x, y, w, h) {       // API di Qt: rettangolo che contiene l'ellisse
                const cx = x + w / 2, cy = y + h / 2;
                const rr = Math.max(w, h) / 2 * this._scaleLen();
                const n = Math.max(12, Math.min(96, Math.ceil(rr)));
                this.moveTo(cx + w / 2, cy);
                for (let i = 1; i < n; i++) {
                    const t = i / n * Math.PI * 2;
                    this.lineTo(cx + Math.cos(t) * w / 2, cy + Math.sin(t) * h / 2);
                }
                this.closePath();
            },
            _polys(close) {
                const out = [];
                for (const s of this._path) {
                    if (s.pts.length < 2) continue;
                    const p = s.pts.slice();
                    if (close || s.closed) p.push(p[0]);
                    out.push(p);
                }
                return out;
            },
            _push(op) {
                const ops = this._ops, last = ops[ops.length - 1];
                // tracciati consecutivi con lo stesso stile finiscono nella stessa Shape
                if (op.t === "s" && last && last.t === "s" && !op.grad && !last.grad && last.fill === op.fill
                    && last.stroke === op.stroke && last.lw === op.lw && last.a === op.a && String(last.dash) === String(op.dash)) {
                    last.polys = last.polys.concat(op.polys);
                    return;
                }
                ops.push(op);
            },
            fill() {
                const polys = this._polys(true);
                if (!polys.length) return;
                const fs = this.fillStyle;
                if (typeof fs === "object" && fs && fs._grad) {
                    const g = fs, m = this._m;
                    const c0 = this._pt(g.x1, g.y1);
                    this._ops.push({ t: "s", polys: polys, fill: "transparent", stroke: "", lw: 0, a: this.globalAlpha, dash: [],
                                     grad: { cx: c0.x, cy: c0.y, r0: g.r0 * this._scaleLen(), r1: g.r1 * this._scaleLen(), stops: g.stops } });
                    return;
                }
                this._push({ t: "s", polys: polys, fill: String(fs), stroke: "", lw: 0, a: this.globalAlpha, dash: [] });
            },
            stroke() {
                const polys = this._polys(false);
                if (!polys.length) return;
                this._push({ t: "s", polys: polys, fill: "", stroke: String(this.strokeStyle),
                             lw: this.lineWidth * this._scaleLen(), a: this.globalAlpha, dash: this._dash.slice() });
            },
            createRadialGradient(x0, y0, r0, x1, y1, r1) {
                return { _grad: true, x1: x1, y1: y1, r0: r0, r1: r1, stops: [],
                         addColorStop(p, c) { this.stops.push([p, c]); } };
            },

            // --- rettangoli ---
            fillRect(x, y, w, h) {
                const m = this._m;
                if (m[1] === 0 && m[2] === 0) {
                    let x0 = m[0] * x + m[4], y0 = m[3] * y + m[5];
                    let x1 = m[0] * (x + w) + m[4], y1 = m[3] * (y + h) + m[5];
                    this._ops.push({ t: "r", x: Math.min(x0, x1), y: Math.min(y0, y1), w: Math.abs(x1 - x0), h: Math.abs(y1 - y0),
                                     col: String(this.fillStyle), a: this.globalAlpha });
                    return;
                }
                const save = this._path, sub = this._sub;
                this.beginPath(); this.rect(x, y, w, h); this.fill();
                this._path = save; this._sub = sub;
            },
            strokeRect(x, y, w, h) {
                const save = this._path, sub = this._sub;
                this.beginPath(); this.rect(x, y, w, h); this.stroke();
                this._path = save; this._sub = sub;
            },
            clearRect(x, y, w, h) {
                if (x <= 0 && y <= 0 && x + w >= R.width && y + h >= R.height) this._ops = [];
            },

            // --- testo ---
            fillText(t, x, y) {
                const f = this.font.match(/(bold\s+)?(\d+(?:\.\d+)?)px\s+(.+)/);
                const px = f ? +f[2] : 10;
                const p = this._pt(x, y);
                this._ops.push({ t: "x", text: String(t), x: p.x, y: p.y, px: px * this._scaleLen(), bold: !!(f && f[1]),
                                 fam: f ? f[3].replace(/["']/g, "") : "sans-serif", col: String(this.fillStyle), a: this.globalAlpha,
                                 align: this.textAlign, base: this.textBaseline });
            }
        };
        return ctx;
    }

    // ---------- dalle operazioni registrate agli oggetti del scene graph ----------
    function _commit(ops) {
        let nr = 0, ns = 0, nt = 0;
        for (const o of ops) { if (o.t === "r") nr++; else if (o.t === "s") ns++; else nt++; }
        if (nr > _nr) _nr = Math.max(nr, Math.ceil(_nr * 1.5));
        if (ns > _ns) _ns = Math.max(ns, Math.ceil(_ns * 1.5));
        if (nt > _nt) _nt = Math.max(nt, Math.ceil(_nt * 1.5));
        let ir = 0, is = 0, it = 0;
        for (let z = 0; z < ops.length; z++) {
            const o = ops[z];
            if (o.t === "r") {
                const r = rRep.itemAt(ir++);
                r.x = o.x; r.y = o.y; r.width = o.w; r.height = o.h;
                r.color = _col(o.col); r.opacity = o.a; r.z = z; r.visible = true;
            } else if (o.t === "s") {
                const s = sRep.itemAt(is++);
                s.z = z; s.opacity = o.a;
                const sp = s.sp;
                if (o.grad) {
                    const st = o.grad.stops, g = s.grad;
                    const pick = (i) => st[Math.min(i, st.length - 1)];
                    g.centerX = o.grad.cx; g.centerY = o.grad.cy; g.centerRadius = o.grad.r1;
                    g.focalX = o.grad.cx; g.focalY = o.grad.cy; g.focalRadius = o.grad.r0;
                    s.g0.position = pick(0)[0]; s.g0.color = _col(pick(0)[1]);
                    s.g1.position = pick(1)[0]; s.g1.color = _col(pick(1)[1]);
                    s.g2.position = pick(2)[0]; s.g2.color = _col(pick(2)[1]);
                    s.useGrad = true;
                    sp.fillColor = "transparent";
                } else {
                    s.useGrad = false;
                    sp.fillColor = o.fill ? _col(o.fill) : "transparent";
                }
                sp.strokeColor = o.stroke ? _col(o.stroke) : "transparent";
                sp.strokeWidth = o.stroke ? Math.max(0.01, o.lw) : -1;
                if (o.dash.length && o.lw > 0) {
                    sp.strokeStyle = ShapePath.DashLine;
                    sp.dashPattern = o.dash.map(d => d / o.lw);
                } else sp.strokeStyle = ShapePath.SolidLine;
                s.ml.paths = o.polys;
                s.visible = true;
            } else {
                const t = tRep.itemAt(it++);
                t.text = o.text; t.font.pixelSize = Math.max(1, o.px); t.font.bold = o.bold; t.font.family = o.fam;
                t.color = _col(o.col); t.opacity = o.a; t.z = z;
                const w = t.implicitWidth;
                t.x = o.align === "center" ? o.x - w / 2 : (o.align === "right" || o.align === "end") ? o.x - w : o.x;
                t.y = o.base === "top" ? o.y : o.base === "middle" ? o.y - t.implicitHeight / 2 : o.y - t.fm.ascent;
                t.visible = true;
            }
        }
        for (let i = ir; i < _ur; i++) { const r = rRep.itemAt(i); if (r) r.visible = false; }
        for (let i = is; i < _us; i++) { const s = sRep.itemAt(i); if (s) { s.visible = false; s.ml.paths = []; } }
        for (let i = it; i < _ut; i++) { const t = tRep.itemAt(i); if (t) t.visible = false; }
        _ur = ir; _us = is; _ut = it;
    }

    Repeater {
        id: rRep
        model: root._nr
        Rectangle { visible: false }
    }
    Repeater {
        id: sRep
        model: root._ns
        Shape {
            id: sh
            visible: false
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            property bool useGrad: false
            property alias sp: path
            property alias ml: multi
            property alias grad: rg
            property alias g0: s0
            property alias g1: s1
            property alias g2: s2
            RadialGradient {
                id: rg
                GradientStop { id: s0 }
                GradientStop { id: s1 }
                GradientStop { id: s2 }
            }
            ShapePath {
                id: path
                fillRule: ShapePath.WindingFill
                capStyle: ShapePath.FlatCap
                joinStyle: ShapePath.MiterJoin
                fillGradient: sh.useGrad ? rg : null
                PathMultiline { id: multi }
            }
        }
    }
    Repeater {
        id: tRep
        model: root._nt
        Text {
            visible: false
            property alias fm: metrics
            FontMetrics { id: metrics; font: parent.font }
        }
    }
}
