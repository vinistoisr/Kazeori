import QtQuick
import QtQuick.Window
import QtCore
import "engine.js" as E

Window {
    id: win
    visible: true
    width: 1404
    height: 1872
    color: "#ffffff"
    title: "Kazeori"

    property int levelIdx: 0
    property string foldId: "glider"
    property var strokes: []
    property var activeStroke: null
    property string tool: "draw" // "draw" | "erase"
    property bool activeEraser: false

    // Slingshot launch aiming
    property bool aimingSlingshot: false
    property real slingX: 0
    property real slingY: 0
    property var customLaunch: null // { vx, vy } or null for level default

    property var preview: null
    property var lastGhost: null
    property bool flying: false
    property var liveState: null
    property var collectedStars: ({})
    property int collectedCount: 0
    property real bonusInk: 0
    property var trickLog: []
    property string trickBanner: ""

    property real planeX: 130
    property real planeY: 690
    property real planeAngleDeg: 0

    property bool showWin: false
    property bool showSheets: false
    property int lastMastery: 0

    property var progress: ({})
    property double lastInkPaintMs: 0
    property int trailCount: 0
    property real lastTrailX: -999
    property real lastTrailY: -999

    Settings {
        id: store
        location: "/home/root/kazeori/save.ini"
        property string bestStars: ""
    }

    function loadProgress() {
        if (store.bestStars) {
            try {
                var parsed = JSON.parse(store.bestStars)
                if (parsed && typeof parsed === "object") progress = parsed
            } catch (e) {}
        }
    }

    function recordWin(idx, stars) {
        var cur = progress[idx] || 0
        if (stars > cur) {
            var next = {}
            for (var k in progress) next[k] = progress[k]
            next[idx] = stars
            progress = next
            try { store.bestStars = JSON.stringify(progress) } catch (e) {}
        }
    }

    function totalMasteryStars() {
        var sum = 0
        for (var i = 0; i < E.LEVELS.length - 1; i++) {
            sum += (progress[i] || 0)
        }
        return sum
    }

    function readPenState() {
        try {
            var x = new XMLHttpRequest()
            x.open("GET", "file:///tmp/kazeori-pen", false)
            x.send(null)
            if (x.responseText) {
                var parts = x.responseText.trim().split(/\s+/)
                if (parts.length >= 2) {
                    var isRub = parts[0] === "1"
                    var rawP = parseInt(parts[1], 10)
                    if (isNaN(rawP)) rawP = 2048
                    var norm = Math.max(0.15, Math.min(1.0, Math.pow(Math.max(0, rawP) / 4095.0, 0.85)))
                    return { isRubber: isRub, pressure: norm }
                }
            }
        } catch (e) {}
        return { isRubber: false, pressure: 0.5 }
    }

    function currentLevel() {
        return E.LEVELS[levelIdx]
    }

    function currentLaunch() {
        var lvl = currentLevel()
        if (customLaunch) return customLaunch
        return { vx: lvl.start.vx, vy: lvl.start.vy }
    }

    function effectiveBudget() {
        var lvl = currentLevel()
        if (lvl.unlimited) return 999999
        return lvl.inkBudget + bonusInk
    }

    function inkRemainingPct() {
        var lvl = currentLevel()
        if (lvl.unlimited) return 100
        var used = E.totalInk(strokes, activeStroke)
        var rem = Math.max(0, effectiveBudget() - used)
        return Math.min(100, Math.round((rem / lvl.inkBudget) * 100))
    }

    function inkUsedPct() {
        var lvl = currentLevel()
        if (lvl.unlimited) return 0
        var used = E.totalInk(strokes, activeStroke)
        return Math.min(100, Math.round((used / lvl.inkBudget) * 100))
    }

    function parRemainingPct() {
        var lvl = currentLevel()
        if (lvl.unlimited) return 0
        return Math.max(0, Math.min(100, Math.round(((lvl.inkBudget - lvl.parInk) / lvl.inkBudget) * 100)))
    }

    function isUnderPar() {
        var lvl = currentLevel()
        if (lvl.unlimited) return true
        return E.totalInk(strokes, activeStroke) <= lvl.parInk
    }

    function resetPlaneToStart() {
        var lvl = currentLevel()
        var lch = currentLaunch()
        planeX = lvl.start.x
        planeY = lvl.start.y
        planeAngleDeg = Math.atan2(lch.vy, lch.vx) * 180 / Math.PI
    }

    function clearTrailDots() {
        trailCount = 0
        lastTrailX = -999
        lastTrailY = -999
        for (var i = 0; i < trailPool.count; i++) {
            var item = trailPool.itemAt(i)
            if (item) item.visible = false
        }
    }

    function dropTrailDot(x, y) {
        if (trailCount >= trailPool.count) return
        var dx = x - lastTrailX
        var dy = y - lastTrailY
        if (dx * dx + dy * dy < 32 * 32) return
        var item = trailPool.itemAt(trailCount)
        if (item) {
            item.x = x - 3
            item.y = y - 3
            item.visible = true
            trailCount++
            lastTrailX = x
            lastTrailY = y
        }
    }

    function recomputePreview() {
        if (!flying) {
            preview = E.simulate(levelIdx, strokes, activeStroke, foldId, 130, currentLaunch())
        }
        inkCanvas.requestPaint()
    }

    function loadLevel(idx) {
        idle.restart()
        levelIdx = (idx + E.LEVELS.length) % E.LEVELS.length
        foldId = currentLevel().defaultFold || "glider"
        strokes = []
        activeStroke = null
        customLaunch = null
        aimingSlingshot = false
        lastGhost = null
        bonusInk = 0
        trickLog = []
        trickBanner = ""
        stopFlight(false)
        showWin = false
        showSheets = false
        resetPlaneToStart()
        planeCanvas.requestPaint()
        bgCanvas.requestPaint()
        dynamicCanvas.requestPaint()
        recomputePreview()
    }

    function toggleFold() {
        idle.restart()
        if (flying) stopFlight(true)
        showWin = false
        foldId = (foldId === "glider") ? "dart" : "glider"
        planeCanvas.requestPaint()
        recomputePreview()
    }

    function startFlight() {
        idle.restart()
        showWin = false
        showSheets = false
        aimingSlingshot = false
        resetDelay.stop()
        clearTrailDots()

        bonusInk = 0
        collectedStars = {}
        collectedCount = 0
        trickLog = []
        trickBanner = ""
        liveState = E.createFlightState(levelIdx, foldId, currentLaunch())
        planeX = liveState.x
        planeY = liveState.y
        planeAngleDeg = liveState.angle * 180 / Math.PI
        flying = true

        dynamicCanvas.requestPaint()
        inkCanvas.requestPaint()
        flightTimer.start()
    }

    function stopFlight(doRepaint) {
        flightTimer.stop()
        resetDelay.stop()
        flying = false
        liveState = null
        collectedStars = {}
        collectedCount = 0
        bonusInk = 0
        clearTrailDots()
        resetPlaneToStart()
        if (doRepaint !== false) {
            dynamicCanvas.requestPaint()
            recomputePreview()
        }
    }

    function hasFallingLantern() {
        if (!liveState || !liveState.lanternStates) return false
        for (var i = 0; i < liveState.lanternStates.length; i++) {
            var ls = liveState.lanternStates[i]
            if (ls.cut && ls.y < E.WORLD_H + 150) return true
        }
        return false
    }

    function eraseAt(wx, wy) {
        var eraseR2 = 52 * 52
        var kept = []
        var changed = false
        for (var i = 0; i < strokes.length; i++) {
            var s = strokes[i]
            var hit = false
            if (s.kind === "vortex") {
                var vdx = s.cx - wx, vdy = s.cy - wy
                if (vdx * vdx + vdy * vdy < (s.r + 36) * (s.r + 36)) hit = true
            } else {
                var pts = s.points
                for (var j = 0; j < pts.length; j++) {
                    var dx = pts[j].x - wx
                    var dy = pts[j].y - wy
                    if (dx * dx + dy * dy < eraseR2) {
                        hit = true
                        break
                    }
                }
            }
            if (hit) changed = true
            else kept.push(s)
        }
        if (changed) {
            strokes = kept
            recomputePreview()
        }
    }

    Timer {
        id: idle
        interval: 600000
        running: true
        onTriggered: Qt.quit()
    }

    // Live Flight Timer: ~18 FPS with tiny partial refreshes around the moving plane!
    Timer {
        id: flightTimer
        interval: 55
        repeat: true
        onTriggered: {
            if (!liveState || !flying) {
                flightTimer.stop()
                return
            }

            var ev = E.advanceFlight(liveState, levelIdx, strokes, activeStroke, foldId, 3)

            planeX = liveState.x
            planeY = liveState.y
            planeAngleDeg = liveState.angle * 180 / Math.PI
            dropTrailDot(liveState.x, liveState.y)

            if (ev.inkBonus > 0) {
                bonusInk += ev.inkBonus
            }

            if (ev.stars.length > 0) {
                var nextMap = {}
                for (var k in collectedStars) nextMap[k] = collectedStars[k]
                for (var ni = 0; ni < ev.stars.length; ni++) {
                    nextMap[ev.stars[ni]] = true
                    collectedCount++
                }
                collectedStars = nextMap
            }

            if (ev.tricks.length > 0) {
                var nextTricks = trickLog.slice()
                for (var ti = 0; ti < ev.tricks.length; ti++) {
                    nextTricks.push(ev.tricks[ti])
                }
                trickLog = nextTricks
                trickBanner = ev.tricks.join("  ")
                trickClearTimer.restart()
            }

            if (ev.stateChanged || hasFallingLantern()) {
                dynamicCanvas.requestPaint()
            }

            if (liveState.outcome !== "flying") {
                flightTimer.stop()
                if (liveState.outcome === "goal") {
                    lastGhost = null
                    lastMastery = E.masteryStars(levelIdx, collectedCount, E.totalInk(strokes, null))
                    recordWin(levelIdx, lastMastery)
                    flying = false
                    showWin = true
                } else {
                    lastGhost = { path: liveState.path, outcome: liveState.outcome }
                    resetDelay.restart()
                }
            }
        }
    }

    Timer {
        id: trickClearTimer
        interval: 1100
        onTriggered: trickBanner = ""
    }

    Timer {
        id: resetDelay
        interval: 380
        onTriggered: {
            if (flying) stopFlight(true)
        }
    }

    // =========================================================================
    // TOP HEADER (1404 x 122)
    // =========================================================================
    Item {
        id: header
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 122

        Canvas {
            id: hanko
            x: 42
            anchors.verticalCenter: parent.verticalCenter
            width: 58
            height: 58
            onPaint: {
                var c = getContext("2d")
                c.clearRect(0, 0, width, height)
                c.strokeStyle = "#111111"
                c.lineWidth = 3
                c.strokeRect(3, 3, width - 6, height - 6)
                c.fillStyle = "#111111"
                c.beginPath()
                c.moveTo(46, 14); c.lineTo(12, 27); c.lineTo(26, 32); c.lineTo(34, 46)
                c.closePath()
                c.fill()
                c.strokeStyle = "#ffffff"
                c.lineWidth = 2
                c.beginPath(); c.moveTo(46, 14); c.lineTo(26, 32); c.stroke()
            }
        }

        Column {
            anchors.left: hanko.right
            anchors.leftMargin: 18
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            Row {
                spacing: 16
                Text {
                    text: "KAZEORI"
                    font.pixelSize: 34
                    font.weight: Font.Bold
                    font.letterSpacing: 6
                    color: "#111111"
                }
                Text {
                    anchors.baseline: parent.children[0].baseline
                    text: "★ " + totalMasteryStars() + "/" + ((E.LEVELS.length - 1) * 3)
                    font.pixelSize: 22
                    font.weight: Font.DemiBold
                    color: "#555555"
                }
            }
            Text {
                text: currentLevel().name
                font.pixelSize: 22
                font.italic: true
                color: "#555555"
            }
        }

        Row {
            anchors.right: parent.right
            anchors.rightMargin: 42
            anchors.verticalCenter: parent.verticalCenter
            spacing: 12

            Btn {
                label: "Sheets"
                active: showSheets
                implicitWidth: 144
                onClicked: {
                    idle.restart()
                    if (flying) stopFlight(true)
                    showWin = false
                    showSheets = !showSheets
                }
            }
            Btn {
                label: "‹"
                implicitWidth: 74
                fontSize: 34
                onClicked: loadLevel(levelIdx - 1)
            }
            Btn {
                label: "›"
                implicitWidth: 74
                fontSize: 34
                onClicked: loadLevel(levelIdx + 1)
            }
            Btn {
                label: "Exit"
                implicitWidth: 106
                onClicked: Qt.quit()
            }
        }

        Rectangle {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 42
            anchors.rightMargin: 42
            height: 2
            color: "#111111"
        }
    }

    // =========================================================================
    // CONTROL STRIP
    // =========================================================================
    Item {
        id: toolbar
        anchors.top: header.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        height: 118

        Column {
            x: 42
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            Row {
                spacing: 12
                Text {
                    text: currentLevel().unlimited ? "SUMI: ∞" : ("SUMI " + inkRemainingPct() + "%")
                    font.pixelSize: 20
                    font.weight: Font.Bold
                    font.letterSpacing: 1.5
                    color: "#111111"
                }
                Text {
                    visible: !currentLevel().unlimited
                    text: isUnderPar() ? "PAR ★" : "OVER PAR"
                    font.pixelSize: 18
                    font.weight: isUnderPar() ? Font.Bold : Font.Normal
                    color: isUnderPar() ? "#111111" : "#777777"
                }
            }

            Item {
                width: 224
                height: 20

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 14
                    radius: 7
                    color: "#eeeeee"
                    border.color: "#111111"
                    border.width: 2

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.margins: 2
                        width: Math.max(0, (parent.width - 4) * (inkRemainingPct() / 100))
                        radius: 5
                        color: "#111111"
                    }
                }

                Rectangle {
                    visible: !currentLevel().unlimited
                    x: Math.round(parent.width * (parRemainingPct() / 100)) - 1
                    y: 0
                    width: 3
                    height: 20
                    color: "#111111"
                }
            }
        }

        Row {
            anchors.right: parent.right
            anchors.rightMargin: 42
            anchors.verticalCenter: parent.verticalCenter
            spacing: 12

            Btn {
                label: foldId === "glider" ? "Glider" : "Dart"
                implicitWidth: 146
                fontSize: 25
                onClicked: toggleFold()
            }
            Btn {
                label: "Brush"
                active: tool === "draw"
                implicitWidth: 112
                onClicked: { idle.restart(); tool = "draw" }
            }
            Btn {
                label: "Erase"
                active: tool === "erase"
                implicitWidth: 112
                onClicked: { idle.restart(); tool = "erase" }
            }
            Btn {
                label: "Undo"
                implicitWidth: 108
                disabled: strokes.length === 0
                onClicked: {
                    idle.restart()
                    if (flying) stopFlight(true)
                    if (strokes.length > 0) {
                        strokes = strokes.slice(0, strokes.length - 1)
                        recomputePreview()
                    }
                }
            }
            Btn {
                label: "Clear"
                implicitWidth: 108
                disabled: strokes.length === 0 && !activeStroke && !lastGhost && !customLaunch
                onClicked: {
                    idle.restart()
                    stopFlight(false)
                    showWin = false
                    strokes = []
                    activeStroke = null
                    customLaunch = null
                    lastGhost = null
                    resetPlaneToStart()
                    dynamicCanvas.requestPaint()
                    recomputePreview()
                }
            }
            Btn {
                label: flying ? "Stop" : "Throw"
                filled: true
                implicitWidth: 158
                onClicked: {
                    if (flying) stopFlight(true)
                    else startFlight()
                }
            }
        }
    }

    // =========================================================================
    // LAYERED PARTIAL-REFRESH SKETCHBOOK STAGE (1320 x 1400)
    // =========================================================================
    Rectangle {
        id: stageFrame
        anchors.top: toolbar.bottom
        anchors.topMargin: 6
        anchors.horizontalCenter: parent.horizontalCenter
        width: E.WORLD_W
        height: E.WORLD_H
        color: "#ffffff"
        border.color: "#111111"
        border.width: 3

        // LAYER 1: Static Woodblock & Solid Scenery (Painted ONCE per sheet!)
        Canvas {
            id: bgCanvas
            anchors.fill: parent
            anchors.margins: 3
            renderTarget: Canvas.Image
            renderStrategy: Canvas.Immediate

            onPaint: {
                var c = getContext("2d")
                var lvl = currentLevel()

                c.fillStyle = "#ffffff"
                c.fillRect(0, 0, E.WORLD_W, E.WORLD_H)

                c.strokeStyle = "#cccccc"
                c.lineWidth = 1.5
                c.strokeRect(14, 14, E.WORLD_W - 28, E.WORLD_H - 28)

                // Layered origami mountains & distant pagoda
                c.fillStyle = "#f4f4f4"
                c.beginPath()
                c.moveTo(14, E.WORLD_H - 14)
                c.lineTo(190, E.WORLD_H - 150)
                c.lineTo(360, E.WORLD_H - 72)
                c.lineTo(580, E.WORLD_H - 195)
                c.lineTo(810, E.WORLD_H - 78)
                c.lineTo(1060, E.WORLD_H - 165)
                c.lineTo(E.WORLD_W - 14, E.WORLD_H - 65)
                c.lineTo(E.WORLD_W - 14, E.WORLD_H - 14)
                c.closePath()
                c.fill()

                c.strokeStyle = "#dedede"
                c.lineWidth = 1.5
                c.beginPath()
                c.moveTo(190, E.WORLD_H - 150); c.lineTo(240, E.WORLD_H - 14)
                c.moveTo(580, E.WORLD_H - 195); c.lineTo(645, E.WORLD_H - 14)
                c.moveTo(1060, E.WORLD_H - 165); c.lineTo(1015, E.WORLD_H - 14)
                c.stroke()

                var px = 1150, py = E.WORLD_H - 94
                c.fillStyle = "#e4e4e4"
                for (var tier = 0; tier < 3; tier++) {
                    var tw = 34 - tier * 6
                    var ty = py - tier * 15
                    c.beginPath()
                    c.moveTo(px - tw, ty); c.lineTo(px + tw, ty)
                    c.lineTo(px + tw - 7, ty - 9); c.lineTo(px - tw + 7, ty - 9)
                    c.closePath(); c.fill()
                }
                c.fillRect(px - 2, py - 58, 4, 18)

                // Environmental zones (Incense / Sensu Fan)
                for (var zi = 0; zi < lvl.zones.length; zi++) {
                    var z = lvl.zones[zi]
                    var isThermal = z.type === "thermal"
                    c.fillStyle = isThermal ? "#f7f7f7" : "#f1f1f1"
                    c.fillRect(z.x, z.y, z.w, z.h)
                    c.strokeStyle = "#a0a0a0"
                    c.lineWidth = 1.5
                    c.strokeRect(z.x, z.y, z.w, z.h)

                    c.strokeStyle = "#777777"
                    c.lineWidth = 2
                    var cols = Math.max(2, Math.floor(z.w / 54))
                    var dir = z.fy < 0 ? -1 : 1
                    for (var ci = 0; ci < cols; ci++) {
                        var cx = z.x + ((ci + 0.5) / cols) * z.w
                        c.beginPath()
                        for (var py2 = 24; py2 <= z.h - 24; py2 += 16) {
                            var wy = z.y + py2
                            var wave = Math.sin(py2 * 0.032 + ci * 1.3) * 9
                            if (py2 === 24) c.moveTo(cx + wave, wy)
                            else c.lineTo(cx + wave, wy)
                        }
                        c.stroke()
                        for (var ay = 100; ay < z.h - 80; ay += 180) {
                            var cy = z.y + ay
                            c.beginPath()
                            if (dir < 0) {
                                c.moveTo(cx - 7, cy + 8); c.lineTo(cx, cy); c.lineTo(cx + 7, cy + 8)
                            } else {
                                c.moveTo(cx - 7, cy - 8); c.lineTo(cx, cy); c.lineTo(cx + 7, cy - 8)
                            }
                            c.stroke()
                        }
                    }

                    if (isThermal) {
                        var bx = z.x + z.w / 2
                        var by = Math.min(E.WORLD_H - 16, z.y + z.h)
                        c.fillStyle = "#111111"
                        c.beginPath()
                        c.moveTo(bx - 26, by); c.lineTo(bx - 18, by - 14)
                        c.lineTo(bx + 18, by - 14); c.lineTo(bx + 26, by)
                        c.closePath(); c.fill()
                        c.strokeStyle = "#111111"; c.lineWidth = 2.5
                        c.beginPath(); c.moveTo(bx, by - 14); c.lineTo(bx + 6, by - 32); c.stroke()
                    } else {
                        var fx = z.x + z.w / 2, fy = z.y + 12
                        c.fillStyle = "#ffffff"; c.strokeStyle = "#111111"; c.lineWidth = 2
                        c.beginPath(); c.moveTo(fx, fy)
                        c.arc(fx, fy, 32, Math.PI * 0.18, Math.PI * 0.82); c.closePath()
                        c.fill(); c.stroke()
                        for (var ri = 1; ri <= 4; ri++) {
                            var ra = Math.PI * 0.18 + (Math.PI * 0.64 * ri) / 5
                            c.beginPath(); c.moveTo(fx, fy)
                            c.lineTo(fx + Math.cos(ra) * 32, fy + Math.sin(ra) * 32); c.stroke()
                        }
                    }
                }

                // Solid non-destructible walls (Stone / Bamboo / Beam)
                for (var wi = 0; wi < lvl.walls.length; wi++) {
                    var w = lvl.walls[wi]
                    if (w.style === "shoji") continue // Drawn on dynamicCanvas so it can tear!
                    if (w.style === "bamboo") {
                        c.fillStyle = "#ececec"; c.fillRect(w.x, w.y, w.w, w.h)
                        c.fillStyle = "#ffffff"; c.fillRect(w.x + 8, w.y, 10, w.h)
                        c.strokeStyle = "#111111"; c.lineWidth = 2.8
                        for (var ny = w.y + 85; ny < w.y + w.h - 20; ny += 110) {
                            c.beginPath(); c.moveTo(w.x - 4, ny); c.lineTo(w.x + w.w + 4, ny); c.stroke()
                        }
                        c.lineWidth = 3.2; c.strokeRect(w.x, w.y, w.w, w.h)
                    } else if (w.style === "stone") {
                        c.fillStyle = "#e4e4e4"; c.fillRect(w.x, w.y, w.w, w.h)
                        c.fillStyle = "#cfcfcf"
                        c.beginPath(); c.moveTo(w.x, w.y + w.h); c.lineTo(w.x + w.w, w.y); c.lineTo(w.x + w.w, w.y + w.h); c.closePath(); c.fill()
                        c.strokeStyle = "#888888"; c.lineWidth = 1.5
                        c.beginPath(); c.moveTo(w.x, w.y + w.h); c.lineTo(w.x + w.w, w.y); c.stroke()
                        c.strokeStyle = "#111111"; c.lineWidth = 3.5; c.strokeRect(w.x, w.y, w.w, w.h)
                    } else {
                        c.fillStyle = "#dcdcdc"; c.fillRect(w.x, w.y, w.w, w.h)
                        c.strokeStyle = "#888888"; c.lineWidth = 1.5
                        c.beginPath(); c.moveTo(w.x, w.y + w.h * 0.5); c.lineTo(w.x + w.w, w.y + w.h * 0.5); c.stroke()
                        c.strokeStyle = "#111111"; c.lineWidth = 3.5; c.strokeRect(w.x, w.y, w.w, w.h)
                    }
                }

                // Taut Silk Canopies
                for (var ski = 0; ski < lvl.silks.length; ski++) {
                    var s = lvl.silks[ski]
                    var dx = s.x2 - s.x1, dy = s.y2 - s.y1
                    var len = Math.sqrt(dx * dx + dy * dy)
                    var nx = -dy / len, ny = dx / len
                    if (ny > 0) { nx = -nx; ny = -ny }

                    c.strokeStyle = "#d8d8d8"; c.lineWidth = 14; c.lineCap = "round"
                    c.beginPath(); c.moveTo(s.x1, s.y1 + 6); c.lineTo(s.x2, s.y2 + 6); c.stroke()
                    c.strokeStyle = "#111111"; c.lineWidth = 5
                    c.beginPath(); c.moveTo(s.x1, s.y1); c.lineTo(s.x2, s.y2); c.stroke()
                    c.strokeStyle = "#666666"; c.lineWidth = 2
                    c.beginPath(); c.moveTo(s.x1 - nx * 9, s.y1 - ny * 9); c.lineTo(s.x2 - nx * 9, s.y2 - ny * 9); c.stroke()
                    c.fillStyle = "#111111"
                    c.beginPath(); c.arc(s.x1, s.y1, 8, 0, Math.PI * 2); c.fill()
                    c.beginPath(); c.arc(s.x2, s.y2, 8, 0, Math.PI * 2); c.fill()

                    var mx = (s.x1 + s.x2) / 2 + nx * 24, my = (s.y1 + s.y2) / 2 + ny * 24
                    c.save(); c.translate(mx, my); c.rotate(Math.atan2(ny, nx))
                    c.strokeStyle = "#333333"; c.lineWidth = 2.4
                    c.beginPath(); c.moveTo(-8, -10); c.lineTo(4, 0); c.lineTo(-8, 10); c.stroke()
                    c.restore()
                }

                // Slingshot Launch Ring around plane start
                c.strokeStyle = "#bbbbbb"; c.lineWidth = 1.8
                c.beginPath(); c.arc(lvl.start.x, lvl.start.y, 58, 0, Math.PI * 2); c.stroke()

                // Enso Ring Goal
                c.save()
                c.translate(lvl.goal.x, lvl.goal.y)
                c.strokeStyle = "#111111"; c.lineCap = "round"; c.lineWidth = 5.5
                c.beginPath(); c.arc(0, 0, lvl.goal.r, -0.35, Math.PI * 1.82); c.stroke()
                c.lineWidth = 2
                c.beginPath(); c.arc(0, 0, lvl.goal.r * 0.6, 0.35, Math.PI * 2.05); c.stroke()
                c.fillStyle = "#111111"
                c.beginPath(); c.moveTo(0, -8); c.lineTo(8, 0); c.lineTo(0, 8); c.lineTo(-8, 0); c.closePath(); c.fill()
                c.restore()
            }
        }

        // LAYER 2: Interactive World Objects (Breakable Shoji, Cuttable Lanterns, Bells, Gates, Boost Rings)
        // Only repaints when an object actually reacts (tear / snip / ring / gate open / falling lantern)!
        Canvas {
            id: dynamicCanvas
            anchors.fill: parent
            anchors.margins: 3
            renderTarget: Canvas.Image
            renderStrategy: Canvas.Immediate

            onPaint: {
                var c = getContext("2d")
                c.clearRect(0, 0, E.WORLD_W, E.WORLD_H)
                var lvl = currentLevel()

                // 1. Breakable Shoji Paper Screens + Torn Paper Holes!
                for (var wi = 0; wi < lvl.walls.length; wi++) {
                    var w = lvl.walls[wi]
                    if (w.style !== "shoji") continue

                    c.fillStyle = "#ffffff"
                    c.fillRect(w.x, w.y, w.w, w.h)
                    c.strokeStyle = "#aaaaaa"; c.lineWidth = 1.5
                    for (var gx = w.x + 23; gx < w.x + w.w; gx += 23) {
                        c.beginPath(); c.moveTo(gx, w.y); c.lineTo(gx, w.y + w.h); c.stroke()
                    }
                    for (var gy = w.y + 42; gy < w.y + w.h; gy += 42) {
                        c.beginPath(); c.moveTo(w.x, gy); c.lineTo(w.x + w.w, gy); c.stroke()
                    }
                    // Dashed tearable border aesthetic + crisp frame
                    c.strokeStyle = "#111111"; c.lineWidth = 3
                    c.strokeRect(w.x, w.y, w.w, w.h)

                    // Draw any ripped holes punched through this shoji screen!
                    if (liveState && liveState.tornHoles) {
                        for (var hi = 0; hi < liveState.tornHoles.length; hi++) {
                            var h = liveState.tornHoles[hi]
                            if (h.wallIdx !== wi) continue
                            c.save()
                            // Clear torn opening
                            c.fillStyle = "#ffffff"
                            c.beginPath()
                            c.arc(h.x, h.y, h.r * 0.85, 0, Math.PI * 2)
                            c.fill()
                            // Jagged torn paper shards around the breach!
                            c.strokeStyle = "#111111"
                            c.lineWidth = 2.4
                            c.beginPath()
                            for (var j = 0; j < 12; j++) {
                                var a = (j / 12) * Math.PI * 2
                                var rr = (j % 2 === 0) ? (h.r * 0.95) : (h.r * 0.65)
                                var px = h.x + Math.cos(a) * rr
                                var py = h.y + Math.sin(a) * rr
                                if (j === 0) c.moveTo(px, py)
                                else c.lineTo(px, py)
                            }
                            c.closePath()
                            c.stroke()
                            c.restore()
                        }
                    }
                }

                // 2. Locked Wooden Gates (retract when their Temple Bell rings!)
                for (var gi = 0; gi < lvl.gates.length; gi++) {
                    var g = lvl.gates[gi]
                    var isOpen = liveState && liveState.gateStates && liveState.gateStates[gi] && liveState.gateStates[gi].open
                    if (isOpen) {
                        // Subtle open track lines
                        c.strokeStyle = "#cccccc"
                        c.lineWidth = 2
                        c.strokeRect(g.x + 8, g.y, g.w - 16, g.h)
                    } else {
                        // Solid locked gate with cross-bracing
                        c.fillStyle = "#222222"
                        c.fillRect(g.x, g.y, g.w, g.h)
                        c.strokeStyle = "#ffffff"
                        c.lineWidth = 2
                        c.beginPath()
                        c.moveTo(g.x + 6, g.y + 10); c.lineTo(g.x + g.w - 6, g.y + g.h - 10)
                        c.moveTo(g.x + g.w - 6, g.y + 10); c.lineTo(g.x + 6, g.y + g.h - 10)
                        c.stroke()
                        // Center lock circle
                        c.fillStyle = "#ffffff"
                        c.beginPath(); c.arc(g.x + g.w / 2, g.y + g.h / 2, 12, 0, Math.PI * 2); c.fill()
                        c.fillStyle = "#111111"
                        c.beginPath(); c.arc(g.x + g.w / 2, g.y + g.h / 2, 5, 0, Math.PI * 2); c.fill()
                    }
                }

                // 3. Boost Hoops (Paper Speed Rings)
                for (var ri = 0; ri < lvl.rings.length; ri++) {
                    var rg = lvl.rings[ri]
                    var used = liveState && liveState.ringStates && liveState.ringStates[ri] && liveState.ringStates[ri].used
                    c.save()
                    c.translate(rg.x, rg.y)
                    c.strokeStyle = used ? "#999999" : "#111111"
                    c.lineWidth = used ? 2 : 3.5
                    // Outer double hoop (vertical oval perspective)
                    c.beginPath(); c.arc(0, 0, rg.r, 0, Math.PI * 2); c.stroke()
                    c.lineWidth = 1.5
                    c.beginPath(); c.arc(0, 0, rg.r - 10, 0, Math.PI * 2); c.stroke()
                    if (!used) {
                        // Speed chevron inside ring
                        c.strokeStyle = "#555555"; c.lineWidth = 2.4
                        c.beginPath()
                        c.moveTo(-10, -11); c.lineTo(4, 0); c.lineTo(-10, 11)
                        c.moveTo(2, -11); c.lineTo(16, 0); c.lineTo(2, 11)
                        c.stroke()
                    }
                    c.restore()
                }

                // 4. Temple Bells (Ring to open locked gates!)
                for (var bi = 0; bi < lvl.bells.length; bi++) {
                    var b = lvl.bells[bi]
                    var rung = liveState && liveState.bellStates && liveState.bellStates[bi] && liveState.bellStates[bi].rung
                    c.save()
                    c.translate(b.x, b.y)

                    // Hanging cord from top
                    c.strokeStyle = "#444444"; c.lineWidth = 2
                    c.beginPath(); c.moveTo(0, -b.y + 14); c.lineTo(0, -b.r); c.stroke()

                    // Expanding acoustic shockwave rings when rung!
                    if (rung) {
                        c.strokeStyle = "#444444"; c.lineWidth = 2.2
                        c.beginPath(); c.arc(0, 0, b.r + 16, 0, Math.PI * 2); c.stroke()
                        c.strokeStyle = "#999999"; c.lineWidth = 1.6
                        c.beginPath(); c.arc(0, 0, b.r + 32, 0, Math.PI * 2); c.stroke()
                    }

                    // Traditional Bonsho temple bell silhouette
                    c.fillStyle = rung ? "#111111" : "#e8e8e8"
                    c.strokeStyle = "#111111"; c.lineWidth = 3
                    c.beginPath()
                    c.moveTo(-16, -24)
                    c.quadraticCurveTo(0, -34, 16, -24)
                    c.lineTo(24, 22)
                    c.lineTo(-24, 22)
                    c.closePath()
                    c.fill(); c.stroke()

                    // Bell clapper dot
                    c.fillStyle = rung ? "#ffffff" : "#111111"
                    c.beginPath(); c.arc(0, 4, 5, 0, Math.PI * 2); c.fill()
                    c.restore()
                }

                // 5. Cuttable Hanging Paper Lanterns!
                for (var li = 0; li < lvl.lanterns.length; li++) {
                    var l = lvl.lanterns[li]
                    var ls = (liveState && liveState.lanternStates && liveState.lanternStates[li])
                             ? liveState.lanternStates[li]
                             : { y: l.y, cut: false }

                    // Cord (taut if intact, snapped stub at top if cut!)
                    if (!ls.cut) {
                        c.strokeStyle = "#444444"; c.lineWidth = 2.2
                        c.beginPath(); c.moveTo(l.x, 14); c.lineTo(l.x, ls.y - l.r); c.stroke()
                        // Subtle mid-cord cut-target mark so player knows it can be snipped!
                        var midY = (14 + (ls.y - l.r)) * 0.55
                        c.strokeStyle = "#111111"; c.lineWidth = 1.8
                        c.beginPath()
                        c.moveTo(l.x - 10, midY - 4); c.lineTo(l.x + 10, midY + 4)
                        c.moveTo(l.x - 10, midY + 4); c.lineTo(l.x + 10, midY - 4)
                        c.stroke()
                    } else {
                        // Snapped cord curling near ceiling
                        c.strokeStyle = "#777777"; c.lineWidth = 2
                        c.beginPath(); c.moveTo(l.x, 14); c.quadraticCurveTo(l.x + 12, 48, l.x - 6, 76); c.stroke()
                    }

                    if (ls.y < E.WORLD_H + l.r + 30) {
                        c.fillStyle = "#f5f5f5"; c.strokeStyle = "#111111"; c.lineWidth = 3
                        c.beginPath(); c.arc(l.x, ls.y, l.r, 0, Math.PI * 2); c.fill(); c.stroke()
                        c.strokeStyle = "#999999"; c.lineWidth = 1.5
                        for (var ry = -0.6; ry <= 0.65; ry += 0.4) {
                            var yy = ls.y + ry * l.r
                            var hw = Math.sqrt(Math.max(0, l.r * l.r - (ry * l.r) * (ry * l.r)))
                            c.beginPath(); c.moveTo(l.x - hw, yy)
                            c.quadraticCurveTo(l.x, yy + 7, l.x + hw, yy); c.stroke()
                        }
                        c.fillStyle = "#111111"
                        c.fillRect(l.x - 18, ls.y - l.r - 4, 36, 8)
                        c.fillRect(l.x - 18, ls.y + l.r - 4, 36, 8)
                        c.beginPath(); c.moveTo(l.x, ls.y + l.r + 4); c.lineTo(l.x, ls.y + l.r + 22)
                        c.strokeStyle = "#111111"; c.lineWidth = 2; c.stroke()
                    }
                }
            }
        }

        // LAYER 3: Sumi Ink Streamlines + Vortexes + Slingshot Bowstring + Ghost + Sight-Line
        Canvas {
            id: inkCanvas
            anchors.fill: parent
            anchors.margins: 3
            renderTarget: Canvas.Image
            renderStrategy: Canvas.Immediate

            onPaint: {
                var c = getContext("2d")
                c.clearRect(0, 0, E.WORLD_W, E.WORLD_H)
                var lvl = currentLevel()

                // Last-throw ghost trail
                if (!flying && lastGhost && lastGhost.path.length > 1) {
                    var gpts = lastGhost.path
                    c.strokeStyle = "#b5b5b5"; c.lineWidth = 2
                    c.beginPath()
                    for (var gi = 0; gi < gpts.length - 3; gi += 6) {
                        c.moveTo(gpts[gi].x, gpts[gi].y)
                        c.lineTo(gpts[Math.min(gpts.length - 1, gi + 3)].x, gpts[Math.min(gpts.length - 1, gi + 3)].y)
                    }
                    c.stroke()
                    var end = gpts[gpts.length - 1]
                    c.strokeStyle = "#888888"; c.lineWidth = 2.2
                    c.beginPath()
                    c.moveTo(end.x - 8, end.y - 8); c.lineTo(end.x + 8, end.y + 8)
                    c.moveTo(end.x + 8, end.y - 8); c.lineTo(end.x - 8, end.y + 8)
                    c.stroke()
                }

                // Slingshot bowstring while pulling back on the plane!
                if (aimingSlingshot) {
                    c.save()
                    c.strokeStyle = "#111111"
                    c.lineWidth = 3
                    c.beginPath()
                    c.moveTo(lvl.start.x, lvl.start.y)
                    c.lineTo(slingX, slingY)
                    c.stroke()
                    c.fillStyle = "#111111"
                    c.beginPath(); c.arc(slingX, slingY, 10, 0, Math.PI * 2); c.fill()
                    c.restore()
                }

                // Committed & Active Wind Streamlines / Vortexes
                var allStrokes = activeStroke ? strokes.concat([activeStroke]) : strokes
                for (var si = 0; si < allStrokes.length; si++) {
                    var s = allStrokes[si]
                    if (s.kind === "vortex") drawVortex(c, s)
                    else drawPressureWindStroke(c, s)
                }

                // Fading Sight-Line Preview
                if (!flying && preview && preview.path.length > 1) {
                    var ppts = preview.path
                    var maxDist = aimingSlingshot ? 720 : 600
                    var totalDist = 0
                    var distSinceDot = 0
                    for (var pi = 1; pi < ppts.length; pi++) {
                        var dx = ppts[pi].x - ppts[pi - 1].x
                        var dy = ppts[pi].y - ppts[pi - 1].y
                        var d = Math.sqrt(dx * dx + dy * dy)
                        totalDist += d; distSinceDot += d
                        if (totalDist > maxDist) break
                        if (distSinceDot >= 20) {
                            distSinceDot = 0
                            var fade = 1 - (totalDist / maxDist)
                            c.fillStyle = fade > 0.45 ? "#222222" : "#777777"
                            c.beginPath()
                            c.arc(ppts[pi].x, ppts[pi].y, 1.4 + fade * 2.1, 0, Math.PI * 2)
                            c.fill()
                        }
                    }
                }
            }

            function drawVortex(c, s) {
                c.save()
                c.translate(s.cx, s.cy)
                var r = s.r
                c.fillStyle = "rgba(0, 0, 0, 0.04)"
                c.beginPath(); c.arc(0, 0, r + 14, 0, Math.PI * 2); c.fill()

                c.strokeStyle = "#111111"; c.lineCap = "round"
                var turns = 2.4, steps = 54
                for (var i = 1; i <= steps; i++) {
                    var t0 = (i - 1) / steps, t1 = i / steps
                    var a0 = t0 * turns * Math.PI * 2, a1 = t1 * turns * Math.PI * 2
                    var r0 = 8 + t0 * (r - 8), r1 = 8 + t1 * (r - 8)
                    c.lineWidth = 1.6 + Math.sin(t1 * Math.PI) * (3.5 + (s.avgP || 0.5) * 3.5)
                    c.beginPath()
                    c.moveTo(Math.cos(a0) * r0, Math.sin(a0) * r0)
                    c.lineTo(Math.cos(a1) * r1, Math.sin(a1) * r1)
                    c.stroke()
                }
                c.strokeStyle = "#111111"; c.lineWidth = 2.6
                for (var k = -1; k <= 1; k += 2) {
                    var yy = k * 14
                    c.beginPath(); c.moveTo(-11, yy + 6); c.lineTo(0, yy - 6); c.lineTo(11, yy + 6); c.stroke()
                }
                c.restore()
            }

            function drawPressureWindStroke(c, stroke) {
                var pts = stroke.points
                if (pts.length < 2) return
                c.save()
                c.lineCap = "round"; c.lineJoin = "round"

                var avgP = 0
                for (var ap = 0; ap < pts.length; ap++) avgP += (pts[ap].p !== undefined ? pts[ap].p : 0.5)
                avgP /= pts.length

                c.strokeStyle = "rgba(0, 0, 0, 0.06)"
                c.lineWidth = 22 + avgP * 28
                c.beginPath()
                c.moveTo(pts[0].x, pts[0].y)
                for (var i = 1; i < pts.length; i++) c.lineTo(pts[i].x, pts[i].y)
                c.stroke()

                var n = pts.length
                c.strokeStyle = "#111111"
                for (var j = 1; j < n; j++) {
                    var pVal = pts[j].p !== undefined ? pts[j].p : 0.5
                    var endTaper = Math.min(1, Math.sin((j / n) * Math.PI) * 2.2)
                    c.lineWidth = 1.4 + pVal * 9.5 * (0.35 + 0.65 * endTaper)
                    c.beginPath()
                    c.moveTo(pts[j - 1].x, pts[j - 1].y)
                    c.lineTo(pts[j].x, pts[j].y)
                    c.stroke()
                }

                var accum = 0, spacing = 84
                c.strokeStyle = "#333333"; c.lineWidth = 2.4
                for (var k = 1; k < n; k++) {
                    var ax = pts[k - 1].x, ay = pts[k - 1].y
                    var bx = pts[k].x, by = pts[k].y
                    var seg = Math.sqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay))
                    if (seg < 1) continue
                    var prev = accum; accum += seg
                    if (Math.floor(accum / spacing) > Math.floor(prev / spacing)) {
                        var ang = Math.atan2(by - ay, bx - ax)
                        c.save(); c.translate(bx, by); c.rotate(ang)
                        c.beginPath(); c.moveTo(-10, -9); c.lineTo(3, 0); c.lineTo(-10, 9); c.stroke()
                        c.restore()
                    }
                }

                var p1 = pts[n - 2], p2 = pts[n - 1]
                var endAng = Math.atan2(p2.y - p1.y, p2.x - p1.x)
                c.save(); c.translate(p2.x, p2.y); c.rotate(endAng)
                c.strokeStyle = "#111111"; c.lineWidth = 2.8 + avgP * 2
                c.beginPath(); c.moveTo(-13, -10); c.lineTo(2, 0); c.lineTo(-13, 10); c.stroke()
                c.restore()
                c.restore()
            }
        }

        // LAYER 4A: Tiny Partial-Refresh Trail Dots
        Item {
            anchors.fill: parent
            anchors.margins: 3

            Repeater {
                id: trailPool
                model: 100
                delegate: Rectangle {
                    width: 6
                    height: 6
                    radius: 3
                    color: "#333333"
                    visible: false
                }
            }
        }

        // LAYER 4B: Individual Origami Star Sprites
        Item {
            anchors.fill: parent
            anchors.margins: 3

            Repeater {
                model: currentLevel().stars
                delegate: Canvas {
                    property bool isCollected: !!collectedStars[index]
                    x: modelData.x - 28
                    y: modelData.y - 28
                    width: 56
                    height: 56
                    onIsCollectedChanged: requestPaint()
                    Component.onCompleted: requestPaint()

                    onPaint: {
                        var c = getContext("2d")
                        c.clearRect(0, 0, 56, 56)
                        c.save()
                        c.translate(28, 28)
                        var outer = 22, inner = 8, pts = []
                        for (var i = 0; i < 8; i++) {
                            var r = i % 2 === 0 ? outer : inner
                            var a = (i * Math.PI) / 4 - Math.PI / 2
                            pts.push({ x: Math.cos(a) * r, y: Math.sin(a) * r })
                        }
                        for (var k = 0; k < 4; k++) {
                            var tip = pts[k * 2], left = pts[(k * 2 + 7) % 8], right = pts[(k * 2 + 1) % 8]
                            c.beginPath(); c.moveTo(0, 0); c.lineTo(left.x, left.y); c.lineTo(tip.x, tip.y); c.closePath()
                            c.fillStyle = isCollected ? "#111111" : "#ffffff"; c.fill()
                            c.beginPath(); c.moveTo(0, 0); c.lineTo(tip.x, tip.y); c.lineTo(right.x, right.y); c.closePath()
                            c.fillStyle = isCollected ? "#333333" : "#cccccc"; c.fill()
                        }
                        c.beginPath()
                        for (var p = 0; p < pts.length; p++) {
                            if (p === 0) c.moveTo(pts[p].x, pts[p].y)
                            else c.lineTo(pts[p].x, pts[p].y)
                        }
                        c.closePath()
                        c.strokeStyle = "#111111"; c.lineWidth = 2.2; c.stroke()
                        c.restore()
                    }
                }
            }
        }

        // LAYER 4C: Ultra-Fast Partial-Refresh Origami Airplane Sprite (96x96!)
        Item {
            anchors.fill: parent
            anchors.margins: 3

            Canvas {
                id: planeCanvas
                width: 96
                height: 96
                x: planeX - 48
                y: planeY - 48
                rotation: planeAngleDeg
                renderTarget: Canvas.Image

                onPaint: {
                    var c = getContext("2d")
                    c.clearRect(0, 0, 96, 96)
                    c.save()
                    c.translate(48, 48)
                    c.lineJoin = "round"

                    if (foldId === "dart") {
                        c.save(); c.translate(4, 7); c.fillStyle = "#d8d8d8"
                        c.beginPath(); c.moveTo(38, 0); c.lineTo(-24, -11); c.lineTo(-15, 0); c.lineTo(-24, 11); c.closePath(); c.fill(); c.restore()
                        c.fillStyle = "#ffffff"
                        c.beginPath(); c.moveTo(38, 0); c.lineTo(-24, -11); c.lineTo(-15, -1); c.closePath(); c.fill()
                        c.fillStyle = "#999999"
                        c.beginPath(); c.moveTo(38, 0); c.lineTo(-15, -1); c.lineTo(-18, 4); c.closePath(); c.fill()
                        c.fillStyle = "#e4e4e4"
                        c.beginPath(); c.moveTo(38, 0); c.lineTo(-18, 4); c.lineTo(-24, 11); c.closePath(); c.fill()
                        c.fillStyle = "#111111"
                        c.beginPath(); c.moveTo(38, 0); c.lineTo(14, -4.5); c.lineTo(16, 0); c.closePath(); c.fill()
                        c.strokeStyle = "#111111"; c.lineWidth = 2.6
                        c.beginPath(); c.moveTo(38, 0); c.lineTo(-24, -11); c.lineTo(-15, -1); c.lineTo(-18, 4); c.lineTo(-24, 11); c.closePath(); c.stroke()
                    } else {
                        c.save(); c.translate(4, 7); c.fillStyle = "#d8d8d8"
                        c.beginPath(); c.moveTo(30, 0); c.lineTo(-22, -18); c.lineTo(-12, 0); c.lineTo(-22, 18); c.closePath(); c.fill(); c.restore()
                        c.fillStyle = "#ffffff"
                        c.beginPath(); c.moveTo(30, 0); c.lineTo(-22, -18); c.lineTo(-12, -2); c.closePath(); c.fill()
                        c.fillStyle = "#bdbdbd"
                        c.beginPath(); c.moveTo(30, 0); c.lineTo(-12, -2); c.lineTo(-15, 6); c.closePath(); c.fill()
                        c.fillStyle = "#ededed"
                        c.beginPath(); c.moveTo(30, 0); c.lineTo(-15, 6); c.lineTo(-22, 18); c.closePath(); c.fill()
                        c.fillStyle = "#111111"
                        c.beginPath(); c.moveTo(-16, -13.5); c.lineTo(-22, -18); c.lineTo(-18, -7.5); c.closePath(); c.fill()
                        c.strokeStyle = "#111111"; c.lineWidth = 2.6
                        c.beginPath(); c.moveTo(30, 0); c.lineTo(-22, -18); c.lineTo(-12, -2); c.lineTo(-15, 6); c.lineTo(-22, 18); c.closePath(); c.stroke()
                        c.lineWidth = 1.8
                        c.beginPath(); c.moveTo(30, 0); c.lineTo(-12, -2); c.moveTo(30, 0); c.lineTo(-15, 6); c.stroke()
                    }
                    c.restore()
                }
            }
        }

        // Crisp Floating Trick Callout Badge (SHRED! / SNIP! / BELL! / LOOP! / BOUNCE!)
        Rectangle {
            visible: trickBanner.length > 0
            anchors.top: parent.top
            anchors.topMargin: 28
            anchors.horizontalCenter: parent.horizontalCenter
            height: 62
            width: trickTxt.implicitWidth + 52
            radius: 6
            color: "#111111"

            Text {
                id: trickTxt
                anchors.centerIn: parent
                text: trickBanner
                font.pixelSize: 28
                font.weight: Font.Bold
                font.letterSpacing: 3
                color: "#ffffff"
            }
        }

        // INPUT HANDLER: Slingshot Pull-Back on Plane + Pressure Streamlines + Flip-to-Erase + Live Steering!
        MouseArea {
            anchors.fill: parent
            anchors.margins: 3
            preventStealing: true

            onPressed: function(mouse) {
                idle.restart()
                if (showSheets || showWin) return

                var pen = readPenState()
                activeEraser = (tool === "erase") || pen.isRubber
                if (activeEraser) {
                    eraseAt(mouse.x, mouse.y)
                    return
                }

                // Grabbing near the poised paper airplane activates SLINGSHOT AIMING!
                var lvl = currentLevel()
                var dxp = mouse.x - lvl.start.x
                var dyp = mouse.y - lvl.start.y
                if (!flying && (dxp * dxp + dyp * dyp) <= 72 * 72) {
                    aimingSlingshot = true
                    slingX = mouse.x
                    slingY = mouse.y
                    lastInkPaintMs = Date.now()
                    return
                }

                if (!lvl.unlimited && E.totalInk(strokes, null) >= effectiveBudget()) return

                activeStroke = {
                    kind: "wind",
                    points: [{ x: mouse.x, y: mouse.y, p: pen.pressure }],
                    length: 0,
                    inkCost: 0
                }
                lastInkPaintMs = Date.now()
            }

            onPositionChanged: function(mouse) {
                idle.restart()
                if (showSheets || showWin) return

                if (activeEraser) {
                    eraseAt(mouse.x, mouse.y)
                    return
                }

                if (aimingSlingshot) {
                    var lvl = currentLevel()
                    var px = lvl.start.x - mouse.x
                    var py = lvl.start.y - mouse.y
                    var pullDist = Math.sqrt(px * px + py * py)
                    if (pullDist > 22) {
                        var clampedPull = Math.min(180, pullDist)
                        // Map pull distance (22..180px) to throw speed (270..470 px/s)
                        var speed = 265 + ((clampedPull - 22) / 158) * 210
                        customLaunch = {
                            vx: (px / pullDist) * speed,
                            vy: (py / pullDist) * speed
                        }
                        slingX = lvl.start.x - (px / pullDist) * clampedPull
                        slingY = lvl.start.y - (py / pullDist) * clampedPull
                        planeAngleDeg = Math.atan2(customLaunch.vy, customLaunch.vx) * 180 / Math.PI
                    } else {
                        slingX = mouse.x
                        slingY = mouse.y
                    }

                    var nowS = Date.now()
                    if (nowS - lastInkPaintMs >= 75) {
                        lastInkPaintMs = nowS
                        recomputePreview()
                    }
                    return
                }

                if (!activeStroke) return

                var pts = activeStroke.points
                var last = pts[pts.length - 1]
                var dx = mouse.x - last.x
                var dy = mouse.y - last.y
                var dist = Math.sqrt(dx * dx + dy * dy)
                if (dist < 14) return

                var pen = readPenState()
                var lvl2 = currentLevel()
                var segCost = E.inkCostForSegment(dist, pen.pressure)

                if (!lvl2.unlimited) {
                    var rem = effectiveBudget() - E.totalInk(strokes, activeStroke)
                    if (rem <= 0) return
                    if (segCost > rem) {
                        var ratio = rem / segCost
                        pts.push({ x: last.x + dx * ratio, y: last.y + dy * ratio, p: pen.pressure })
                        activeStroke.length += dist * ratio
                        activeStroke.inkCost += rem
                    } else {
                        pts.push({ x: mouse.x, y: mouse.y, p: pen.pressure })
                        activeStroke.length += dist
                        activeStroke.inkCost += segCost
                    }
                } else {
                    pts.push({ x: mouse.x, y: mouse.y, p: pen.pressure })
                    activeStroke.length += dist
                    activeStroke.inkCost += segCost
                }

                var now = Date.now()
                if (now - lastInkPaintMs >= 75) {
                    lastInkPaintMs = now
                    recomputePreview()
                }
            }

            onReleased: {
                activeEraser = false
                if (aimingSlingshot) {
                    aimingSlingshot = false
                    startFlight()
                    return
                }
                if (activeStroke) {
                    if (activeStroke.points.length >= 2 && activeStroke.length >= 20) {
                        E.finalizeStroke(activeStroke)
                        var next = strokes.slice()
                        next.push(activeStroke)
                        strokes = next
                    }
                    activeStroke = null
                    recomputePreview()
                }
            }
        }

        // =====================================================================
        // WIN OVERLAY CARD
        // =====================================================================
        Rectangle {
            visible: showWin
            anchors.centerIn: parent
            width: 700
            height: 455
            radius: 6
            color: "#ffffff"
            border.color: "#111111"
            border.width: 4

            Rectangle {
                anchors.fill: parent
                anchors.margins: 10
                color: "transparent"
                border.color: "#111111"
                border.width: 1.5
            }

            Column {
                anchors.centerIn: parent
                spacing: 18
                width: parent.width - 80

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: {
                        var s = ""
                        for (var i = 0; i < 3; i++) s += (i < lastMastery ? "★" : "☆") + (i < 2 ? "  " : "")
                        return s
                    }
                    font.pixelSize: 52
                    color: "#111111"
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: lastMastery === 3 ? "Masterful Flight" : (lastMastery === 2 ? "Graceful Flight" : "Arrived")
                    font.pixelSize: 40
                    font.weight: Font.Bold
                    color: "#111111"
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: {
                        var lvl = currentLevel()
                        var trickStr = trickLog.length > 0 ? ("Stunts: " + trickLog.join(" · ") + "\n") : ""
                        if (lvl.unlimited) return trickStr + "Open toybox flight."
                        var sStr = "Origami stars: " + collectedCount + "/" + lvl.stars.length
                        var pStr = isUnderPar() ? "Under Par ink!" : ("Ink: " + inkUsedPct() + "% (under Par for 3★)")
                        return trickStr + sStr + "  ·  " + pStr
                    }
                    font.pixelSize: 22
                    color: "#444444"
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 20

                    Btn {
                        label: "Refine Ink"
                        implicitWidth: 210
                        onClicked: {
                            showWin = false
                            stopFlight(true)
                        }
                    }
                    Btn {
                        label: levelIdx < E.LEVELS.length - 1 ? "Next Sheet →" : "First Sheet"
                        filled: true
                        implicitWidth: 240
                        onClicked: loadLevel(levelIdx + 1)
                    }
                }
            }
        }

        // =====================================================================
        // SHEET SELECTOR SCROLL OVERLAY
        // =====================================================================
        Rectangle {
            visible: showSheets
            anchors.fill: parent
            anchors.margins: 24
            color: "#ffffff"
            border.color: "#111111"
            border.width: 4

            Column {
                anchors.fill: parent
                anchors.margins: 36
                spacing: 26

                Row {
                    width: parent.width
                    Text {
                        text: "SELECT A SHEET"
                        font.pixelSize: 34
                        font.weight: Font.Bold
                        font.letterSpacing: 5
                        color: "#111111"
                        width: parent.width - 140
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Btn {
                        label: "Close"
                        implicitWidth: 130
                        onClicked: showSheets = false
                    }
                }

                Grid {
                    columns: 3
                    columnSpacing: 22
                    rowSpacing: 22
                    width: parent.width

                    Repeater {
                        model: E.LEVELS.length
                        delegate: Rectangle {
                            width: (parent.width - 44) / 3
                            height: 185
                            radius: 6
                            color: index === levelIdx ? "#111111" : "#ffffff"
                            border.color: "#111111"
                            border.width: index === levelIdx ? 4 : 2

                            Column {
                                anchors.centerIn: parent
                                width: parent.width - 28
                                spacing: 10

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    elide: Text.ElideRight
                                    text: E.LEVELS[index].name
                                    font.pixelSize: 23
                                    font.weight: Font.Bold
                                    color: index === levelIdx ? "#ffffff" : "#111111"
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: {
                                        if (E.LEVELS[index].unlimited) return "TOYBOX"
                                        var got = progress[index] || 0
                                        var s = ""
                                        for (var k = 0; k < 3; k++) s += (k < got ? "★" : "☆") + (k < 2 ? " " : "")
                                        return s
                                    }
                                    font.pixelSize: 28
                                    color: index === levelIdx ? "#ffffff" : "#333333"
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: loadLevel(index)
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // FOOTER HINT & STATUS
    // =========================================================================
    Item {
        anchors.top: stageFrame.bottom
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right

        Text {
            anchors.left: parent.left
            anchors.leftMargin: 42
            anchors.verticalCenter: parent.verticalCenter
            width: 890
            elide: Text.ElideRight
            text: currentLevel().hint
            font.pixelSize: 20
            font.italic: true
            color: "#444444"
        }

        Text {
            anchors.right: parent.right
            anchors.rightMargin: 42
            anchors.verticalCenter: parent.verticalCenter
            font.pixelSize: 20
            color: "#222222"
            text: {
                if (aimingSlingshot) return "Pull back & release to throw!"
                if (flying) return trickLog.length > 0 ? trickLog.join(" · ") : "Live flight — brush wind to steer!"
                if (lastGhost) {
                    return lastGhost.outcome === "wall"
                        ? "Last throw: clipped obstacle"
                        : "Last throw: drifted off sheet"
                }
                return "Drag plane to aim · Flip pen to erase"
            }
        }
    }

    Component.onCompleted: {
        loadProgress()
        loadLevel(0)
    }
}
