"""Remove the three broken picture rows from assets/bank/bank.json.

Run through apply_pictures.py, or by hand after both merges:

    python3 merge_batch1.py
    python3 merge_batch2.py
    python3 remove_broken.py

Each row is removed by id, guarded by its answer text, so a stale or wrong id
can never silently leave a broken row in the file. The file must also already
hold both batches: on a bank that never got them, this script would happily
remove three rows from a 44-row file and report success.

  id present, answer matches  -> removed
  id present, answer differs  -> refuse, nothing written
  id absent,  answer absent   -> already removed, nothing to do
  id absent,  answer present  -> refuse, this script's id is stale
  batches not merged          -> refuse, nothing written
"""
import sys

import pictures_state as st

TARGETS = [
    ('c15-0038', 'جبل الثلج'),
    ('c15-0039', 'جبل النار'),
    ('c15-0044', 'قلم رصاص'),
]

bank, cat = st.load()
st.require_merged(cat)

before = st.counts(cat)
remove = []
problems = []

for qid, answer in TARGETS:
    tier, row = st.find(cat, qid)
    if row is not None:
        if row['a'] != answer:
            problems.append('%s holds %r, expected %r' % (qid, row['a'], answer))
        else:
            remove.append((qid, tier, answer))
    else:
        elsewhere = next((q for t, q in st.rows(cat) if q['a'] == answer), None)
        if elsewhere is not None:
            problems.append('%s is missing but %r is still in the file as %s'
                            % (qid, answer, elsewhere['id']))
        else:
            print('already gone: %s %s' % (qid, answer))

if problems:
    print('REFUSED, nothing written:')
    for p in problems:
        print('  -', p)
    raise SystemExit(1)

for qid, tier, answer in remove:
    cat[tier] = [q for q in cat[tier] if q['id'] != qid]
    print('removed %s %s (%s)' % (qid, answer, tier))

if remove:
    st.save(bank)

after = st.counts(cat)
print('before:', before, 'total', sum(before.values()))
print('after: ', after, 'total', sum(after.values()))
