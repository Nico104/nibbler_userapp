#!/usr/bin/env python3
# -*- coding: utf-8 -*-

import argparse
import csv
import json
import sys
import time
from dataclasses import dataclass
from datetime import datetime, timezone
from typing import Iterable, Optional, Dict, Any, List
import requests

try:
    from zoneinfo import ZoneInfo  # Python 3.9+
except Exception:
    print("This script requires Python 3.9+ for zoneinfo.", file=sys.stderr)
    sys.exit(2)

DEFAULT_HOST = "87.106.13.111"
DEFAULT_PORT = 8088
DEFAULT_ROUTE = "/diary"
DEFAULT_TZ = "Europe/Vienna"

@dataclass
class Mapping:
    date_col: str = "Date"
    note_col: str = "Note"
    rating_col: Optional[str] = "Rating"   # optional
    title_col: Optional[str] = None        # optional
    tags_col: Optional[str] = "Tags"       # optional

def parse_args() -> argparse.Namespace:
    p = argparse.ArgumentParser(description="Upload diary entries CSV → NestJS API")
    p.add_argument("csv_path", help="Path to the CSV file")
    p.add_argument("--host", default=DEFAULT_HOST)
    p.add_argument("--port", type=int, default=DEFAULT_PORT)
    p.add_argument("--route", default=DEFAULT_ROUTE)
    p.add_argument("--tz", default=DEFAULT_TZ, help="Local timezone of CSV dates (default Europe/Vienna)")
    # CSV column names:
    p.add_argument("--date-col", default="Date")
    p.add_argument("--note-col", default="Note")
    p.add_argument("--rating-col", default="Rating", help="'' to disable")
    p.add_argument("--title-col", default="", help="If provided, use this CSV column for title")
    p.add_argument("--tags-col", default="Tags", help="CSV column with comma/semicolon-separated tags. '' to disable.")
    # Behavior:
    p.add_argument("--dry-run", action="store_true", help="Print payloads, do not send")
    p.add_argument("--skip-existing", action="store_true",
                   help="Skip when same-day entry already has identical bodyMd")
    p.add_argument("--throttle", type=float, default=0.15)
    p.add_argument("--timeout", type=float, default=12.0)
    return p.parse_args()

def build_base_url(host: str, port: int, route: str) -> str:
    route = route if route.startswith("/") else f"/{route}"
    return f"http://{host}:{port}{route}"

def read_csv(path: str) -> Iterable[Dict[str, str]]:
    with open(path, "r", encoding="utf-8-sig", newline="") as f:
        yield from csv.DictReader(f)

def to_iso_utc(date_str: str, tz_name: str) -> str:
    tz = ZoneInfo(tz_name)
    local_dt = datetime.strptime(date_str.strip(), "%Y-%m-%d").replace(
        hour=12, minute=0, second=0, microsecond=0, tzinfo=tz
    )
    return local_dt.astimezone(timezone.utc).isoformat()

def normalize_text(s: Optional[str]) -> str:
    if s is None: return ""
    return " ".join(s.strip().split())

def fetch_existing_for_day(base_url: str, dt_utc_iso: str, timeout: float) -> List[Dict[str, Any]]:
    dt = datetime.fromisoformat(dt_utc_iso.replace("Z", "+00:00")).astimezone(timezone.utc)
    params = {"year": dt.year, "month": dt.month, "day": dt.day}
    r = requests.get(base_url, params=params, timeout=timeout)
    r.raise_for_status()
    data = r.json()
    return data if isinstance(data, list) else []

def first_nonempty_line(text: str) -> str:
    for line in (text or "").splitlines():
        t = line.strip()
        if t: return t
    return "Untitled"

def split_tags(raw: Optional[str]) -> List[str]:
    if not raw or not raw.strip():
        return ["imported"]
    separators = [",", ";", "|"]
    s = raw
    for sep in separators[1:]:
        s = s.replace(sep, separators[0])
    tags = [t.strip() for t in s.split(separators[0]) if t.strip()]
    return tags or ["imported"]

def payload_from_row(row: Dict[str, str], mapping: Mapping, tz_name: str) -> Dict[str, Any]:
    date_val = (row.get(mapping.date_col) or "").strip()
    if not date_val:
        raise ValueError(f"Missing date in '{mapping.date_col}'")

    note = row.get(mapping.note_col) or ""
    title = (row.get(mapping.title_col) if mapping.title_col else None) or first_nonempty_line(note)
    title = title[:80]  # keep it tidy

    payload: Dict[str, Any] = {
        "entryDate": to_iso_utc(date_val, tz_name),
        "title": title,
        "bodyMd": note,
        "tags": split_tags(row.get(mapping.tags_col) if mapping.tags_col else None),
    }

    if mapping.rating_col and str(row.get(mapping.rating_col) or "").strip() != "":
        try:
            payload["rating"] = int(float(str(row[mapping.rating_col]).strip()))
        except Exception:
            pass

    return payload

def already_has_same_body(existing: List[Dict[str, Any]], body: str) -> bool:
    want = normalize_text(body)
    for item in existing:
        if normalize_text(item.get("bodyMd") or item.get("content") or "") == want:
            return True
    return False

def main() -> int:
    a = parse_args()
    mapping = Mapping(
        date_col=a.date_col,
        note_col=a.note_col,
        rating_col=(a.rating_col if a.rating_col.strip() else None),
        title_col=(a.title_col if a.title_col.strip() else None),
        tags_col=(a.tags_col if a.tags_col.strip() else None),
    )
    base_url = build_base_url(a.host, a.port, a.route)
    print(f"Target: {base_url}")

    rows = list(read_csv(a.csv_path))
    print(f"Found {len(rows)} rows in CSV\n")

    sent = skipped = errors = 0
    session = requests.Session()

    for idx, row in enumerate(rows, start=1):
        try:
            payload = payload_from_row(row, mapping, a.tz)

            if a.dry_run:
                print(f"[{idx}] DRY-RUN → {json.dumps(payload, ensure_ascii=False)}")
                continue

            if a.skip_existing:
                try:
                    todays = fetch_existing_for_day(base_url, payload["entryDate"], a.timeout)
                    if already_has_same_body(todays, payload["bodyMd"]):
                        print(f"[{idx}] SKIP (duplicate bodyMd for that day)")
                        skipped += 1
                        continue
                except requests.HTTPError as e:
                    print(f"[{idx}] WARN: could not check existing ({e}). Proceeding.")

            r = session.post(base_url, json=payload, timeout=a.timeout)
            r.raise_for_status()
            rid = (r.json() or {}).get("id", "?")
            print(f"[{idx}] OK  → id={rid}")
            sent += 1
            if a.throttle > 0:
                time.sleep(a.throttle)

        except requests.HTTPError as e:
            errors += 1
            status = e.response.status_code if e.response is not None else "?"
            body = e.response.text if e.response is not None else ""
            print(f"[{idx}] ERROR HTTP {status}: {body[:300]}", file=sys.stderr)
        except Exception as e:
            errors += 1
            print(f"[{idx}] ERROR: {e}", file=sys.stderr)

    if a.dry_run:
        print("\nDry run complete. No data was sent.")
        return 0

    print(f"\nDone. Sent: {sent}, Skipped: {skipped}, Errors: {errors}")
    return 0 if errors == 0 else 1

if __name__ == "__main__":
    raise SystemExit(main())
