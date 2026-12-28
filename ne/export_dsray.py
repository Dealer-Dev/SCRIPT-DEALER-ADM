#!/usr/bin/env python3
import argparse
import base64
import json


def main() -> None:
    parser = argparse.ArgumentParser(description="Exporta un enlace dsray:// sin campo version")
    parser.add_argument("--host", default="85.9.197.211")
    parser.add_argument("--port", type=int, default=90)
    parser.add_argument("--path", default="/dsray")
    parser.add_argument("--user", required=True)
    parser.add_argument("--password", required=True)
    parser.add_argument("--name", default="Dealer DS-Ray")
    args = parser.parse_args()

    payload = {
        "ps": args.name,
        "protocol": "dsray",
        "host": args.host,
        "port": args.port,
        "path": args.path,
        "headers": {
            "Upgrade": "dsray",
            "Connection": "Upgrade",
        },
        "auth": {
            "type": "ssh",
            "username": args.user,
            "password": args.password,
        },
    }

    raw = json.dumps(payload, separators=(",", ":")).encode("utf-8")
    token = base64.urlsafe_b64encode(raw).decode("ascii").rstrip("=")
    print(f"dsray://{token}")


if __name__ == "__main__":
    main()
