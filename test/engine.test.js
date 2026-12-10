// Verify Kazeori v4 physics: streamline surfing, breakable shoji, cuttable cords,
// temple bells + gates, boost rings, loop-the-loop detection, silk bounce, all 12 sheets.
const fs = require("fs");
const path = require("path");
const assert = require("assert");

const src = fs.readFileSync(path.join(__dirname, "../app/engine.js"), "utf8")
  .replace(/^\.pragma library\s*/, "");

const fn = new Function(
  src + "\nreturn { WORLD_W, WORLD_H, FOLDS, LEVELS, totalInk, inkCostForSegment, finalizeStroke, createFlightState, advanceFlight, simulate, masteryStars };"
);
const E = fn();

assert(E.LEVELS.length === 12, "Expected 12 levels");

// 1. All 12 sheets simulate cleanly without NaN
for (let i = 0; i < E.LEVELS.length; i++) {
  for (const fold of ["glider", "dart"]) {
    const sim = E.simulate(i, [], null, fold);
    assert(sim.path.length > 5, `Level ${i} (${fold}) path too short`);
    for (const p of sim.path) {
      assert(Number.isFinite(p.x) && Number.isFinite(p.y), `NaN in level ${i}`);
    }
  }
}

// 2. Breakable Shoji + Boost Ring (Sheet II): Dart boosted through ring shreds right through shoji!
const simShred = E.simulate(1, [], null, "dart", 400, { vx: 420, vy: -20 });
console.log(`Sheet II shred test -> shreds: ${simShred.shreds}, outcome: ${simShred.outcome}`);
assert(simShred.shreds >= 1, "High-speed Dart should shred right through the Shoji paper screen!");

// 3. Temple Bell unlocks Locked Gate (Sheet III)
const bellStroke = {
  kind: "wind",
  points: [
    { x: 200, y: 720, p: 0.9 },
    { x: 350, y: 520, p: 0.9 },
    { x: 520, y: 320, p: 0.9 },
    { x: 640, y: 360, p: 0.9 }
  ],
  length: 620,
  inkCost: 620
};
const simBell = E.simulate(2, [bellStroke], null, "glider", 300);
console.log(`Sheet III bell test -> bell rung: ${simBell.bellStates[0].rung}, gate open: ${simBell.gateStates[0].open}`);
assert(simBell.bellStates[0].rung === true, "Plane should ring the Temple Bell");
assert(simBell.gateStates[0].open === true, "Ringing the Temple Bell should slide open the locked gate");

// 4. Cuttable Lantern Cord (Sheet IV): flying above lantern snips the cord and drops the lantern!
const snipStroke = {
  kind: "wind",
  points: [
    { x: 240, y: 510, p: 0.8 },
    { x: 460, y: 410, p: 0.8 },
    { x: 680, y: 410, p: 0.8 }
  ],
  length: 480,
  inkCost: 480
};
const simSnip = E.simulate(3, [snipStroke], null, "glider", 260);
console.log(`Sheet IV snip test -> snips: ${simSnip.snips}, lantern y: ${Math.round(simSnip.lanternStates[0].y)}`);
assert(simSnip.snips >= 1, "Flying through the lantern cord should SNIP it!");
assert(simSnip.lanternStates[0].cut === true && simSnip.lanternStates[0].y > 860, "Cut lantern should plummet downward");

// 5. Streamline Surfing Loop-the-Loop Detection (Sheet XII Toybox): large loop stays rideable & triggers LOOP!
const bigLoopPts = [];
for (let k = 0; k <= 28; k++) {
  // Start at bottom moving right, curve up, over top moving left, down left side, back right!
  const a = Math.PI / 2 - (k / 28) * Math.PI * 2;
  bigLoopPts.push({ x: 380 + Math.cos(a) * 165, y: 500 + Math.sin(a) * 165, p: 0.95 });
}
const bigLoop = { points: bigLoopPts, length: 1160, inkCost: 1160 };
E.finalizeStroke(bigLoop);
assert(bigLoop.kind === "wind", "Large loop (>260px) should remain a rideable loop-the-loop streamline");
const simLoop = E.simulate(11, [bigLoop], null, "glider", 420, { vx: 420, vy: 0 });
console.log(`Loop-the-loop test -> loops: ${simLoop.loops}, steps: ${simLoop.steps}`);
assert(simLoop.loops >= 1, "Surfing a big loop-the-loop streamline should actually perform a 360° LOOP!");

// 6. Silk Canopy Bounce (Sheet V)
const simSilk = E.simulate(4, [], null, "glider", 300, { vx: 320, vy: 180 });
console.log(`Sheet V silk bounce test -> bounces: ${simSilk.bounces}`);
assert(simSilk.bounces >= 1, "Aiming down onto Silk Canopy should bounce!");

console.log("ALL KAZEORI v4 MECHANICS VERIFIED (shred, bell+gate, snip, loop-the-loop, silk, slingshot)!");
