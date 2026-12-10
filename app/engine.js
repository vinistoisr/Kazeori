.pragma library

// =========================================================================
// KAZEORI v4 — Streamline Surfing, Slingshot Throw & Interactive Origami
// Logical sketchbook canvas: 1320 x 1400
// =========================================================================

var WORLD_W = 1320;
var WORLD_H = 1400;
var DT = 1 / 60;
var MAX_STEPS = 1200;

var WIND_RADIUS = 125;
var STAR_INK_BONUS_RATIO = 0.14;
var LOOP_INK_BONUS_RATIO = 0.18;
var RING_INK_BONUS_RATIO = 0.10;

var SHRED_SPEED_GLIDER = 455;
var SHRED_SPEED_DART = 400;

var FOLDS = {
  glider: {
    id: "glider",
    label: "Glider",
    gravity: 205,
    liftRatio: 0.86,
    liftSlope: 0.55,
    windMul: 1.12,
    speedMul: 1.0,
    drag: 0.00042,
    diveTransfer: 0.30,
    maxSpeed: 720,
    shredSpeed: SHRED_SPEED_GLIDER
  },
  dart: {
    id: "dart",
    label: "Dart",
    gravity: 250,
    liftRatio: 0.78,
    liftSlope: 0.44,
    windMul: 0.85,
    speedMul: 1.24,
    drag: 0.00028,
    diveTransfer: 0.42,
    maxSpeed: 820,
    shredSpeed: SHRED_SPEED_DART
  }
};

