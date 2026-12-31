#!/usr/bin/env python3
"""Show Zotero items in full, or a collection as a reading list.

Usage: show.py KEY... | show.py --recent [MINUTES=60] | show.py --collection "Parent/Child"
--recent lists what the user changed in the last MINUTES (Zotero stores UTC).
--collection lists what is in each subcollection. Exits 1 if an item has no PDF.
"""

from __future__ import annotations

import sys
from datetime import datetime, timedelta, timezone

import zotlib


def reading_list(root: str, db=zotlib.DB) -> int:
    """Print the items under root by collection, and return how many have no PDF."""
    con = zotlib.connect(db)
    items = [it for it in zotlib.load(con).values() if it.regular and not it.trashed]
    paths = sorted(p for p in zotlib.collection_paths(con).values() if p == root or p.startswith(root + "/"))
    if not paths:
        sys.exit(f"no collection {root}")
    pdfs = {parent for parent, in con.execute(
        "select parentItemID from itemAttachments where contentType = 'application/pdf'"
        " and itemID not in (select itemID from deletedItems)")}
    missing = set()
    for path in paths:
        inside = sorted((it for it in items if path in it.collections), key=lambda it: it.title.lower())
        print(f"{path} ({len(inside)})")
        for it in inside:
            print(f"  {it.key} {it.fields.get('date', '')[:4]:4} {it.title}{'' if it.id in pdfs else '  NO PDF'}")
            missing |= set() if it.id in pdfs else {it.key}
    return len(missing)


def main(args: list[str], db=zotlib.DB) -> None:
    items = zotlib.load(zotlib.connect(db))
    if args[:1] == ["--recent"]:
        try:
            minutes = float(args[1]) if len(args) > 1 else 60
        except ValueError:
            sys.exit(f"invalid minutes value: {args[1]!r}")
        since = datetime.now(timezone.utc) - timedelta(minutes=minutes)
        keys = sorted((k for k, it in items.items() if it.modified >= since.strftime("%Y-%m-%d %H:%M:%S")),
                      key=lambda k: items[k].modified, reverse=True)
    else:
        keys = args
    for k in keys:
        print(zotlib.describe(items[k], items) if k in items else f"{k} not found", end="\n\n")
    if not keys:
        print("nothing")


if __name__ == "__main__":
    if not sys.argv[1:]:
        sys.exit(__doc__)
    if sys.argv[1] == "--collection":
        if len(sys.argv) != 3:
            sys.exit(__doc__)
        sys.exit(1 if reading_list(sys.argv[2]) else 0)
    main(sys.argv[1:])
