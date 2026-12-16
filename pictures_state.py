"""Shared state checks for the صور وكلمة migration steps.

Every step refuses rather than writing when the bank is not in the state it
expects, so a partial run cannot leave a file that looks fine and is wrong.
"""
import json
import os
import sys

BANK = 'assets/bank/bank.json'
CATEGORY = 'صور وكلمة'
TIERS = ('easy', 'medium', 'hard')
IMG = 'assets/bank/img/rb'

# Every row the batches add. Their presence is what tells a later step that
# the merges really ran, so step 3 cannot remove three rows from a bank that
# never got the batches and call that success.
BATCH_IDS = ['c15-%04d' % i for i in range(45, 90)]


def load():
    if not os.path.exists(BANK):
        sys.exit('run me from the repository root (assets/bank/bank.json not found)')
    bank = json.load(open(BANK, encoding='utf-8'))
    cat = next((c for c in bank['cats'] if c['name'] == CATEGORY), None)
    if cat is None:
        sys.exit('REFUSED, nothing written: %s is not in %s' % (CATEGORY, BANK))
    return bank, cat


def rows(cat):
    return [(t, q) for t in TIERS for q in cat[t]]


def find(cat, qid):
    for t, q in rows(cat):
        if q['id'] == qid:
            return t, q
    return None, None


def counts(cat):
    return {t: len(cat[t]) for t in TIERS}


def total(cat):
    return sum(counts(cat).values())


def require_merged(cat):
    """Refuse unless both batches are already in the file."""
    have = {q['id'] for t, q in rows(cat)}
    missing = [i for i in BATCH_IDS if i not in have]
    if missing:
        sys.exit('REFUSED, nothing written: the batches are not merged in this file '
                 '(%d of %d batch rows missing, first %s). Run the merge steps first '
                 '(merge_batch1.py through merge_batch4.py), or use apply_pictures.py.'
                 % (len(missing), len(BATCH_IDS), missing[0]))


def save(bank):
    with open(BANK, 'w', encoding='utf-8') as fh:
        json.dump(bank, fh, ensure_ascii=False, indent=1)
        fh.write('\n')
