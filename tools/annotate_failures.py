#!/usr/bin/env python3
"""Turn a red test run into annotations that name the failing tests.

`flutter test --reporter json` writes one JSON object per line. The step summary
that tools/test_summary.py writes is only readable by someone signed in, so a
red build on this repo used to say "flutter test failed" and nothing else. This
prints one workflow-command annotation per failing test, carrying its name and
the first line of its error, and the annotation is readable without a session.

    python3 tools/annotate_failures.py test-report.json

Exits 0 when the report names no failure. Exits 2 when the report is missing or
empty, because a run that fails without saying what failed is the thing this
script exists to stop.
"""
import json
import os
import sys


def escape(text):
    """Workflow commands are one line each: % , CR and LF are escaped."""
    return (text.replace('%', '%25').replace('\r', '%0D').replace('\n', '%0A')
            .replace('\r\n', '%0A'))


def first_line(text, limit=300):
    for line in (text or '').splitlines():
        line = line.strip()
        if line:
            return line[:limit]
    return ''


def main(path):
    if not os.path.exists(path) or os.path.getsize(path) == 0:
        print('::error::%s is missing or empty, so this run cannot name the '
              'tests that failed' % path)
        return 2

    names = {}
    errors = {}
    failed = []
    passed = skipped = 0
    for line in open(path, encoding='utf-8', errors='replace'):
        line = line.strip()
        if not line:
            continue
        try:
            event = json.loads(line)
        except ValueError:
            continue
        kind = event.get('type')
        if kind == 'testStart':
            test = event.get('test') or {}
            names[test.get('id')] = test.get('name', 'unknown test')
        elif kind == 'error':
            key = event.get('testID')
            detail = first_line(event.get('error'))
            if detail:
                errors.setdefault(key, detail)
        elif kind == 'testDone' and not event.get('hidden'):
            result = event.get('result')
            if result == 'success':
                passed += 1
            elif result == 'skipped':
                skipped += 1
            else:
                failed.append((names.get(event.get('testID'), 'unknown test'),
                               result, event.get('testID')))

    print('passed %d, skipped %d, failed %d' % (passed, skipped, len(failed)))
    for name, result, test_id in failed:
        detail = errors.get(test_id, '')
        message = 'test failed (%s): %s' % (result, name)
        if detail:
            message += ' :: ' + detail
        print('::error title=flutter test::%s' % escape(message))

    if not failed and passed == 0 and skipped == 0:
        print('::error::%s parsed to zero tests: the reporter wrote something '
              'this script does not understand' % path)
        return 2
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1]))
