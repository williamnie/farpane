#!/usr/bin/env python3
"""在当前 Wayland 显示模式下生成带帧号的全屏动图，按 Escape 提前退出。"""

import argparse
import time

import gi

gi.require_version("Gtk", "4.0")
gi.require_version("Gdk", "4.0")
gi.require_version("Graphene", "1.0")
from gi.repository import Gdk, GLib, Graphene, Gtk


def color(red, green, blue):
    value = Gdk.RGBA()
    value.red, value.green, value.blue, value.alpha = red, green, blue, 1.0
    return value


DARK, LIGHT = color(0.02, 0.03, 0.08), color(1, 1, 1)
PALETTE = [color((i % 7 + 1) / 9, (i % 9 + 1) / 11, (i % 11 + 1) / 13) for i in range(80)]


class Motion(Gtk.Widget):
    def __init__(self, scene):
        super().__init__()
        self.full = scene == "full"
        self.sequence = 0
        self.add_tick_callback(self.tick)

    def tick(self, widget, clock):
        self.sequence += 1
        if self.sequence % 300 == 0:
            print(self.sequence, time.monotonic(), self.get_width(), self.get_height(), flush=True)
        self.queue_draw()
        return True

    def do_snapshot(self, snapshot):
        w, h = self.get_width(), self.get_height()
        n = self.sequence

        def rect(fill, x, y, width, height):
            snapshot.append_color(fill, Graphene.Rect().init(x, y, width, height))

        rect(DARK, 0, 0, w, h)
        if self.full:
            for i in range(-1, 32):
                rect(PALETTE[i + 10], (i + (n % 24) / 24) * w / 32, 0, w / 32 - 2, h)
            for i in range(20):
                rect(PALETTE[55 + i], (n * 10 + i * 260) % (w + 320) - 320, i * h / 20, 320, h / 28)
        else:
            rect(LIGHT, (n * 6) % 700, h / 2, 100, 70)

        # 第四分之三高度处的 16 格从左到右是低位到高位。只需采样各格中心。
        width = w / (16 if self.full else 40)
        for i in range(16):
            rect(LIGHT if n & (1 << i) else DARK, (i + 0.5) * w / 16 - width / 2,
                 h * 0.75 - 25, width, 50)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("seconds", type=int)
    parser.add_argument("scene", choices=["full", "small"])
    args = parser.parse_args()
    if args.seconds <= 0:
        parser.error("seconds must be positive")

    def activate(app):
        window = Gtk.ApplicationWindow(application=app)
        window.set_title("FarPane motion test")
        window.set_child(Motion(args.scene))
        keys = Gtk.EventControllerKey()
        keys.connect("key-pressed", lambda _, key, *_args: app.quit() if key == Gdk.KEY_Escape else False)
        window.add_controller(keys)
        window.fullscreen()
        window.present()
        GLib.timeout_add_seconds(args.seconds, app.quit)

    app = Gtk.Application(application_id=None)
    app.connect("activate", activate)
    app.run([])


if __name__ == "__main__":
    main()
