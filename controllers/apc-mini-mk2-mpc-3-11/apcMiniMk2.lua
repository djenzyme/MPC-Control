-----------------------------------------------------------------------------------------------
-- apcMiniMk2.lua: Akai APC mini mk2 as an 8x8 clip launcher for the MPC clip matrix.
--
-- LEDs are driven by MPC state (property listeners) not by button presses.
-- A press calls the MPC; the MPC changes clip state; the listener repaints the pad.
--
-- The 8x8 pads are a WINDOW onto the MPC clip matrix, which can be larger in both dimensions.
-- Shift + the four arrow buttons (track buttons 5-8) move that window around the whole matrix.
--
-- Version 1.0 (github.com/djenzyme/MPC-Control)
--
-- Updated for MPC 3.11: no checksum (load it with the Unverified Controller Scripts
-- enhancement), HandleMIDISysex added, on-screen messages on connect.
--
-- Surface (MIDI layout from Akai's protocol doc):
--   grid 8x8          notes 0-63, note = col + row*8, row 0 = BOTTOM  -> launch clip in window
--   scene buttons     notes 112-119, top to bottom                    -> launch scene (window row)
--   track buttons 1-8 notes 100-107, under columns 1-8                -> act on that track; what
--                     they do is the button mode: Clip Stop, Solo, Mute, Rec Arm or Select (default)
--   shift             note 122; while held, the buttons light to show the modes in use
--     shift + track 1-4 (Volume, Pan, Send, Device)                   -> fader mode; Send again
--                     steps through sends 1-4, Device again swaps Q-Links 1-8 and 9-16
--     shift + scene 1-5 (Clip Stop, Solo, Mute, Rec Arm, Select)      -> track button mode
--     shift + track 5-8 (the arrows)                                  -> move the window by 1
--     shift + scene 6 (Drum)                                          -> drum mode on/off: the grid
--                     plays the MPC's pads. In drum mode shift + up/down changes the layout:
--                     the MPC's own 16 pads on the bottom left 4x4, banks A-D, or banks E-H
--     shift + scene 7 (Note)                                          -> transport page on/off: the
--                     grid becomes transport, undo, tempo and quantise buttons (see transportPads).
--                     There shift + pad shows the pad's name on the MPC without pressing it
--     shift + scene 8 (stop all clips)                                -> stop all clips
--     shift + pad                                                     -> select clip, no launch
--   faders 0-7       CC 48-55                                         -> volume, pan or send of the
--                    track in that column, or 8 Q-Links in Device mode
--   master fader     CC 56                                            -> main output volume
--   Faders use pickup: a fader does nothing until it reaches the current value, so nothing jumps.
--   Send and Device modes use scaling instead: the value moves at once, from its own value, and meets the
--   fader at the end of its travel.
-----------------------------------------------------------------------------------------------

local version = "1.0";
local deviceName = "apcMiniMk2"; -- must match the file name; the MPC exposes the table apcMiniMk2
local controlPortIndex = 0;      -- order of output= lines in apcMiniMk2.ini

local cols, rows = 8, 8;
local trackButtonBase, sceneButtonBase, shiftNote = 100, 112, 122;
local faderCCBase = 48;          -- faders 0-7 = CC 48-55
local masterFader = 8;           -- fader index of the master fader (CC 56)
local SCENE_STOP_ALL = 7;

-- With Shift, the four arrow buttons move the window. Keys are the track-button index (0-7, i.e.
-- note - trackButtonBase); the value is the direction. Notes 104-107 sit under columns 5-8 and
-- are printed up, down, left, right (checked on the hardware).
local CURSOR = { [4] = "up", [5] = "down", [6] = "left", [7] = "right" };

-- Fader modes, by track-button index: Shift + track buttons 1-4, as printed on the APC.
local F = { volume = 0, pan = 1, send = 2, device = 3 };
local faderModeNames = { [0] = "Volume", "Pan", "Send", "Q-Links" };
local SEND_COUNT = 4;

-- Track button modes, by scene-button index: Shift + scene buttons 1-5, as printed on the APC.
-- Scene buttons 6-7 (Drum, Note) with Shift switch the pad mode; see HandleMIDISysex.
local B = { clipStop = 0, solo = 1, mute = 2, recArm = 3, select = 4 };
local buttonModeNames = { [0] = "Clip Stop", "Solo", "Mute", "Rec Arm", "Select" };
local buttonModeProperty = { [B.solo] = "Solo", [B.mute] = "Mute", [B.recArm] = "RecArm" };

-- Pad modes. (The drum mode follows the one in the MPC-Control project, MIT licence.)
local M = { clip = 0, drum = 1, transport = 2 };
local SCENE_DRUM, SCENE_TRANSPORT = 5, 6;

-- Drum layouts, stepped through with Shift + up/down. firstPad: the first of 64 pads counted across
-- all eight banks (0 = A01); each bank is a 4x4: bottom left, bottom right, top left, top right.
-- Without firstPad: the MPC's 16 physical pads, whatever they play, on the bottom left 4x4.
local drumLayouts = {
  { name = "MPC pads (4x4)", count = 16 },
  { name = "Banks A-D", count = 64, firstPad = 0 },
  { name = "Banks E-H", count = 64, firstPad = 64 },
};
local DRUM_LAYOUT_DEFAULT = 2;
-- Pad i of a layout (0 = its first pad) -> APC note. Pads count left to right from the bottom row.
local function drumPadNote(i)
  local bank, pad = i // 16, i % 16;
  return (bank % 2) * 4 + pad % 4 + ((bank // 2) * 4 + pad // 4) * cols;
end

-- Lighting behaviour = MIDI channel of the pad note on.
local L = { solid = 6, pulse4th = 9, blink16th = 12, blink8th = 13 };
local BTN_OFF, BTN_ON, BTN_BLINK = 0, 1, 2;

-- Clip states (order confirmed by the stock MPK script and mpc-3-ce's Gen1 enum).
local S = { NoSlot = 0, Empty = 1, Ready = 2, WillPlay = 3, Playing = 4, WillStopPlaying = 5,
            WillRecord = 6, Recording = 7, WillStopRecording = 8,
            WillOverdub = 9, Overdubbing = 10, WillStopOverdubbing = 11 };

-- Palette indices (Akai's velocity-to-colour chart) for the fixed state colours.
local P = { black = 0, white = 3, red = 5, orange = 9, green = 21 };

-- The MPC's 27 track/clip colours -> palette index. Taken from Akai's own mpkMiniMkIV.lua
-- (velocityForColour), whose MPK mini IV uses the same 128-colour palette as the APC mini mk2:
-- Akai's hand-picked LED match for each MPC colour. Colours outside this set get the nearest
-- palette colour (nearestPaletteVelocity).
local mpcColourVelocity = {
  [0xFFFFFF] = 2,  [0x00FF00] = 87, [0xFF0000] = 5,  [0xFF6D17] = 96, [0xFF4400] = 60,
  [0xFF8800] = 84, [0xECEC24] = 12, [0xFFD500] = 13, [0xE6FF00] = 109, [0xA2FF00] = 73,
  [0x55FF00] = 75, [0x11FF00] = 88, [0x00FF33] = 29, [0x00FF80] = 33, [0x00FFC4] = 32,
  [0x00F7FF] = 90, [0x00AAFF] = 78, [0x0066FF] = 91, [0xA2A9AD] = 3,  [0x0022FF] = 41,
  [0x5200FF] = 45, [0x6F00FF] = 49, [0xB200FF] = 48, [0xFF00FF] = 53, [0xFF00BB] = 56,
  [0xFF0077] = 57, [0x29B574] = 77 };
local unknownColoursLogged = {};

-- The APC's palette: velocity -> RGB (Akai's protocol doc).
local palette = { [0] =
  0x000000, 0x1E1E1E, 0x7F7F7F, 0xFFFFFF, 0xFF4C4C, 0xFF0000, 0x590000, 0x190000,  -- 0-7
  0xFFBD6C, 0xFF5400, 0x591D00, 0x271B00, 0xFFFF4C, 0xFFFF00, 0x595900, 0x191900,  -- 8-15
  0x88FF4C, 0x54FF00, 0x1D5900, 0x142B00, 0x4CFF4C, 0x00FF00, 0x005900, 0x001900,  -- 16-23
  0x4CFF5E, 0x00FF19, 0x00590D, 0x001902, 0x4CFF88, 0x00FF55, 0x00591D, 0x001F12,  -- 24-31
  0x4CFFB7, 0x00FF99, 0x005935, 0x001912, 0x4CC3FF, 0x00A9FF, 0x004152, 0x001019,  -- 32-39
  0x4C88FF, 0x0055FF, 0x001D59, 0x000819, 0x4C4CFF, 0x0000FF, 0x000059, 0x000019,  -- 40-47
  0x874CFF, 0x5400FF, 0x190064, 0x0F0030, 0xFF4CFF, 0xFF00FF, 0x590059, 0x190019,  -- 48-55
  0xFF4C87, 0xFF0054, 0x59001D, 0x220013, 0xFF1500, 0x993500, 0x795100, 0x436400,  -- 56-63
  0x033900, 0x005735, 0x00547F, 0x0000FF, 0x00454F, 0x2500CC, 0x7F7F7F, 0x202020,  -- 64-71
  0xFF0000, 0xBDFF2D, 0xAFED06, 0x64FF09, 0x108B00, 0x00FF87, 0x00A9FF, 0x002AFF,  -- 72-79
  0x3F00FF, 0x7A00FF, 0xB21A7D, 0x402100, 0xFF4A00, 0x88E106, 0x72FF15, 0x00FF00,  -- 80-87
  0x3BFF26, 0x59FF71, 0x38FFCC, 0x5B8AFF, 0x3151C6, 0x877FE9, 0xD31DFF, 0xFF005D,  -- 88-95
  0xFF7F00, 0xB9B000, 0x90FF00, 0x835D07, 0x392B00, 0x144C10, 0x0D5038, 0x15152A,  -- 96-103
  0x16205A, 0x693C1C, 0xA8000A, 0xDE513D, 0xD86A1C, 0xFFE126, 0x9EE12F, 0x67B50F,  -- 104-111
  0x1E1E30, 0xDCFF6B, 0x80FFBD, 0x9A99FF, 0x8E66FF, 0x404040, 0x757575, 0xE0FFFF,  -- 112-119
  0xA00000, 0x350000, 0x1AD000, 0x074200, 0xB9B000, 0x3F3100, 0xB35F00, 0x4B1502,  -- 120-127
};
local nearestCache = {};

-- The palette colour closest in hue to an RGB colour (not 0). The colour is first scaled up so
-- its brightest component is FF: brightness isn't easily discernable on the pads, so dark palette
-- entries (brightest component below 0x50) are skipped.
-- Distance: squared component differences, weighted 2:4:3 for R:G:B.
local function nearestPaletteVelocity(rgb)
  if nearestCache[rgb] then return nearestCache[rgb]; end
  local r, g, b = (rgb >> 16) & 0xFF, (rgb >> 8) & 0xFF, rgb & 0xFF;
  local top = math.max(r, g, b);
  r, g, b = r * 255 // top, g * 255 // top, b * 255 // top;
  local best, bestDistance = 3, nil;   -- white, if nothing qualifies
  for velocity = 1, 127 do
    local p = palette[velocity];
    local pr, pg, pb = (p >> 16) & 0xFF, (p >> 8) & 0xFF, p & 0xFF;
    if math.max(pr, pg, pb) >= 0x50 then
      local d = 2 * (r - pr) ^ 2 + 4 * (g - pg) ^ 2 + 3 * (b - pb) ^ 2;
      if bestDistance == nil or d < bestDistance then best, bestDistance = velocity, d; end
    end
  end
  nearestCache[rgb] = best;
  return best;
end

local sysexHeader = string.char(0x47, 0x7F, 0x4F);   -- Akai, device 7F, APC mini mk2
local introductionSysex = sysexHeader .. string.char(0x60, 0x00, 0x04, 0x00, 0x00, 0x02, 0x00);

-- Pad mode message: 62 00 01 <mode>, 0 Session, 1 Note, 2 Drum. The APC sends it on Shift + Drum or
-- Note, and obeys it when the script sends it.
local padModeSysex = sysexHeader .. string.char(0x62, 0x00, 0x01);
local sessionModeSysex = padModeSysex .. string.char(0x00);

local shiftHeld = false;
local padMode = M.clip;
local drumLayout = DRUM_LAYOUT_DEFAULT;   -- index into drumLayouts, kept while in other pad modes
local faderMode = F.volume;
local sendIndex = 1;         -- 1-4, the send the faders control in Send mode
local qlinkBase = 0;         -- 0 or 8: the first Q-Link (zero-based) the faders control in Device mode
local buttonMode = B.select;
local faderState = {};       -- fader index -> pickup state, see moveFader and scaleFader
local boundTrackProperties = {};   -- Solo/Mute/RecArm properties currently listened to
local loaded = false;    -- from a completed OnLoad set-up until teardown: listeners, mappings, Show

local ledCache = {};     -- note -> last LED command sent (a string key); only changes are sent

-----------------------------------------------------------------------------------------------
-- Utilities
-----------------------------------------------------------------------------------------------

-- On MPC hardware, print goes to the journal: journalctl -u acvs (timestamped there).
local function log(msg)
  pcall(function() print(deviceName .. ": " .. tostring(msg)); end);
end

-- pcall(fn), with a failure logged the first time only for each label. A call that doesn't work
-- on this MPC (e.g. one marked UNVERIFIED) then shows up once in the journal, and is otherwise
-- ignored. Returns what pcall returns.
local failuresLogged = {};
local function report(label, ok, ...)
  if not ok and not failuresLogged[label] then
    failuresLogged[label] = true;
    log(label .. " failed: " .. tostring((...)));
  end
  return ok, ...;
end
local function try(label, fn) return report(label, pcall(fn)); end

-- Palette LED: behaviour (channel) + palette colour (velocity). Also used for buttons (ch 0).
local function sendLed(note, channel, velocity)
  local key = channel .. ":" .. velocity;
  if ledCache[note] == key then return; end
  ledCache[note] = key;
  apcMiniMk2.midiOut.SendMIDINoteOn(channel, note, velocity, controlPortIndex);
end

-- Pad note <-> window position. APC rows count from the bottom; aperture rows from the top.
local function padNote(col, apertureRow) return col + (rows - 1 - apertureRow) * cols; end
local function padPosition(note) return note % cols, rows - 1 - note // cols; end

local function aperture() return apcMiniMk2.clipMatrixAperture; end

-- Every note and CC the script handles, on channel 0 (MIDI channel 1): OnLoad routes them to the
-- script, teardown routes them back.
local surfaceNotes, surfaceCCs = {}, {};
for note = 0, cols * rows - 1 do surfaceNotes[#surfaceNotes + 1] = note; end
for col = 0, cols - 1 do surfaceNotes[#surfaceNotes + 1] = trackButtonBase + col; end
for row = 0, rows - 1 do surfaceNotes[#surfaceNotes + 1] = sceneButtonBase + row; end
surfaceNotes[#surfaceNotes + 1] = shiftNote;
for fader = 0, masterFader do surfaceCCs[#surfaceCCs + 1] = faderCCBase + fader; end

local function routeSurface(toScript)
  local script = apcMiniMk2.mappings.script;
  for _, note in ipairs(surfaceNotes) do
    if toScript then script.AddNoteToScript(0, note); else script.RemoveNoteToScript(0, note); end
  end
  for _, cc in ipairs(surfaceCCs) do
    if toScript then script.AddCCToScript(0, cc); else script.RemoveCCToScript(0, cc); end
  end
end
local function clip(col, row) return aperture().clipProperties[col][row]; end

-----------------------------------------------------------------------------------------------
-- State -> LED
-----------------------------------------------------------------------------------------------

-- Returns channel (behaviour), velocity (palette colour) for one clip slot. Selection is not
-- shown: the MPC screen shows it but I found brightness levels to be too subtle to mark it on
-- the APC.
local function clipLed(state, argb)
  if state == S.NoSlot or state == S.Empty then
    return L.solid, P.black;
  elseif state == S.Ready then
    -- A ready clip must never look empty: with no colour (0) it shows white.
    local rgb = (argb or 0) & 0xFFFFFF;
    if rgb == 0 then return L.solid, P.white; end
    local velocity = mpcColourVelocity[rgb];
    if velocity then return L.solid, velocity; end
    velocity = nearestPaletteVelocity(rgb);
    if not unknownColoursLogged[rgb] then
      unknownColoursLogged[rgb] = true;
      log(string.format("clip colour %08X not in the MPC colour table: palette %d", argb, velocity));
    end
    return L.solid, velocity;
  elseif state == S.WillPlay then            return L.blink8th, P.green;
  elseif state == S.Playing then             return L.pulse4th, P.green;
  elseif state == S.WillStopPlaying then     return L.blink16th, P.green;
  elseif state == S.WillRecord then          return L.blink8th, P.red;
  elseif state == S.Recording then           return L.pulse4th, P.red;
  elseif state == S.WillStopRecording then   return L.blink16th, P.red;
  elseif state == S.WillOverdub then         return L.blink8th, P.orange;
  elseif state == S.Overdubbing then         return L.pulse4th, P.orange;
  elseif state == S.WillStopOverdubbing then return L.blink16th, P.orange;
  end
  return L.solid, P.black; -- unknown state: dark rather than wrong
end

local function updatePad(col, row)
  if padMode ~= M.clip then return; end
  local c = clip(col, row);
  local channel, velocity = clipLed(c.State.value, c.Colour.value);
  sendLed(padNote(col, row), channel, velocity);
end

-- The MPC pad object (for its colour) behind pad i of the current drum layout.
local function drumPad(i)
  local firstPad = drumLayouts[drumLayout].firstPad;
  if firstPad then return mpc.controlSurface.pads.virtual[firstPad + i]; end
  return mpc.controlSurface.pads[i];
end

-- Drum mode: pad i in the colour of the MPC's pad; dark if that pad is dark.
local function updateDrumPad(i)
  if padMode ~= M.drum then return; end
  local ok, argb = try("pad Colour", function() return drumPad(i).Colour.value; end);
  local rgb = ok and (argb or 0) & 0xFFFFFF or 0;
  local velocity = P.black;
  if rgb ~= 0 then velocity = mpcColourVelocity[rgb] or nearestPaletteVelocity(rgb); end
  sendLed(drumPadNote(i), L.solid, velocity);
end

-- Transport page: APC note -> { name, led = function returning behaviour and colour, press }.
-- Filled in below, once the functions it needs exist.
local transportPads = {};

local function updateTransportPads()
  for note = 0, cols * rows - 1 do
    local pad, channel, velocity = transportPads[note], L.solid, P.black;
    if pad then
      local ok, c, v = try(pad.name .. " LED", pad.led);
      if ok then channel, velocity = c, v; end
    end
    sendLed(note, channel, velocity);
  end
end

local function refreshPads()
  if padMode == M.clip then
    for col = 0, cols - 1 do
      for row = 0, rows - 1 do updatePad(col, row); end
    end
  elseif padMode == M.drum then
    local count = drumLayouts[drumLayout].count;
    for i = 0, count - 1 do updateDrumPad(i); end
    for i = count, cols * rows - 1 do sendLed(drumPadNote(i), L.solid, P.black); end
  else
    updateTransportPads();
  end
end

-- The window column of the MPC's current track, or nil when the current track is outside the
-- window or isn't a normal track. currentTrack.Index counts normal tracks first, then master
-- tracks (as the stock MPK script reads it); normal track i is clip-matrix column i.
local function currentTrackColumn()
  local ok, col = try("currentTrack.Index", function()
    local index = mpc.tracks.currentTrack.Index.value;
    if index >= mpc.tracks.normalTracks.Count.value then return nil; end
    return aperture().ToLocalColumn(index);
  end);
  if ok and col and col >= 0 then return col; end
  return nil;
end

-- The normal-track list is indexed like clip-matrix columns while ActiveMatrix is "Normal"
-- (the stock MPK script relies on the same correspondence). Returns the track and its index, or
-- nil past the last track.
local function trackForColumn(col)
  local global = aperture().ToGlobalColumn(col);
  if global == nil or global < 0 or global >= mpc.tracks.normalTracks.Count.value then return nil; end
  return mpc.tracks.normalTracks[global], global;
end

-- In drum mode up/down change the drum layout; left/right still move the window, for the faders and
-- track buttons.
local function changesDrumLayout(dir) return padMode == M.drum and (dir == "up" or dir == "down"); end

local function canMove(dir)
  if changesDrumLayout(dir) then return drumLayouts[drumLayout + (dir == "up" and 1 or -1)] ~= nil; end
  local a = aperture();
  if dir == "up" then return a.CanMoveUp.value; elseif dir == "down" then return a.CanMoveDown.value;
  elseif dir == "left" then return a.CanMoveLeft.value; end
  return a.CanMoveRight.value;
end

-- Clip Stop mode: lit = a clip on the track is playing or recording, blinking = about to change.
local function clipStopLed(col)
  local ok, s = try("trackProperties.State", function() return aperture().trackProperties[col].State.value; end);
  if not ok or s == nil or s <= S.Ready then return BTN_OFF; end
  if s == S.Playing or s == S.Recording or s == S.Overdubbing then return BTN_ON; end
  return BTN_BLINK;
end

-- Track button LEDs. Shift held: the fader mode in use, and the arrows that can still move.
-- Otherwise the state that the button mode controls.
local function updateTrackButtons()
  local current = currentTrackColumn();
  for col = 0, cols - 1 do
    local led = BTN_OFF;
    if shiftHeld then
      if CURSOR[col] then
        local ok, can = try("CanMove", function() return canMove(CURSOR[col]); end);
        if ok and can then led = BTN_ON; end
      elseif col == faderMode then
        led = (col == F.device and qlinkBase > 0) and BTN_BLINK or BTN_ON;   -- flashing: Q-Links 9-16
      end
    elseif buttonMode == B.select then
      if col == current then led = BTN_ON; end
    elseif buttonMode == B.clipStop then
      led = clipStopLed(col);
    else
      local track = trackForColumn(col);
      if track and track[buttonModeProperty[buttonMode]].value then led = BTN_ON; end
    end
    sendLed(trackButtonBase + col, 0, led);
  end
end

-- Scene button LED. sceneProperties[row].State uses the clip-state enum, and covers the whole
-- scene, including tracks outside the 8-column window.
-- Shift held: the button mode in use, and Drum or Note if the drum or transport page is on.
local function updateSceneButton(row)
  if shiftHeld then
    local lit = row == buttonMode or (row == SCENE_DRUM and padMode == M.drum)
                or (row == SCENE_TRANSPORT and padMode == M.transport);
    sendLed(sceneButtonBase + row, 0, lit and BTN_ON or BTN_OFF);
    return;
  end
  local ok, s = try("sceneProperties.State", function() return aperture().sceneProperties[row].State.value; end);
  local led = BTN_OFF;
  if ok and s then
    if s == S.WillPlay or s == S.WillStopPlaying then led = BTN_BLINK;
    elseif s == S.Playing then led = BTN_ON; end
  end
  sendLed(sceneButtonBase + row, 0, led);
end

local function updateButtons()
  updateTrackButtons();
  for row = 0, rows - 1 do updateSceneButton(row); end
end

local function refreshAll()
  refreshPads();
  updateButtons();
end

-- Forget what the APC is believed to show and send every LED again.
local function repaintAll()
  ledCache = {};
  refreshAll();
end

-- Every pad one solid colour and every button the same: the start-up flash (white, or red with
-- no clip workflow) and the dark at unload.
local function fillAll(padColour, buttonLed)
  local out = apcMiniMk2.midiOut;
  for note = 0, cols * rows - 1 do out.SendMIDINoteOn(L.solid, note, padColour, controlPortIndex); end
  for col = 0, cols - 1 do out.SendMIDINoteOn(0, trackButtonBase + col, buttonLed, controlPortIndex); end
  for row = 0, rows - 1 do out.SendMIDINoteOn(0, sceneButtonBase + row, buttonLed, controlPortIndex); end
  ledCache = {};
end

-----------------------------------------------------------------------------------------------
-- Listeners: one per clip property and scene state. Re-registered on load only; moving the
-- aperture changes which global clips the same local properties refer to.
-----------------------------------------------------------------------------------------------

-- Solo/Mute/RecArm belong to tracks, not to window columns, so these are the exception: they are
-- bound again whenever the window moves or tracks are added or removed.
local function clearTrackBindings()
  for _, property in ipairs(boundTrackProperties) do
    try("track property stopListening", function() property:stopListening(deviceName); end);
  end
  boundTrackProperties = {};
end

local function refreshTrackBindings()
  clearTrackBindings();
  for col = 0, cols - 1 do
    local track = trackForColumn(col);
    if track then
      for _, name in pairs(buttonModeProperty) do
        local property = track[name];
        if try(name .. ":listen", function() property:listen(updateTrackButtons, deviceName); end) then
          boundTrackProperties[#boundTrackProperties + 1] = property;
        end
      end
    end
  end
end

local function windowChanged()
  refreshTrackBindings();
  refreshAll();
end

local function registerListeners()
  refreshTrackBindings();
  try("tracks.Count:listen", function() mpc.tracks.Count:listen(windowChanged, deviceName); end);
  for col = 0, cols - 1 do
    try("trackProperties.State:listen", function()
      aperture().trackProperties[col].State:listen(updateTrackButtons, deviceName);
    end);
  end
  for col = 0, cols - 1 do
    for row = 0, rows - 1 do
      local c = clip(col, row);
      local function changed() updatePad(col, row); end
      c.State:listen(changed, deviceName);
      c.Colour:listen(changed, deviceName);
    end
  end
  for row = 0, rows - 1 do
    try("sceneProperties.State:listen", function()
      aperture().sceneProperties[row].State:listen(function() updateSceneButton(row); end, deviceName);
    end);
  end
  -- UNVERIFIED: currentTrack.Index as a listenable property. The stock MPK script listens to
  -- Name instead, which also changes with the current track (unless two tracks share a name).
  try("currentTrack.Index:listen", function() mpc.tracks.currentTrack.Index:listen(updateTrackButtons, deviceName); end);
  try("currentTrack.Name:listen", function() mpc.tracks.currentTrack.Name:listen(updateTrackButtons, deviceName); end);
  -- UNVERIFIED: OriginX/OriginY as listenable properties. The refresh after each move in page()
  -- covers the case where they are not listenable.
  try("OriginX:listen", function() aperture().OriginX:listen(windowChanged, deviceName); end);
  try("OriginY:listen", function() aperture().OriginY:listen(windowChanged, deviceName); end);
end

local function clearListeners()
  clearTrackBindings();
  try("tracks.Count:stopListening", function() mpc.tracks.Count:stopListening(deviceName); end);
  for col = 0, cols - 1 do
    try("trackProperties.State:stopListening", function()
      aperture().trackProperties[col].State:stopListening(deviceName);
    end);
  end
  for col = 0, cols - 1 do
    for row = 0, rows - 1 do
      local c = clip(col, row);
      c.State:stopListening(deviceName);
      c.Colour:stopListening(deviceName);
    end
  end
  for row = 0, rows - 1 do
    try("sceneProperties.State:stopListening", function() aperture().sceneProperties[row].State:stopListening(deviceName); end);
  end
  try("currentTrack.Index:stopListening", function() mpc.tracks.currentTrack.Index:stopListening(deviceName); end);
  try("currentTrack.Name:stopListening", function() mpc.tracks.currentTrack.Name:stopListening(deviceName); end);
  try("OriginX:stopListening", function() aperture().OriginX:stopListening(deviceName); end);
  try("OriginY:stopListening", function() aperture().OriginY:stopListening(deviceName); end);
end

-----------------------------------------------------------------------------------------------
-- Faders
-----------------------------------------------------------------------------------------------

local function feedback(msg) try("ShowTUIFeedback", function() mpc.ui.ShowTUIFeedback(msg); end); end

local function resetFaders()
  for fader = 0, masterFader do faderState[fader] = {}; end
end

local function toLevel(value) return value / 127; end
-- Pan is 0.0-1.0 with 0.5 in the centre: CC 64 is exactly the centre, 0 and 127 the ends.
local function toPan(value)
  if value <= 64 then return value / 128; end
  return 0.5 + (value - 64) / 126;
end

-- Pickup. A fader takes hold of a property when it comes within PICKUP_RANGE of the current value
-- or passes it, and keeps hold while nothing else changes that property. For HOLD_MS after each
-- move it keeps hold regardless, in case the MPC is slow to report the value just written.
local PICKUP_RANGE, SAME_VALUE, HOLD_MS = 3 / 127, 0.01, 300;

-- key: identifies what the fader controls; when it changes, the fader has to pick up again.
local function moveFader(fader, value, key, label, property, scale)
  local f = faderState[fader];
  if f.key ~= key then f.key, f.written, f.hinted = key, nil, false; end
  local target, current, now = scale(value), property.value, apcMiniMk2.timer.Now();
  local previous = f.position and scale(f.position);
  f.position = value;

  local held = false;
  if f.written then
    local elapsed = now - f.time;
    held = math.abs(current - f.written) <= SAME_VALUE or (elapsed >= 0 and elapsed < HOLD_MS);
  end
  if not held then
    local near = math.abs(target - current) <= PICKUP_RANGE;
    local passed = previous ~= nil and (previous - current) * (target - current) <= 0;
    if not near and not passed then
      if f.written then f.written, f.hinted = nil, false; end
      if not f.hinted then       -- say once why nothing is happening
        f.hinted = true;
        feedback(label .. ": move fader " .. (target < current and "up" or "down") .. " to pick up");
      end
      return;
    end
  end
  property.value = target;
  f.written, f.time, f.hinted = target, now, false;
end

-- Scaling, for Q-Links and sends: the fader's movement counts, not its position. Moving up by some
-- share of the travel the fader has left moves the value by the same share of what it has left,
-- and likewise down. So nothing jumps, there is no dead travel, both ends can always be reached,
-- and the two run together once they have met.
-- current: the value now, 0-127. tolerance: the largest difference that still counts as the same
-- value. Returns the new exact (fractional) value, or nil if the fader has not moved.
local function scaleFader(fader, value, key, current, tolerance)
  local f = faderState[fader];
  if f.key ~= key then f.key, f.written, f.hinted = key, nil, false; end
  local previous, now = f.position, apcMiniMk2.timer.Now();
  f.position = value;
  -- f.level is the exact value. Start again from the current one if something else changed it.
  -- Still reading f.before is not that: the MPC may be slow to report the last write, or the
  -- parameter has coarse steps and needs more movement.
  if f.written == nil then
    f.level = current;
  elseif math.abs(current - f.written) > tolerance and math.abs(current - f.before) > tolerance then
    local elapsed = now - f.time;
    if elapsed < 0 or elapsed >= HOLD_MS then f.level = current; end
  end
  f.before, f.time = current, now;
  if previous == nil or previous == value then   -- first sight of this fader: no movement yet
    f.written = current;
    return nil;
  end
  if value > previous then
    f.level = f.level + (127 - f.level) * (value - previous) / (127 - previous);
  else
    f.level = f.level * value / previous;
  end
  f.level = math.max(0, math.min(127, f.level));
  f.written = f.level;
  return f.level;
end

local function moveSend(fader, value, key, property)
  local level = scaleFader(fader, value, key, property.value * 127, 0.5);
  if level then property.value = level / 127; end
end

-- Q-Link positions are integers 0-127.
local qlinkMissing = {};   -- Q-Links already reported as not available
local function moveQLink(fader, value)
  local index = qlinkBase + fader;
  local ok = try("Q-Link position", function()
    local qlink = mpc.controlSurface.qlinks[index];
    local current = qlink.GetPosition();
    local level = scaleFader(fader, value, "qlink" .. index, current, 0);
    if level then
      local position = math.floor(level + 0.5);
      faderState[fader].written = position;
      if position ~= current then qlink.SetPosition(position); end
    end
  end);
  if not ok and not qlinkMissing[index] then
    qlinkMissing[index] = true;
    feedback("Q-Link " .. (index + 1) .. " not available");
  end
end

-- The main output: the first master-section track of type "Output".
local function mainOutput()
  local masters = mpc.tracks.masterTracks;
  for i = 0, masters.Count.value - 1 do
    if masters[i].Type.value == "Output" then return masters[i]; end
  end
  return nil;
end

local function handleFader(fader, value)
  if fader == masterFader then
    local output = mainOutput();
    if output then moveFader(fader, value, "master", "Main volume", output.Volume, toLevel); end
    return;
  end
  if faderMode == F.device then moveQLink(fader, value); return; end
  local track, index = trackForColumn(fader);
  if not track then return; end
  local name = track.Name.value;
  if faderMode == F.volume then
    moveFader(fader, value, "volume" .. index, name .. " volume", track.Volume, toLevel);
  elseif faderMode == F.pan then
    moveFader(fader, value, "pan" .. index, name .. " pan", track.Pan, toPan);
  else
    local send = "Send" .. sendIndex;
    moveSend(fader, value, send .. "." .. index, track[send]);
  end
end

local function setFaderMode(mode)
  if mode == F.send and faderMode == F.send then sendIndex = sendIndex % SEND_COUNT + 1; end
  if mode == F.device and faderMode == F.device then qlinkBase = cols - qlinkBase; end
  faderMode = mode;
  local detail = "";
  if mode == F.send then detail = " " .. sendIndex;
  elseif mode == F.device then detail = " " .. (qlinkBase + 1) .. "-" .. (qlinkBase + cols); end
  feedback("Faders: " .. faderModeNames[mode] .. detail);
  updateTrackButtons();
end

-----------------------------------------------------------------------------------------------
-- Actions
-----------------------------------------------------------------------------------------------

-- Move the window by one row or column.  At the edge of the matrix they do nothing.
local function page(dir)
  local a = aperture();
  if dir == "left" then a.MoveLeft(1); elseif dir == "right" then a.MoveRight(1);
  elseif dir == "up" then a.MoveUp(1); elseif dir == "down" then a.MoveDown(1); end
  windowChanged();
end

local function handleTransportPad(note)
  local pad = transportPads[note];
  if not pad then return; end
  if shiftHeld then mpc.ui.ShowTUIFeedback(pad.name); return; end
  if pad.press then try(pad.name, pad.press); end
  updateTransportPads();
end

local function handlePad(note)
  if padMode == M.transport then handleTransportPad(note); return; end
  if padMode ~= M.clip then return; end    -- drum mode: pads outside the layout do nothing
  local col, row = padPosition(note);
  local a = aperture();
  a.SelectClip(col, row);         -- always, as the stock MPK script does, so edit views follow
  if not shiftHeld then a.TriggerClip(col, row); end   -- shift + pad: select only
end

local stepDrumLayout;   -- defined with the pad modes below

local function handleTrackButton(idx)      -- idx 0-7 within the 8 track buttons
  if shiftHeld then
    local dir = CURSOR[idx];
    if dir and changesDrumLayout(dir) then stepDrumLayout(dir == "up" and 1 or -1);
    elseif dir then page(dir);               -- shift + arrow: move the window by 1
    else setFaderMode(idx); end              -- shift + track 1-4: fader mode
    return;
  end
  local track = trackForColumn(idx);
  if not track then return; end              -- no track in this column
  if buttonMode == B.select then
    aperture().SelectTrack(idx);             -- make it the MPC's current track
  elseif buttonMode == B.clipStop then
    aperture().StopClipsOnTrack(idx);
  else
    local property = track[buttonModeProperty[buttonMode]];
    property.value = not property.value;     -- its listener repaints the button
  end
end

local function handleSceneButton(row)
  if shiftHeld then
    if row == SCENE_STOP_ALL then mpc.clipMatrix.StopAllClips();
    elseif buttonModeNames[row] then
      buttonMode = row;
      feedback("Track buttons: " .. buttonModeNames[row]);
      updateButtons();
    end
  else
    aperture().TriggerRow(row);
  end
end

-----------------------------------------------------------------------------------------------
-- Pad modes: clips, drum, transport
-----------------------------------------------------------------------------------------------

-- Drum mode maps the grid straight to the MPC's pads, which is faster than going through the script.
-- The 4x4 layout plays the bank the MPC shows; the bank layouts play fixed banks. All of them follow
-- Pad Perform's scale and key (checked on the hardware).
local function routeDrumPads(toPads)
  local script, pads = apcMiniMk2.mappings.script, apcMiniMk2.mappings.pads;
  local layout = drumLayouts[drumLayout];
  for i = 0, layout.count - 1 do
    local note = drumPadNote(i);
    if toPads then
      script.RemoveNoteToScript(0, note);
      if layout.firstPad then pads.AddNoteToVirtualPad(0, note, layout.firstPad + i);
      else pads.AddNoteToMpcPad(0, note, i); end
      try("pad Colour:listen", function()
        drumPad(i).Colour:listen(function() updateDrumPad(i); end, deviceName);
      end);
    else
      try("pad Colour:stopListening", function() drumPad(i).Colour:stopListening(deviceName); end);
      if layout.firstPad then pads.RemoveNoteToVirtualPad(0, note);
      else pads.RemoveNoteToMpcPad(0, note); end
      script.AddNoteToScript(0, note);
    end
  end
end

-- Shift + up/down in drum mode. Assigned to the local declared above handleTrackButton.
stepDrumLayout = function(step)
  if not drumLayouts[drumLayout + step] then return; end
  routeDrumPads(false);
  drumLayout = drumLayout + step;
  routeDrumPads(true);
  feedback("Drum: " .. drumLayouts[drumLayout].name);
  refreshPads();
  updateButtons();
end

-- The transport page. Rows count from the bottom. Dim = off or available, bright = on.
local TAP_NOTE = 1 * cols + 3;

local function addTransportPad(row, col, name, led, press)
  transportPads[row * cols + col] = { name = name, led = led, press = press };
end

local function steady(colour) return function() return L.solid, colour; end; end
-- state: 0 off, 1 waiting to start, 2 on (RecordState and OverdubState).
local function recordLed(property, bright, dim)
  return function()
    local state = mpc.sequencer[property].value;
    if state == 0 then return L.solid, dim; end
    return state == 1 and L.blink8th or L.pulse4th, bright;
  end;
end
local function toggleLed(isOn) return function() return L.solid, isOn() and 3 or 1; end; end

local function buildTransportPage()
  local seq = mpc.sequencer;
  local function property(object, name)   -- an on/off property: its LED and its toggle
    return toggleLed(function() return object[name].value; end),
           function() object[name].value = not object[name].value; end;
  end

  -- Bottom row, in the order of the MPC's own buttons.
  addTransportPad(0, 0, "Record", recordLed("RecordState", 5, 6), function()
    if seq.RecordState.value ~= 0 then seq.RecordOff(); else seq.Record(); end
  end);
  addTransportPad(0, 1, "Overdub", recordLed("OverdubState", 9, 10), function()
    if seq.OverdubState.value ~= 0 then seq.RecordOff(); else seq.Overdub(); end
  end);
  addTransportPad(0, 2, "Stop", steady(2), function() seq.Stop(); end);
  addTransportPad(0, 3, "Play", function()
    if seq.Playing.value then return L.pulse4th, 21; end
    return L.solid, 22;
  end, function() seq.TogglePlay(); end);
  addTransportPad(0, 4, "Play from start", steady(22), function() seq.PlayStart(); end);
  addTransportPad(0, 6, "Back 1 bar", steady(45), function() seq.BarBack(); end);
  addTransportPad(0, 7, "Forward 1 bar", steady(45), function() seq.BarForward(); end);

  -- Second row: undo and tempo.
  local commands = mpc.commandManager;
  addTransportPad(1, 0, "Undo", function() return L.solid, commands.CanUndo() and 53 or 54; end, function()
    if commands.CanUndo() then commands.Undo(); feedback("Undo"); else feedback("Nothing to undo"); end
  end);
  addTransportPad(1, 1, "Redo", function() return L.solid, commands.CanRedo() and 53 or 54; end, function()
    if commands.CanRedo() then commands.Redo(); feedback("Redo"); else feedback("Nothing to redo"); end
  end);
  -- Tap tempo is mapped straight to the MPC's own button, so its timing is as good as it gets.
  transportPads[TAP_NOTE] = { name = "Tap tempo", led = steady(13) };
  for i, step in ipairs({ -10, -1, 1, 10 }) do
    addTransportPad(1, 3 + i, string.format("Tempo %+d", step), steady(math.abs(step) == 10 and 13 or 14), function()
      local bpm = mpc.project.BPM;
      bpm.value = math.max(20.0, math.min(300.0, bpm.value + step));
      feedback(string.format("Tempo: %.1f", bpm.value));
    end);
  end

  -- Third row: switches.
  local function addSwitch(col, name, led, toggle)
    addTransportPad(2, col, name, led, function()
      toggle();
      local _, colour = led();
      feedback(name .. (colour == 3 and " on" or " off"));
    end);
  end
  addSwitch(0, "Metronome", property(seq, "MetronomeEnabled"));
  addSwitch(1, "Count-in", toggleLed(function() return seq.GetCountInEnable(); end),
            function() seq.SetCountInEnable(not seq.GetCountInEnable()); end);
  addSwitch(2, "Loop", property(seq, "Loop"));
  addSwitch(3, "Quantise", property(seq.quantiser, "Enabled"));
  addTransportPad(2, 4, "Automation", function()
    local kind = mpc.project.GlobalAutomationFilterType.value;
    return L.solid, kind == "Write" and 5 or kind == "Read" and 21 or 1;
  end, function()
    mpc.project.AdvanceGlobalAutomationFilterType();
    feedback("Automation: " .. mpc.project.GlobalAutomationFilterType.value);
  end);

  -- Fourth row: the quantise value (TC) in the MPC's order, and a triplet switch on the last pad.
  -- The MPC writes triplets as "1/8T", but "4/4 T"; scripts can read that one but not set it.
  local function division()
    local base, triplet = seq.quantiser.GetTimeDivision():match("^(%d+/%d+) ?(T?)$");
    return base, triplet == "T";
  end
  local function setDivision(base, triplet)
    local value = base .. (triplet and "T" or "");
    local ok = pcall(function() seq.quantiser.SetTimeDivision(value); end);
    feedback(ok and "Quantise: " .. value or "Quantise " .. value .. ": set this on the MPC");
  end
  for i, value in ipairs({ "4/4", "1/4", "1/8", "1/16", "1/32", "1/64" }) do
    addTransportPad(3, i - 1, "Quantise " .. value, function()
      return L.solid, division() == value and 37 or 38;
    end, function()
      local _, triplet = division();
      setDivision(value, triplet and value ~= "4/4");   -- triplet stays on, except for 4/4
    end);
  end
  addTransportPad(3, 7, "Quantise triplet", function()
    local _, triplet = division();
    return L.solid, triplet and 37 or 38;
  end, function()
    local base, triplet = division();
    if base then setDivision(base, not triplet); end
  end);
end

-- Some of this state (count-in, undo, quantise value) can't be listened to, so the page is checked
-- on a timer while it is showing. Only LEDs that change are sent.
local TRANSPORT_POLL_MS = 150;
local settling = false;      -- the timer is in use for the start-up flash, see HandleTimer

local function stopTimer() try("timer.Stop", function() apcMiniMk2.timer.Stop(); end); end
local function startTransportTimer()
  try("timer.Start", function() apcMiniMk2.timer.Start(TRANSPORT_POLL_MS); end);
end

local function routeTransport(on)
  local script, surface = apcMiniMk2.mappings.script, apcMiniMk2.mappings.controlSurface;
  if on then
    buildTransportPage();
    script.RemoveNoteToScript(0, TAP_NOTE);
    surface.AddNoteToControl(0, TAP_NOTE, "Tap Tempo");
    if not settling then startTransportTimer(); end
  else
    if not settling then stopTimer(); end
    surface.RemoveNoteToControl(0, TAP_NOTE);
    script.AddNoteToScript(0, TAP_NOTE);
  end
end

local function setPadMode(mode)
  if mode == padMode then return; end
  if padMode == M.drum then routeDrumPads(false); elseif padMode == M.transport then routeTransport(false); end
  padMode = mode;
  if mode == M.drum then routeDrumPads(true); elseif mode == M.transport then routeTransport(true); end
end

-----------------------------------------------------------------------------------------------
-- MPC entry points
-----------------------------------------------------------------------------------------------

function apcMiniMk2.HandleMIDINoteOn(channel, note, velocity)
  if velocity == 0 then return apcMiniMk2.HandleMIDINoteOff(channel, note, velocity); end
  if note == shiftNote then shiftHeld = true; updateButtons();
  elseif note < cols * rows then handlePad(note);
  elseif note >= trackButtonBase and note < trackButtonBase + cols then handleTrackButton(note - trackButtonBase);
  elseif note >= sceneButtonBase and note < sceneButtonBase + rows then handleSceneButton(note - sceneButtonBase);
  end
end

-- Releasing Shift ends the Shift layer. Everything is sent again in case the APC lost some LEDs.
function apcMiniMk2.HandleMIDINoteOff(channel, note, velocity)
  if note == shiftNote then
    shiftHeld = false;
    repaintAll();
  end
end

function apcMiniMk2.HandleMIDICC(channel, cc, value)
  if cc >= faderCCBase and cc <= faderCCBase + masterFader then handleFader(cc - faderCCBase, value); end
end

-- The APC reports Shift + Drum/Note as a change of its own pad mode. Either way it is put back in
-- Session mode, where the script controls the pads, and the script's own page is switched on or off.
-- (The APC answers with mode 0, which needs nothing.)
function apcMiniMk2.HandleMIDISysex(sysex)
  if not loaded or #sysex ~= #sessionModeSysex or sysex:sub(1, #padModeSysex) ~= padModeSysex then return; end
  local mode = sysex:byte(#sysex);
  local wanted = mode == 2 and M.drum or mode == 1 and M.transport or nil;
  if not wanted then return; end
  apcMiniMk2.midiOut.SendMIDISysex(sessionModeSysex, controlPortIndex);
  setPadMode(padMode == wanted and M.clip or wanted);
  if padMode == M.drum then feedback("Drum: " .. drumLayouts[drumLayout].name);
  elseif padMode == M.transport then feedback("Pads: Transport");
  else feedback("Pads: Clips"); end
  repaintAll();
end

-- One-shot, shortly after load: the first messages after a USB MIDI port opens can be lost, so
-- introduce and repaint again once the port has settled.
local settleDelayMs = 1000;  -- also how long the start-up flash stays visible

-- The introduction goes first. If a listener sent an LED note just before this, the two could be
-- packed together and the APC would ignore this copy; the one sent at OnLoad still stands.
-- After that the timer only runs while the transport page is showing.
function apcMiniMk2.HandleTimer()
  if not settling then
    if padMode == M.transport then updateTransportPads(); else stopTimer(); end
    return;
  end
  settling = false;
  if padMode == M.transport then startTransportTimer(); else stopTimer(); end
  apcMiniMk2.midiOut.SendMIDISysex(introductionSysex, controlPortIndex);
  repaintAll();
end

-- Undo what OnLoad set up after the clip-workflow check. Only runs if that set-up happened:
-- without the clip workflow, the clip properties may not exist at all.
local function teardown()
  if not loaded then return; end
  loaded = false;
  clearListeners();
  setPadMode(M.clip);
  routeSurface(false);
  try("SetHandleSysex", function() apcMiniMk2.mappings.script.SetHandleSysex(false); end);
  try("clipMatrixAperture.Hide", function() aperture().Hide(); end);
end

function apcMiniMk2.OnLoad()
  -- Loading again without an unload in between starts from scratch.
  stopTimer();
  settling = false;
  teardown();

  -- Introduction first.
  apcMiniMk2.midiOut.SendMIDISysex(introductionSysex, controlPortIndex);
  -- Start-up signal: all pads white for settleDelayMs, then the real clip state (HandleTimer).
  fillAll(P.white, BTN_ON);

  local ok, clipWorkflow = try("mpc.features.UseClipWorkflow", function() return mpc.features.UseClipWorkflow.value; end);
  if not ok or not clipWorkflow then
    fillAll(P.red, BTN_ON);   -- red pads = loaded, but no clip matrix to show
    if ok then log("clip workflow not available on this MPC"); end
    try("ShowTUIFeedback", function() mpc.ui.ShowTUIFeedback("APC mini mk2: turn on Clip Workflow"); end);
    return;
  end

  shiftHeld = false;
  faderMode, sendIndex, qlinkBase, buttonMode = F.volume, 1, 0, B.select;
  drumLayout = DRUM_LAYOUT_DEFAULT;
  resetFaders();
  loaded = true;

  local a = aperture();
  a.SetColumns(cols);
  a.SetRows(rows);
  a.SetFollowsTUI(false);
  a.SetFollowsTUIActiveMatrix(false);
  a.ActiveMatrix.value = "Normal";
  a.SetLabel("APC mini mk2");
  a.MoveToColumn(0);
  a.MoveToRow(0);
  try("clipMatrixAperture.Show", function() a.Show(); end);

  routeSurface(true);
  try("SetHandleSysex", function() apcMiniMk2.mappings.script.SetHandleSysex(true); end);
  -- In case the APC was left in its own note mode.
  apcMiniMk2.midiOut.SendMIDISysex(sessionModeSysex, controlPortIndex);

  registerListeners();
  -- The first real paint happens in HandleTimer, after the white flash. If the timer cannot be
  -- started, paint now instead so the pads still show the clip state.
  settling = try("timer.Start", function() apcMiniMk2.timer.Start(settleDelayMs); end);
  if not settling then repaintAll(); end
  log("ready");
  try("ShowTUIFeedback", function() mpc.ui.ShowTUIFeedback("APC mini mk2 v" .. version .. " connected"); end);
end

function apcMiniMk2.OnUnload()
  stopTimer();
  settling = false;
  teardown();      -- listeners first, so nothing repaints after the LEDs go dark
  fillAll(P.black, BTN_OFF);
end

-- Runs when the MPC reads this file, before any APC is attached: proves the file was found and
-- accepted (folder location and checksum are right), independently of the port-name match.
log("script file loaded, version " .. version);
