"""Rename the place to its real name: العين السخنة, with the article.

Run through apply_pictures.py, or by hand after replace_hot_tile.py:

    python3 merge_batch1.py
    python3 merge_batch2.py
    python3 remove_broken.py
    python3 replace_hot_tile.py
    python3 rename_sakhna.py

The place appears in three places in this category and all three move together,
or one category ends up spelling one town two ways:

    c15-0018  the answer field, and the option that carries it
    c15-0002  the distractor that names the same town

In this category the answer is always one of the four options, so the answer
and its option cannot be renamed apart.

Guarded: the batches must be merged, each target must be in the state this
script expects, and a target that already reads the new name is left alone.
Anything else and nothing is written. Re-running is a no-op.
"""
import sys

import pictures_state as st

OLD = 'عين السخنة'
NEW = 'العين السخنة'

bank, cat = st.load()
st.require_merged(cat)

problems = []
work = []

# c15-0018: the answer and the option that carries it, together
tier, row = st.find(cat, 'c15-0018')
if row is None:
    problems.append('c15-0018 is not in %s' % st.CATEGORY)
else:
    print('c15-0018 (%s): answer %r, options %s' % (tier, row['a'], row['ch']))
    if row['a'] not in (OLD, NEW):
        problems.append('c15-0018 answer is %r, expected %r or %r' % (row['a'], OLD, NEW))
    elif row['a'] not in row['ch']:
        problems.append('c15-0018 answer %r is not among its own options %s'
                        % (row['a'], row['ch']))
    elif (NEW if row['a'] == OLD else OLD) in row['ch']:
        problems.append('c15-0018 options hold both spellings')
    elif row['a'] == OLD:
        work.append(('c15-0018 answer', row, 'a', OLD, NEW))
        work.append(('c15-0018 option', row, 'ch', OLD, NEW))

# c15-0002: the distractor that names the same town
tier2, row2 = st.find(cat, 'c15-0002')
if row2 is None:
    problems.append('c15-0002 is not in %s' % st.CATEGORY)
else:
    print('c15-0002 (%s): answer %r, options %s' % (tier2, row2['a'], row2['ch']))
    has_old, has_new = OLD in row2['ch'], NEW in row2['ch']
    if has_old and has_new:
        problems.append('c15-0002 options hold both spellings')
    elif not has_old and not has_new:
        problems.append('c15-0002 does not carry %r at all' % OLD)
    elif has_old:
        work.append(('c15-0002 option', row2, 'ch', OLD, NEW))

if problems:
    print('REFUSED, nothing written:')
    for p in problems:
        print('  -', p)
    raise SystemExit(1)

if not work:
    print('already done, nothing to change')
    raise SystemExit(0)

for label, target, field, old, new in work:
    if field == 'a':
        target['a'] = new
    else:
        target['ch'] = [new if c == old else c for c in target['ch']]
    print('%s: %r -> %r' % (label, old, new))

st.save(bank)

for qid in ('c15-0018', 'c15-0002'):
    _, q = st.find(cat, qid)
    print('%s: answer %r, options %s' % (qid, q['a'], q['ch']))
