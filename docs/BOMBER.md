# Suicide bomber (TIF 0.38.87)

User, 2026-11-28: "build bmr as an insurgent suicide bomber", holding the SandSWEP throwables IED detonator phone, the
Nokia 3310 ringtone "when they approach and get ready to det ... make em blow up near the end. shooting will kill
normally", with a second phone ring as an alternate.

Status: built 0.38.87, reworked 0.38.88 after the first look in game (see STATUS.md); 0.38.88 not yet seen in game.

## What it does

- Spawn: NPC tab, "TIF - Insurgents" > "Suicide Bomber" (only guerrilla-style factions list it). Survival: one at most
  per squad from wave 7 (weight 1 of 12), guerrilla factions only. Other squads don't roll it.
- No spot / startle reactions, no activities (PassiveMW off for him).
- He never shows or uses a gun. The IED phone is in his right hand from spawn. Calm and standing he plays MW19's
  bomber phone idle (`mwbm_idle`); calm walking uses the normal patrol walk.
- Alerted or engaged with a live target: he drops cover and prone and sprints straight at it, right arm raised with the
  phone (`mwbm_charge1-3`, ~195-205 u/s), at full speed from the first step. Straight line whenever the ground to the
  target is clear and flat (hull + floor checks every 0.25 s); otherwise the navmesh path without the usual
  exposure / fire-lane detours. No squad leash and no formation spread while charging.
- The ring: each bomber picks one of two at spawn.
  - Nokia 3310 (3.06 s, silences trimmed): starts ~640 u out, blast at 2.85 s.
  - IED drone ring (0.96 s): starts ~240 u out, blast at 0.86 s.
  Ring distance = blast time x 200 u/s + 70, so he reaches you as it ends.
- Close to the target late in the ring he plays one of MW19's four bomber "arrivals" (`mwbm_arrive1-4`, a lunge), picked
  so its own `explode` notetrack lands on the blast time. Otherwise he blows mid-run.
- Blast: HL2 explosion + mega-bomb effect, scorch decal, screen shake, util.BlastDamage (260 dmg, 420 radius; it hurts
  everyone, his own side included). No body: one of `models/Gibs/Fast_Zombie_Torso.mdl` / `models/Zombie/Classic_legs.mdl`
  is thrown out of the blast with a blood burst.
- Shot or killed before the blast: the ring stops and he dies like anyone else. No dead-man switch.
- Hit while charging: arm-raised running pains by hit region (head / torso / legs). Killed while charging: MW19 bomber
  run deaths (`mwd_bomber_any_1-5`).
- Loses his target for 14 s before ringing: stands down (phone idle again).

## Settings

| cvar | default | |
|---|---|---|
| `tif_bomber` | 1 | 0 = bombers don't charge (they stay unarmed) |
| `tif_bomber_damage` | 260 | blast damage at the centre |
| `tif_bomber_radius` | 420 | blast radius |
| `tif_bomber_phone_grip` (client) | `4.10 -1.97 -1.51 43.6 -166.6 -152.4` | phone on the right hand, fitted from SandSWEP's viewmodel grip |

## Files

- `addon/lua/tif/tactics/sv_bomber.lua` (TIF.Bomber: Think, Detonate, Pain, DeathSituation; numbers at the top)
- `addon/lua/tif/npc/cl_bomber.lua` (phone as a carried prop through TIF.Props, NW2 `tif_bomber_phone`; legs, NW2 int
  `tif_bomber`: 1 armed, 2 charging)
- `addon/sound/tif/bomber/ringtone.wav`, `ringtone2.wav` (sources in K:\illegalgames\TLOU, cut with ffmpeg)
- `addon/models/tif_mw/props/ied_phone.mdl`, `addon/materials/tif_mw/props/ied_phone*`: built by
  `tools/props/phone_build.py` from SandSWEP's `v_sand_ieddet.mdl` (viewmodel only; the phone mesh on b_wpn, 2,362
  triangles, recentred). Textures copied in so TIF doesn't need SandSWEP installed.
- Anims: `tools/anims/manifest.py` bomber_family -> `models/tif_mw/mw_male_bomber.mdl`. Rebuild:
  `python tif_mw_build.py manifest.py --compile --only "mwbm_*,mwd_bomber_*"`.
- Harness: `tools/harness/bomber.lua`.

## Clips (MW19 `bmr_com_*`, all type 3 with legs, triaged 2026-11-28)

| role | source |
|---|---|
| mwbm_charge1-3 | run_arm_raised_loop01-03 |
| mwbm_arrive1-4 | run_arrival_01-04 (explode at frame 22 / 14 / 9 / 10) |
| mwbm_idle | casual_idle_cp |
| mwbm_pain_head_1-2, _torso_1-4, _legs_1-3 | run_arm_raised_pain_* |
| mwd_bomber_any_1-5 | run_death01-05 |

Not used yet: the arm-raised run turns (`run_arm_raised_turn_*`), flashed-while-running, the 30 s casual idle.

## To check in game

1. Phone grip (thumb on the keys), calm and raised.
2. Ring timing against the blast for both rings, and the arrival lunge lining up.
3. The bomber's arms in the calm walk with no gun.
4. Blast size and damage vs his own squad.
