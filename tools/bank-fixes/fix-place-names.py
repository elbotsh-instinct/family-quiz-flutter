#!/usr/bin/env python3
"""Fix three place-name strings in assets/bank/bank.json, in place, as text.

  c02-0300  option  "بحرين"    -> "البحرين"
  c02-0300  option  "أوال"     -> "بوبيان"
  c09-0214  إستانبول           -> إسطنبول   (q, four options, the key, and why: 7 strings)

Nine lines in the file, nothing else. أوال and بحرين name the same island (أوال is
Bahrain's old name), so the row had two options for one place; بوبيان is Kuwait's
largest island and the Gulf's second largest at 890 km2, which makes it a
plausible distractor instead of a duplicate.

Why text and not re-serialised JSON: the bank is pretty-printed over 68k lines,
and json.dump would rewrite every one of them. The fix touches 9 substrings and
nothing else.

Guards, in the shape the picture lane uses:
  * both rows must be found by id and must hold exactly the strings expected
    here, or nothing is written and the script exits 2;
  * each replacement must match its expected number of occurrences in the file
    (1 for "بحرين", 1 for "أوال", 7 for إستانبول), or nothing is written;
  * a re-run is a no-op: rows already holding the fixed strings are skipped;
  * the result is re-parsed and compared with the original document; any
    difference outside the fixed fields aborts the write;
  * the write goes to a temporary file in the same directory and is swapped in
    with os.replace only after all checks pass.

Default is a dry run. Pass --apply to write.
"""
import argparse
import copy
import json
import os
import sys
import tempfile

ID_BAHRAIN = "c02-0300"
ID_ISTANBUL = "c09-0214"

EXPECTED = {
    ID_BAHRAIN: {
        "q": "ما اسم أكبر جزيرة في الخليج العربي؟",
        "ch": ["قشم", "بحرين", "فيلكا", "أوال"],
        "a": "قشم",
        "hint": "تتبع إيران",
    },
    ID_ISTANBUL: {
        "q": "رتب هذه المدن الإسلامية من الأقدم: (بغداد - الكوفة - إستانبول - القاهرة) (اختر الترتيب الصحيح)",
        "ch": [
            "إستانبول ← القاهرة ← بغداد ← الكوفة",
            "بغداد ← القاهرة ← إستانبول ← الكوفة",
            "الكوفة ← القاهرة ← إستانبول ← بغداد",
            "الكوفة ← بغداد ← القاهرة ← إستانبول",
        ],
        "a": "الكوفة ← بغداد ← القاهرة ← إستانبول",
        "why": "الكوفة أقدمهم، وبعدها بغداد، ثم القاهرة، وإستانبول آخرهم.",
        "hint": "",
    },
}

FIXED = {
    ID_BAHRAIN: {
        "q": "ما اسم أكبر جزيرة في الخليج العربي؟",
        "ch": ["قشم", "البحرين", "فيلكا", "بوبيان"],
        "a": "قشم",
        "hint": "تتبع إيران",
    },
    ID_ISTANBUL: {
        "q": "رتب هذه المدن الإسلامية من الأقدم: (بغداد - الكوفة - إسطنبول - القاهرة) (اختر الترتيب الصحيح)",
        "ch": [
            "إسطنبول ← القاهرة ← بغداد ← الكوفة",
            "بغداد ← القاهرة ← إسطنبول ← الكوفة",
            "الكوفة ← القاهرة ← إسطنبول ← بغداد",
            "الكوفة ← بغداد ← القاهرة ← إسطنبول",
        ],
        "a": "الكوفة ← بغداد ← القاهرة ← إسطنبول",
        "why": "الكوفة أقدمهم، وبعدها بغداد، ثم القاهرة، وإسطنبول آخرهم.",
        "hint": "",
    },
}

# (old text, new text, exact expected occurrences, row it belongs to)
REPLACEMENTS = [
    ('"بحرين"', '"البحرين"', 1, ID_BAHRAIN),
    ('"أوال"', '"بوبيان"', 1, ID_BAHRAIN),
    ("إستانبول", "إسطنبول", 7, ID_ISTANBUL),
]


