# Cat Ideas

Brainstorming doc for new cats in CatGame.

---

## My Ideas

### Stonk Cat
- Starts at **+2 Cash**, then increases or decreases by **1** every time you let another cat into the house.
- Likely bounded to **+5 / -5**, though some more extreme randomness would be funny.
- **Bonus idea:** Sometimes becomes **WSB Cat** and just loses a ton of money.
- *Existing assets in repo:* `sprites/cats/stonk_cat.png`, placeholder `cats/stonk_cat.tres`.

### Gambler Cat
- Active ability that **rolls dice** with a mix of good and bad outcomes.
- Roll ideas so far:
  - Randomly kick a cat out of your tree
  - +1 Noise
  - Jackpot — get a bunch of money
  - Additional rolls TBD

---

## AI Ideas

### AI Expansions on Your Ideas
- **Stonk Cat:**
  - On each cat entrance after Stonk Cat, 50/50 tick +1/-1 within `[-5, +5]`, plus a ~10% market event: **To the Moon** (+3 Cash, breaking cap up to +$8) or **WSB / Rug Pull** (-4 Cash, crashing down to -$6 with a WSB overlay/sound).
  - Natural synergies: **Boot** / **Teleport** to panic-sell after a crash; **Photographer Cat** to double-score at a peak.
- **Gambler Cat (example d6 table):**
  1. **Snake Eyes:** +1 Noise for the day.
  2. **Kicked Out:** Randomly boots another cat from the tree (or itself if alone).
  3. **House Cut:** -$2 Cash for the day.
  4. **Double Down:** Immediately lets the next cat in and scores it (like Bug Catcher).
  5. **Hot Streak:** +4 Popularity (or permanently buffs a random cat on the tree +1 Pop).
  6. **Jackpot:** +$6 Cash.

### Ideas Using Unused Sprites Already in `sprites/cats/`
- **Pirate Cat (`pirate_cat.png`) — *Walk the Plank*:** Targeted active ability that boots a cat from the house and plunders **+$3 Cash** (optional downside: +1 Noise or -1 Pop).
- **Angel Cat (`angel_cat.png`) — *Guardian Angel*:** Raises the Noise bust limit from **3 to 4** while on the tree, or auto-silences the 3rd Noise cat and ascends (leaves the tree).
- **Introvert Cat (`introvert_cat.png`) — *Small Party Payoff*:** Starts at **+5 Pop**, loses **-1 Pop for each other cat** on the tree (min 0). Rewards stopping early.
- **Gift Cat (`gift_cat.png`) — *Mystery Box*:** Active ability that unwraps into a random effect for the day (e.g., transforms into a random shop cat or grants a random Pop/Cash/refresh bonus).
- **Persian Cat (`persian.png`) — *Rich Cat*:** Passive **+1 Pop for every $5 Cash** you currently hold (rewards banking cash instead of spending immediately).
- **Kirby Cat (`kirby_cat.png`, unfinished `cats/kirby_cat.gd`) — *Copycat*:** Targeted active ability to copy another cat's stats and/or ability for the day.

### New Mechanic Archetypes
- **Black Hole / Shredder Cat — *Deck Thinning*:** Targeted active ability (high cost or -$3 Cash) to permanently remove a cat from your deck for the rest of the run.
- **Zoomies Cat — *High-Noise Greed*:** Enters with **+1 Noise**, and gains **+2 Pop** for the day every time you open the door after it enters.
- **Influencer / Streamer Cat — *Tower-Position Combo*:** Passively doubles the Popularity of the cat directly below (or above) it on the cat tower.
- **Loaf / Chonky Cat — *2-Slot Blocker*:** Takes up **2 tower slots** (overflows if only 1 slot remains) in exchange for strong cheap stats (e.g., +6 Pop, +2 Cash).
- **Zen Cat — *Negative-Stat Eraser*:** Passively cancels all negative Cash and negative Popularity from cats in the house today (combos with Chef, Clown, Thief, Meowth, and crashed Stonk Cat).
- **Tax Collector / Venture Cat — *Cash → Pop Converter*:** Active ability to spend **-$3 Cash** for **+6 Popularity**.
- **Siamese / Mirror Cat — *Temp Clone*:** Expensive targeted active ability that summons a temporary copy of another cat in the house into an open tower slot for the day (clutch potential for hitting 4 Star Cats).
- **Time-Travel Cat — *Undo*:** Sends the most recently admitted cat back outside (or auto-triggers once per day to undo a bad draw).
- **Vampire Cat — *Sacrifice Scaling*:** Targeted active ability that boots another cat from the house and permanently gains **+1 Pop** (or scores the booted cat before kicking it out).
