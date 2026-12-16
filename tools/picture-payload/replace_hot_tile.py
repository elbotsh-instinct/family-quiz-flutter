"""Point c15-0018 at the thermometer tile instead of the coffee cup.

Run through apply_pictures.py, or by hand after remove_broken.py:

    python3 merge_batch1.py
    python3 merge_batch2.py
    python3 remove_broken.py
    python3 replace_hot_tile.py

hot_1 is a coffee cup. In c15-0018 it has to read "سخن", which a coffee cup
cannot say, so the row uses rb/thermo_0 instead and hot_1 keeps one reading,
قهوة, across the whole category.

Guarded: the batches must be merged, the row must be there, its image list must
be exactly the pair this script expects, and the new tile must exist in
assets/bank/img/rb/. Otherwise nothing is written. Re-running is a no-op.
"""
import os
import sys

import pictures_state as st

ROW = 'c15-0018'
OLD = ['rb/eye_0', 'rb/hot_1']
NEW = ['rb/eye_0', 'rb/thermo_0']
NEW_TILE = 'thermo_0.webp'

bank, cat = st.load()
st.require_merged(cat)

if not os.path.exists(os.path.join(st.IMG, NEW_TILE)):
    sys.exit('REFUSED, nothing written: missing %s/%s - copy the tile in first'
             % (st.IMG, NEW_TILE))

tier, row = st.find(cat, ROW)
if row is None:
    print('REFUSED, nothing written: %s is not in %s' % (ROW, st.CATEGORY))
    raise SystemExit(1)

print('%s in %s: answer %r, imgs %s, ialt %s'
      % (ROW, tier, row['a'], row['imgs'], row['ialt']))

if row['imgs'] == NEW:
    print('already done, nothing to change')
    raise SystemExit(0)
if row['imgs'] != OLD:
    print('REFUSED, nothing written: %s has imgs %s, expected %s' % (ROW, row['imgs'], OLD))
    raise SystemExit(1)

row['imgs'] = list(NEW)
st.save(bank)

print('%s imgs %s -> %s' % (ROW, OLD, row['imgs']))
print('hot_1 now appears only in c15-0072 قهوة بلبن')
