// Simulates a one-finger tap on the rM2 touchscreen by writing evdev
// multitouch (protocol B) events. Usage: tap X Y [device]
#include <fcntl.h>
#include <linux/input.h>
#include <stdlib.h>
#include <string.h>
#include <sys/time.h>
#include <unistd.h>

static int fd;
static void ev(int type, int code, int value) {
    struct input_event e; memset(&e, 0, sizeof e);
    gettimeofday(&e.time, 0);
    e.type = type; e.code = code; e.value = value;
    write(fd, &e, sizeof e);
}

int main(int argc, char **argv) {
    if (argc < 3) return 1;
    int x = atoi(argv[1]), y = atoi(argv[2]);
    fd = open(argc > 3 ? argv[3] : "/dev/input/event2", O_WRONLY);
    if (fd < 0) return 2;
    int id = getpid() & 0xffff;
    ev(EV_ABS, ABS_MT_SLOT, 0);
    ev(EV_ABS, ABS_MT_TRACKING_ID, id);
    ev(EV_ABS, ABS_MT_POSITION_X, x);
    ev(EV_ABS, ABS_MT_POSITION_Y, y);
    ev(EV_ABS, ABS_MT_TOUCH_MAJOR, 10);
    ev(EV_SYN, SYN_REPORT, 0);
    usleep(80000);
    ev(EV_ABS, ABS_MT_SLOT, 0);
    ev(EV_ABS, ABS_MT_TRACKING_ID, -1);
    ev(EV_SYN, SYN_REPORT, 0);
    close(fd);
    return 0;
}
