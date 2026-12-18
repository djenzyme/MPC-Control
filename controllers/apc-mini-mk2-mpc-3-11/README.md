# APC mini mk2 for MPC 3.11 (unsigned version)

Use an Akai APC mini mk2 as a clip launcher and mixer for a standalone Akai MPC running
**MPC 3.11 or later**. It installs by copying a folder, with no computer link, SSH or signing,
because MPC 3.11 can load unverified controller scripts.

This is a separate script from the signed one in [`../apc-mini-mk2`](../apc-mini-mk2/README.md).
**Install only one of the two:** they use the same script name.

## Install

1. Download [`APC_mini_mk2_MPC_3.11.zip`](../../APC_mini_mk2_MPC_3.11.zip) and unzip it.
2. On the MPC, go to **Preferences > Enhancements** and turn on **Enable Enhancements**, then
   **Unverified Controller Scripts**.
3. Copy the `APC mini mk2` folder into `MPC Documents/Devices/` on the MPC's internal drive. Create
   `Devices` if it isn't there. If you are updating, replace the old files.
4. Turn **Unverified Controller Scripts** off and on again, or restart the MPC.
5. Plug in the APC. The pads flash white, then show the clips.

If all the pads go red, Clip Workflow is off. It comes with the MPC Pro Pack.

## Controls

| Control | Press | With Shift held |
|---|---|---|
| Pads | Launch the clip | Select the clip without launching it |
| Scene buttons | Launch the row | 1-5: choose the track button mode. 6 (Drum), 7 (Note): choose the pad mode. Bottom: stop all clips |
| Track buttons | Use the track button mode (**Select** at start-up) | 1-4: choose the fader mode. 5-8: move the 8x8 window |
| Faders 1-8 | Use the fader mode (**Volume** at start-up) | |
| Master fader | Main output volume | |

- **Track button modes:** Clip Stop, Solo, Mute, Rec Arm, Select.
- **Fader modes:** Volume, Pan, Send, Device. Press Shift + Send again to step through sends 1-4.
- **Device mode** controls the Q-Links. Press Shift + Device again to swap between 1-8 and 9-16.
  With Shift held, the button is solid for 1-8 and flashes for 9-16.
- Hold Shift to see which modes are in use.

## Pad modes

The faders, scene buttons and track buttons keep working in every pad mode.

**Drum mode** (Shift + Drum, again to return to clips) plays the MPC's pads, lit in their colours.
It follows the scale and key set in the MPC's Pad Perform. Shift + up/down steps through three
layouts:

| Layout | Pads |
|---|---|
| Banks E-H | All 64 |
| Banks A-D (where it starts) | All 64 |
| MPC pads (4x4) | Bottom left 16, following the pad bank selected on the MPC |

On the full grid, A or E is bottom left, B or F bottom right, C or G top left, D or H top right. In
drum mode, Shift + left/right still moves across the tracks.

**Note mode** (Shift + Note, again to return to clips) is the APC's own. It sends MIDI notes to the
current track, so it plays melodies on plugin and keygroup tracks and triggers pads on drum tracks.
Hold Shift + Note to set the scale, key and octave on the APC; it doesn't follow the MPC's. If it is
silent, turn on **Track** for `APC mini mk2 Notes` in **Preferences > MIDI/Sync**. Very high octaves
may trigger the scene or track buttons, because the APC uses the same note numbers for both.

## How the faders take over

- **Volume, Pan and the master fader use pickup.** The fader does nothing until it reaches the
  current value. The MPC's screen says which way to move it.
- **Send and Device use scaling.** The value moves at once from where it is, without jumping, and
  meets the fader at the top or bottom of its travel.

The APC's pads aren't velocity sensitive, and its faders aren't motorised.

## Credits

Based on **Dara Gallagher's** [`mpc_tools`](https://github.com/daragallagher/mpc_tools) (MIT).
The drum and note modes follow those in this project's signed script.
See [`LICENSE.txt`](LICENSE.txt). Not made or endorsed by Akai Professional.
