"""Record a demo of Kazeori on the PC (offscreen PySide6) for the README.

Drives the real QML app: draws wind strokes with simulated pen input, launches
the plane, and saves frames. Output: OUT_DIR/frames/*.png plus stills.

Usage: python demo.py OUT_DIR
Needs fonts: set QT_QPA_FONTDIR, or it falls back to C:/Windows/Fonts or /usr/share/fonts.
"""
import os
import shutil
import sys
import tempfile
from pathlib import Path

os.environ["QT_QPA_PLATFORM"] = "offscreen"
os.environ["QT_QUICK_BACKEND"] = "software"
os.environ["QML_XHR_ALLOW_FILE_READ"] = "1"
for d in ("C:/Windows/Fonts", "/usr/share/fonts/truetype"):
    if "QT_QPA_FONTDIR" not in os.environ and Path(d).is_dir():
        os.environ["QT_QPA_FONTDIR"] = d

from PySide6.QtCore import Q_ARG, QMetaObject, QPointF, Qt, QTimer, QUrl
from PySide6.QtGui import QGuiApplication, QMouseEvent
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow
from shiboken6 import Shiboken

out = Path(sys.argv[1])
frames_dir = out / "frames"
shutil.rmtree(frames_dir, ignore_errors=True)
frames_dir.mkdir(parents=True)

# Work on a copy so the PC run never touches a real save file.
src = Path(__file__).resolve().parent.parent / "app"
work = Path(tempfile.mkdtemp()) / "app"
shutil.copytree(src, work)
qml = work / "main.qml"
txt = qml.read_text(encoding="utf-8").replace("/home/root/kazeori/save.ini", str(work.parent / "save.ini").replace("\\", "/"))
qml.write_text(txt, encoding="utf-8")

app = QGuiApplication(["kazeori"])
engine = QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(qml)))
if not engine.rootObjects():
    sys.exit("QML failed to load")
root = engine.rootObjects()[0]
win = Shiboken.wrapInstance(Shiboken.getCppPointer(root)[0], QQuickWindow)

OX, OY = 42, 246  # stage origin inside the window
SCALE_W = 520
n_frame = [0]
recording = [False]


def call(name, *args):
    QMetaObject.invokeMethod(root, name, Qt.DirectConnection, *[Q_ARG("QVariant", a) for a in args])


def mouse(kind, x, y):
    p = QPointF(OX + x, OY + y)
    if kind == "press":
        t, b, bs = QMouseEvent.Type.MouseButtonPress, Qt.MouseButton.LeftButton, Qt.MouseButton.LeftButton
    elif kind == "release":
        t, b, bs = QMouseEvent.Type.MouseButtonRelease, Qt.MouseButton.LeftButton, Qt.MouseButton.NoButton
    else:
        t, b, bs = QMouseEvent.Type.MouseMove, Qt.MouseButton.NoButton, Qt.MouseButton.LeftButton
    QGuiApplication.sendEvent(win, QMouseEvent(t, p, p, b, bs, Qt.KeyboardModifier.NoModifier))


def grab(name=None, full=False):
    img = win.grabWindow()
    if name:
        img.save(str(out / name))
    if recording[0]:
        small = img.scaledToWidth(SCALE_W, Qt.TransformationMode.SmoothTransformation)
        small.save(str(frames_dir / f"f{n_frame[0]:04d}.png"))
        n_frame[0] += 1


def lerp_path(pts, step=22):
    res = [pts[0]]
    for a, b in zip(pts, pts[1:]):
        dx, dy = b[0] - a[0], b[1] - a[1]
        n = max(1, int((dx * dx + dy * dy) ** 0.5 // step))
        for i in range(1, n + 1):
            res.append((a[0] + dx * i / n, a[1] + dy * i / n))
    return res


def prop(name):
    return root.property(name)


def scene(level, fold, stroke, still=None, still_after=None, settle=14):
    call("loadLevel", level)
    yield 6
    if fold != prop("foldId"):
        call("toggleFold")
        yield 4
    yield 4
    pts = lerp_path(stroke)
    mouse("press", *pts[0])
    for p in pts[1:]:
        mouse("move", *p)
        yield 1
    mouse("release", *pts[-1])
    yield 8
    if still:
        grab(still)
    call("startFlight")
    waited = 0
    while prop("flying") and waited < 260:
        waited += 1
        yield 1
    if not prop("showWin"):
        yield 4
    yield 3
    if still_after and prop("showWin"):
        grab(still_after)
    yield settle


def script():
    recording[0] = True
    yield 8
    # Sheet I: one stroke carries the plane through the ring to the ensō.
    yield from scene(0, "glider", [(220, 690), (450, 590), (650, 540), (800, 545)],
                     still="gameplay.png", still_after="win.png")
    # Sheet II: a short firm stroke into the Dart, which shreds the shoji.
    yield from scene(1, "dart", [(220, 670), (430, 660), (700, 668)], still="shred.png")
    recording[0] = False
    app.quit()


gen = script()
wait = [0]


def tick():
    if wait[0] > 0:
        wait[0] -= 1
    else:
        try:
            wait[0] = max(0, next(gen) - 1)
        except StopIteration:
            return
    grab()


timer = QTimer()
timer.setInterval(70)
timer.timeout.connect(tick)
QTimer.singleShot(400, timer.start)
QTimer.singleShot(150000, app.quit)
app.exec()
print("frames:", n_frame[0], "in", frames_dir)