var LEVELS = [
  {
    name: "I. First Flight",
    hint: "Pull back on the plane to aim your throw—or brush a curved streamline for the plane to surf!",
    inkBudget: 660,
    parInk: 260,
    defaultFold: "glider",
    start: { x: 130, y: 690, vx: 340, vy: -20 },
    goal: { x: 1170, y: 600, r: 56 },
    walls: [
      { x: 590, y: 740, w: 120, h: 660, style: "stone" }
    ],
    lanterns: [],
    silks: [],
    zones: [],
    bells: [],
    gates: [],
    rings: [
      { x: 650, y: 540, r: 54 }
    ],
    stars: [
      { x: 650, y: 540 },
      { x: 930, y: 560 }
    ]
  },
  {
    name: "II. Tear the Shoji",
    hint: "Shoji rice paper rips apart at high speed! Press firmly for a jetstream (or switch to Dart) and punch straight through.",
    inkBudget: 620,
    parInk: 260,
    defaultFold: "dart",
    start: { x: 125, y: 670, vx: 350, vy: -10 },
    goal: { x: 1175, y: 670, r: 56 },
    walls: [
      { x: 635, y: 120, w: 46, h: 1160, style: "shoji" }
    ],
    lanterns: [],
    silks: [],
    zones: [],
    bells: [],
    gates: [],
    rings: [
      { x: 430, y: 660, r: 54 }
    ],
    stars: [
      { x: 430, y: 660 },
      { x: 920, y: 665 }
    ]
  },
  {
    name: "III. The Temple Bell",
    hint: "Ring the hanging temple bell to slide open the wooden gate, then swoop down into the ring!",
    inkBudget: 780,
    parInk: 380,
    defaultFold: "glider",
    start: { x: 125, y: 760, vx: 340, vy: -40 },
    goal: { x: 1155, y: 980, r: 56 },
    walls: [
      { x: 860, y: 0, w: 56, h: 720, style: "stone" },
      { x: 860, y: 1160, w: 56, h: 240, style: "stone" }
    ],
    lanterns: [],
    silks: [],
    zones: [],
    bells: [
      { x: 560, y: 310, r: 34, gateIdx: 0 }
    ],
    gates: [
      { x: 860, y: 720, w: 56, h: 440 }
    ],
    rings: [],
    stars: [
      { x: 560, y: 310 },
      { x: 888, y: 950 }
    ]
  },
  {
    name: "IV. Snip the Cord",
    hint: "Slice the thin cord above the giant lantern so it drops out of the way—then surf back into the ring!",
    inkBudget: 900,
    parInk: 460,
    defaultFold: "glider",
    start: { x: 125, y: 540, vx: 340, vy: -20 },
    goal: { x: 1155, y: 840, r: 56 },
    walls: [
      { x: 790, y: 0, w: 52, h: 660, style: "beam" },
      { x: 790, y: 1020, w: 52, h: 380, style: "stone" }
    ],
    lanterns: [
      { x: 640, y: 840, r: 92 }
    ],
    silks: [
      { x1: 310, y1: 1080, x2: 560, y2: 1040 }
    ],
    zones: [],
    bells: [],
    gates: [],
    rings: [],
    stars: [
      { x: 640, y: 410 },
      { x: 816, y: 840 }
    ]
  },
  {
    name: "V. Silk & Paper",
    hint: "Dive onto the taut silk canopy to slingshot upward and rip straight through the overhead shoji paper!",
    inkBudget: 660,
    parInk: 290,
    defaultFold: "glider",
    start: { x: 120, y: 560, vx: 330, vy: 30 },
    goal: { x: 1170, y: 370, r: 56 },
    walls: [
      { x: 650, y: 560, w: 68, h: 840, style: "stone" },
      { x: 660, y: 0, w: 48, h: 560, style: "shoji" }
    ],
    lanterns: [
      { x: 960, y: 710, r: 62 }
    ],
    silks: [
      { x1: 320, y1: 860, x2: 570, y2: 790 }
    ],
    zones: [],
    bells: [],
    gates: [],
    rings: [
      { x: 520, y: 540, r: 54 }
    ],
    stars: [
      { x: 520, y: 540 },
      { x: 940, y: 380 }
    ]
  },
  {
    name: "VI. Loop the Sky",
    hint: "Draw a full 360° loop-the-loop streamline! Loops refill Sumi ink and let you line up the bell and gate.",
    inkBudget: 960,
    parInk: 520,
    defaultFold: "glider",
    start: { x: 135, y: 760, vx: 360, vy: 0 },
    goal: { x: 1165, y: 740, r: 56 },
    walls: [
      { x: 890, y: 0, w: 54, h: 560, style: "stone" },
      { x: 890, y: 920, w: 54, h: 480, style: "stone" }
    ],
    lanterns: [],
    silks: [],
    zones: [],
    bells: [
      { x: 500, y: 320, r: 36, gateIdx: 0 }
    ],
    gates: [
      { x: 890, y: 560, w: 54, h: 360 }
    ],
    rings: [
      { x: 350, y: 750, r: 56 }
    ],
    stars: [
      { x: 500, y: 320 },
      { x: 670, y: 690 }
    ]
  },
  {
    name: "VII. Incense & Lanterns",
    hint: "Ride the rising incense smoke, snip the lanterns or weave around them, and shred the final shoji screen.",
    inkBudget: 740,
    parInk: 360,
    defaultFold: "glider",
    start: { x: 115, y: 930, vx: 330, vy: -20 },
    goal: { x: 1175, y: 500, r: 54 },
    walls: [
      { x: 345, y: 1000, w: 68, h: 400, style: "stone" },
      { x: 920, y: 140, w: 46, h: 1120, style: "shoji" }
    ],
    lanterns: [
      { x: 740, y: 560, r: 66 },
      { x: 740, y: 930, r: 64 }
    ],
    silks: [],
    zones: [
      { x: 465, y: 380, w: 185, h: 1020, fx: 30, fy: -390, type: "thermal" }
    ],
    bells: [],
    gates: [],
    rings: [
      { x: 760, y: 350, r: 54 }
    ],
    stars: [
      { x: 555, y: 540 },
      { x: 760, y: 350 }
    ]
  },
  {
    name: "VIII. The Folding Fan",
    hint: "A fierce sensu fan blasts downward. Use the Dart fold + slingshot throw to slice right through the wind and shoji!",
    inkBudget: 820,
    parInk: 380,
    defaultFold: "dart",
    start: { x: 120, y: 520, vx: 350, vy: 0 },
    goal: { x: 1175, y: 500, r: 54 },
    walls: [
      { x: 470, y: 960, w: 360, h: 440, style: "stone" },
      { x: 950, y: 0, w: 46, h: 960, style: "shoji" }
    ],
    lanterns: [],
    silks: [],
    zones: [
      { x: 505, y: 0, w: 290, h: 960, fx: -115, fy: 310, type: "fan" }
    ],
    bells: [],
    gates: [],
    rings: [
      { x: 830, y: 510, r: 54 }
    ],
    stars: [
      { x: 650, y: 420 },
      { x: 830, y: 510 }
    ]
  },
  {
    name: "IX. Bell Choir",
    hint: "Ring BOTH temple bells in a single flight to unlock the grand courtyard gate!",
    inkBudget: 940,
    parInk: 500,
    defaultFold: "glider",
    start: { x: 120, y: 690, vx: 340, vy: -20 },
    goal: { x: 1175, y: 690, r: 54 },
    walls: [
      { x: 940, y: 0, w: 54, h: 520, style: "bamboo" },
      { x: 940, y: 860, w: 54, h: 540, style: "bamboo" }
    ],
    lanterns: [
      { x: 630, y: 690, r: 62 }
    ],
    silks: [
      { x1: 490, y1: 1120, x2: 770, y2: 1090 }
    ],
    zones: [],
    bells: [
      { x: 470, y: 340, r: 34, gateIdx: 0 },
      { x: 760, y: 970, r: 34, gateIdx: 0 }
    ],
    gates: [
      { x: 940, y: 520, w: 54, h: 340 }
    ],
    rings: [],
    stars: [
      { x: 470, y: 340 },
      { x: 760, y: 970 }
    ]
  },
  {
    name: "X. Mountain Hairpin",
    hint: "Surf a bold sweeping C-curve on the right to whip the plane back beneath the veranda and through the shoji!",
    inkBudget: 1120,
    parInk: 580,
    defaultFold: "glider",
    start: { x: 150, y: 360, vx: 345, vy: 0 },
    goal: { x: 225, y: 1070, r: 58 },
    walls: [
      { x: 0, y: 640, w: 800, h: 56, style: "beam" },
      { x: 1210, y: 0, w: 110, h: 1400, style: "stone" },
      { x: 520, y: 696, w: 44, h: 704, style: "shoji" }
    ],
    lanterns: [],
    silks: [],
    zones: [],
    bells: [],
    gates: [],
    rings: [
      { x: 840, y: 1030, r: 56 }
    ],
    stars: [
      { x: 1020, y: 660 },
      { x: 840, y: 1030 }
    ]
  },
  {
    name: "XI. Grand Contraption",
    hint: "Bounce the silk, thread the ring, ring the temple bell, and shred the final shoji screen in one fluid flight!",
    inkBudget: 960,
    parInk: 520,
    defaultFold: "glider",
    start: { x: 115, y: 460, vx: 335, vy: 20 },
    goal: { x: 1180, y: 340, r: 54 },
    walls: [
      { x: 520, y: 0, w: 52, h: 480, style: "bamboo" },
      { x: 960, y: 540, w: 56, h: 860, style: "stone" },
      { x: 965, y: 120, w: 46, h: 420, style: "shoji" }
    ],
    lanterns: [
      { x: 546, y: 940, r: 62 }
    ],
    silks: [
      { x1: 210, y1: 840, x2: 440, y2: 780 }
    ],
    zones: [
      { x: 660, y: 300, w: 170, h: 1100, fx: 30, fy: -380, type: "thermal" }
    ],
    bells: [
      { x: 745, y: 270, r: 34, gateIdx: 0 }
    ],
    gates: [
      { x: 1060, y: 160, w: 44, h: 360 }
    ],
    rings: [
      { x: 546, y: 690, r: 54 }
    ],
    stars: [
      { x: 546, y: 690 },
      { x: 745, y: 270 },
      { x: 1082, y: 340 }
    ]
  },
  {
    name: "XII. Origami Toybox",
    hint: "Unlimited Sumi ink! Slingshot, draw loop-the-loops, snip cords, ring the bell, and shred shoji screens.",
    inkBudget: 999999,
    parInk: 999999,
    unlimited: true,
    defaultFold: "glider",
    start: { x: 135, y: 680, vx: 350, vy: -15 },
    goal: { x: 1175, y: 660, r: 58 },
    walls: [
      { x: 930, y: 350, w: 46, h: 660, style: "shoji" }
    ],
    lanterns: [
      { x: 640, y: 720, r: 74 }
    ],
    silks: [
      { x1: 480, y1: 1140, x2: 790, y2: 1110 }
    ],
    zones: [],
    bells: [
      { x: 640, y: 260, r: 34, gateIdx: -1 }
    ],
    gates: [],
    rings: [
      { x: 370, y: 640, r: 56 }
    ],
    stars: [
      { x: 370, y: 640 },
      { x: 640, y: 260 },
      { x: 1060, y: 660 }
    ]
  }
];

