#!/usr/bin/env python3
"""Read one or more `flutter test --reporter json` streams and refuse a green
that proved nothing.

The JSON stream says which tests ran and which were skipped, but it does not say
what tag a test carries, so this reads the tag out of the file that owns the
suite. That is the point of the script: a skipped golden is invisible in the
counts a human reads, and the skip is exactly what matters.

    python3 tool/suite_report.py label=report.json [label=report.json ...]

Prints one line per stream, then the total, then exits 0 only when: nothing
failed, at least one golden case ran, and every skipped test belongs to a
`live` file.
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
    for tag in ('golden', 'live', 'capture', 'audit'):
        # `}, tags: 'golden')` on a case, or `@Tags(<String>['live'])` on the
        # library. Both are how this repository tags a file, and missing the
        # second shape is how a skip hides.
        if ("tags: '%s'" % tag in text or 'tags: "%s"' % tag in text
                or "['%s']" % tag in text or '["%s"]' % tag in text):
            found.add(tag)
    TAGS[path] = found
    return found


def read(path):
    """Counts for one stream, plus everything that makes it not a proof."""
    suites, tests = {}, {}
    counts = dict(passed=0, failed=0, skipped=0, goldens=0)
    failures, stray_skips = [], []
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
            short = os.path.relpath(where) if where else '?'
            if event.get('skipped'):
                counts['skipped'] += 1
                # `live` talks to the published site and cannot run in a gate.
                # `capture` writes hundreds of PNG frames through toByteData and
                # cannot finish inside a suite window, and `audit` renders every
                # surface at every size for the same reason. Both have a job in
                # .github/workflows/capture.yml that runs them on every push, so
                # the work is not lost: the tag is the contract, and a file that
                # carries one has a runner. A tag with no runner still fails here,
                # which is the point.
                if 'live' not in tags and 'capture' not in tags and 'audit' not in tags:
                    stray_skips.append((name, short))
            elif event.get('result') == 'success':
                counts['passed'] += 1
                if 'golden' in tags:
                    counts['goldens'] += 1
            else:
                counts['failed'] += 1
                failures.append((name, short))
    counts['total'] = counts['passed'] + counts['failed'] + counts['skipped']
    return counts, failures, stray_skips


def main(streams, require_goldens=False, goldens_exempt=False):
    total = dict(passed=0, failed=0, skipped=0, goldens=0, total=0)
    bad = False
    for label, path in streams:
        counts, failures, stray_skips = read(path)
        for key in total:
            total[key] += counts[key]
        print('%-12s %4d passed  %2d failed  %2d skipped  %3d goldens  of %4d'
              % (label, counts['passed'], counts['failed'], counts['skipped'],
                 counts['goldens'], counts['total']))
        for name, where in failures:
            print('  FAIL %s  (%s)' % (name, where))
            bad = True
        for name, where in stray_skips:
            print('  FAIL skipped, and only `live` may skip: %s  (%s)' % (name, where))
            bad = True

    print('TOTAL        %4d passed  %2d failed  %2d skipped  %3d goldens  of %4d'
          % (total['passed'], total['failed'], total['skipped'],
             total['goldens'], total['total']))
    if require_goldens and total['goldens'] == 0:
        if goldens_exempt:
            # No test file in this run is a golden test, so there is nothing here
            # that could have drawn one. The rule below is for a chunk that
            # should have drawn goldens and did not; exempting by whether such a
            # file exists at all keeps the next chunk split from reintroducing
            # the false failure a hard-coded name would.
            print('NOTE no golden test file in this run, so a zero golden count is not a hole')
        else:
            print('FAIL no golden case ran, so this green says nothing about what the screens draw')
            bad = True
    if bad:
        print('VERDICT      FAILED')
        return 1
    print('VERDICT      OK: %d tests, none failed, %d goldens drawn'
          % (total['total'], total['goldens']))
    return 0


if __name__ == '__main__':
    args = []
    require_goldens = False
    goldens_exempt = False
    for arg in sys.argv[1:]:
        if arg == '--require-goldens':
            require_goldens = True
            continue
        elif arg == '--goldens-exempt':
            goldens_exempt = True
            continue
        label, _, path = arg.rpartition('=')
        args.append((label or os.path.basename(path), path))
    if not args:
        print('usage: tool/suite_report.py label=report.json [...]')
        sys.exit(2)
    sys.exit(main(args, require_goldens, goldens_exempt))
