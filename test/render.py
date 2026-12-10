"""Render Kazeori on PC (offscreen PySide6) and save a 1404x1872 screenshot."""
import os
import sys
from pathlib import Path

os.environ["QT_QPA_PLATFORM"] = "offscreen"
os.environ["QT_QUICK_BACKEND"] = "software"

from PySide6.QtCore import QPointF, Qt, QTimer, QUrl
from PySide6.QtGui import QGuiApplication, QMouseEvent
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow
from shiboken6 import Shiboken

out = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("kazeori_shot.png")
qml_path = Path(__file__).resolve().parent.parent / "app" / "main.qml"

app = QGuiApplication(["kazeori", str(qml_path)])
engine = QQmlApplicationEngine()
engine.load(QUrl.fromLocalFile(str(qml_path)))
if not engine.rootObjects():
    sys.exit("QML failed to load")

win = Shiboken.wrapInstance(Shiboken.getCppPointer(engine.rootObjects()[0])[0], QQuickWindow)

def send_drag(pts):
    # Stage starts at x=42, y=246
    ox, oy = 42, 246
    for i, (x, y) in enumerate(pts):
        p = QPointF(ox + x, oy + y)
        if i == 0:
            typ = QMouseEvent.Type.MouseButtonPress
            btn = Qt.MouseButton.LeftButton
            btns = Qt.MouseButton.LeftButton
        elif i == len(pts) - 1:
            typ = QMouseEvent.Type.MouseButtonRelease
            btn = Qt.MouseButton.LeftButton
            btns = Qt.MouseButton.NoButton
        else:
            typ = QMouseEvent.Type.MouseMove
            btn = Qt.MouseButton.NoButton
            btns = Qt.MouseButton.LeftButton
        ev = QMouseEvent(typ, p, p, btn, btns, Qt.KeyboardModifier.NoModifier)
        QGuiApplication.sendEvent(win, ev)

def do_test():
    # Draw a sample wind swoosh on Level 1 so we verify stroke + trajectory rendering!
    send_drag([(240, 720), (340, 650), (460, 580), (590, 545)])
    QTimer.singleShot(150, save_and_quit)

def save_and_quit():
    win.grabWindow().save(str(out))
    print("Saved screenshot to", out)
    app.quit()

QTimer.singleShot(250, do_test)
app.exec()
