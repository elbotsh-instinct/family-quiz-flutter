# Picture payload

One run, from the repo root with these files beside it and `img/` already copied
into `assets/bank/img/rb/`:

    python3 apply_pictures.py

It took صور وكلمة from 44 rows to 74 on 2026-12-16: merge batch 1, merge batch 2,
remove the three broken rows, swap the coffee cup for a thermometer in c15-0018,
rename «عين السخنة» to «العين السخنة». Each step refuses rather than half-runs if
the bank is not the one it expects, and re-running is a no-op. The reasoning
behind every tile decision is in `docs/picture-category-audit.md`.

`apply_pictures.py` runs the five in order and requires 74 rows at the end. The
five can still be run one at a time, which is how the hazard below was found.

Keep the guards if you reuse this: the steps share `pictures_state.py`, which
refuses when the 33 batch rows are absent, so a step cannot act on a bank that
never got the batches.
