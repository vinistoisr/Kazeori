#!/bin/sh
# Build the ARM launcher and deploy Kazeori to a reMarkable 2 over USB/SSH.
# Usage: ./deploy.sh [ssh-host]   (default: remarkable)
set -e
export MSYS_NO_PATHCONV=1
cd "$(dirname "$0")"

HOST="${1:-remarkable}"
ZIG="uv run --with ziglang python -m ziglang cc -target arm-linux-gnueabihf.2.31 -mcpu=cortex_a7 -O2 -s"
for b in launcher penbridge tap; do $ZIG -o "launcher/$b" "launcher/$b.c"; done
$ZIG -o launcher/kazeori-watcher launcher/watcher.c

node test/engine.test.js

ssh "$HOST" 'mkdir -p /home/root/kazeori/app && (systemctl stop kazeori-watcher 2>/dev/null; killall kazeori-watcher 2>/dev/null; true)'
scp -q launcher/launcher launcher/penbridge launcher/tap launcher/kazeori-watcher run.sh kazeori-watcher.service "$HOST:/home/root/kazeori/"
scp -q app/main.qml app/Btn.qml app/engine.js "$HOST:/home/root/kazeori/app/"
ssh "$HOST" 'cd /home/root/kazeori && sed -i "s/\r$//" run.sh kazeori-watcher.service \
  && chmod +x launcher penbridge tap kazeori-watcher run.sh \
  && cp kazeori-watcher.service /etc/systemd/system/ && systemctl daemon-reload \
  && systemctl enable kazeori-watcher && systemctl restart kazeori-watcher \
  && sleep 1 && systemctl is-active kazeori-watcher'
echo "Deployed Kazeori to $HOST:/home/root/kazeori"
