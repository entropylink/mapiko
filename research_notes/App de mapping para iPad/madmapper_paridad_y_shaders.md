# MadMapper: feature parity checklist and shader file formats (state as of 10 December 2026)

Companion to `madmapper_pro_benchmark.md` (Nov 2026). That file's section 7 has a 36-row capability table. This note does two things: (A) it lists everything in the latest release that the table does not cover, and (B) it gives the exact on-disk format of MadMapper's shader content, so an iPad app can load those files unmodified.

**Method and reliability.**
- All 99 pages of docs.madmapper.com/madmapper/6 were downloaded on 2026-12-10 with curl. The server renders them, so the full text was available.
- The official shader repo `github.com/madmappersoftware/MadMapper-Materials` was cloned and its 746 `.fs` files were analysed with a script.
- Corpus counts below come from that script. They are marked **[corpus]**, with the repo URL as the source.
- **Caution:** parts of the v6 docs site look machine-written. The Materials page contains an editorial leftover: "Here is the fully commented code… so you can drop it directly at the bottom of your Chapter 14 documentation page" ([Writing Custom GLSL Materials](https://docs.madmapper.com/madmapper/6/3.-media/writing-custom-glsl-materials)). Some docs pages are also older than the release notes. Where the two disagree, these notes trust the GitHub spec files and the release notes first.

---

## A1. Latest version (stable and beta)

### Takeaway
- **Stable: MadMapper 6.2 (6.2.0), released 6 Nov 2026.** It is a free update for v6 owners.
- **Beta:** there is no newer public beta as of 10 Dec 2026. The 6.2.0 betas (Beta 1 on 9 Oct, Beta 2 on 16 Oct) were superseded by the 6.2 release.
- The last 6.1 build was 6.1.7 (9 Oct 2026).

### Cited findings
- "MadMapper 6.2 is now out with many additions", posted by MADben on Fri 6 Nov 2026. The post says it is free for v6 owners. — [forum t=36489](https://forum.garagecube.com/viewtopic.php?t=36489)
- The full 6.2.0 release notes (Additions, Improvements, Fixes) are on the news page. — [madmapper.com/news/madmapper-6-2](https://madmapper.com/news/madmapper-6-2)
- 6.2.0 Beta was posted on 9 Oct 2026 and Beta 2 on 16 Oct 2026. Beta 2 was marked "don't use it for production yet". — [t=36481](https://forum.garagecube.com/viewtopic.php?t=36481); [t=36485](https://forum.garagecube.com/viewtopic.php?t=36485)
- On 10 Dec 2026, the newest topics in the forum's General section are the 6.2 release and a "BLACK FRIDAY: 25% OFF" post (23 Nov 2026). No 6.2.x or 6.3 post exists. The madmapper.com home page still headlines "MadMapper 6.2". — [forum f=20](https://forum.garagecube.com/viewforum.php?f=20); [madmapper.com](https://madmapper.com/)
- Point-release history (forum posts):
  - 6.1 ("Quality of Life"): 2 Apr 2026 — [t=36432](https://forum.garagecube.com/viewtopic.php?t=36432)
  - 6.1.3: 26 Jun 2026 — [t=36456](https://forum.garagecube.com/viewtopic.php?t=36456)
  - 6.1.5: around Sep 2026, posted without public notes; users found the notes under Help > Release Notes in the app — [t=36470](https://forum.garagecube.com/viewtopic.php?t=36470)
  - 6.1.7: 9 Oct 2026 — [t=36480](https://forum.garagecube.com/viewtopic.php?t=36480)
- The docs site lags behind. "Release Notes v6" stops at 6.1.2, and "Release Notes History" stops at 6.1.1. — [release-notes-v6](https://docs.madmapper.com/madmapper/6/1.-introduction/what's-new/release-notes-v6); [release-notes-history](https://docs.madmapper.com/madmapper/6/15.-troubleshooting/madmapper-release-notes-history)

### Gaps
- No exact build number beyond "6.2.0" was found. A silent 6.2.x could exist (as happened with 6.1.4/6.1.5), but none was found.
- The 6.1.4–6.1.6 notes exist only inside the app.

---

## A2. Features not covered by the 36-row table (complete checklist)

### Takeaway
- The 36-row table covers the mapping core well. What it leaves out falls into five groups:
  - **6.2 media and integration types:** Notch, TouchDesigner, WebPage, Window Grabber, Subtitles, MediaPipe, VST3/AU audio FX
  - **Theatre cueing:** Tasks/GO
  - **Show Sequencer details:** track types, banks, ghosts, MadLight track
  - **Media types:** a separate "ISF" media type, Quartz, Lottie, SVG player, generators
  - **Infrastructure:** about 20 modules, buffers, preview mode, templates, expert-mode OSC commands
- Also, **soft-edge black-level compensation now exists (6.2).** The earlier note said it was undocumented.

### Cited findings — new in 6.1 / 6.2 (each one line)

**6.2.0** (all from [6.2 news](https://madmapper.com/news/madmapper-6-2) unless noted)
1. **Tasks / Task List:** group Cues into Tasks and step through them with a big GO button, theatre style. OSC: `/show/<bank>/tasks/go`, `start_by_number`, `start_next`, `start_previous`, `by_number/<n>/start`, `by_name/<task>/start`, `by_name/<task>/alternate_next/<target task>`.
2. **Notch Block as media:** exposed parameters appear in MadMapper and can be timelined, mapped on quads or sent to DMX. Windows only; needs a Notch license.
3. **TouchDesigner `.tox` loaded as a Module:** publishes textures and parameters. Needs a TD licence, and 6.2 Beta 2 added a licence check before loading ([t=36485](https://forum.garagecube.com/viewtopic.php?t=36485)).
4. **WebPage media:** any web page as an interactive media.
5. **Window Grabber media:** any application window as a media.
6. **Subtitles:** from MKV tracks or external SRT, several at once, with font, size, colour and outline settings. The SRT is imported like a movie, per a user report ([t=36489](https://forum.garagecube.com/viewtopic.php?t=36489)).
7. **MediaPipe module:** hand, body and face tracking from cameras or media, multi-instance, with DefaultEasing when nothing is detected.
8. **Audio FX:** stackable VST3 (macOS and Windows) and Audio Unit (macOS) plugins on the master and on audio tracks. Also an audio output level meter.
9. **Show Sequencer:** "Timelines" renamed. Conductors and Grids live in separate banks; one conductor can reference Scenes/Cues from any Grid bank; ghost copies of scenes/cues; cue grid can be flipped; timeline start marker; incoming-timecode monitor window.
10. **MadLight track:** records all incoming Art-Net into a clip and plays it back.
11. **OSC Query client** to build OSC tracks.
12. **Audio tracks:** EQ on timeline audio tracks; "Link Audio level to surface opacity" on montage clips.
13. **DMX fixtures:** HSI and CIE xy colour control (marketed as "used on Christopher Nolan's The Odyssey"); fixed or variable FPS for Art-Net/sACN output; all RGB channel orders for strips and matrices.
14. **MIDI mappings per specific device:** set under Project Settings / MIDI / Mapping Device.
15. **Soft-edge "black level compensation"**.
16. **New Surface FX "Ascii Art"**.
17. **Expert Mode saved per project.**
18. **Editor panels can be extracted** into their own windows.
19. **Output parameters can be controlled and cued**, for example starting or stopping fullscreen.
20. **Project export archive.** Demo version can now save (test projects only).
21. **Lazy, asynchronous image loading.**
22. **Canon EDSDK updated to 13.20.20.0.**
23. **5.1/7.1 audio downmix.**
24. **Laser device status** now shows network errors; **IDN** fix (all ports of a device are now detected).

**6.1 – 6.1.7**
25. **File > Merge Project.** — [t=36432](https://forum.garagecube.com/viewtopic.php?t=36432)
26. **DMX Bézier fixture** for LED strips. — same source
27. **LED Strip Mode / Matrix Mode** in fixture definitions. — same source
28. **Export fixtures to SVG**, plus improved SVG import (universe, channel and fixture definition can be set in the device id). — same source
29. **Preview Mode:** preview surfaces that are hidden on the output, so you can prepare looks before showing them. — same source
30. **Video Buffer and Laser Buffer:** off-screen outputs used for loopbacks and pre-compositions. — same source
31. **Macro module:** one widget mapped to many controls. **DMX To OSC module:** forwards a universe as an array of floats. — same source
32. **Test Pattern generator** as media (handles aspect ratio since 6.1.3). — same source; [t=36456](https://forum.garagecube.com/viewtopic.php?t=36456)
33. **DMX output background image**; the Code Editor points to the error when an ISF header is invalid. — [t=36432](https://forum.garagecube.com/viewtopic.php?t=36432)
34. **Controls for timeline loop start/end**, and "Start Columns in range". — [release-notes-v6](https://docs.madmapper.com/madmapper/6/1.-introduction/what's-new/release-notes-v6)
35. **6.1.2:** Strob in Oscillator Bank; clock-time mode in the Chrono generator; "Check for Updates" menu. — same source
36. **6.1.3:** audio-track gain control; unlimited Pangolin Beyond outputs. — [t=36456](https://forum.garagecube.com/viewtopic.php?t=36456)
37. **6.1.7:** laser max frame delay raised from 20 to 120 frames. — [t=36480](https://forum.garagecube.com/viewtopic.php?t=36480)

### Cited findings — documentation chapter-by-chapter checklist (items not in the 36 rows)

**2. Interface**
- Advanced Tools dock with undockable panels: Show Sequencer, Control List, Library, AI/Code Editor, Fixture Editor, MadLight Recorder, DMX Monitor, Notes. — [Toolbar & Workspace](https://docs.madmapper.com/madmapper/6/2.-the-interface/toolbar-and-workspace)
- Code editor GLSL limit: "version max 4.1 for Mac, 4.5 for Windows". — same page
- **Expert Mode adds:**
  - OSC/MIDI/DMX system commands `/application/exit`, `/application/shutdown_computer`, `/application/restart_computer`
  - pixel-format choice for render-to-texture materials and loopbacks
  - mappable `show_desktop_window`, `publish_to_syphon_spout`, `publish_to_ndi`
  - a Geometry Precision slider for lines and laser lines
  - Dynamic Bounding Rect
  - nested Timeline Player tracks
  - per-timeline external sync

  — [Expert Mode](https://docs.madmapper.com/madmapper/6/2.-the-interface/madmapper-preferences/expert-mode)
- **Project format:** a `.madproject` workspace folder holding the `.mad` files, an Auto-Saves folder and a Resources folder (materials, generators, 3D objects); File > Collect External Resources. — [Project File Structure](https://docs.madmapper.com/madmapper/6/2.-the-interface/madmapper-project-file-structure)

**3. Media**
- **Media Bin categories:** Generators (built-in, rendered once to a texture), Materials (rendered per surface, directly to the output), Laser Materials, Laser Generators, **ISFs** (standard ISF files, a separate category from Materials), **Quartz Composer**, Images, Movies, Image Folders (with watchdog/Auto Scan), Syphon/Spout/NDI, Live Input (webcams, Blackmagic), Loopbacks, Montages. — [Media Bin](https://docs.madmapper.com/madmapper/6/3.-media/media-bin)
- **Image containers:** jpg, jpeg, jp2, j2k, jxl, bmp, png, psd, exr, heic, hdr, raw, tiff, tif, sgi, ico, tga, dds, webp, pict, pdf, svg. — same page
- **Movie containers:** mov, mpeg, mpg, mp4, m4v, mkv, avi, wmv, asf, gif, mts, ts, h264, flv, dnxhd, m2ts, vob, dv, webm. — same page
- **Movie inspector:** playback modes loop / once-hold / ping-pong / **random frames**; Loop in/out points; per-movie audio device routing and volume; link audio level to surface opacity; hardware-acceleration toggle; FFMPEG player backend; colour-profile override. — same page
- **Media-type list (from OSC selection):** generator, image, image_folder, isf, laser_generator, laser_material, live_input, material, montage, movie, quartz, syphon. — [OSC Commands](https://docs.madmapper.com/madmapper/6/11.-live-performance-and-control/osc-commands-and-channels-list)
- **Built-in generators named in release notes:** Text, Chrono, Audio Graph, GPU Particles, 3D Particles, Kinect Masker, Test Pattern; laser generators Polyline Mixer, Countdown, Text, Laser FX. — [release history](https://docs.madmapper.com/madmapper/6/15.-troubleshooting/madmapper-release-notes-history)
- **Lottie** (Bodymovin JSON) used as precise vector animation for lasers; **SVG image player** gives a coloured vector input for laser surfaces and a resizable SVG for video. — same source; [release-notes-v6](https://docs.madmapper.com/madmapper/6/1.-introduction/what's-new/release-notes-v6)
- **"Replace" a material or generator on a visual** (right-click in the Media Bin). — [release-notes-v6](https://docs.madmapper.com/madmapper/6/1.-introduction/what's-new/release-notes-v6)

**4. Surfaces**
- **Surface Inspector sections:** Media, Appearance (Opacity, **Blend Modes**, Flip, Color), **FX** (default "Color Controls" plus downloadable 2D FX), Output, Feathering, Mesh Warping, Soft-Edge, Input. — [Surface Inspector](https://docs.madmapper.com/madmapper/6/4.-surfaces/surface-inspector)
- **Shadow Groups:** masks and blend modes act only inside their group. — [Surface Groups & Masks](https://docs.madmapper.com/madmapper/6/4.-surfaces/surface-groups-and-masks)
- **Dragging a file onto the stage** creates a quad with the media's aspect ratio. — [Assigning Content](https://docs.madmapper.com/madmapper/6/4.-surfaces/assigning-content-to-surfaces)
- **Line surface:** freehand stroke auto-converted to Bézier points; thickness, join styles, how the texture runs along the path. — [FreeDraw & madLine](https://docs.madmapper.com/madmapper/6/4.-surfaces/freedraw-and-madline)
- **SVG import becomes native Line surfaces**, which can carry BPM-synced materials. — [SVG Import](https://docs.madmapper.com/madmapper/6/4.-surfaces/svg-import-and-animation)
- **3D surface:**
  - calibration with point pairs, live RMS error, Fix Position
  - **3D Lighting**: distance/longitude/latitude, light and ambient colours, attenuation type, spotlight with cutoff and exposure, shadow quality
  - wireframe, Edit UVs

  — [Advanced 3D & Scanning](https://docs.madmapper.com/madmapper/6/4.-surfaces/advanced-3d-and-scanning); [Surface Inspector](https://docs.madmapper.com/madmapper/6/4.-surfaces/surface-inspector)
- **Video Wall template** (File > New Project > From Template): screen grid, resolution, bezel compensation in cm or inches, orientation; builds quads or DMX fixtures. — [Video Wall Setup](https://docs.madmapper.com/madmapper/6/4.-surfaces/video-wall-setup)

**5. DMX/LED**
- **Fixture types:** Fixture, Line, Circle, Bézier. — [DMX Fixtures](https://docs.madmapper.com/madmapper/6/5.-dmx-and-led-mapping/dmx-fixtures)
- **Fixture definitions:**
  - stored as **`.mmfl`** files
  - pixel types RGB / RGBW / Custom
  - 16 wiring/addressing patterns (Z, serpentine, …)
  - per-pixel patch / UNPATCHED
  - `avoidCrossUniversePixels`

  — same page
- **Per-fixture settings:** DMX filtering None / Box / Anamorphic; response curve; "DMX dip switch" addressing. — same page
- **Moving lights:** colour channels sample the video; Pan/Tilt/Gobo become Slider channels (shown in the inspector, can be timelined or driven by oscillators). DMX Monitor panel. — [Controlling Moving Lights](https://docs.madmapper.com/madmapper/6/5.-dmx-and-led-mapping/controlling-moving-lights)
- **MadLight Recorder:** records outgoing Art-Net/sACN into a MadLight Sequence (optionally with audio) and exports to MiniMad Light. — [MadLight Recorder](https://docs.madmapper.com/madmapper/6/5.-dmx-and-led-mapping/madlight-recorder)
- **Network sending modes:** broadcast, unicast, multicast (sACN). — [Additional Hardware](https://docs.madmapper.com/madmapper/6/13.-setup-and-installation/additional-hardware)

**6. Outputs**
- **Output kinds:** Video, Laser, DMX, Buffers. — [Outputs](https://docs.madmapper.com/madmapper/6/6.-outputs)
- **Per video output:**
  - frame Delay
  - MSAA antialiasing
  - Desktop Window
  - Publish to Syphon/Spout, Publish to NDI, Publish Internal Loopback
  - per-output background image and mask with opacity
  - Save Video Snapshot (PNG 8-bit RGBA, …)

  — same page
- **Templates**, e.g. "SoftEdge Blending 4 Outputs Example", which uses a loopback to keep mappings fixed while cues change the media. — [Loopback](https://docs.madmapper.com/madmapper/6/6.-outputs/loopback-and-advanced-output-techniques)
- **Timeline export:**
  - video as H264, HEVC, ProRes, HAP, HAP Alpha, HAP Q or image sequence, with a quality slider
  - ILDA
  - MadLight sequence (delta-compressed, zipped, chunked for FAT32)
  - audio as WAV, MP3 or M4A

  — [Timeline Export](https://docs.madmapper.com/madmapper/6/6.-outputs/timeline-export)
- **MiniMad:**
  - Video mode: Quad/Triangle/Circle/Mask only, one media, ≤1080p
  - Light mode: DMX sequences with audio
  - OSC on port 1111 + Bonjour; MiniMad Controller module; USB keyboard control

  — [MiniMad](https://docs.madmapper.com/madmapper/6/6.-outputs/minimad)

**7. Laser (MadLaser, paid)**
- **Laser surfaces:** Quad (vectorises video), Lines (Bézier), Circle, Text (stick fonts), 3D (.OBJ wireframe, face culling). — [Getting Started](https://docs.madmapper.com/madmapper/6/7.-laser-madlaser/getting-started-with-madlaser); [3D Object Rendering](https://docs.madmapper.com/madmapper/6/7.-laser-madlaser/3d-object-rendering-for-laser)
- **Laser Render inspector:** Scan/Beam mode, Max Speed, Optimize Angles, In/Out Fade, Soft Close. — [Getting Started](https://docs.madmapper.com/madmapper/6/7.-laser-madlaser/getting-started-with-madlaser)
- **Safety:** arming toggle with a mandatory warning; "Max non-moving Beam Intensity"; unlocking security settings. — same page
- **Laser output settings:**
  - PPS (warning above 45 kpps), ILDA FPS = PPS ÷ point count, Scan Area, Blank Delay
  - masks at partial opacity for audience scanning, "Mask Beams Only"
  - colour calibration: levels, min voltage, response curves, colour delay
  - X/Y distortion correction
  - ILDA frame and movie recording
  - Publish to **PONK**; Publish Internal Loopback

  — [Outputs](https://docs.madmapper.com/madmapper/6/6.-outputs)
- **Real-time vectorisation** (OpenCV-based): Find Paths / Find Contours, threshold, use colour, min/max length, count limit, keep longest/shortest. — [Video Vectorization](https://docs.madmapper.com/madmapper/6/7.-laser-madlaser/real-time-video-vectorization)
- **Laser Dispatch** across projectors (up to 100 kpps scanners); laser soft-edge on Laser Quads. — [Extensions & Companions](https://docs.madmapper.com/madmapper/6/1.-introduction/extensions-and-companions)
- **Laser Scanner** (16×16 dot matrix, camera-based auto-calibration). — [Laser Scanner](https://docs.madmapper.com/madmapper/6/7.-laser-madlaser/tools-laser-scanner)

**8. Modules (full list on the page)**
- Audio Player; Calendar Scheduler (ICS); Control Surface (AKAI APC mini Mk2, APC40 Mk2, Novation Launchpad MK2 / Mini Mk3 / X); Controls Combiner; Cue Scheduler; Device Activity; DMX to OSC; Idle Timeline; DMX Router (Art-Net/sACN to USB-DMX); Macro; MadLight Player; MiniMad Controller; MIDI Out; OSC Out; Oscillator / Oscillator 2D / Oscillator Bank; Pollution / Weather (environmental data); RandomNoise; Startup Timeline; Timeline Scheduler. — [Modules](https://docs.madmapper.com/madmapper/6/8.-modules)
- Also modules, documented elsewhere: Timeline Automation ([Scheduling](https://docs.madmapper.com/madmapper/6/9.-master-settings/scheduling-and-automation)), Firmata ([Arduino](https://docs.madmapper.com/madmapper/6/12.-advanced/arduino-and-firmata-integration)), PJLink ([MadProjectorControl](https://docs.madmapper.com/madmapper/6/12.-advanced/madprojectorcontrol)), MediaPipe and TouchDesigner (6.2).

**9. Master settings**
- Master Output opacity for video, DMX and audio (multiplies everything); 4-band EQ; audio input level. — [Master Settings](https://docs.madmapper.com/madmapper/6/9.-master-settings)
- **Master Speed, Freeze Engine, and Freeze Video & DMX Output** (stops output without stopping playback). — same page
- Global BPM; Video Cursor; Laser Cursor; project Color Palette; "Force media" ratio. — same page
- **Audio-control filters:** Average, Weighted Average, Pulse Detection, Attack Release, Damper. Response curves: None / Linear / Hermite / Catmull-Rom, editable graph. Beat sources: audio, Ableton Link, MIDI clock, tap. — [Audio Input & Beat Detection](https://docs.madmapper.com/madmapper/6/9.-master-settings/audio-input-and-beat-detection)
- **Calendar Scheduler:** imports ICS, recurring events (next 365 days), per-second DTSTART, works offline. **Timeline Scheduler:** by weekday, date and time, "Stop on Loop End". — [Scheduling & Automation](https://docs.madmapper.com/madmapper/6/9.-master-settings/scheduling-and-automation)

**10. Show Sequencer (Timelines)**
- **Track types:**
  - Timeline Player (scenes/cues in a line)
  - Montage (NLE with crossfades; becomes a media; "No Media Behavior" Skip or Black)
  - Audio (Spectrum or Waveform view, routing matrix, "Use as Background")
  - OSC (Float, Integer, String, Color, Bool, Events)
  - MIDI (CC, 14-bit CC, Pitch Bend, Notes)
  - Color tracks and fixture slider tracks (named in the release notes)
  - MadLight (6.2)

  — [Track Types](https://docs.madmapper.com/madmapper/6/10.-timelines/track-types-and-inspectors)
- **Keyframes:** interpolation None / Linear / Bézier / Auto Curve; Simplify; Quantize; record-arm. — [Creating & Editing](https://docs.madmapper.com/madmapper/6/10.-timelines/creating-and-editing-timelines)
- **Markers:** P/ (Pause), L/ (Loop), G/ (Go to), Continue; Follow Actions; manual Go / Go and Play. — [Markers](https://docs.madmapper.com/madmapper/6/10.-timelines/time-markers-and-follow-actions)
- **Clips:** loopable segments; ghostable or consolidated. — [Clips](https://docs.madmapper.com/madmapper/6/10.-timelines/clips); [What's new v6](https://docs.madmapper.com/madmapper/6/1.-introduction/what's-new/madmapper-v6)

**12. Advanced**
- **Mad AI:** credits per prompt; generates Materials, 2D Surface FX and Laser Materials. — [Mad AI](https://docs.madmapper.com/madmapper/6/12.-advanced/mad-ai-extension); [Online Library](https://docs.madmapper.com/madmapper/6/3.-media/online-material-library)
- **PJLink:** discovery, power, mute/shutter, bidirectional state, lamp/info. — [MadProjectorControl](https://docs.madmapper.com/madmapper/6/12.-advanced/madprojectorcontrol)
- **Firmata:** Uno, Mega, Teensy and any board running StandardFirmata or StandardFirmataPlus; PWM and Servo. — [Arduino & Firmata](https://docs.madmapper.com/madmapper/6/12.-advanced/arduino-and-firmata-integration)
- **Scanners menu:** Space, LED and Laser scanners. — [Special Tools](https://docs.madmapper.com/madmapper/6/12.-advanced/special-tools-and-auto-calibration)

**Library**
- In-app Public library of Materials, Laser Materials, 2D FX, 3D FX, Line FX and Laser Line FX.
- Favourites (synchronised since v6).
- Publish privately (kept on your account) or publicly.
- Whole library downloaded on first launch for offline use (v6).

— [Online Material Library](https://docs.madmapper.com/madmapper/6/3.-media/online-material-library); [What's new v6](https://docs.madmapper.com/madmapper/6/1.-introduction/what's-new/madmapper-v6)

### Gaps
- Pages for Timelines Overview, MadLaser Preferences and Laser Visualization & Safety returned an empty body; the HTML existed but held no article text.
- No list of built-in Surface FX names or count was found (only scattered names: Color Controls, Chroma Key, Shatter, Voronoize, Emboss, Channels Shuffle, Curve RGBA/Luma, Vertex Noise, Ascii Art).
- Not read in depth: Keyboard Shortcuts, the full OSC command list, Live Performance (already covered in the earlier note).

---

## A3. Hardware and protocols behind hardware-dependent features

### Takeaway
- **Laser output** is mostly over the network: Ether Dream, ShowNET, IDN, AVB/Dante, PONK, LaserCube Wi-Fi/Ethernet, and probably Moncha. Exceptions: Helios is USB, LaserCube USB works on macOS only, and Pangolin FB3/FB4 needs Pangolin Beyond on Windows.
- **DMX** runs over Art-Net/sACN on the network, or through four or five named USB interfaces.
- **Cameras:** AVFoundation/DirectShow webcams, Canon DSLRs through EDSDK (needed for full-resolution Space Scanner), Blackmagic capture, Kinect One v2, Intel RealSense.

### Cited findings

| Feature | Hardware / protocol | Link type | Source |
|---|---|---|---|
| Laser DAC | **Ether Dream** (16-bit XY); needs a clean network, don't mix with Art-Net | Ethernet | [Additional Hardware](https://docs.madmapper.com/madmapper/6/13.-setup-and-installation/additional-hardware) |
| Laser DAC | **LaserCube**: Wi-Fi, Ethernet and USB; "USB version is Mac only"; prefer Ethernet over Wi-Fi | Network / USB | same |
| Laser DAC | **ShowNET** (Laserworld built-in mainboard; Auto-IP) | Ethernet | same |
| Laser DAC | **Helios** | USB | same; [Outputs](https://docs.madmapper.com/madmapper/6/6.-outputs) |
| Laser DAC | **Pangolin FB3/FB4** through Pangolin Beyond (not QuickShow); Windows only; Beyond licence required | Via Beyond (FB3 = USB and FB4 = network is background knowledge, **unverified**) | [Additional Hardware](https://docs.madmapper.com/madmapper/6/13.-setup-and-installation/additional-hardware) |
| Laser DAC | **IDN** (ILDA Digital Network) | Network | [Extensions & Companions](https://docs.madmapper.com/madmapper/6/1.-introduction/extensions-and-companions); [release history](https://docs.madmapper.com/madmapper/6/15.-troubleshooting/madmapper-release-notes-history) |
| Laser | **AVB / Dante** (audio-network lasers such as LaserAnimation Sollinger); per-device channel count | Network audio | [Getting Started MadLaser](https://docs.madmapper.com/madmapper/6/7.-laser-madlaser/getting-started-with-madlaser); [Additional Hardware](https://docs.madmapper.com/madmapper/6/13.-setup-and-installation/additional-hardware) |
| Laser DAC | **Moncha** (Showtacle) | Not stated (**unverified**; probably network) | [release history](https://docs.madmapper.com/madmapper/6/15.-troubleshooting/madmapper-release-notes-history) |
| Laser data | **PONK** ("Pathes Over NetworK"), in and out, multicast; open-source protocol (Apache-2.0 repo) | Network | same; [github madmappersoftware/Ponk](https://github.com/madmappersoftware/Ponk) |
| USB DMX | garageCube USB-DMX, ShowJockey (Windows needs the Zadig driver), Enttec DMX USB Pro and Pro MK2 (input or output, not both at once), DMXking eDMX2 Pro; Open DMX USB is mentioned in fixes | USB | [DMX Fundamentals](https://docs.madmapper.com/madmapper/6/5.-dmx-and-led-mapping/dmx-fundamentals); [FAQ](https://docs.madmapper.com/madmapper/6/faqs); [release notes](https://docs.madmapper.com/madmapper/6/15.-troubleshooting/madmapper-release-notes-history) |
| Network DMX | Art-Net (Art-Net 4) and sACN nodes: PixLite, Advatek, Enttec, garageCube Art-Net node (8 universes) | Ethernet | [DMX Fundamentals](https://docs.madmapper.com/madmapper/6/5.-dmx-and-led-mapping/dmx-fundamentals); [Additional Hardware](https://docs.madmapper.com/madmapper/6/13.-setup-and-installation/additional-hardware) |
| Scanners | Webcam or USB camera through AVFoundation/DirectShow; **Canon DSLR through EDSDK** for full-resolution Space Scanner ("we only support the Canon SDK") | USB | [FAQ](https://docs.madmapper.com/madmapper/6/faqs); [Special Tools](https://docs.madmapper.com/madmapper/6/12.-advanced/special-tools-and-auto-calibration) |
| Depth cameras | **Kinect ONE (v2)** on Windows, macOS Intel and Apple Silicon (with the Kinect Masker generator); **Intel RealSense** on Windows and macOS up to Monterey | USB | [release history](https://docs.madmapper.com/madmapper/6/15.-troubleshooting/madmapper-release-notes-history) |
| Video I/O | Blackmagic capture **and output** devices (Desktop Video); NDI 6 in and out; Syphon (macOS) / Spout (Windows) | PCIe / TB / network | same; [Media Bin](https://docs.madmapper.com/madmapper/6/3.-media/media-bin) |
| Output expansion | Datapath FX4, Matrox TripleHead2Go / QuadHead2Go, StarTech; DeckLink 8K Pro quad-split | — | [Additional Hardware](https://docs.madmapper.com/madmapper/6/13.-setup-and-installation/additional-hardware) |
| Control | Class-compliant MIDI (with feedback); control surfaces APC mini Mk2, APC40 Mk2, Launchpad MK2 / Mini Mk3 / X; gamepads (PS3/4/5, Xbox, HID); Arduino through Firmata | USB / BT | [Modules](https://docs.madmapper.com/madmapper/6/8.-modules); [Arduino](https://docs.madmapper.com/madmapper/6/12.-advanced/arduino-and-firmata-integration) |
| Projectors | PJLink over the network | Ethernet | [MadProjectorControl](https://docs.madmapper.com/madmapper/6/12.-advanced/madprojectorcontrol) |

### Gaps
- The docs pages for Helios, AVB/Dante and Moncha say "(Information coming soon)".
- MediaPipe camera requirements are not documented.

---

## B1. Materials: exact file format

### Takeaway
A MadMapper **Material** is a **folder** containing:
- exactly one `.fs` fragment shader
- `thumbnail.jpg`, `thumbnail.jpeg` or `thumbnail.png`
- optionally a `.vs` vertex shader, `.glsl` include files and images

The `.fs` file starts with an **ISF-style JSON header in `/*{ … }*/`** followed by GLSL. It is GLSL **150 core** by default, with a `GLSL_VERSION` override.

It is **not** an ISF host file:
- there is no `main()`; instead `vec4 materialColorForPixel(vec2 texCoord)` (and optionally `void materialVsFunc(...)`) is spliced into a MadMapper surface shader
- **multipass is not supported for Materials**

MadMapper adds its own header keys and types: `GENERATORS`, `RASTERISATION_SETTINGS`, `RENDER_SETTINGS`, `RESOURCE_TYPE`, extended `IMPORTED`, `floatRange`, `curve`, string-valued `long`, extra flags, `SIZE`/`ATTACK`/`DECAY`/`RELEASE` on audio inputs. It also adds uniforms (`mm_LastFrame`, `CLOCK_TIME`), macros, `#include` libraries and `SURFACE_IS_*` defines.

The JSON is **lenient**: trailing commas, mixed-case keys, comments and GLSL-style numbers all appear. A strict JSON parser will reject much of the corpus.

### Cited findings — container and files
- "A fragment shader file, ie: "myShader.fs" Remarks: file extension must be .fs and there must be only one .fs in the folder." Thumbnail recommended at 400×300, max 100 kB. Optional `.vs`. Optional embedded images and "sample code that are included in your shaders (name it something.glsl)". — [README](https://github.com/madmappersoftware/MadMapper-Materials/blob/main/README.md)
- Material folders in the repo also contain a `.info` XML file (`<info><author>…</author><date>…</date></info>`). Library metadata: 686 `.info` files in the repo **[corpus]**. — [repo](https://github.com/madmappersoftware/MadMapper-Materials)
- "MadMapper Materials are based on ISF specification… So the "Materials" for MadMapper are not standard ISF shaders. But they use the same jSon header format, same builtin variables (TIME etc.), same macros (IMG_NORM_PIXEL etc.)… you don't implement the function "main", but a function "materialColorForPixel"". — [MaterialsDoc.md](https://github.com/madmappersoftware/MadMapper-Materials/blob/main/MaterialsDoc.md)
- No ISF version is named. Only 2 of 746 files carry `"ISFVSN": "2"` **[corpus]**. The vocabulary (audio/audioFFT, TIMEDELTA, DATE, FRAMEINDEX, `isf_FragNormCoord`) is ISF v2 ([ISF spec, "Differences from the first version"](https://github.com/mrRay/ISF_Spec)). So: an ISF-v2 dialect.
- The shader is "mixed with a MadMapper internal shader that is specific to the surface type (Quad, Surface 3D, Lines, Fixture etc.)". — [MaterialsDoc.md](https://github.com/madmappersoftware/MadMapper-Materials/blob/main/MaterialsDoc.md)

### Cited findings — entry points
- Fragment entry: `vec4 materialColorForPixel( vec2 texCoord )`. `texCoord` is the "position in the input media for this pixel". Used in 638 of 746 `.fs` files **[corpus]**. — [MaterialsDoc.md](https://github.com/madmappersoftware/MadMapper-Materials/blob/main/MaterialsDoc.md)
- Vertex entry, documented as `void materialVsFunc(vec2 uv)`. In the shipped corpus, 2 of 13 `.vs` files use an undocumented overload `materialVsFunc(vec2 posInUvs, vec2 posInSurface)` **[corpus]**.
- Varyings pass between stages with `out`/`flat out` in the `.vs` and `in`/`flat in` in the `.fs` (Raymarching Template). — [Materials/Factory/Raymarching Template](https://github.com/madmappersoftware/MadMapper-Materials/tree/main/Materials/Factory)
- Converting ISF to a Material: rename `void main()` to `vec4 materialColorForPixel(vec2 texCoord)`, use `texCoord` instead of `isf_FragNormCoord`, and `return` the colour instead of writing `gl_FragColor`. — [MaterialsDoc.md](https://github.com/madmappersoftware/MadMapper-Materials/blob/main/MaterialsDoc.md)

### Cited findings — top-level JSON keys (with frequency in 746 `.fs` files) **[corpus]**
- **Shared with ISF:** `INPUTS` (743), `CREDIT` (739), `DESCRIPTION` (718), `VSN` (701), `CATEGORIES` (117), `IMPORTED` (72), `ISFVSN` (2).
- **MadMapper-only:**
  - `RESOURCE_TYPE` (737): `"Material For MadMapper"` in 634 files, `"Laser Material for MadMapper"` in 106. Added 1 Apr 2025, commit "MM: Added resource_type in ISF headers" ([commits](https://github.com/madmappersoftware/MadMapper-Materials/commits/main)).
  - `TAGS` (416): a comma-separated string, not an array.
  - `GENERATORS` (680)
  - `RASTERISATION_SETTINGS` (44)
  - `RENDER_SETTINGS` (93)
  - `GLSL_VERSION` (documented; 0 uses)
- **Undocumented keys seen:**
  - inside settings blocks: `INDEX_COUNT` (12; with laser materials, a number or an input name — looks like a synonym of `POINT_COUNT`), `ENABLE_FRAME_BLENDING` (7), `PREVIEW_ASPECT_RATIO` (4), `VERSION`, `AUTHOR`
  - per-input: `DESCRIPTION` (tooltip), `LABELS`
- `RASTERISATION_SETTINGS` keys: `DEFAULT_RENDER_TO_TEXTURE`, `DEFAULT_WIDTH`, `DEFAULT_HEIGHT`, `DEFAULT_PIXEL_FORMAT` (`"PF_U8_BGRA"` / `"PF_U8_RGBA"`), `REQUIRES_LAST_FRAME` (5.1+; forces render-to-texture and exposes `sampler2D mm_LastFrame`). — [MaterialsDoc.md](https://github.com/madmappersoftware/MadMapper-Materials/blob/main/MaterialsDoc.md)
- `RENDER_SETTINGS.CLAMP_MATERIAL_OUTPUT` (5.2+, default clamps to 0–1). — same source

### Cited findings — INPUT types and keys
- **Types in the corpus:** float (7384), bool (2423), color (744), long (565), point2D (483), int (394), event (191), audioFFT (49), image (31), floatRange (12), audio (7), curve (1). **[corpus]**
- **`floatRange`** is sent as a `vec2` (min, max); `DEFAULT` is `[a,b]`. — [MaterialsDoc.md](https://github.com/madmappersoftware/MadMapper-Materials/blob/main/MaterialsDoc.md)
- **`long`:**
  - MadMapper style: **`VALUES` is an array of strings** (the labels; the shader receives the index as an int); `DEFAULT` is a string, e.g. `"DEFAULT": "Cross"`. Used 556 times, against 3 times for the numeric `VALUES` + `LABELS` form **[corpus]**.
  - Standard ISF `VALUES` (ints) + `LABELS` has been accepted since 5.7.x ("Support standard ISF long declaration ("VALUES" & "LABELS")"). — [release history](https://docs.madmapper.com/madmapper/6/15.-troubleshooting/madmapper-release-notes-history)
- **`event`:** "true for 1 frame" (All Widgets Template comment). — [All Widgets Template.fs](https://github.com/madmappersoftware/MadMapper-Materials/tree/main/Materials/Factory/All%20Widgets%20Template)
- **`curve`:**
  - `"DEFAULT": [x0,y0,x1,y1,…]`, `"MIN":[0,0]`, `"MAX":[1,1]`, `"INTERPOLATION": "catmull_rom"`, `"DISPLAY": "linear"`
  - sampled as a texture: `IMG_NORM_PIXEL(mat_curve, vec2(x,0.5)).r`
  - undocumented except in that template — same source
- **`image`:** a user-selectable media input, sampled with `IMG_NORM_PIXEL` (e.g. BadTV, credited "originally by VIDVOX"). Mipmapping on image inputs since 4.x ("handle mipmapping in IMPORTED images and INPUTS of type image"). — [repo](https://github.com/madmappersoftware/MadMapper-Materials); [release history](https://docs.madmapper.com/madmapper/6/15.-troubleshooting/madmapper-release-notes-history)
- **`audio` / `audioFFT`:**
  - **`SIZE`** (max 512) sets the texture width; the texture is SIZE×1
  - `audioFFT` adds per-bin `ATTACK` / `DECAY` / `RELEASE`
  - standard ISF uses `MAX` for the sample count, not `SIZE`

  — [MaterialsDoc.md](https://github.com/madmappersoftware/MadMapper-Materials/blob/main/MaterialsDoc.md); [ISF spec](https://github.com/mrRay/ISF_Spec)
- **Per-input keys:** `NAME`, `TYPE`, `LABEL` (a `/` creates nested inspector groups, e.g. `"Scale/Animation/Active"`), `DEFAULT`, `MIN` and `MAX` (optional; the template has a float with MIN and no MAX), `FLAGS`, `VALUES`, `LABELS`, `DESCRIPTION`.
- **Key spelling varies:** `"Label"` in mixed case appears in 371 files **[corpus]**, so key lookup must be case-insensitive.
- **FLAGS** (comma-separated string): `button` (2331), `generate_as_define` (170), `no_alpha` (164), `button_grid` (156, on `long`), `hidden` (20), `collapsed` (4), `trigger` (3, makes a bool momentary), `spinbox` (documented). **[corpus]** + [MaterialsDoc.md](https://github.com/madmappersoftware/MadMapper-Materials/blob/main/MaterialsDoc.md)
- **`generate_as_define`:** compiles with `#define <NAME>_IS_<Value>`, with spaces turned into `_` (e.g. `mat_animation_IS_Centered_Filled`, `…_IS_true`). Every change of value therefore needs a recompile. — same source
- **Naming:** prefix `mat_`; "Some names are reserved" (no list given). Surface FX use `fx_`. — same source

### Cited findings — IMPORTED (MadMapper extension of ISF)
- MadMapper writes `IMPORTED` as an **array of objects with `NAME`**. The ISF spec defines `IMPORTED` as a **dictionary keyed by buffer name**. — [MaterialsDoc.md](https://github.com/madmappersoftware/MadMapper-Materials/blob/main/MaterialsDoc.md); [ISF spec](https://github.com/mrRay/ISF_Spec)
- Extra keys:
  - `"TYPE"`: `"2D"` | `"cube"` | `"3D"`. A cube map's `PATH` is either a 6-file array (posx, negx, posy, negy, posz, negz) or a folder. A 3D texture comes from a 2D strip with optional `DEPTH`.
  - `GL_TEXTURE_MIN_FILTER` (LINEAR, NEAREST, and the four MIPMAP variants)
  - `GL_TEXTURE_MAG_FILTER`
  - `GL_TEXTURE_WRAP` (REPEAT, CLAMP_TO_EDGE, MIRRORED_REPEAT)

  — [MaterialsDoc.md](https://github.com/madmappersoftware/MadMapper-Materials/blob/main/MaterialsDoc.md)

### Cited findings — GENERATORS (host-side CPU state that feeds a float uniform)
- Purpose: smooth animation when speed changes, plus filtering of inputs. "Their output is a floating point value."
- Schema: `{ "NAME": …, "TYPE": …, "PARAMS": {…} }`. A param value can be a literal, an INPUT name, or another GENERATOR's name (chaining). — [MaterialsDoc.md](https://github.com/madmappersoftware/MadMapper-Materials/blob/main/MaterialsDoc.md)
- Documented types and params:
  - `time_base` adds speed × dt each frame. Params: speed, reverse, speed_curve (pow, sign kept), strob (hold for N s), bpm_sync (quantise to 1/64…32 beats), link_speed_to_global_bpm (× BPM/120).
  - `animator` (time_base + `shape`: Smooth, In, Out, Linear, Cut, Noise; output 0–1)
  - `pass_thru` (`input_value` = a control URL such as `/custom/BPM/bpm` or `/custom/BPM/bpmPos`)
  - `damper` (hardness 0.1, damping 0.8)
  - `adsr` (attack/decay/release formulas given)
  - `linear_filter` (duration)
  - `ease_filter` (duration, type EaseInOut/EaseIn/EaseOut, curve 1–10)
  - `multiplier` (value1–4)
  - `incrementer` (increment/decrement events)

  — same source
- **Undocumented but used [corpus]:**
  - type `shaper` (params `active`, `input_value`, `shape`)
  - params `reset` (an event input that restarts the generator; see also "Handled "restart" / "reset" in all ISF generators" in the [release history](https://docs.madmapper.com/madmapper/6/15.-troubleshooting/madmapper-release-notes-history))
  - `active`, `max_value`, `bpm_phase_sync` (added in 3.7: "Added bpm_phase_sync parameter to TimeBase generator/filter")
- **Inconsistencies in the docs:**
  - the type list says `"adr"` and `"shape_generator"`, but the examples use `"adsr"`
  - one time_base example uses the key `"FILTERS"` instead of `"PARAMS"`
- **Usage:** generators are declared in 586 of the 638 video materials; `time_base` accounts for 799 of the 850 generators. — [rustjay-engine PR #252](https://github.com/BlueJayLouche/rustjay-engine/pull/252), independent count (Sep 2026)

### Cited findings — uniforms, macros, includes, defines
- ISF uniforms supported in Materials: FRAMEINDEX, TIME, TIMEDELTA, DATE, RENDERSIZE. "RENDERSIZE is only valid if rendering to a texture." — [MaterialsDoc.md](https://github.com/madmappersoftware/MadMapper-Materials/blob/main/MaterialsDoc.md)
- **`PASSINDEX`** is not listed, because there is no multipass.
- **`isf_FragNormCoord`** is replaced by `texCoord` (it appears in only 1 file **[corpus]**).
- **Added uniforms:**
  - `CLOCK_TIME` (wall clock, unaffected by Engine Speed, while TIME is affected)
  - `mm_LastFrame` (sampler2D, requires REQUIRES_LAST_FRAME)
- **Macros:**
  - ISF's `IMG_PIXEL`, `IMG_NORM_PIXEL`, `IMG_THIS_PIXEL`, plus MadMapper's `IMG_NORM_PIXEL_LOD(sampler, uv, lod)` and `IMG_TEXEL_FETCH(sampler, ivec2, lod)` (both need mipmapped filtering)
  - **Raw `texture()` / `texelFetch()` are used directly on samplers:** `texture` in 120 files, `texelFetch` in 45, `IMG_NORM_PIXEL` in 55, `texture2D` only in commented-out or dead code **[corpus]**

  — [MaterialsDoc.md](https://github.com/madmappersoftware/MadMapper-Materials/blob/main/MaterialsDoc.md)
- **`#include "file.glsl"`:**
  - paths are relative to the including file, except the bundled `MadCommon.glsl`, `MadNoise.glsl`, `MadSDF.glsl` and `MadLaserMaterialShapeLibrary.glsl`
  - `#define NOISE_TEXTURE_BASED` plus an imported `noiseLUT.png` switches MadNoise to a lookup texture
  - include counts: MadCommon 523, MadNoise 314, MadSDF 154; case variants such as `MadCOMMON.glsl` occur, so includes must resolve case-insensitively **[corpus]**

  — [MaterialsDoc.md](https://github.com/madmappersoftware/MadMapper-Materials/blob/main/MaterialsDoc.md); [Libraries](https://github.com/madmappersoftware/MadMapper-Materials/tree/main/Libraries)
- **Surface defines (marked "Unofficial", "NOT FOR SHARING"):** `SURFACE_IS_quad`, `SURFACE_IS_circle`, `SURFACE_IS_lines`, `SURFACE_IS_triangle`, `SURFACE_IS_surface3D`, `SURFACE_IS_fixture`, `SURFACE_IS_fixture_line`. — [MaterialsDoc.md](https://github.com/madmappersoftware/MadMapper-Materials/blob/main/MaterialsDoc.md)
- **Multipass and persistent buffers:** "MadMapper Materials don't support multi-pass ISF". The only feedback path is `REQUIRES_LAST_FRAME` / `mm_LastFrame`. Float targets are possible through pixel format plus `CLAMP_MATERIAL_OUTPUT:false`. — same source

### Gaps
- The full list of reserved names was not found.
- The internal surface shader the snippets are spliced into is not published. In particular, how `texCoord` is derived on Lines, 3D surfaces and fixtures is unknown.
- `ENABLE_FRAME_BLENDING`, `PREVIEW_ASPECT_RATIO`, the `shaper` generator and the `hidden`/`collapsed` flags are undocumented; their behaviour is inferred only from their names.
- The GitHub docs were last pushed 1 Apr 2025. v6.x may have added header keys that are not documented there.

---

## B2. Surface FX

### Takeaway
- Surface FX use the same folder layout and header dialect as Materials, but they **receive the surface's media**.
- Fragment entry: `vec4 fxColorForPixel(vec2 mm_FragNormCoord)`. Read the media with `FX_NORM_PIXEL(uv)`, which works whether the source is a texture or an inline Material.
- Optional vertex entry `void fxVsFunc()`, which must set `mm_FragNormCoord` and `gl_Position` itself.
- Three families: 2D (Quad/Triangle/Circle), 3D and Line. Each has different uniforms, which are documented only inside each family's built-in "Empty Template".

### Cited findings
- Three categories: "Surface 2D FX: for surface types Quad, Triangle & Circle; Surface 3D FX: for 3D surfaces; Surface Line FX: for Lines surfaces". 2D FX get the feathering/mask alpha; Lines FX get the "pixel position along the path, path length"; 3D FX get "lights position / settings". These are "documented in the "Empty Template" FX available for each surface type." — [MadMapperSurfaceFxDoc.md](https://github.com/madmappersoftware/MadMapper-Materials/blob/main/MadMapperSurfaceFxDoc.md)
- **Vertex example (2D):** `mm_FragNormCoord = (mm_TextureMatrix*vec4(mm_TexCoord0.xy,0,1)).xy; gl_Position = mm_ModelViewProjectionMatrix * vec4(mm_Vertex.x + …, mm_Vertex.y, 0, 1);`. This shows the built-in attributes and uniforms `mm_Vertex`, `mm_TexCoord0`, `mm_TextureMatrix`, `mm_ModelViewProjectionMatrix`. — same source
- **Common macros:**
  - `FX_NORM_PIXEL(vec2)`
  - `FX_IMG_SIZE()` (returns 1024×1024 when the source is an inline Material)
  - `FX_NORM_PIXEL_LOD`, `FX_TEXEL_FETCH`
  - `#define IS_MATERIAL` when the FX and the Material are compiled into one program

  — same source
- **`"MEDIA"` header dict:** `REQUIRES_TEXTURE` (forces the user to enable "Render To Texture" on a heavy material), plus GL filter and wrap. — same source
- Uniforms: FRAMEINDEX, TIME, TIMEDELTA, DATE (RENDERSIZE is not listed for FX). No multipass. Input prefix `fx_`. — same source
- Since 4.1, FX are editable in the code editor and publishable; there is an online library for 2D, 3D and Line FX. — [release history](https://docs.madmapper.com/madmapper/6/15.-troubleshooting/madmapper-release-notes-history)
- Since v6 the "Surface FX Timebase can be controlled by timelines playback". — [release-notes-v6](https://docs.madmapper.com/madmapper/6/1.-introduction/what's-new/release-notes-v6)
- Mad AI can generate 2D Surface FX. — [Online Material Library](https://docs.madmapper.com/madmapper/6/3.-media/online-material-library)
- **No Surface FX source files are in the public repo.** Only the doc is there; FX ship inside the app or the in-app library. — [repo tree](https://github.com/madmappersoftware/MadMapper-Materials)

### Gaps
- The exact uniform lists for 2D, 3D and Line FX (alpha/feather variables, path length, light uniforms) are only in the in-app Empty Templates. **Not verified.**
- The "Laser Line FX" format is undocumented.

---

## B3. Other shader-based content types

### Takeaway

| Type | Entry function / format | Notes |
|---|---|---|
| **Laser Material** | `.fs` folder, `RESOURCE_TYPE: "Laser Material for MadMapper"`, `void laserMaterialFunc(int pointNumber, int pointCount, out vec2 pos, out vec4 color, out int shapeNumber, out vec4 userData)` | Outputs coloured 2D paths, not pixels |
| **Surface FX 2D / 3D / Line** | `fxColorForPixel` / `fxVsFunc` | See B2 |
| **Laser Line FX** | Undocumented | Listed in the library |
| **ISF media** | Standard ISF `.fs` loaded as its own media type; v6 added render passes | Separate from Materials |
| **Materials on fixtures and lines** | Same Material file; the surface type is detected with `SURFACE_IS_*` | No separate "fixture shader" format |
| **Generators** (media category) | Built-in, not user files | Do not confuse with the `GENERATORS` header key |
| **Notch `.dfx`, TouchDesigner `.tox`, Quartz `.qtz`, Lottie** | Third-party runtimes | Not portable shader files |

### Cited findings
- **Laser Materials:**
  - one call per sample point; default 8192 points or `RENDER_SETTINGS.POINT_COUNT`
  - a change of `shapeNumber` starts a new path; alpha is ignored
  - `RENDER_SETTINGS` keys: `POINT_COUNT`, `MAX_SPEED` (≤4), `SKIP_BLACK`, `PRESERVE_ORDER`, `ANGLE_OPTIMIZATION`, `ANGLE_THRESHOLD` (radians), `ANGLE_MAX_DELAY`, `FIRST_POINT_REPEAT`, `LAST_POINT_REPEAT`, `POLY_FADE_IN`, `MIN_ILDA_POINTS_PER_POLYLINE`
  - previous frame available through `sampler2D mm_LastFrameData`, laid out as a texture POINT_COUNT wide × 3 rows: row 0 = x, y, shape; row 1 = colour; row 2 = userData

  — [LaserMaterialsDoc.md](https://github.com/madmappersoftware/MadMapper-Materials/blob/main/LaserMaterialsDoc.md)
- **Laser shape helper library** `MadLaserMaterialShapeLibrary.glsl`: `sl_init`, `sl_beginPath`, `sl_moveTo`, `sl_lineTo`, `sl_cubicTo`, `sl_quadTo`, `sl_drawBeam`, `sl_drawLine`, ellipse, … ("first draft"). — [MadLaserMaterialShapeLibrary.md](https://github.com/madmappersoftware/MadMapper-Materials/blob/main/Libraries/MadLaserMaterialShapeLibrary.md)
- **Corpus:** 96 files implement `laserMaterialFunc`; 106 headers declare the laser resource type; the repo holds 67 Factory and 42 Online laser material folders **[corpus]**.
- **ISF media type:** "Interactive Shader Format files are GLSL fragment shaders, just like the materials… Note that MadMapper doesn't support multi-pass ISF." — [Media Bin](https://docs.madmapper.com/madmapper/6/3.-media/media-bin). **This conflicts with the v6.0.0 release notes, "+ Support render passes in ISFs".** — [release-notes-v6](https://docs.madmapper.com/madmapper/6/1.-introduction/what's-new/release-notes-v6). The release notes are newer, so the Media Bin page is probably stale. Whether `PERSISTENT` and `FLOAT` pass buffers are honoured is **unverified**.
- **Cue/scene transitions** are built in (fade duration and transition type). No user-authored transition shader format was found. Standard ISF "transition" shaders are defined by the ISF spec ([ISF spec](https://github.com/mrRay/ISF_Spec)), but no MadMapper doc says they work as cue transitions. **Not found / unverified.**
- **DMX fixture definitions** are `.mmfl` files (data, not shaders). — [DMX Fixtures](https://docs.madmapper.com/madmapper/6/5.-dmx-and-led-mapping/dmx-fixtures)

### Gaps
- The Laser Line FX and Surface 3D/Line FX templates are not public.
- The ISF-media feature matrix (passes, persistent buffers, image inputs fed by other media) is not documented beyond the single release-note line.

---

## B4. ISF ↔ MadMapper portability

### Takeaway
- **Standard ISF into MadMapper:** works as-is through the **"ISFs" media type**, including standard `long` VALUES/LABELS (since 5.7.x) and render passes (since 6.0). To make an ISF a *Material*, you must edit it (main → `materialColorForPixel`).
- **MadMapper Material into a standard ISF host (VDMX, VVISF, isf.video editor): breaks.** All 638 published video materials hit at least one incompatibility.
- A reimplementation by a third party (rustjay-engine, Sep 2026) reached **599 of 638 video materials and 98 of 109 laser materials compiling** after implementing the MadMapper extensions. That is a realistic ceiling for an iPad host that sets out to support them.

### Cited findings — what breaks in a standard ISF host
1. **No `main()`.** The entry point is `materialColorForPixel` / `laserMaterialFunc` / `fxColorForPixel`. — [MaterialsDoc.md](https://github.com/madmappersoftware/MadMapper-Materials/blob/main/MaterialsDoc.md)
2. **`GENERATORS`** need host-side CPU integrators; without them those uniforms stay undeclared and compilation fails. — same source
3. **`long` with string `VALUES`** (556 uses) versus ISF's integer VALUES + LABELS. — [ISF spec](https://github.com/mrRay/ISF_Spec); **[corpus]**
4. **Non-ISF types:** `floatRange`, `curve`; `int` (ISF uses `long`). — [ISF spec](https://github.com/mrRay/ISF_Spec) (the allowed types are "event", "bool", "long", "float", "point2D", "color", "image", "audio", "audioFFT")
5. **`IMPORTED` as an array** with `NAME`/`TYPE` cube/3D and GL filter keys, versus ISF's dictionary of 2D images. — [ISF spec](https://github.com/mrRay/ISF_Spec); [MaterialsDoc.md](https://github.com/madmappersoftware/MadMapper-Materials/blob/main/MaterialsDoc.md)
6. **Audio inputs:** `SIZE`/`ATTACK`/`DECAY`/`RELEASE` versus ISF's `MAX`. — same sources
7. **Uniforms:** `mm_LastFrame`, `mm_LastFrameData`, `CLOCK_TIME`; `#include` of the Mad libraries; `SURFACE_IS_*` and `*_IS_<value>` defines; `materialVsFunc` varyings. — same sources
8. **Lenient JSON:** trailing commas, `"Label"` versus `"LABEL"`, `//` comments in the header (docs example), GLSL-style numbers (`360.`, `.5`), booleans as `"True"`, scalar defaults for `point2D`. — **[corpus]**; [Writing Custom GLSL Materials](https://docs.madmapper.com/madmapper/6/3.-media/writing-custom-glsl-materials); [rustjay PR #252](https://github.com/BlueJayLouche/rustjay-engine/pull/252)
- **rustjay's remaining 39 failures:** varyings from a companion vertex shader (8), `generate_as_define` in `#if` (5), cubemap sampling (4); 9 laser files need an `auto_all.glsl` that has its own header. — [rustjay PR #252](https://github.com/BlueJayLouche/rustjay-engine/pull/252)
- Another web host (docsify-isf, MIT) emulates the MadMapper wrapper and the GENERATORS types `time_base`, `incrementer`, `pass_thru`, `multiplier`, filter/damper/ease/animator/adsr on the CPU, and ships ports of MadCommon/MadNoise/MadSDF. — [gllmAR/docsify-isf](https://github.com/gllmAR/docsify-isf)

### Gaps
- Whether MadMapper's ISF-media path honours `IMG_THIS_PIXEL`, image inputs fed from other MadMapper media, `PERSISTENT`/`FLOAT` passes, and ISF transitions was not tested. No public doc covers it.

---

## B5. GLSL dialect

### Takeaway
- The target is **desktop GLSL 150 core** (OpenGL 3.2 core). The `"GLSL_VERSION"` header key can raise it; the editor allows up to 4.1 on macOS and 4.5 on Windows.
- The corpus therefore uses `texture()`, `texelFetch()` and `in`/`out`. It does **not** use `texture2D` or `gl_FragColor` (those appear only in comments).
- None of the 746 files declares `#version`; the host injects it.
- 44 files use precision qualifiers (`highp`/`mediump`), which GLSL 150 accepts and ignores. A converter must tolerate them.

### Cited findings
- "Shaders are compiled using GLSL version 150 core". "You can specify GLSL version in ISF header. By default we use version "150 core"". — [MaterialsDoc.md](https://github.com/madmappersoftware/MadMapper-Materials/blob/main/MaterialsDoc.md); [GLSL Shader Functions Reference](https://docs.madmapper.com/madmapper/6/14.-technical-notes/glsl-shader-functions-reference) ("GLSL version 150 core with OpenGL 3.2 contexts")
- Editor: "materials are coded in GLSL (version max 4.1 for Mac, 4.5 for Windows)". — [Toolbar & Workspace](https://docs.madmapper.com/madmapper/6/2.-the-interface/toolbar-and-workspace)
- Corpus counts (746 `.fs` files) **[corpus]**:
  - `texture(` in 120 files; `texelFetch` in 45; `IMG_NORM_PIXEL` in 55
  - `gl_FragCoord` in 51 (screen-space; meaning depends on the surface)
  - `RENDERSIZE` in 188; `FRAMEINDEX` in 44; `TIME` in 36 (most animation goes through GENERATORS); `DATE` in 3; `TIMEDELTA` in 1
  - `isf_FragNormCoord` in 1; `PASSINDEX` in 0
  - `#version` in 0; top-level `uniform` declarations in 2
- **ISF reference for comparison:**
  - ISF declares `PASSINDEX`, `RENDERSIZE`, `isf_FragNormCoord`, `TIME`, `TIMEDELTA`, `DATE`, `FRAMEINDEX`
  - functions: `IMG_PIXEL`, `IMG_NORM_PIXEL`, `IMG_THIS_PIXEL`, **`IMG_NORM_THIS_PIXEL`** (that spelling, not `IMG_THIS_NORM_PIXEL`), `IMG_SIZE`
  - these "should be used instead of texture2D() or texture2DRect()"

  — [docs.isf.video variables](https://docs.isf.video/ref_variables.html); [docs.isf.video functions](https://docs.isf.video/ref_functions.html); [ISF spec](https://github.com/mrRay/ISF_Spec)
- **Coordinates:** `isf_FragNormCoord` has [0,0] at bottom-left ([ISF spec](https://github.com/mrRay/ISF_Spec)). MadMapper's `texCoord` is the media coordinate; one corpus material is named `a_normcoords_yflip` and fails in rustjay, so there is a possible Y-flip convention issue **(unverified)**. Release 4.0.x fixed "Material Generators were Y flipped". — [release history](https://docs.madmapper.com/madmapper/6/15.-troubleshooting/madmapper-release-notes-history)

### Gaps
- Whether MadMapper on macOS still renders with OpenGL or also with Metal is not stated anywhere. The GLSL 150/4.1 ceiling suggests OpenGL. **Inference.**

---

## B6. Where built-ins live; licence; online library

### Takeaway
- **Built-in materials** live inside the application bundle and are read-only.
- **User and installed materials** are in `<Workspace>/Materials`, by default `Documents/MadMapper/Materials` on both macOS and Windows. In v6, projects also carry copies in `<Project>.madproject/Resources`.
- **The public GitHub mirror** (Factory and Online Library materials plus the libraries) is licensed **Apache-2.0** at the repo level. That is the strongest legal basis for bundling. **But:**
  - about 297 of the 582 Online-Library video materials mention Shadertoy
  - Shadertoy's default licence is CC BY-NC-SA 3.0
  - user-authored items carry their own CREDITs

  So garageCube's Apache label probably cannot relicense third-party code. A commercial iPad app should bundle **only Factory items written by Mad Team / Simon Geilfus / 1024 architecture plus the BSD-licensed libraries**, keep their notices, and let users import anything else themselves.
- **There is no web gallery.** The online library is in-app only (Tools > Library > Public). The GitHub repo is a snapshot dated **1 Apr 2025**.

### Cited findings
- "Bundled materials are inside the application package / folder. You can't modify it. User / installed Materials are located in the "Materials" subfolder of your Workspace folder… on Windows: C:\Users\your_login\Documents\MadMapper\Materials; on macOS: /Users/your_login/Documents/MadMapper". — [README](https://github.com/madmappersoftware/MadMapper-Materials/blob/main/README.md)
- v6 workspace default is "Documents / MadMapper"; `.madproject` has a Resources folder for "materials, generators, 3D objects". — [Updating from MadMapper 5](https://docs.madmapper.com/madmapper/6/15.-troubleshooting/updating-from-madmapper-5); [Project File Structure](https://docs.madmapper.com/madmapper/6/2.-the-interface/madmapper-project-file-structure)
- "When you first start MadMapper, your entire library downloads directly to your computer". — [What's new v6](https://docs.madmapper.com/madmapper/6/1.-introduction/what's-new/madmapper-v6)
- **Repo licence:** GitHub reports `Apache-2.0`. Last push 2025-04-01 ("Added MadLaserMaterialShapeLibrary and demo samples"). — [API: repo](https://api.github.com/repos/madmappersoftware/MadMapper-Materials); [LICENSE](https://github.com/madmappersoftware/MadMapper-Materials/blob/main/LICENSE)
- **Library licences:** MadCommon, MadNoise and MadSDF are "Copyright (c) 2016, Garage Cube… Simon Geilfus" under a BSD-style redistribution licence. MadNoise contains Stefan Gustavson code under MIT. MadCommon has "Portions of code from Romain Dura". — [Libraries/](https://github.com/madmappersoftware/MadMapper-Materials/tree/main/Libraries)
- **Repo composition [corpus]:**
  - Materials/Factory: 42 `.fs`, 2 mentioning Shadertoy. CREDITs: Mad Team 19, Simon Geilfus 8, 1024 architecture 7, Matt Beghin 2, …
  - LaserMaterials/Factory: 65 `.fs`, 1 mentioning Shadertoy
  - Materials/Online Library: 582 `.fs`, **297 mentioning Shadertoy**
  - LaserMaterials/Online Library: 41 `.fs`, 0 mentioning Shadertoy
  - "license" appears in 56 files
- **Shadertoy default licence:** "if you don't place a license on a shader, it will be protected by [CC Attribution-NonCommercial-ShareAlike 3.0 Unported]", quoting shadertoy.com/terms. The primary page returned HTTP 403 to the fetch tool, so this is second-hand. — [GameDev.net](https://gamedev.net/forums/topic/684320-shadertoycom-issue/); [Godot Shaders](https://godotshaders.com/shader/balatro-background-shader/); [shadertoy.com/terms](https://www.shadertoy.com/terms) (not loaded)
- **MadMapper's own guidance:** "Many shaders are released under specific open-source licenses… Comply with any usage restrictions embedded in the original code before performing with it publicly or publishing it back". — [Online Material Library](https://docs.madmapper.com/madmapper/6/3.-media/online-material-library)
- **Publishing options:** Public (available to everyone) or Private (backed up to the user's account). — same page
- **Community collection:** `dinther/madmaterials` ("for Version 6 of MadMapper and upwards"), MIT, last push 2025-11-25. — [github dinther/madmaterials](https://github.com/dinther/madmaterials)
- **Third-party offering of a lower licence:** the rustjay PR vendors MadMapper's libraries "verbatim with their notices" under Apache-2.0. — [PR #252](https://github.com/BlueJayLouche/rustjay-engine/pull/252)

### Gaps
- The exact folder inside `MadMapper.app` (macOS) and the Windows install folder for factory materials, and the v6 offline-library cache path, were not found in the docs. They need checking on an installed copy.
- No EULA clause specific to the bundled materials was found. Nothing beyond the GitHub Apache-2.0 label was checked. Legal review is recommended before shipping any Online Library content.

---

## B7. Converting ISF/GLSL to Metal on iPad at runtime

### Takeaway
The realistic pipeline is: **parse the header yourself** (lenient JSON) → **generate a full GLSL fragment and vertex shader** (wrap the entry function, declare uniforms, emulate GENERATORS on the CPU) → **glslang** (GLSL to SPIR-V, using relaxed Vulkan rules or OpenGL semantics so loose uniforms are allowed) → **SPIRV-Cross** (SPIR-V to MSL) → **compile the MSL on the device with Metal**.

- All the parts are permissively licensed (BSD, MIT or Apache) and are plain C++.
- **mrRay's ISFMSLKit** does exactly this, but it is a **macOS** framework that ships prebuilt macOS `.dylib`s. It would need rebuilding for iOS.
- **naga** cannot ingest MadMapper GLSL directly, because it accepts "GLSL 440+ and Vulkan semantics only".
- **MoltenVK** is evidence that SPIRV-Cross runs at runtime on iOS.

### Cited findings

| Tool | Role | Runs on iOS at runtime? | Licence | Source |
|---|---|---|---|---|
| **ISFMSLKit** (mrRay / Vidvox) | ISF → GLSL (ISFGLSLGenerator) → SPIR-V (glslang fork) → MSL (SPIRV-Cross fork); caches compiled binaries | Described as "a Mac framework"; `extern/` holds only `libGLSLangValidatorLib.dylib` and `libSPIRVCrossLib.dylib`; source for both forks is available. iOS port is **feasible but unverified** | MIT; dependencies BSD, MIT, Apache | [README](https://github.com/mrRay/ISFMSLKit); [LICENSE.txt](https://github.com/mrRay/ISFMSLKit/blob/main/LICENSE.txt); last push 2026-09-16 |
| **ISFGLSLGenerator** | Cross-platform C++ ISF parser and GLSL generator (a subset of VVISF-GL) | Plain C++ (portable, **inference**) | GitHub "NOASSERTION"; ISFMSLKit lists it as BSD | [github](https://github.com/mrRay/ISFGLSLGenerator) |
| **VVISF-GL** | ISF host on OpenGL | OpenGL ES on iOS is deprecated (background, **unverified**) | BSD-3-Clause; last push 2024-12-05 | [github](https://github.com/mrRay/VVISF-GL) |
| **glslang** | GLSL/ESSL → SPIR-V. `-R`: "relaxed verification rules for generating Vulkan SPIR-V, allowing the use of default uniforms"; auto-map bindings and locations | C++ library; can be built for iOS (**inference**; used by ISFMSLKit on macOS) | BSD-3, BSD-2, MIT, Apache-2.0. LICENSE.txt still has a "GPL 3 with special bison exception" section although "Bison was removed long ago" | [README](https://github.com/KhronosGroup/glslang); [LICENSE.txt](https://github.com/KhronosGroup/glslang/blob/main/LICENSE.txt); [StandAlone.cpp](https://github.com/KhronosGroup/glslang/blob/main/StandAlone/StandAlone.cpp) |
| **shaderc** | Google wrapper around glslang with an include resolver | Same as glslang | Apache-2.0 | [LICENSE](https://github.com/google/shaderc/blob/main/LICENSE) |
| **SPIRV-Cross** | SPIR-V → MSL (and GLSL/HLSL) | "tested on Linux, iOS/OSX, Windows and Android"; embedded in the MoltenVK runtime on iOS | Apache-2.0 | [README](https://github.com/KhronosGroup/SPIRV-Cross); [MoltenVK README](https://github.com/KhronosGroup/MoltenVK) ("The converter is embedded in the MoltenVK runtime to automatically convert SPIR-V shaders to their MSL equivalents") |
| **naga** (wgpu) | SPIR-V / WGSL / GLSL → MSL. GLSL input is "GLSL 440+ and Vulkan semantics only" | Rust library, cross-platform | Apache-2.0 / MIT (wgpu repo reports Apache-2.0) | [naga README](https://github.com/gfx-rs/wgpu/tree/trunk/naga) |
| **MoltenVK** | Vulkan on Metal; runtime SPIR-V → MSL | iOS, tvOS, visionOS | Apache-2.0 | [github](https://github.com/KhronosGroup/MoltenVK) |
| **ANGLE** | OpenGL ES on Metal (alternative: run GLSL ES without transpiling to MSL) | Lists iOS | BSD-style (GitHub "NOASSERTION") | [github](https://github.com/google/angle) |
| **Metal runtime compile** | `MTLDevice.makeLibrary(source:options:)` compiles MSL text on the device | Yes (background knowledge; Apple page not fetched, **unverified here**) | Apple SDK | [Apple docs](https://developer.apple.com/documentation/metal/mtldevice/makelibrary(source:options:)) |

- **Real-world proof that the approach handles the MadMapper corpus:** rustjay-engine (shaderc front-end) compiled 599 of 638 materials and 98 of 109 laser materials. Its notes list the needed adaptations: an include resolver with case-insensitive basenames, `long` read as `int`, precision qualifiers dropped, entry-point `out` parameters rewritten as `inout`, `mm_LastFrameData` bound as a texture. — [PR #252](https://github.com/BlueJayLouche/rustjay-engine/pull/252)

### Inferences (for the iPad app; not verified)
- **Minimum loader work for "unmodified" MadMapper files:**
  1. lenient JSON5-like header parser with case-insensitive keys
  2. a wrapper `main()` that calls `materialColorForPixel(texCoord)` (and `materialVsFunc` when a `.vs` exists)
  3. uniform declarations for INPUTS, GENERATORS, `TIME`, `TIMEDELTA`, `FRAMEINDEX`, `DATE`, `RENDERSIZE`, `CLOCK_TIME`
  4. macro definitions for `IMG_*`
  5. `#define <NAME>_IS_<Value>` emission plus a recompile on change
  6. bundled MadCommon, MadNoise and MadSDF (BSD)
  7. CPU implementations of about 10 generator types
  8. render-to-texture plus a last-frame texture
  9. a compile cache keyed by source and defines
- **Cube and 3D textures, `curve` textures and laser materials** are extra work. Laser materials need a different output path (POINT_COUNT×3 float texture).
- **App Review:** compiling user-supplied shader text into GPU code on device is common practice (for example, Metal shader playground apps), but this was not checked against the current App Store Review Guidelines (2.5.2). **Verify.**

### Gaps
- No public iOS build of ISFMSLKit was found.
- No published compile-time benchmark for glslang + SPIRV-Cross on an A14/M1 iPad was found. Caching compiled `MTLLibrary` objects (as ISFMSLKit does with PINCache) is the obvious mitigation.
