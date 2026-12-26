"""Uploads our sound files to Roblox and writes their numbers into the game.

    ROBLOX_API_KEY=... python3 tools/upload_sounds.py YOUR_USER_ID [engine road ...]

The key needs the Assets API with read and write. It is only read from the environment and never saved."""
import json
import os
import re
import sys
import time
import urllib.request
import uuid

HOST = "https://apis.roblox.com/assets/v1/"
IDS = "src/shared/Sounds/Ids.luau"


def ask(path, body=None, kind=None):
    headers = {"x-api-key": os.environ["ROBLOX_API_KEY"]}
    if kind:
        headers["Content-Type"] = kind
    with urllib.request.urlopen(urllib.request.Request(HOST + path, body, headers)) as answer:
        return json.load(answer)


def upload(name, user):
    about = {"assetType": "Audio", "displayName": f"rostreets_{name}", "description": "RoStreets game sounds", "creationContext": {"creator": {"userId": user}}}
    edge = uuid.uuid4().hex
    with open(f"sounds/rostreets_{name}.ogg", "rb") as f:
        data = f.read()
    body = (f'--{edge}\r\nContent-Disposition: form-data; name="request"\r\n\r\n{json.dumps(about)}\r\n'
            f'--{edge}\r\nContent-Disposition: form-data; name="fileContent"; filename="rostreets_{name}.ogg"\r\nContent-Type: audio/ogg\r\n\r\n').encode() + data + f"\r\n--{edge}--\r\n".encode()
    job = ask("assets", body, f"multipart/form-data; boundary={edge}")
    for _ in range(40):
        if job.get("done"):
            return int(job["response"]["assetId"])
        time.sleep(3)
        job = ask(job["path"])
    raise SystemExit(f"{name}: Roblox took too long. Look on the Creator Dashboard.")


def main():
    if len(sys.argv) < 2 or "ROBLOX_API_KEY" not in os.environ:
        raise SystemExit(__doc__)
    text = open(IDS).read()
    names = sys.argv[2:] or re.findall(r"^\t(\w+) = \d+,", text, re.M)
    for name in names:
        number = upload(name, sys.argv[1])
        print(name, number)
        text = re.sub(rf"(\t{name} = )\d+", rf"\g<1>{number}", text)
        open(IDS, "w").write(text)


if __name__ == "__main__":
    main()
