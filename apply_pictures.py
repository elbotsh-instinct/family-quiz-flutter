"""Run the five صور وكلمة steps in order, stopping at the first failure.

    python3 apply_pictures.py        (from the repository root)

    1  merge_batch1.py        20 new rows
    2  merge_batch2.py        13 new rows
    3  merge_batch3.py        4 new rows from the four drawings
    4  merge_batch4.py        8 new rows, no new drawings
    5  remove_broken.py       the owner removed three broken rows
    6  replace_hot_tile.py    c15-0018 uses a thermometer instead of a coffee cup
    7  rename_sakhna.py       the town is العين السخنة

Why a runner: run by hand, steps 3 to 5 will act on a bank that steps 1 and 2
never touched, because the rows they guard exist in the original file too. The
result is a bank that looks fine and holds 41 rows instead of 74. This script
checks its inputs before it starts, runs the steps in order, stops at the first
non-zero exit, and checks the row count at the end. Every step also checks the
bank is in the state it expects, so a step run alone on the wrong file refuses.
"""
import os
import subprocess
import sys

import pictures_state as st

STEPS = [
    ('merge_batch1.py', 'merge batch 1 (20 rows)'),
    ('merge_batch2.py', 'merge batch 2 (13 rows)'),
    ('merge_batch3.py', 'merge batch 3 (4 rows)'),
    ('merge_batch4.py', 'merge batch 4 (8 rows)'),
    ('remove_broken.py', 'remove the three broken rows'),
    ('replace_hot_tile.py', 'swap hot_1 for thermo_0 in c15-0018'),
    ('rename_sakhna.py', 'rename the town to العين السخنة'),
]
INPUTS = ('batch1_questions.json', 'batch2_questions.json', 'batch3_questions.json', 'batch4_questions.json')
EXPECTED_ROWS = 86


def state():
    try:
        bank, cat = st.load()
    except SystemExit:
        return 'bank.json unreadable'
    return '%s, total %d' % (st.counts(cat), st.total(cat))


def main():
    if not os.path.exists(st.BANK):
        sys.exit('run me from the repository root (assets/bank/bank.json not found)')
    missing = [name for name, _ in STEPS if not os.path.exists(name)]
    if missing:
        sys.exit('REFUSED, nothing run: %s not in this directory' % ', '.join(missing))
    missing = [name for name in INPUTS if not os.path.exists(name)]
    if missing:
        sys.exit('REFUSED, nothing run: %s missing. It has to sit beside this '
                 'script, or step 1 cannot run and the later steps would act on a '
                 'bank that never got the batches.' % ', '.join(missing))

    print('starting: %s' % state(), flush=True)
    for n, (name, what) in enumerate(STEPS, 1):
        print('\n--- step %d/%d  %s  (%s) ---' % (n, len(STEPS), name, what), flush=True)
        rc = subprocess.call([sys.executable, name])
        if rc != 0:
            print('\nSTOPPED at step %d/%d (%s), exit %d' % (n, len(STEPS), name, rc), flush=True)
            print('bank.json now: %s' % state(), flush=True)
            print('no later step ran', flush=True)
            raise SystemExit(rc)

    bank, cat = st.load()
    got = st.total(cat)
    print('\nfinished: %s' % state(), flush=True)
    if got != EXPECTED_ROWS:
        sys.exit('REFUSED: expected %d rows at the end, found %d' % (EXPECTED_ROWS, got))
    print('expected %d rows, found %d' % (EXPECTED_ROWS, got), flush=True)


main()
