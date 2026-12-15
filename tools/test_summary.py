#!/usr/bin/env python3
"""Name the failing tests in the run summary, so a red build explains itself.

`flutter test --reporter json` writes one JSON object per line. This reads that
stream and prints a short markdown summary: how many passed, how many were
skipped, and the name of every test that did not pass. The workflow appends it
to $GITHUB_STEP_SUMMARY, which is visible on the run page without a session.

    flutter test --reporter json > test-report.json
    python3 tools/test_summary.py test-report.json >> "$GITHUB_STEP_SUMMARY"
"""
import json
import sys


def main(path):
    names = {}
    failed = []
    passed = 0
    skipped = 0
    for line in open(path, encoding='utf-8', errors='replace'):
        try:
            event = json.loads(line)
        except ValueError:
            continue
        kind = event.get('type')
        if kind == 'testStart':
            names[event['test']['id']] = event['test']['name']
        elif kind == 'testDone' and not event.get('hidden'):
            result = event.get('result')
            if result == 'success':
                passed += 1
            elif result == 'skipped':
                skipped += 1
            else:
                failed.append((names.get(event.get('testID'), 'unknown test'), result))

    print('## Tests')
    print('')
    print('passed %d, skipped %d, failed %d' % (passed, skipped, len(failed)))
    if failed:
        print('')
        print('Failing tests:')
        for name, result in failed:
            print('- `%s` (%s)' % (name, result))
    return 1 if failed else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1]))
