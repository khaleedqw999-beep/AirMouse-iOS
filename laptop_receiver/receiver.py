import json
import socket
import sys
from pynput.keyboard import Controller as KeyboardController, Key
from pynput.mouse import Button, Controller as MouseController
import qrcode

PORT = 5005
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


def main() -> None:
    ip_addr = get_local_ip()
    uri = f"airmouse://{ip_addr}:{PORT}"

    print("\n" + "=" * 56)
    print("  AirMouse Native UDP Receiver is LIVE!")
    print(f"  IP: {ip_addr}  |  Port: {PORT}")
    print("=" * 56)
    qr = qrcode.QRCode(border=1)
    qr.add_data(uri)
    qr.make(fit=True)
    qr.print_ascii(invert=True)
    print("Open the AirMouse iOS app -> tap 'مسح QR' -> scan above!")
    print("Press Ctrl+C to stop.\n")

    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    sock.bind(("0.0.0.0", PORT))
    sock.settimeout(0.5)

    try:
        while True:
            try:
                raw, _ = sock.recvfrom(2048)
                payload = json.loads(raw.decode("utf-8"))
                handle_packet(payload)
            except socket.timeout:
                continue
            except Exception as exc:
                print(f"[WARN] Ignored packet: {exc}")
    except KeyboardInterrupt:
        print("\nStopped AirMouse Receiver.")
    finally:
        sock.close()


if __name__ == "__main__":
    main()
    sys.exit(0)
