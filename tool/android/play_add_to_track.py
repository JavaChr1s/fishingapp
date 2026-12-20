#!/usr/bin/env python3
"""Hängt eine bereits hochgeladene Version an einen weiteren Play-Track.

Genutzt von .github/workflows/android-release.yml für „internal+alpha“:
Die AAB wird einmal in den internen Test hochgeladen, danach setzt dieses
Skript denselben versionCode auch in den geschlossenen Test.

Umgebung: PLAY_SERVICE_ACCOUNT_JSON, PACKAGE_NAME, VERSION_CODE, TRACK, STATUS
Braucht: pip install google-auth requests
"""
import json
import os
import sys

import requests
from google.auth.transport.requests import Request
from google.oauth2 import service_account

API = "https://androidpublisher.googleapis.com/androidpublisher/v3/applications"


def main() -> int:
    info = json.loads(os.environ["PLAY_SERVICE_ACCOUNT_JSON"])
    package = os.environ["PACKAGE_NAME"]
    version_code = os.environ["VERSION_CODE"]
    track = os.environ["TRACK"]
    status = os.environ.get("STATUS", "completed")

    creds = service_account.Credentials.from_service_account_info(
        info, scopes=["https://www.googleapis.com/auth/androidpublisher"]
    )
    creds.refresh(Request())
    s = requests.Session()
    s.headers["Authorization"] = f"Bearer {creds.token}"

    def check(r: requests.Response) -> dict:
        if not r.ok:
            print(f"Google Play antwortet {r.status_code}: {r.text}", file=sys.stderr)
            r.raise_for_status()
        return r.json() if r.text else {}

    edit = check(s.post(f"{API}/{package}/edits"))["id"]
    base = f"{API}/{package}/edits/{edit}"
    release = {"versionCodes": [version_code], "status": status}
    check(s.put(f"{base}/tracks/{track}", json={"track": track, "releases": [release]}))
    check(s.post(f"{base}:commit"))
    print(f"Version {version_code} steht jetzt im Track „{track}“ ({status}).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
