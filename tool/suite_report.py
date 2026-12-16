#!/usr/bin/env python3
"""Read `flutter test --reporter json` and refuse a green that proved nothing.

The JSON stream says which tests ran and which were skipped, but it does not
say what tag a test carries, so this reads the tag out of the file that owns the
suite. That is the point of the script: a skipped golden is invisible in the
counts a human reads, and it is exactly the skip that matters.

    tool/verify.sh                    # the only command anyone needs
    flutter test --reporter json > r.json && python3 tool/suite_report.py r.json

Exit status is 0 only when: nothing failed, at least one golden case ran, and
every skipped test belongs to a `live` file.
"""
import json
import os
import sys

TAGS = {}


def tags_of(path):
    """The tags a suite file declares, read from the file itself."""
    if path in TAGS:
        return TAGS[path]
    found = set()
    try:
        with open(path, encoding='utf-8', errors='replace') as handle:
            text = handle.read()
    except OSError:
        TAGS[path] = found
        return found
    for tag in ('golden', 'live'):
        # `}, tags: 'golden')` on a case, or `@Tags(<String>['live'])` on the
        # library. Both are how this repository tags a file, and missing the
        # second shape is how a skip hides.
        if ("tags: '%s'" % tag in text or 'tags: "%s"' % tag in text
                or "['%s']" % tag in text or '["%s"]' % tag in text):
            found.add(tag)
    TAGS[path] = found
    return found


def main(path):
    suites = {}
    tests = {}
    passed = failed = skipped = 0
    goldens = 0
    failures = []
    stray_skips = []

    for line in open(path, encoding='utf-8', errors='replace'):
        try:
            event = json.loads(line)
        except ValueError:
            continue
        kind = event.get('type')
        if kind == 'suite':
            suites[event['suite']['id']] = event['suite']['path']
        elif kind == 'testStart':
            test = event['test']
            tests[test['id']] = (test.get('name'), test.get('suiteID'))
        elif kind == 'testDone' and not event.get('hidden'):
            name, suite_id = tests.get(event['testID'], (None, None))
            where = suites.get(suite_id) or ''
            tags = tags_of(where)
            if event.get('skipped'):
                skipped += 1
                if 'live' not in tags:
                    stray_skips.append((name, os.path.relpath(where) if where else '?'))
            elif event.get('result') == 'success':
                passed += 1
                if 'golden' in tags:
                    goldens += 1
            else:
                failed += 1
                failures.append((name, os.path.relpath(where) if where else '?'))

    total = passed + failed + skipped
    print('suite: %d passed, %d failed, %d skipped, %d total'
          % (passed, failed, skipped, total))
    print('golden cases that actually ran: %d' % goldens)

    bad = False
    if total == 0:
        print('FAIL: the run produced no tests at all')
        bad = True
    for name, where in failures:
        print('FAIL: %s  (%s)' % (name, where))
        bad = True
    for name, where in stray_skips:
        print('FAIL: skipped, and only `live` may skip: %s  (%s)' % (name, where))
        bad = True
    if goldens == 0:
        print('FAIL: no golden case ran, so this green says nothing about what the screens draw')
        bad = True
    if bad:
        return 1
    print('OK: %d tests, none failed, %d goldens drawn' % (total, goldens))
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1]))
