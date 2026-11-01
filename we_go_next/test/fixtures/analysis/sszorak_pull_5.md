The first thing that went wrong was **Kahnu (Balance Druid) dying at 2:35**. They had taken steady damage for about 10 seconds, then a raid-wide **Mutilate** finished them. I can't tell you yet *why* the pull wiped, because the fight lasted about 4 more minutes after that.

**What happened, in order**

1. **2:35, Kahnu dies.** This is the earliest death in the pull [Sszorak pull 5, 2:35, wipe_cause]. In the 10 seconds before it, Kahnu took:
   - three Viscous Cyst ticks of about 31k each (2:26–2:28)
   - Ula'tek's Presence ticks of about 50k every 2 seconds (2:26–2:34) [Sszorak pull 5, 2:26–2:35, deaths]
   
   Then Mutilate hit them for 471,786, which was 15,359 more than they had left [Sszorak pull 5, 2:35, deaths].
2. **Mutilate hits the whole raid, and the second one was much bigger.** At 2:26 it hit almost everyone for about 120k–240k. At 2:35 the hits I could see were about 410k–476k: Wispless 413k, Belprie 407k, Creepitout 476k, Kahnu 472k [Sszorak pull 5, 2:26 and 2:35, log_events]. I only saw some of the 2:35 hits because there were more pages I didn't load, so I can't say whether it was bigger for everyone.
3. **No defensive seen from Kahnu.** The death summary shows no defensives or externals in the window [Sszorak pull 5, 2:35, deaths]. Their own casts from 2:20 to about 2:32 show Dash, a shift into Cat Form and back to Moonkin, and damage spells, but no defensive [Sszorak pull 5, 2:20–2:32, log_events]. I didn't load the last few seconds (about 2:32–2:35), so this isn't proof none was used. I also can't tell whether one was ready.
4. **2:51, Mädz (Survival Hunter) dies to Tempest.** They took five Tempest hits of about 152k each in about one second, then a 253k one [Sszorak pull 5, 2:50–2:51, deaths]. The data marks Tempest as avoidable [Sszorak pull 5, 2:51, wipe_cause].
5. **3:16, Felthuzad dies.** The killing blow is listed as their own Fel Armor, which probably means the real cause isn't recorded properly. I didn't check this one [Sszorak pull 5, 3:16, wipe_cause].

**What this doesn't prove**
- **Not a confirmed cause.** The pull lasted 6:51, so these deaths came 3½–4 minutes before the end. They're the first losses, not proof of what ended the pull.
- **Tempest failure counts aren't useful here.** All 19 players listed have Tempest failures, from 4 (Frostygnome) to 32 (Wispless) [Sszorak pull 5, failures]. The list also continues onto a page I didn't load. So these counts don't point to any one player.
- **Inference:** I think the bigger second Mutilate plus constant Ula'tek's Presence damage put people near death, and Kahnu was the first without enough health or a defensive. I can't tell from this data why the second Mutilate hit harder, for example whether it stacks.

**To settle it**
- Load the rest of the 2:35 Mutilate hits and Kahnu's events from 2:32–2:35.
- Look at the deaths after 3:16 to see what actually ended the pull.
- Compare health and healing going into the 2:35 Mutilate against pull 7, which reached 3:25.

**Possible change (if the above holds up):** plan a raid cooldown or personal defensives for the second Mutilate around 2:35, and dodge Tempest.
