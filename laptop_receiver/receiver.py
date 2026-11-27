import ctypes
import io
import json
import socket
import struct
import sys
import threading
import time

import mss
from PIL import Image, ImageDraw
from pynput.keyboard import Controller as KeyboardController, Key
from pynput.mouse import Button, Controller as MouseController
import qrcode

PORT = 5005
SCREEN_PORT = 5006
MAX_STREAM_WIDTH = 960
JPEG_QUALITY = 58
TARGET_FPS = 30

try:
    ctypes.windll.shcore.SetProcessDpiAwareness(2)
except Exception:
    try:
        ctypes.windll.user32.SetProcessDPIAware()
    except Exception:
        pass

mouse = MouseController()
keyboard = KeyboardController()


def get_local_ip() -> str:
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        s.connect(("8.8.8.8", 80))
        ip = s.getsockname()[0]
    except Exception:
        ip = "127.0.0.1"
    finally:
        s.close()
    return ip


def handle_packet(data: dict) -> None:
    cmd_type = data.get("type")

    if cmd_type == "move":
        dx = float(data.get("dx", 0.0))
        dy = float(data.get("dy", 0.0))
        if abs(dx) > 0.05 or abs(dy) > 0.05:
            mouse.move(dx, dy)

    elif cmd_type == "click":
        btn = Button.left if data.get("button", "left") == "left" else Button.right
        action = data.get("action", "tap")
        if action == "down":
            mouse.press(btn)
        elif action == "up":
            mouse.release(btn)
        else:
            mouse.click(btn, 1)

    elif cmd_type == "scroll":
        dy = float(data.get("dy", 0.0))
        mouse.scroll(0, dy)

    elif cmd_type == "key":
        key_map = {
            "left": Key.left,
            "right": Key.right,
            "up": Key.up,
            "down": Key.down,
            "space": Key.space,
            "esc": Key.esc,
            "enter": Key.enter,
            "backspace": Key.backspace,
            "tab": Key.tab,
            "delete": Key.delete,
        }
        k = key_map.get(data.get("key", ""))
        if k:
            keyboard.press(k)
            keyboard.release(k)

    elif cmd_type == "text":
        text = str(data.get("text", ""))
        for ch in text:
            if ch in ("\n", "\r"):
                keyboard.press(Key.enter)
                keyboard.release(Key.enter)
            elif ord(ch) <= 0xFFFF:
                try:
                    keyboard.type(ch)
                except Exception:
                    pass


def handle_screen_client(conn: socket.socket, addr: tuple) -> None:
    print(f"[SCREEN] Client connected: {addr[0]}")
    try:
        conn.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        conn.settimeout(5.0)
        frame_interval = 1.0 / TARGET_FPS

        with mss.mss() as sct:
            mon = sct.monitors[1]
            mon_left = mon["left"]
            mon_top = mon["top"]
            mon_w = mon["width"]
            mon_h = mon["height"]

            if mon_w > MAX_STREAM_WIDTH:
                out_w = MAX_STREAM_WIDTH
                out_h = max(1, int(mon_h * (MAX_STREAM_WIDTH / mon_w)))
            else:
                out_w, out_h = mon_w, mon_h

            scale_x = out_w / mon_w
            scale_y = out_h / mon_h

            while True:
                t0 = time.perf_counter()
                raw_shot = sct.grab(mon)
                img = Image.frombytes("RGB", raw_shot.size, raw_shot.bgra, "raw", "BGRX")
                if out_w != mon_w:
                    img = img.resize((out_w, out_h), Image.Resampling.BILINEAR)

                # Draw live cursor indicator so mouse movement is clearly visible on iPhone
                try:
                    mx, my = mouse.position
                    cx = int((mx - mon_left) * scale_x)
                    cy = int((my - mon_top) * scale_y)
                    if 0 <= cx < out_w and 0 <= cy < out_h:
                        draw = ImageDraw.Draw(img)
                        arrow = [
                            (cx, cy),
                            (cx, cy + 16),
                            (cx + 5, cy + 12),
                            (cx + 12, cy + 12),
                        ]
                        draw.polygon(arrow, fill=(0, 229, 160), outline=(0, 0, 0))
                except Exception:
                    pass

                buf = io.BytesIO()
                img.save(buf, format="JPEG", quality=JPEG_QUALITY, optimize=False)
                jpg = buf.getvalue()
                header = struct.pack("!I", len(jpg))
                conn.sendall(header + jpg)

                elapsed = time.perf_counter() - t0
                if elapsed < frame_interval:
                    time.sleep(frame_interval - elapsed)
    except (BrokenPipeError, ConnectionResetError, ConnectionAbortedError, TimeoutError, OSError):
        pass
    finally:
        try:
            conn.close()
        except Exception:
            pass
        print(f"[SCREEN] Client disconnected: {addr[0]}")


def screen_server_loop(stop_event: threading.Event) -> None:
    srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind(("0.0.0.0", SCREEN_PORT))
    srv.listen(4)
    srv.settimeout(0.5)

    try:
        while not stop_event.is_set():
            try:
                conn, addr = srv.accept()
                t = threading.Thread(target=handle_screen_client, args=(conn, addr), daemon=True)
                t.start()
            except socket.timeout:
                continue
    finally:
        srv.close()


def main() -> None:
    ip_addr = get_local_ip()
    uri = f"airmouse://{ip_addr}:{PORT}"

    print("\n" + "=" * 56)
    print("  AirMouse Native UDP + Screen Streamer is LIVE!")
    print(f"  IP: {ip_addr}  |  UDP: {PORT}  |  Screen TCP: {SCREEN_PORT}")
    print("=" * 56)
    qr = qrcode.QRCode(border=1)
    qr.add_data(uri)
    qr.make(fit=True)
    qr.print_ascii(invert=True)
    print("Open the AirMouse iOS app -> tap 'مسح QR' -> scan above!")
    print("Press Ctrl+C to stop.\n")

    stop_event = threading.Event()
    screen_thread = threading.Thread(target=screen_server_loop, args=(stop_event,), daemon=True)
    screen_thread.start()

    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    sock.bind(("0.0.0.0", PORT))
    sock.settimeout(0.5)

    try:
        while True:
            try:
                raw, addr = sock.recvfrom(2048)
                payload = json.loads(raw.decode("utf-8"))
                if payload.get("type") == "ping":
                    sock.sendto(b'{"type":"pong"}', addr)
                else:
                    handle_packet(payload)
            except socket.timeout:
                continue
            except Exception as exc:
                print(f"[WARN] Ignored packet: {exc}")
    except KeyboardInterrupt:
        print("\nStopped AirMouse Receiver.")
    finally:
        stop_event.set()
        sock.close()


if __name__ == "__main__":
    main()
    sys.exit(0)