function inkCostForSegment(dist, pressure) {
  var p = (pressure !== undefined) ? pressure : 0.5;
  return dist * (0.65 + 0.70 * p);
}

function totalInk(strokes, activeStroke) {
  var sum = 0;
  for (var i = 0; i < strokes.length; i++) {
    sum += (strokes[i].inkCost !== undefined ? strokes[i].inkCost : strokes[i].length);
  }
  if (activeStroke) {
    sum += (activeStroke.inkCost !== undefined ? activeStroke.inkCost : activeStroke.length);
  }
  return sum;
}

// Recognize tight closed-loop circle gestures -> Rising Updraft Vortex!
// (Large loops > 340px wide stay as rideable loop-the-loop streamlines!)
function finalizeStroke(stroke) {
  var pts = stroke.points;
  if (!pts || pts.length < 6 || stroke.length < 160) {
    stroke.kind = "wind";
    return stroke;
  }

  var first = pts[0];
  var last = pts[pts.length - 1];
  var endDist = Math.sqrt((last.x - first.x) * (last.x - first.x) + (last.y - first.y) * (last.y - first.y));

  var minX = first.x, maxX = first.x, minY = first.y, maxY = first.y;
  var sumX = 0, sumY = 0, sumP = 0;
  for (var i = 0; i < pts.length; i++) {
    var pt = pts[i];
    if (pt.x < minX) minX = pt.x;
    if (pt.x > maxX) maxX = pt.x;
    if (pt.y < minY) minY = pt.y;
    if (pt.y > maxY) maxY = pt.y;
    sumX += pt.x;
    sumY += pt.y;
    sumP += (pt.p !== undefined ? pt.p : 0.5);
  }

  var bw = maxX - minX;
  var bh = maxY - minY;
  var diag = Math.sqrt(bw * bw + bh * bh);

  // Small/medium closed circles become vortex updrafts; huge loops remain rideable rollercoasters!
  if (bw >= 48 && bh >= 48 && bw <= 260 && bh <= 260 && endDist <= Math.max(95, diag * 0.5) && stroke.length >= diag * 2.2) {
    stroke.kind = "vortex";
    stroke.cx = sumX / pts.length;
    stroke.cy = sumY / pts.length;
    stroke.r = Math.max(54, Math.min(115, (bw + bh) * 0.28));
    stroke.avgP = sumP / pts.length;
  } else {
    stroke.kind = "wind";
  }
  return stroke;
}

