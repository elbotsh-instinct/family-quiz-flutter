"""Insert batch-2 picture questions into assets/bank/bank.json.

Run from the repository root:  python3 merge_batch2.py
Idempotent: a question whose id is already in the file is skipped.
Prints what it added and the new per-tier counts.
"""
import json
import os
import sys

BANK = 'assets/bank/bank.json'
IMG = 'assets/bank/img/rb'
BATCH = 'batch2_questions.json'
CATEGORY = 'صور وكلمة'

if not os.path.exists(BANK):
    sys.exit('run me from the repository root (assets/bank/bank.json not found)')

payload = json.load(open(BATCH, encoding='utf-8'))
questions = payload['questions']
tiers = payload['tier']

bank = json.load(open(BANK, encoding='utf-8'))
cat = next(c for c in bank['cats'] if c['name'] == CATEGORY)

existing = {q['id'] for t in ('easy', 'medium', 'hard') for q in cat[t]}
missing = sorted({im.split('/', 1)[1] + '.webp' for q in questions for im in q['imgs']
                  if not os.path.exists(os.path.join(IMG, im.split('/', 1)[1] + '.webp'))})
if missing:
    sys.exit('missing image files under %s: %s' % (IMG, ', '.join(missing)))

added = 0
for q in questions:
    if q['id'] in existing:
        continue
    cat[tiers[q['id']]].append(q)
    added += 1

with open(BANK, 'w', encoding='utf-8') as fh:
    json.dump(bank, fh, ensure_ascii=False, indent=1)
    fh.write('\n')
counts = {t: len(cat[t]) for t in ('easy', 'medium', 'hard')}
print('added %d questions, skipped %d already present' % (added, len(questions) - added))
print('صور وكلمة now:', counts, 'total', sum(counts.values()))
