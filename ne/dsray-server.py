#!/usr/bin/env python3
import argparse
import select
import socket
import threading


def relay(client: socket.socket, target: socket.socket, initial: bytes = b"") -> None:
    try:
        if initial:
            target.sendall(initial)
        socks = [client, target]
        while True:
            readable, _, errored = select.select(socks, [], socks, 180)
            if errored or not readable:
                break
            for s in readable:
                data = s.recv(65536)
                if not data:
                    return
                dst = target if s is client else client
                dst.sendall(data)
    except OSError:
        pass
    finally:
        for s in (client, target):
            try:
                s.close()
            except OSError:
                pass


def handle_client(conn: socket.socket, backend_host: str, backend_port: int) -> None:
    try:
        conn.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        conn.settimeout(5.0)
        peek = conn.recv(16, socket.MSG_PEEK)
        if not peek:
            conn.close()
            return

        initial = b""
        if not peek.startswith(b"SSH-"):
            buf = bytearray()
            while b"\r\n\r\n" not in buf and len(buf) < 16384:
                chunk = conn.recv(1024)
                if not chunk:
                    break
                buf.extend(chunk)
            raw = bytes(buf)
            sep = raw.find(b"\r\n\r\n")
            if sep != -1:
                headers = raw[:sep]
                initial = raw[sep + 4 :]
                first_line = headers.split(b"\r\n", 1)[0].upper()
                if first_line.startswith(b"CONNECT "):
                    conn.sendall(b"HTTP/1.1 200 Connection Established\r\n\r\n")
                else:
                    conn.sendall(
                        b"HTTP/1.1 101 Switching Protocols\r\n"
                        b"Upgrade: dsray\r\n"
                        b"Connection: Upgrade\r\n\r\n"
                    )
            else:
                initial = raw

        conn.settimeout(None)
        target = socket.create_connection((backend_host, backend_port), timeout=10)
        target.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        target.settimeout(None)
        relay(conn, target, initial)
    except OSError:
        try:
            conn.close()
        except OSError:
            pass


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=10085)
    parser.add_argument("--backend-host", default="127.0.0.1")
    parser.add_argument("--backend-port", type=int, default=22)
    args = parser.parse_args()

    srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind((args.host, args.port))
    srv.listen(4096)

    while True:
        try:
            conn, _ = srv.accept()
            threading.Thread(
                target=handle_client,
                args=(conn, args.backend_host, args.backend_port),
                daemon=True,
            ).start()
        except OSError:
            pass


if __name__ == "__main__":
    main()