// Crisp Aerodynamic Streamline Surfing + Environmental Wind + Vortexes
function computeAeroForce(x, y, vx, vy, lvl, strokeList, fold) {
  var ax = 0;
  var ay = 0;
  var surfWeight = 0;

  // Environmental zones (Incense / Sensu fan)
  for (var zi = 0; zi < lvl.zones.length; zi++) {
    var z = lvl.zones[zi];
    if (x >= z.x && x <= z.x + z.w && y >= z.y && y <= z.y + z.h) {
      var edgeX = Math.min(x - z.x, z.x + z.w - x);
      var edgeY = Math.min(y - z.y, z.y + z.h - y);
      var fade = Math.min(1, Math.min(edgeX, edgeY) / 30);
      ax += z.fx * fade * fold.windMul;
      ay += z.fy * fade * fold.windMul;
    }
  }

  // User-drawn streamlines & vortexes
  for (var si = 0; si < strokeList.length; si++) {
    var stroke = strokeList[si];

    if (stroke.kind === "vortex") {
      var vdx = x - stroke.cx;
      var vdy = y - stroke.cy;
      var vr = stroke.r + 75;
      var vd2 = vdx * vdx + vdy * vdy;
      if (vd2 < vr * vr) {
        var vd = Math.sqrt(vd2);
        var vu = 1 - vd / vr;
        var vw = vu * vu * (3 - 2 * vu);
        var pMul = 0.70 + 1.10 * (stroke.avgP !== undefined ? stroke.avgP : 0.5);
        ay += -680 * pMul * vw * fold.windMul;
        ax += -vdx * 0.55 * vw;
        if (vw > surfWeight) surfWeight = vw * 0.7;
      }
      continue;
    }

    var pts = stroke.points;
    if (pts.length < 2) continue;

    var r2 = WIND_RADIUS * WIND_RADIUS;
    var bestDist2 = r2;
    var bestTx = 0;
    var bestTy = 0;
    var bestPx = 0;
    var bestPy = 0;
    var bestP = 0.5;
    var hit = false;

    for (var i = 0; i < pts.length - 1; i++) {
      var ax0 = pts[i].x, ay0 = pts[i].y;
      var bx0 = pts[i + 1].x, by0 = pts[i + 1].y;
      var dx = bx0 - ax0, dy = by0 - ay0;
      var segLen2 = dx * dx + dy * dy;
      if (segLen2 < 1) continue;

      var t = ((x - ax0) * dx + (y - ay0) * dy) / segLen2;
      if (t < 0) t = 0;
      else if (t > 1) t = 1;

      var px = ax0 + dx * t;
      var py = ay0 + dy * t;
      var d2 = (x - px) * (x - px) + (y - py) * (y - py);
      if (d2 < bestDist2) {
        bestDist2 = d2;
        var segLen = Math.sqrt(segLen2);
        bestTx = dx / segLen;
        bestTy = dy / segLen;
        bestPx = px;
        bestPy = py;
        var pa = (pts[i].p !== undefined) ? pts[i].p : 0.5;
        var pb = (pts[i + 1].p !== undefined) ? pts[i + 1].p : 0.5;
        bestP = pa + (pb - pa) * t;
        hit = true;
      }
    }

    if (hit) {
      var dist = Math.sqrt(bestDist2);
      var effR = WIND_RADIUS * (0.85 + 0.35 * bestP);
      if (dist < effR) {
        var u = 1 - dist / effR;
        var weight = u * u * (3 - 2 * u);

        // STREAMLINE SURFING (Crisp rail-like airflow capture):
        // Smoothly steers the plane's velocity onto the exact curve you drew,
        // so ramps, hairpins, S-curves, and 360° loop-the-loops feel Effortless & Electric!
        var targetSpeed = (340 + 350 * bestP) * (fold.id === "dart" ? 1.12 : 1.0);
        var desiredVx = bestTx * targetSpeed + (bestPx - x) * 4.2;
        var desiredVy = bestTy * targetSpeed + (bestPy - y) * 4.2;
        var steerRate = 10.5 * (0.65 + 0.70 * bestP) * fold.windMul * weight;

        ax += (desiredVx - vx) * steerRate;
        ay += (desiredVy - vy) * steerRate;

        if (weight > surfWeight) surfWeight = weight;
      }
    }
  }

  return { ax: ax, ay: ay, surfWeight: surfWeight };
}

