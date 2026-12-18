# Recruit packs

Recruit packs are in the Polo Points Shop. They cost Polo Points and contain only recruits. Each
recruit is an ordinary recruiting signing: the pack uses the game's one currency, its recruit
generator, its four signings a season and its Incoming Recruits list. There is no second
currency, no separate inventory, no cosmetics and no real-money purchase.

## The packs

| Pack | Price | Recruits | Chance of a star on each tap (1>2, 2>3, 3>4, 4>5) |
| --- | --- | --- | --- |
| Rookie | 40 PP | 1 | 65%, 35%, 15%, 5% |
| Pro | 100 PP | 2 | 80%, 55%, 25%, 10% |
| Elite | 180 PP | 3 | 100%, 80%, 50%, 20% |

Every number lives in `game/src/data/pack_data.gd`. The store reads them from there, so the odds
on screen are always the odds the game uses.

Each recruit's card starts at **1 star** and gets **4 upgrade taps**. Each tap can add one star and
never removes one, up to a maximum of **5 stars**.

A card's final rating is the recruit's own current stars, in whole stars:

| Card rating | Recruit's current stars |
| --- | --- |
| 1 star | 1.5 |
| 2 stars | 2.0 or 2.5 |
| 3 stars | 3.0 or 3.5 |
| 4 stars | 4.0 or 4.5 |
| 5 stars | 5.0 |

The recruit is made by the recruiting market's own generator within that range. Nothing extra is
added to him.

**Note:** a 5.0-star recruit is the packs' one exclusive. The market never offers one.

Every card's stars are gold at every rating; colour never marks a recruit's quality. A better
result shows in how its stars arrive: each level's animation and sound is bigger than the one
before, and five stars gets its own reveal.

The store shows each pack's **exact** chance of each final rating (`RecruitPacks.final_odds`) next
to the per-tap chances. GUT tests check those odds by simulation (200,000 upgrade rolls per pack, and whole packs bought end to end).

## Flow

1. **Hub → shop → RECRUIT PACKS tab.** The hub's cart opens the Polo Points Shop
   (`src/ui/screens/store.gd`). The RECRUIT PACKS tab, `PackShop` in `src/ui/packs/pack_shop.gd`,
   shows:
   - the three packs on a shelf
   - the chosen pack's odds
   - the signings it uses and next season's roster
   - BUY, or the reason it can't be bought
2. **BUY → confirm → BUY AND OPEN.** The confirm dialog repeats the price, the signings used and any
   roster cut it will mean. Its buttons ignore presses for 0.35 s, so a double-click on BUY can't
   confirm the purchase.
3. **Purchase** (`RecruitPacks.purchase`), as one step before any animation. It:
   - rolls every upgrade result
   - makes the recruits
   - spends the coins: the dynasty's own first, then the shared vault
   - signs the recruits into Incoming Recruits
   - records the opening, and saves
4. **Opening** (`src/ui/screens/pack_open.gd`, which hosts `PackOpening`):
   - The pack comes in; swipe across its top, or tap it, to tear it.
   - The cards rise. Each card takes 4 upgrade taps, then the recruit is revealed.
   - REVEAL NOW finishes the current card, REVEAL ALL finishes every card, and SKIP jumps to the
     summary. Back does the same as SKIP.
   - Reduce Motion is respected.
   - Each tap only *shows* a result recorded at purchase. Tapping faster or slower can't change
     the outcome.
5. **Summary** (the recruits signed, signings and projected roster):
   - VIEW RECRUITS goes to Recruiting → Incoming.
   - MANAGE TEAM goes to Roster.
   - OPEN ANOTHER returns to the shop on the same pack.
   - BACK TO STORE returns to the shop.
6. **After the season** the recruits join the roster as freshmen with everyone else's signings. If
   the roster is over its cap, the game's own roster cuts follow.

## Rules that protect progress

- **One purchase per confirmation.** Each confirmation carries a request id, and the career
  remembers recent ids (`Career.pack_reqs`). A repeated id returns the same opening and charges
  nothing.
- **No negative balance.** The purchase is refused unless the full price can be paid.
- **Signings.** A pack needs a free signing for each recruit (`Recruiting.SIGN_MAX`, 4 a season),
  and can't be bought during roster cuts.
- **Interrupted openings.** If the game is closed mid-opening, the recruits are already signed and
  saved. The shop shows an UNOPENED strip with OPEN IT, and the opening resumes with the same
  results.
- **A purchase whose save fails** is warned about. The shared-vault part of the price is a
  journaled debit, which `Store.reconcile_career` refunds if the career never saved.
- **Old saves** load without pack data; `Career.from_dict` fills in the defaults.

## Files

| What | Where |
| --- | --- |
| Numbers | `game/src/data/pack_data.gd` |
| Purchase, odds, openings | `game/src/core/recruit_packs.gd` |
| Shop tab | `game/src/ui/packs/pack_shop.gd`, `game/src/ui/screens/store.gd` |
| Opening screen | `game/src/ui/screens/pack_open.gd` |
| Opening sequence, cards, effects | `game/src/ui/packs/` |
| Art | `game/assets/packs/` (made by `tools/art/make_recruit_packs.py` and `tools/art/make_star_fx.py`) |
| Sounds | `game/assets/audio/pk_*.wav`, `rv_*.wav`, `st_*.wav` (made by `tools/gen_audio.py`) |
| Sandbox demos | `game/sandbox/packs/` (never exported) |

## Tests

GUT tests, run with `$GODOT_BIN --headless --path game -s addons/gut/gut_cmdln.gd`:

| Test file | What it covers |
| --- | --- |
| `tests/gut/unit/test_recruit_packs.gd` | prices, the purchase, repeated requests, too few coins, spending order, refunds, saves, old saves and statistical odds |
| `tests/gut/integration/test_recruit_packs_disk.gd` | real saves in a sandbox folder, interrupted openings and refunds |
| `tests/gut/integration/test_pack_opening_taps.gd` | taps shown in order, fast tapping, SKIP, REVEAL ALL and resume |
| `tests/gut/integration/test_pack_store_flow.gd` | the shop tab, BUY, the opening screen, each summary button, unopened packs and double clicks |
| `tests/gut/integration/test_recruit_packs_season.gd` | the recruits join as freshmen after a whole season; cuts; packs work again in the next season |

To print the market value of each rating and each pack's expected value against its price, run:

```
$GODOT_BIN --headless --path game -s addons/gut/gut_cmdln.gd -gtest=res://tests/gut/measure/measure_pack_economy.gd
```