def locate(doc, rid):
    for ci, cat in enumerate(doc.get("cats", [])):
        for band in ("easy", "medium", "hard"):
            for ri, row in enumerate(cat.get(band, [])):
                if row.get("id") == rid:
                    return ci, band, ri, row
    return None


def matches(row, want):
    return all(row.get(k) == v for k, v in want.items())


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--bank", default="assets/bank/bank.json")
    ap.add_argument("--apply", action="store_true")
    args = ap.parse_args()

    with open(args.bank, encoding="utf-8") as fh:
        text = fh.read()
    before_doc = json.loads(text)

    todo = []
    skipped = []
    errors = []

    for rid, want in EXPECTED.items():
        found = locate(before_doc, rid)
        if found is None:
            errors.append("%s: row not found (renumbered or removed)" % rid)
            continue
        row = found[3]
        if matches(row, FIXED[rid]):
            skipped.append("%s: already fixed" % rid)
            continue
        if not matches(row, want):
            for k, v in want.items():
                if row.get(k) != v:
                    errors.append("%s.%s: expected %r, found %r" % (rid, k, v, row.get(k)))
            continue
        todo.append(rid)

    if errors:
        print("REFUSED, nothing written:", file=sys.stderr)
        for e in errors:
            print("  " + e, file=sys.stderr)
        return 2

    if not todo:
        print("nothing to do: both rows already hold the fixed strings")
        return 0

    new_text = text
    for old, new, count, rid in REPLACEMENTS:
        if rid not in todo:
            continue
        found = new_text.count(old)
        if found != count:
            print(
                "REFUSED, nothing written: %s: %r occurs %d times, expected %d"
                % (rid, old, found, count),
                file=sys.stderr,
            )
            return 2
        print("  %s: %r -> %r  (%d occurrence(s))" % (rid, old, new, found))
        new_text = new_text.replace(old, new)

    after_doc = json.loads(new_text)

    # the fixed rows must now hold exactly the intended strings
    for rid in todo:
        if not matches(locate(after_doc, rid)[3], FIXED[rid]):
            print("REFUSED, nothing written: %s does not match the intended result" % rid, file=sys.stderr)
            return 2

    # and nothing outside the fixed fields may differ
    fixed_fields = {rid: set(FIXED[rid]) for rid in EXPECTED}
    for rid in EXPECTED:
        orig = locate(before_doc, rid)[3]
        new = locate(after_doc, rid)[3]
        for k in set(orig) | set(new):
            if k in fixed_fields[rid]:
                continue
            if orig.get(k) != new.get(k):
                print("REFUSED, nothing written: %s.%s would change and is not part of this fix" % (rid, k), file=sys.stderr)
                return 2

    # every other row must be untouched
    if len(before_doc.get("cats", [])) != len(after_doc.get("cats", [])):
        print("REFUSED, nothing written: category count changed", file=sys.stderr)
        return 2
    for ci, cat in enumerate(before_doc["cats"]):
        for band in ("easy", "medium", "hard"):
            a = [r for r in cat.get(band, []) if r.get("id") not in EXPECTED]
            b = [r for r in after_doc["cats"][ci].get(band, []) if r.get("id") not in EXPECTED]
            if a != b:
                print("REFUSED, nothing written: rows changed outside the two targets", file=sys.stderr)
                return 2

    print("lines changed: %d" % sum(
        1 for x, y in zip(text.splitlines(), new_text.splitlines()) if x != y
    ))

    if not args.apply:
        print("dry run: pass --apply to write")
        return 0

    d = os.path.dirname(os.path.abspath(args.bank)) or "."
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".bank-", suffix=".json")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            fh.write(new_text)
        with open(tmp, encoding="utf-8") as fh:
            check = json.load(fh)
        for rid in todo:
            if not matches(locate(check, rid)[3], FIXED[rid]):
                raise SystemExit("verification failed for %s, nothing written" % rid)
        os.replace(tmp, args.bank)
    finally:
        if os.path.exists(tmp):
            os.unlink(tmp)
    print("written: %s" % args.bank)
    return 0


if __name__ == "__main__":
    sys.exit(main())