function bounceSilk(x, y, vx, vy, silks) {
  for (var i = 0; i < silks.length; i++) {
    var s = silks[i];
    var dx = s.x2 - s.x1, dy = s.y2 - s.y1;
    var len2 = dx * dx + dy * dy;
    if (len2 < 1) continue;
    var t = ((x - s.x1) * dx + (y - s.y1) * dy) / len2;
    if (t < 0 || t > 1) continue;
    var px = s.x1 + dx * t;
    var py = s.y1 + dy * t;
    var ox = x - px, oy = y - py;
    var d2 = ox * ox + oy * oy;
    if (d2 < 20 * 20) {
      var len = Math.sqrt(len2);
      var nx = -dy / len;
      var ny = dx / len;
      if (ny > 0) { nx = -nx; ny = -ny; }
      var vn = vx * nx + vy * ny;
      if (vn < 0) {
        var boost = 1.24;
        vx = vx - (1 + boost) * vn * nx;
        vy = vy - (1 + boost) * vn * ny;
        if (vy > -350) vy = -350;
        return { hit: true, silkIdx: i, vx: vx, vy: vy, x: px + nx * 21, y: py + ny * 21 };
      }
    }
  }
  return { hit: false, silkIdx: -1, vx: vx, vy: vy, x: x, y: y };
}

