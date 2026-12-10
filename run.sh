#!/bin/sh
# Runs Kazeori full-screen with xochitl stopped, then always restarts xochitl.
# Usage: run.sh [qml file] [timeout seconds]
DIR=/home/root/kazeori
QML="${1:-$DIR/app/main.qml}"
LIMIT="${2:-600}"
LOG=$DIR/run.log
LOCK=/tmp/kazeori.lock
if ! mkdir "$LOCK" 2>/dev/null; then echo "already running" >&2; exit 1; fi

# Wait until xochitl has been up for >= 30s to avoid boot-crash loops.
i=0
while [ $i -lt 90 ]; do
  if systemctl is-active -q xochitl; then
    since=$(systemctl show -p ActiveEnterTimestampMonotonic --value xochitl)
    now=$(cut -d' ' -f1 /proc/uptime | cut -d. -f1)
    [ $(( now - since / 1000000 )) -ge 30 ] && break
  fi
  sleep 1; i=$((i+1))
done

restore() {
  [ -n "$DONE" ] && return; DONE=1
  [ -n "$PEN" ] && kill "$PEN" 2>/dev/null
  [ -n "$APP" ] && kill "$APP" 2>/dev/null
  [ -n "$WATCH" ] && kill "$WATCH" 2>/dev/null
  sleep 1
  systemctl reset-failed xochitl 2>/dev/null
  systemctl start xochitl
  rmdir "$LOCK"
}
trap restore EXIT INT TERM HUP

if [ "${KAZEORI_CLOSE_DOC:-0}" = "1" ] && [ -x "$DIR/tap" ]; then
  "$DIR/tap" 1348 $((1871 - 56))
  sleep 1
fi

systemctl stop xochitl
if [ -x "$DIR/penbridge" ]; then
  "$DIR/penbridge" &
  PEN=$!
fi
export QT_QPA_PLATFORM=epaper
export QT_QUICK_BACKEND=epaper
export QML_XHR_ALLOW_FILE_READ=1
export QT_QPA_EVDEV_TOUCHSCREEN_PARAMETERS="rotate=180:invertx"
export QT_LOGGING_RULES="${QT_LOGGING_RULES:-*.debug=false;js.debug=true;qml.debug=true;default.debug=true}"

timeout "$LIMIT" "$DIR/launcher" "$QML" > "$LOG" 2>&1 &
APP=$!

( while kill -0 $APP 2>/dev/null; do
    systemctl is-active -q xochitl && { echo "xochitl came back, quitting" >> "$LOG"; kill $APP; }
    sleep 1
  done ) &
WATCH=$!

wait $APP
echo "exit=$?" >> "$LOG"
