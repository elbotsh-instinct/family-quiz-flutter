#!/usr/bin/env python3
"""Move the app's bundled bank to a bank version, pictures and all, in one step.

The bank lives in its own repository (`family-quiz-bank`) and the app bundles a
copy: `assets/bank/bank.json` plus one WebP per picture the rows reference. Those
two used to move by hand, which is how the app came to ship v501 while the site
was on v524 - and how a straight copy of the new bank.json broke the build, with
`every image ref in the bank resolves to a bundled file` naming rows that pointed
at pictures nobody had bundled.

So this does both halves and refuses to do half:

    python3 tool/bank_sync.py --bank-repo /path/to/family-quiz-bank
    python3 tool/bank_sync.py --bank-repo ... --check   # report, change nothing

For every image a row references it either finds `assets/bank/img/<ref>.webp`
already there, or converts the source named in the bank's own `img/index.json`
(the SVG flag set, the landmark photographs) into one. A reference with no source
file is an error, not a warning: a picture question that draws an empty slot is
the defect this exists to prevent.

The image budget is the app's, not this script's: `test/core/bank/
bank_image_assets_test.dart` holds the bundle under 6 MB, and this prints the
total so the next person sees the headroom before they add pictures rather than
after the test goes red.
"""
import argparse
import json
import os
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
IMG_DIR = os.path.join(ROOT, 'assets', 'bank', 'img')
BANK_PATH = os.path.join(ROOT, 'assets', 'bank', 'bank.json')
BUDGET = 6 * 1024 * 1024
WIDTH = 320


def refs_of(bank):
    """Every picture ref the bank's rows reference, in the loader's own shape."""
    out = set()
    for cat in bank.get('cats', []):
        for tier in ('easy', 'medium', 'hard'):
            for row in cat.get(tier, []) or []:
                for ref in row.get('imgs', []) or []:
                    out.add(ref)
    return out


def convert(source, target):
    os.makedirs(os.path.dirname(target), exist_ok=True)
    # A source that is already the format we ship is copied, not re-encoded: a
    # round trip through the encoder costs quality for nothing.
    if source.lower().endswith('.webp'):
        shutil.copyfile(source, target)
        return
    subprocess.run(
        ['magick', source, '-resize', '%dx>' % WIDTH, '-quality', '82', target],
        check=True, capture_output=True,
    )


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--bank-repo', required=True)
    ap.add_argument('--check', action='store_true', help='report only')
    args = ap.parse_args()

    bank_src = os.path.join(args.bank_repo, 'bank.json')
    index_src = os.path.join(args.bank_repo, 'img', 'index.json')
    if not os.path.exists(bank_src):
        sys.exit('no bank.json in %s' % args.bank_repo)
    bank = json.load(open(bank_src, encoding='utf-8'))
    index = json.load(open(index_src, encoding='utf-8')) if os.path.exists(index_src) else {}
    refs = refs_of(bank)

    have = []
    need = []
    for ref in sorted(refs):
        target = os.path.join(IMG_DIR, ref + '.webp')
        (have if os.path.exists(target) else need).append(ref)

    print('bank %s: %d rows reference %d pictures' % (bank.get('version'), len(refs), len(refs)))
    print('  already bundled: %d' % len(have))
    print('  to convert:      %d' % len(need))

    missing_source = [r for r in need if r not in index]
    if missing_source:
        print('  NO SOURCE FILE for %d: %s' % (len(missing_source), ', '.join(missing_source[:10])))
        sys.exit('a row points at a picture nothing can produce')

    if args.check:
        for ref in need[:5]:
            print('  would convert %s from %s' % (ref, index[ref]))
        return

    for i, ref in enumerate(need, 1):
        convert(os.path.join(args.bank_repo, 'img', index[ref]), os.path.join(IMG_DIR, ref + '.webp'))
        if i % 25 == 0:
            print('  converted %d/%d' % (i, len(need)))

    shutil.copyfile(bank_src, BANK_PATH)

    total = 0
    for root, _, files in os.walk(IMG_DIR):
        for f in files:
            if f.endswith('.webp'):
                total += os.path.getsize(os.path.join(root, f))
    print('bundled: %d pictures, %.2f MB of the 6 MB budget' % (len(refs), total / 1024 / 1024))
    if total > BUDGET:
        sys.exit('over the app\'s image budget by %.2f MB' % ((total - BUDGET) / 1024 / 1024))


if __name__ == '__main__':
    main()