function createFlightState(levelIdx, foldId, launchOverride) {
  var lvl = LEVELS[levelIdx];
  var fold = FOLDS[foldId || lvl.defaultFold || "glider"] || FOLDS.glider;
  var baseVx = (launchOverride && launchOverride.vx !== undefined) ? launchOverride.vx : lvl.start.vx;
  var baseVy = (launchOverride && launchOverride.vy !== undefined) ? launchOverride.vy : lvl.start.vy;
  var vx = baseVx * fold.speedMul;
  var vy = baseVy * fold.speedMul;
  var initAng = Math.atan2(vy, vx);

  var lStates = [];
  for (var li = 0; li < lvl.lanterns.length; li++) {
    lStates.push({ y: lvl.lanterns[li].y, vy: 0, cut: false });
  }
  var bStates = [];
  for (var bi = 0; bi < lvl.bells.length; bi++) {
    bStates.push({ rung: false });
  }
  var gStates = [];
  for (var gi = 0; gi < lvl.gates.length; gi++) {
    gStates.push({ open: false });
  }
  var rStates = [];
  for (var ri = 0; ri < lvl.rings.length; ri++) {
    rStates.push({ used: false });
  }

  return {
    x: lvl.start.x,
    y: lvl.start.y,
    vx: vx,
    vy: vy,
    angle: initAng,
    prevAngle: initAng,
    cumTurn: 0,
    loops: 0,
    steps: 0,
    bounces: 0,
    shreds: 0,
    snips: 0,
    starHits: {},
    starCount: 0,
    lanternStates: lStates,
    bellStates: bStates,
    gateStates: gStates,
    ringStates: rStates,
    tornHoles: [],
    outcome: "flying",
    path: [{ x: lvl.start.x, y: lvl.start.y }]
  };
}

function inTornHole(x, y, wallIdx, holes) {
  for (var i = 0; i < holes.length; i++) {
    var h = holes[i];
    if (h.wallIdx !== wallIdx) continue;
    var dx = x - h.x, dy = y - h.y;
    if (dx * dx + dy * dy <= h.r * h.r) return true;
  }
  return false;
}

