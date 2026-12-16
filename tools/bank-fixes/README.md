# Bank text fixes

    python3 tools/bank-fixes/fix-place-names.py            # dry run, prints the lines
    python3 tools/bank-fixes/fix-place-names.py --apply    # writes

Nine substrings in two rows outside the picture category: in c02-0300 «بحرين» to
«البحرين» and «أوال» to «بوبيان» (two of its four options named the same island,
so the row is now a question rather than a giveaway), and «إستانبول» to
«إسطنبول» seven times in c09-0214. It edits the file
as text so the 68k-line bank is not re-serialised, refuses if either row is
missing or holds a string it does not expect, exits 2 with nothing written on anything else, and is a no-op on a second
run. Run it after the picture payload, and on the bank that payload leaves
behind rather than on one already fixed.
