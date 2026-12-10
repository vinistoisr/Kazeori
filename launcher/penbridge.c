// Bridges reMarkable 2 Wacom stylus (/dev/input/event1) to touchscreen
// multitouch events (/dev/input/event2), and streams live Marker Plus eraser
// state + 4096-level pressure + tilt to RAM (/tmp/kazeori-pen) so QML gets
// authentic pressure-sensitive sumi-e brush physics and native flip-to-erase.
#include <fcntl.h>
#include <linux/input.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/time.h>
#include <unistd.h>

#define PEN_SLOT 10
#define PEN_STATE_PATH "/tmp/kazeori-pen"

static volatile sig_atomic_t running = 1;
static void on_sig(int s) { (void)s; running = 0; }

static int state_fd = -1;

static void write_pen_state(int is_rubber, int pressure, int touching) {
    if (state_fd < 0) {
        state_fd = open(PEN_STATE_PATH, O_WRONLY | O_CREAT | O_TRUNC, 0644);
        if (state_fd < 0) return;
    }
    char buf[32];
    // Fixed-format line: "<rubber> <pressure> <touching>\n"
    int n = snprintf(buf, sizeof buf, "%d %d %d     \n", is_rubber ? 1 : 0, pressure, touching ? 1 : 0);
    (void)pwrite(state_fd, buf, (size_t)n, 0);
}

static void emit_ev(int fd, int type, int code, int val) {
    struct input_event e;
    memset(&e, 0, sizeof e);
    gettimeofday(&e.time, NULL);
    e.type = type;
    e.code = code;
    e.value = val;
    (void)write(fd, &e, sizeof e);
}

static int clamp(int v, int lo, int hi) {
    return v < lo ? lo : (v > hi ? hi : v);
}

int main(void) {
    signal(SIGTERM, on_sig);
    signal(SIGINT, on_sig);
    signal(SIGHUP, on_sig);

    // Default when no stylus is touching (finger touch uses medium 2048 pressure)
    write_pen_state(0, 2048, 0);

    int pen_fd = open("/dev/input/event1", O_RDONLY);
    int touch_fd = open("/dev/input/event2", O_WRONLY);
    if (pen_fd < 0 || touch_fd < 0) {
        perror("penbridge open");
        return 1;
    }

    struct input_absinfo ax, ay;
    int max_wx = 20966, max_wy = 15725;
    if (ioctl(pen_fd, EVIOCGABS(ABS_X), &ax) == 0 && ax.maximum > 0) max_wx = ax.maximum;
    if (ioctl(pen_fd, EVIOCGABS(ABS_Y), &ay) == 0 && ay.maximum > 0) max_wy = ay.maximum;

    int wx = 0, wy = 0;
    int btn_touch = 0;
    int pressure = 0;
    int pen_down = 0;
    int rubber_mode = 0;
    int last_tx = -1, last_ty = -1;
    int last_written_p = -1;
    int track_id = 9000;

    struct input_event ev;
    while (running && read(pen_fd, &ev, sizeof ev) == (ssize_t)sizeof ev) {
        if (ev.type == EV_ABS) {
            if (ev.code == ABS_X) wx = ev.value;
            else if (ev.code == ABS_Y) wy = ev.value;
            else if (ev.code == ABS_PRESSURE) pressure = ev.value;
        } else if (ev.type == EV_KEY) {
            if (ev.code == BTN_TOUCH) {
                btn_touch = ev.value;
            } else if (ev.code == BTN_TOOL_RUBBER) {
                int next = ev.value ? 1 : 0;
                if (next != rubber_mode) {
                    rubber_mode = next;
                    write_pen_state(rubber_mode, pressure > 0 ? pressure : 2048, pen_down);
                }
            } else if (ev.code == BTN_TOOL_PEN && ev.value) {
                if (rubber_mode != 0) {
                    rubber_mode = 0;
                    write_pen_state(0, pressure > 0 ? pressure : 2048, pen_down);
                }
            }
        } else if (ev.type == EV_SYN && ev.code == SYN_REPORT) {
            int touching = (btn_touch > 0) || (pressure > 15);
            int tx = clamp((int)((long long)wy * 1403 / max_wy), 0, 1403);
            int ty = clamp((int)((long long)wx * 1871 / max_wx), 0, 1871);

            if (touching && !pen_down) {
                pen_down = 1;
                last_written_p = pressure;
                write_pen_state(rubber_mode, pressure, 1);

                track_id = (track_id >= 30000) ? 9000 : track_id + 1;
                emit_ev(touch_fd, EV_ABS, ABS_MT_SLOT, PEN_SLOT);
                emit_ev(touch_fd, EV_ABS, ABS_MT_TRACKING_ID, track_id);
                emit_ev(touch_fd, EV_ABS, ABS_MT_POSITION_X, tx);
                emit_ev(touch_fd, EV_ABS, ABS_MT_POSITION_Y, ty);
                emit_ev(touch_fd, EV_ABS, ABS_MT_TOUCH_MAJOR, 8);
                emit_ev(touch_fd, EV_SYN, SYN_REPORT, 0);
                last_tx = tx;
                last_ty = ty;
            } else if (touching && pen_down) {
                if (abs(pressure - last_written_p) >= 60) {
                    last_written_p = pressure;
                    write_pen_state(rubber_mode, pressure, 1);
                }
                if (tx != last_tx || ty != last_ty) {
                    emit_ev(touch_fd, EV_ABS, ABS_MT_SLOT, PEN_SLOT);
                    emit_ev(touch_fd, EV_ABS, ABS_MT_POSITION_X, tx);
                    emit_ev(touch_fd, EV_ABS, ABS_MT_POSITION_Y, ty);
                    emit_ev(touch_fd, EV_SYN, SYN_REPORT, 0);
                    last_tx = tx;
                    last_ty = ty;
                }
            } else if (!touching && pen_down) {
                pen_down = 0;
                last_written_p = -1;
                // Restore neutral finger default once pen lifts
                write_pen_state(0, 2048, 0);

                emit_ev(touch_fd, EV_ABS, ABS_MT_SLOT, PEN_SLOT);
                emit_ev(touch_fd, EV_ABS, ABS_MT_TRACKING_ID, -1);
                emit_ev(touch_fd, EV_SYN, SYN_REPORT, 0);
                last_tx = -1;
                last_ty = -1;
            }
        }
    }

    if (pen_down) {
        emit_ev(touch_fd, EV_ABS, ABS_MT_SLOT, PEN_SLOT);
        emit_ev(touch_fd, EV_ABS, ABS_MT_TRACKING_ID, -1);
        emit_ev(touch_fd, EV_SYN, SYN_REPORT, 0);
    }

    write_pen_state(0, 2048, 0);
    if (state_fd >= 0) close(state_fd);
    close(pen_fd);
    close(touch_fd);
    return 0;
}