function advanceFlight(st, levelIdx, strokes, activeStroke, foldId, substeps) {
  var lvl = LEVELS[levelIdx];
  var fold = FOLDS[foldId || lvl.defaultFold || "glider"] || FOLDS.glider;
  var allStrokes = activeStroke ? strokes.concat([activeStroke]) : strokes;

  var events = {
    stars: [],
    tricks: [],      // e.g. "SHRED!", "SNIP!", "BELL!", "BOUNCE!", "BOOST!", "LOOP!"
    inkBonus: 0,
    stateChanged: false // true if a shoji tore, gate opened, bell rang, or cord snapped
  };

  for (var n = 0; n < substeps; n++) {
    if (st.outcome !== "flying") break;
    if (st.steps >= MAX_STEPS) {
      st.outcome = "timeout";
      break;
    }

    // Update falling cut lanterns
    for (var fi = 0; fi < st.lanternStates.length; fi++) {
      var ls = st.lanternStates[fi];
      if (ls.cut && ls.y < WORLD_H + 160) {
        ls.vy += 980 * DT;
        ls.y += ls.vy * DT;
      }
    }

    var aero = computeAeroForce(st.x, st.y, st.vx, st.vy, lvl, allStrokes, fold);

    var horizSpeed = Math.abs(st.vx);
    var lift = Math.min(fold.gravity * fold.liftRatio, horizSpeed * fold.liftSlope);

    var diveBoostX = 0;
    if (st.vy > 45) {
      var dirX = st.vx >= 0 ? 1 : -1;
      diveBoostX = dirX * (st.vy - 45) * fold.diveTransfer;
    }

    var speed = Math.sqrt(st.vx * st.vx + st.vy * st.vy);
    var dragX = -st.vx * speed * fold.drag;
    var dragY = -st.vy * speed * fold.drag;

    // Slightly lighten gravity while actively surfing a wind ribbon so loop-the-loops feel awesome!
    var effGrav = (fold.gravity - lift) * (1 - 0.55 * aero.surfWeight);

    var ax = aero.ax + diveBoostX + dragX;
    var ay = effGrav + aero.ay + dragY;

    st.vx += ax * DT;
    st.vy += ay * DT;

    var newSpeed = Math.sqrt(st.vx * st.vx + st.vy * st.vy);
    if (newSpeed > fold.maxSpeed) {
      st.vx = (st.vx / newSpeed) * fold.maxSpeed;
      st.vy = (st.vy / newSpeed) * fold.maxSpeed;
      newSpeed = fold.maxSpeed;
    }

    st.x += st.vx * DT;
    st.y += st.vy * DT;

    // Track cumulative rotation for 360° LOOP-THE-LOOP detection!
    st.angle = Math.atan2(st.vy, st.vx);
    var dAng = st.angle - st.prevAngle;
    while (dAng > Math.PI) dAng -= Math.PI * 2;
    while (dAng < -Math.PI) dAng += Math.PI * 2;
    st.cumTurn += dAng;
    st.prevAngle = st.angle;
    if (Math.abs(st.cumTurn) >= Math.PI * 1.82) {
      st.cumTurn = 0;
      st.loops++;
      events.tricks.push("LOOP!");
      if (!lvl.unlimited) events.inkBonus += lvl.inkBudget * LOOP_INK_BONUS_RATIO;
    }

    // 1. Silk Canopy Bounce
    if (lvl.silks && lvl.silks.length > 0) {
      var b = bounceSilk(st.x, st.y, st.vx, st.vy, lvl.silks);
      if (b.hit) {
        st.x = b.x; st.y = b.y; st.vx = b.vx; st.vy = b.vy;
        st.angle = Math.atan2(st.vy, st.vx);
        st.prevAngle = st.angle;
        st.bounces++;
        events.tricks.push("BOUNCE!");
      }
    }

    // 2. Boost Hoops (Paper Rings)
    for (var ri = 0; ri < lvl.rings.length; ri++) {
      if (!st.ringStates[ri].used) {
        var rg = lvl.rings[ri];
        var rdx = st.x - rg.x, rdy = st.y - rg.y;
        if (rdx * rdx + rdy * rdy <= (rg.r + 8) * (rg.r + 8)) {
          st.ringStates[ri].used = true;
          var sp = Math.max(1, Math.sqrt(st.vx * st.vx + st.vy * st.vy));
          var boosted = Math.min(fold.maxSpeed, Math.max(sp * 1.38, 560));
          st.vx = (st.vx / sp) * boosted;
          st.vy = (st.vy / sp) * boosted;
          events.tricks.push("BOOST!");
          events.stateChanged = true;
          if (!lvl.unlimited) events.inkBonus += lvl.inkBudget * RING_INK_BONUS_RATIO;
        }
      }
    }

    // 3. Temple Bells -> Unlock Gates!
    for (var bi = 0; bi < lvl.bells.length; bi++) {
      if (!st.bellStates[bi].rung) {
        var bell = lvl.bells[bi];
        var bdx = st.x - bell.x, bdy = st.y - bell.y;
        if (bdx * bdx + bdy * bdy <= (bell.r + 22) * (bell.r + 22)) {
          st.bellStates[bi].rung = true;
          events.tricks.push("BELL!");
          events.stateChanged = true;

          // Check if all bells assigned to this gate are now rung
          if (bell.gateIdx >= 0 && bell.gateIdx < st.gateStates.length) {
            var allRung = true;
            for (var bk = 0; bk < lvl.bells.length; bk++) {
              if (lvl.bells[bk].gateIdx === bell.gateIdx && !st.bellStates[bk].rung) {
                allRung = false;
                break;
              }
            }
            if (allRung && !st.gateStates[bell.gateIdx].open) {
              st.gateStates[bell.gateIdx].open = true;
              events.tricks.push("GATE OPEN!");
            }
          }
        }
      }
    }

    // 4. Cuttable Lantern Cords + Lantern Collision
    var hitSolid = false;
    for (var li = 0; li < lvl.lanterns.length; li++) {
      var l = lvl.lanterns[li];
      var lSt = st.lanternStates[li];

      // Slice cord above the lantern!
      if (!lSt.cut && Math.abs(st.x - l.x) < 20 && st.y >= 14 && st.y <= lSt.y - l.r - 4) {
        lSt.cut = true;
        lSt.vy = 90;
        st.snips++;
        events.tricks.push("SNIP!");
        events.stateChanged = true;
      }

      // Collision with lantern globe itself
      var ldx = st.x - l.x, ldy = st.y - lSt.y;
      var lr = l.r + 6;
      if (ldx * ldx + ldy * ldy <= lr * lr) {
        hitSolid = true;
        break;
      }
    }

    // 5. Locked Gates
    if (!hitSolid) {
      for (var gi = 0; gi < lvl.gates.length; gi++) {
        if (st.gateStates[gi].open) continue;
        var g = lvl.gates[gi];
        if (st.x >= g.x - 8 && st.x <= g.x + g.w + 8 && st.y >= g.y - 8 && st.y <= g.y + g.h + 8) {
          hitSolid = true;
          break;
        }
      }
    }

    // 6. Walls (Shoji paper is BREAKABLE at high speed!!)
    if (!hitSolid) {
      var pad = 8;
      for (var wi = 0; wi < lvl.walls.length; wi++) {
        var w = lvl.walls[wi];
        if (st.x >= w.x - pad && st.x <= w.x + w.w + pad && st.y >= w.y - pad && st.y <= w.y + w.h + pad) {
          if (w.style === "shoji") {
            if (inTornHole(st.x, st.y, wi, st.tornHoles)) {
              // Fly cleanly through the hole we just ripped!
              continue;
            }
            var curSp = Math.sqrt(st.vx * st.vx + st.vy * st.vy);
            if (curSp >= fold.shredSpeed) {
              // SHRED RIGHT THROUGH THE RICE PAPER!
              st.tornHoles.push({ wallIdx: wi, x: st.x, y: st.y, r: 68 });
              st.vx *= 0.88;
              st.vy *= 0.88;
              st.shreds++;
              events.tricks.push("SHRED!");
              events.stateChanged = true;
              continue;
            }
          }
          hitSolid = true;
          break;
        }
      }
    }

    st.steps++;
    st.path.push({ x: st.x, y: st.y });

    // 7. Origami Stars
    for (var si = 0; si < lvl.stars.length; si++) {
      if (!st.starHits[si]) {
        var star = lvl.stars[si];
        var ddx = st.x - star.x, ddy = st.y - star.y;
        if (ddx * ddx + ddy * ddy < 40 * 40) {
          st.starHits[si] = true;
          st.starCount++;
          events.stars.push(si);
          if (!lvl.unlimited) events.inkBonus += lvl.inkBudget * STAR_INK_BONUS_RATIO;
        }
      }
    }

    // 8. Goal Enso Ring
    var gdx = st.x - lvl.goal.x, gdy = st.y - lvl.goal.y;
    if (gdx * gdx + gdy * gdy < lvl.goal.r * lvl.goal.r) {
      st.outcome = "goal";
      break;
    }

    if (hitSolid) {
      st.outcome = "wall";
      break;
    }

    if (st.x < -15 || st.x > WORLD_W + 15 || st.y < -15 || st.y > WORLD_H + 15) {
      st.outcome = "bounds";
      break;
    }
  }

  return events;
}

function simulate(levelIdx, strokes, activeStroke, foldId, maxStepsOverride, launchOverride) {
  var st = createFlightState(levelIdx, foldId, launchOverride);
  var limit = maxStepsOverride || MAX_STEPS;
  advanceFlight(st, levelIdx, strokes, activeStroke, foldId, limit);
  return st;
}

function masteryStars(levelIdx, starCount, inkUsed) {
  var lvl = LEVELS[levelIdx];
  if (lvl.unlimited) return 3;
  var gotAllStars = starCount >= lvl.stars.length;
  var underPar = inkUsed <= lvl.parInk;
  if (gotAllStars && underPar) return 3;
  if (gotAllStars || underPar) return 2;
  return 1;
}
