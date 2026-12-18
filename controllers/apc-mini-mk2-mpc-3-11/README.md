# APC mini mk2 for MPC 3.11: user guide

**Version 1.0** · [Download](../../APC_mini_mk2_MPC_3.11_v1.0.zip) · [What changed](CHANGELOG.md)

Use an Akai APC mini mk2 as a clip launcher, mixer, 64-pad drum grid and transport controller for a
standalone Akai MPC running **MPC 3.11 or later**. You install it by copying a folder: no computer
link, SSH or signing.

**Contents:** [Install](#install) · [The controls at a glance](#the-controls-at-a-glance) ·
[Clips](#clips) · [Drum mode](#drum-mode) · [Transport page](#transport-page) ·
[Track buttons](#track-buttons) · [Faders](#faders) · [Quick recipes](#quick-recipes) ·
[Troubleshooting](#troubleshooting) · [Limits](#limits) · [Credits](#credits)

## Install

You need MPC 3.11 or later, an APC mini **mk2** (not the original APC mini), and the MPC's Clip
Workflow, which comes with the MPC Pro Pack.

1. Download [`APC_mini_mk2_MPC_3.11_v1.0.zip`](../../APC_mini_mk2_MPC_3.11_v1.0.zip) and unzip it.
2. On the MPC, go to **Preferences > Enhancements**. Turn on **Enable Enhancements**, then
   **Unverified Controller Scripts**.
3. Copy the `APC mini mk2` folder into `MPC Documents/Devices/` on the MPC's internal drive, which
   the browser calls "User". Create `Devices` if it isn't there. A USB stick and the MPC's own file
   browser will do.
4. Turn **Unverified Controller Scripts** off and on again, or restart the MPC.
5. Plug the APC into the MPC's USB host port. The pads flash white for a second, then show your
   clips, and the MPC's screen says "APC mini mk2 v1.0 connected".

**To update,** replace the files in the same folder, then repeat step 4. **To uninstall,** delete the
folder.

This is a separate script from the signed one in [`../apc-mini-mk2`](../apc-mini-mk2/README.md).
**Install only one of the two:** they use the same script name.

## The controls at a glance

```
 +-------------------------------+
 |                               |  Clip Stop      <- scene buttons 1-8,
 |                               |  Solo              top to bottom
 |                               |  Mute
 |           8 x 8 pads          |  Rec Arm
 |                               |  Select
 |                               |  Drum
 |                               |  Note
 |                               |  Stop All Clips
 +-------------------------------+
  Vol Pan Send Device  ▲  ▼  ◀  ▶   Shift         <- track buttons 1-8
   |   |   |   |   |   |   |   |     |
              faders 1-8           master
```

The names printed on the buttons are what they do **with Shift held**:

| Control | On its own | With Shift held |
|---|---|---|
| Pads | Launch clips, play drums or press transport pads, depending on the page | Clips: select without launching. Transport page: show the pad's name |
| Scene buttons 1-5 | Launch that row of clips | Choose what the track buttons do |
| Scene button 6 (Drum) | Launch that row | [Drum mode](#drum-mode) on or off |
| Scene button 7 (Note) | Launch that row | [Transport page](#transport-page) on or off |
| Scene button 8 | Launch that row | Stop all clips |
| Track buttons 1-4 | Act on the track above | Choose what the faders do |
| Track buttons 5-8 | Act on the track above | Move the 8x8 window (▲ ▼ ◀ ▶) |
| Faders 1-8 | Control the track above, or a Q-Link | |
| Master fader | Main output volume | |

**Hold Shift at any time to see where you are.** The lit buttons show the current fader mode, track
button mode and page, and which way the window can still move. Most changes also show a message on
the MPC's screen.

It always starts on the clips page, with the track buttons on **Select** and the faders on
**Volume**.

## Clips

The pads are a window onto the MPC's clip matrix: columns are tracks, rows are scenes.

- **Press a pad** to launch that clip. It also becomes the selected clip on the MPC.
- **Shift + pad** selects the clip without launching it.
- **Press a scene button** to launch the whole row.
- **Shift + Stop All Clips** stops everything.
- **Shift + ▲ ▼ ◀ ▶** moves the window one row or track at a time, if your project is bigger than
  8x8. The faders and track buttons move with it.

| Pad light | Meaning |
|---|---|
| Dark | Empty |
| Steady, in the clip's colour | Ready (white if the clip has no colour) |
| Blinking green | About to play |
| Pulsing green | Playing |
| Fast blinking green | About to stop |
| The same in red | Recording |
| The same in orange | Overdubbing |

A scene button is lit while its row plays, and blinks when it is about to start or stop.

## Drum mode

**Shift + Drum** turns it on, and the same again returns to clips. The pads play the MPC's own pads,
lit in the MPC's colours, on whichever track is selected. They follow the scale and key you set in
the MPC's **Pad Perform**, so this is also how you play melodic tracks.

**Shift + ▲ / ▼** steps through three layouts:

| Layout | What you get |
|---|---|
| Banks E-H (top) | All 64 pads |
| Banks A-D (where it starts) | All 64 pads |
| MPC pads 4x4 (bottom) | The bottom left 16 pads, following the bank selected on the MPC |

On the full grid, each bank is a 4x4 block:

| | Left | Right |
|---|---|---|
| **Top** | C (or G) | D (or H) |
| **Bottom** | A (or E) | B (or F) |

Shift + ◀ / ▶ still moves across the tracks, for the faders and track buttons. To move the window up
or down, go back to the clips page.

## Transport page

**Shift + Note** turns it on, and the same again returns to clips. The bottom four rows of pads
become buttons, laid out like this on the APC:

| Row | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |
|---|---|---|---|---|---|---|---|---|
| **4th from bottom** | 4/4 | 1/4 | 1/8 | 1/16 | 1/32 | 1/64 | | Triplet |
| **3rd** | Metronome | Count-in | Loop | Quantise | Automation | | | |
| **2nd** | Undo | Redo | | Tap tempo | Tempo -10 | Tempo -1 | Tempo +1 | Tempo +10 |
| **Bottom** | Record | Overdub | Stop | Play | Play from start | | Back 1 bar | Forward 1 bar |

**Forgotten what a pad does?** Hold Shift and press it: the MPC's screen shows its name and nothing
else happens. Tap tempo is the exception, as it always taps.

- **Record and Overdub** (red, orange) arm first. Recording starts when you press Play or Play from
  start. Press the pad again to turn recording off. It blinks while armed and pulses while
  recording.
- **Play** (green) pulses while playing. Pressing it again stops.
- **Undo and Redo** (pink) are bright when there is something to undo or redo.
- **Tempo** (yellow): tap it in, or change it in steps of 1 or 10 BPM.
- **Metronome, Count-in, Loop and Quantise** are bright white when on and dim when off.
- **Automation** steps through the MPC's global automation modes: green is Read, red is Write, dim is
  Off.
- **Quantise value** (blue): the bright pad is the current value, in the same order as the MPC's TC
  list. **Triplet** stays on as you change values. The MPC doesn't let scripts set a 4/4 triplet, so
  choosing 4/4 turns Triplet off. You can still set it on the MPC, and the APC will show it.

The lights follow changes you make on the MPC too.

## Track buttons

**Shift + scene button 1-5** chooses what the eight track buttons do. They work the same on every
page.

| Mode | Pressing a track button | Lit when |
|---|---|---|
| Clip Stop | Stops the clips on that track | A clip is playing or recording. Blinks when about to change |
| Solo | Turns solo on or off | The track is soloed |
| Mute | Turns mute on or off | The track is muted |
| Rec Arm | Turns record arm on or off | The track is armed |
| **Select** (at start-up) | Makes it the MPC's current track | It is the current track |

## Faders

**Shift + track button 1-4** chooses what faders 1-8 do. They work the same on every page. The master
fader always controls the main output volume.

| Mode | Faders 1-8 control | Press Shift + the button again |
|---|---|---|
| **Volume** (at start-up) | Track volume | |
| Pan | Track pan. The middle of the fader is centre | |
| Send | One send on each track | Next send: 1, 2, 3, 4, then 1 |
| Device | The MPC's Q-Links | Swaps Q-Links 1-8 and 9-16. With Shift held, the button is solid for 1-8 and flashes for 9-16 |

What the Q-Links control is chosen on the MPC, as usual.

### Why a fader can seem to do nothing

The APC's faders have no motors, so a fader is often not where the MPC's value is. To stop values
jumping, the script uses one of two methods:

- **Pickup: Volume, Pan and the master fader.** The fader does nothing until it reaches the MPC's
  current value, then takes over. The MPC's screen tells you which way to move it.
- **Scaling: Send and Device.** The value moves straight away from where it is, faster or slower than
  the fader, so that both reach the top or bottom together. After that they move as one.

With scaling, the very first movement of a fader after start-up may do nothing, because the script
has to see where the fader is.

## Quick recipes

**Record a drum part**

1. Shift + Select, then press a track button to choose your drum track.
2. Shift + Note. Turn on Metronome and Count-in if you want them, then press Record.
3. Press Play from start, then Shift + Drum to switch to the drum pads, and play.
4. Shift + Note, then press Stop. If you didn't like it, press Undo.

Turn on Count-in, or press Play only when you're ready: recording starts while you are still on the
transport page.

**Play a melody in key**

1. Set the scale and key in **Pad Perform** on the MPC.
2. Select a plugin or keygroup track.
3. Shift + Drum, and play.

**Mix a set of clips**

1. Stay on the clips page. Shift + Mute makes the track buttons mutes.
2. Ride the faders on Volume. Shift + Send for effects, Shift + Volume to go back.

## Troubleshooting

- **Nothing lights up.** Check that the folder is in `MPC Documents/Devices/` on the internal drive,
  that both `apcMiniMk2` files are in it, and that **Unverified Controller Scripts** is on. Turn that
  setting off and on again.
- **All the pads are red.** Clip Workflow is off or not available. It comes with the MPC Pro Pack,
  which activates when you sign in. Turn it on and restart.
- **A fader does nothing.** It is probably waiting to pick up. Move it through its whole travel once.
  Faders also do nothing in a column with no track.
- **The pads don't launch clips.** You are in drum mode or on the transport page. Hold Shift: if Drum
  or Note is lit, press that button to go back.
- **The lights look wrong.** Press and release Shift, which sends every light again.
- **It behaves like another version.** Make sure there is only one `apcMiniMk2` script in `Devices`.

## Limits

- The APC's pads aren't velocity sensitive, so drum hits are all the same strength.
- The APC's own Drum and Note modes aren't available while the script runs, because their buttons are
  used for the pages above.

## Credits

Based on **Dara Gallagher's** [`mpc_tools`](https://github.com/daragallagher/mpc_tools) (MIT). Drum
mode follows the one in this project's signed script. See [`LICENSE.txt`](LICENSE.txt). Not made or
endorsed by Akai Professional.
