# MadMapper as the professional benchmark for an iPad mapping app (state as of November 2026)

> Research date: 2026-11-16. Scope: desktop software only (MadMapper first; HeavyM, Resolume Arena, Millumin, TouchDesigner as references). Mobile apps are covered by another researcher. Market tiers, general pricing and enterprise auto-calibration are in the October 2026 notes (`mapiko/research_notes/.../projection_software_landscape.md` and `field_workflows_pain_points.md`) and are not repeated here.
>
> Method caveats (read before using):
> - Pages were read through a fetch tool that summarises content with a small model. Text in quotation marks is as that tool returned it; treat it as close to verbatim, not guaranteed character-exact. Re-check any quote before printing it as a literal citation.
> - **Reddit is blocked** for both search and fetch in this environment. No r/projectionmapping, r/vjing or r/VIDEOENGINEERING material was obtained. Facebook groups and YouTube comments were also not reachable. User voice here comes from the garageCube forum (primary), plus comparison articles, most of which have a commercial interest (flagged per source).
> - heavym.net returned HTTP 403; HeavyM facts come from search snippets of heavym.net/help.heavym.net and from third-party reviews.
> - Items marked **[snippet]** were seen only in a search-result summary, not on the fetched page. Items marked **[TOC only]** are confirmed to exist as a chapter in the MadMapper 6 manual, but the chapter text was not read.

---

## 1. MadMapper's current version, pricing/licensing, platforms and minimum hardware

### Takeaway
MadMapper is at version 6.x (6.0.0 shipped 19 Nov 2025; the perpetual licence is tied to "6.xx"). It runs on macOS and Windows only, is sold either as a perpetual licence that always includes a spare seat or as a non-renewing monthly rental, and its stated minimum hardware is very low (2 GB RAM, OpenGL 3.3 GPU) — an iPad Air M1 is far above MadMapper's own floor, so the constraint on iPad is the OS and I/O model, not raw power.

### Cited Findings

**Version and release history**
- MadMapper 6.0.0 was announced on the garageCube forum by staff member MADben on Wed 19 Nov 2025 ("MadMapper 6 is OUT!"), headline: "Timelines, native export, refreshed UI, workspaces, offline library and more". The thread has no user replies. — [garageCube forum t=36371](https://forum.garagecube.com/viewtopic.php?t=36371)
- Public beta of v6 opened 27 Nov 2024; the beta ran about a year (Beta 4 ≈ Dec 2024, Beta 13 on 15 Jul 2025, Beta 18 on 5 Sep 2025). — [garageCube forum, MadMapper 6 Beta](https://forum.garagecube.com/viewtopic.php?t=36222); [Beta 13](https://forum.garagecube.com/viewtopic.php?t=36325); [Beta 18](https://forum.garagecube.com/viewtopic.php?t=36341) **[snippet]**
- Later point releases reported in the October 2026 note (not re-verified today): 6.0.3 (Dec 2025), 6.0.8 (Feb 2026), 6.1.1 (Apr 2026), 6.2.0 Beta 2 (16 Oct 2026). — [garageCube forum search](https://forum.garagecube.com/search.php?keywords=crash)
- The official release-notes page lives under "What's New > Release Notes v6" in the manual; the direct URL returned 404 to the fetch tool, so the per-version change list was not read. — [docs.madmapper.com TOC](https://docs.madmapper.com/)

**Pricing and licensing (vendor page fetched 2026-11-16)**
- Perpetual: "From 399€ excl tax", "works forever for the current 6.xx MadMapper version", one extra seat included. Rental: "From 39€/month excl tax", works with current and future versions, months and seats selectable. — [madmapper.com/madmapper/software](https://madmapper.com/madmapper/software)
- **Conflict:** two third-party pages from mid-2026 give "perpetual from €479 excl. tax (2 seats included), or rent from €44/month excl. tax" (Lime Art says prices checked July 2026). The vendor page read today still shows 399/39. Either the third parties quote a different seat/VAT configuration or the price changed and reverted; not resolved. — [Lime Art Group, 17 Sep 2026](https://limeartgroup.com/top-5-video-mapping-software/); [videomapping.store, 2 Jun 2026](https://videomapping.store/madmapper-projection-mapping-software/)
- Seats: "Only rental licenses are sold for one computer. Perpetual licenses start at two seats, including a spare in case of failure during a show." "It's not possible to add seats to your existing license." A licence can be moved between computers after logging out of the previous one; activation needs a server connection. — [MadMapper docs FAQ](https://docs.madmapper.com/madmapper/6/faqs); [madmapper.com FAQ](https://madmapper.com/madmapper/faq)
- Rental never auto-renews. — [videomapping.store](https://videomapping.store/madmapper-projection-mapping-software/)
- "All features are available under any paid license type. Only the Demo version is restricted." There are no feature tiers (unlike HeavyM Live/Pro/Pro+ or Resolume Avenue/Arena). — [MadMapper at a Glance](https://docs.madmapper.com/madmapper/6/1.-introduction/madmapper-at-a-glance)
- Demo limits: watermark on input, output and preview; project load/save disabled; SVG/PNG/PDF export disabled; Spatial Scanner at 1/4 resolution; "DMX lighting devices will blackout once every 30 seconds"; material installation disabled. The demo is "not a version aimed to professional work." — [MadMapper docs FAQ](https://docs.madmapper.com/madmapper/6/faqs)
- Education discount exists for students, teachers and schools (non-commercial); non-profits do not qualify. Software is English-only. — [MadMapper docs FAQ](https://docs.madmapper.com/madmapper/6/faqs)
- Paid add-ons: MadLaser (bundle "MadBundle"), Mad AI (credits per prompt), MadProjectorControl (PJLink; from €19/month or perpetual), MiniMad hardware player (€229 + tax). — [videomapping.store](https://videomapping.store/madmapper-projection-mapping-software/); [madmapper.com/minimad](https://madmapper.com/minimad)

**Platforms**
- "Compatible with MacOs 11+ minimum and Windows 10+ minimum." — [madmapper.com/madmapper/software](https://madmapper.com/madmapper/software)
- **Conflict inside the vendor's own docs:** the Requirements page says macOS 11+; the FAQ says macOS 10.13 High Sierra or later (with a separate legacy build for 10.9–10.12) and names only Big Sur/Monterey for Apple Silicon. The FAQ looks older. — [Requirements](https://docs.madmapper.com/madmapper/6/13.-setup-and-installation/requirements); [FAQ](https://docs.madmapper.com/madmapper/6/faqs)
- Native on Apple Silicon since version 5. Mac and Windows have feature parity. Not meant for virtual machines. — [Requirements](https://docs.madmapper.com/madmapper/6/13.-setup-and-installation/requirements); [FAQ](https://docs.madmapper.com/madmapper/6/faqs)
- No iOS/iPadOS/Android version (confirmed in the October note). — [LazyLighting](https://lazylighting.com/blog/madmapper-alternatives)

**Minimum and recommended hardware**
- Minimum: 300 MB disk, 2 GB RAM, "any GPU compatible with OpenGL 3.3". — [FAQ](https://docs.madmapper.com/madmapper/6/faqs)
- Recommended: 2–4 CPU cores, 8 GB RAM (16 GB+ on Windows), SSD, dedicated GPU. Heavy material use on Windows: "6-8 cores CPU, Nvidia 1080 up to 20xx GPU". "Avoid Intel integrated GPUs and mechanical drives." — [FAQ](https://docs.madmapper.com/madmapper/6/faqs); [Requirements](https://docs.madmapper.com/madmapper/6/13.-setup-and-installation/requirements)
- The docs say a standard MacBook Air is fine for common tasks; heavy shaders, multiple video inputs or large 3D need more GPU. — [Requirements](https://docs.madmapper.com/madmapper/6/13.-setup-and-installation/requirements)
- "Modern Apple Silicon (M-Series) machines utilize unified memory" and are described as efficient for large video workloads, especially with native ProRes hardware decoding. — [Performance Optimization](https://docs.madmapper.com/madmapper/6/12.-advanced/performance-optimization)
- Windows advice: connect displays before launching, because hot-plugging displays under GPU load is described as the most common cause of crashes; use the NVIDIA Studio driver. — [Requirements](https://docs.madmapper.com/madmapper/6/13.-setup-and-installation/requirements)

### Inferences
- MadMapper's own bar for "fine for common tasks" is a fanless MacBook Air. An iPad Air M1 has the same chip class, so 1080p–4K single-output mapping with shader content is plausible on performance grounds. This is an inference from the vendor's hardware guidance, not a benchmark.
- The seat policy (perpetual always ships with a spare seat "in case of failure during a show") is itself a robustness feature: the vendor assumes a pro carries a backup machine. An iPad app should make "open the same show on a second iPad" trivial (file export / iCloud / AirDrop) to meet the same expectation.
- The single SKU with all features is part of MadMapper's professional reputation (no surprise paywalls on site). Tiered paywalls for blending/outputs are a recurring complaint about HeavyM and Resolume (see Q6).

### Gaps
- Exact current build number on 2026-11-16 and the 6.1/6.2 change lists (release-notes page 404 for the fetch tool).
- Upgrade price from v5 to v6 (vendor page shows "from € + tax" with no figure).
- Whether MadMapper renders with OpenGL only or also Metal on macOS: docs state only "OpenGL 3.3"; nothing found on Metal.
- Why third parties list €479/€44 while the vendor page shows €399/€39.

---

## 2. Complete feature taxonomy of MadMapper 6 (with short descriptions)

### Takeaway
MadMapper is organised around one idea — a list of **surfaces**, each with an **input** (which part of the media it shows) and an **output** (where and how it lands on the projector) — and then stacks four further systems on top: media/materials, show sequencing (scenes, cues, timelines, Conductor), a universal "learn" control layer (keyboard, MIDI, OSC, DMX, gamepad, audio), and non-video outputs (DMX/LED, laser). Everything outside the surface/warp/media/cue core is where the product grows beyond what a single-output tablet needs.

### Cited Findings

**A. Core model: surfaces, input vs output**
- The centre of the UI "is split into two views, the Input view and the Stage preview". Input view = choose which part of the source media is mapped (texture coordinates / UVs). Stage (output) view = move surfaces and adjust perspective to fit the physical object. A bar lets you show both or only one. Stage resolution is set by the projector, not the stage size. — [Interface Overview](https://docs.madmapper.com/madmapper/6/2.-the-interface/interface-overview)
- "Link Input and Output Mesh" is on by default, so output edits are mirrored to the input mesh; to edit source geometry independently you enable "Show Input Mesh" and disable the link. — [Warping & Geometry](https://docs.madmapper.com/madmapper/6/4.-surfaces/warping-and-geometry)
- Surfaces list behaves as a layer stack (top = foreground), with rename, show/hide, lock ("Locking prevents accidental setting changes"), duplicate (Cmd/Ctrl+D) and groups. — [Surfaces](https://docs.madmapper.com/madmapper/6/4.-surfaces)
- Toolbar surface tools: Snap to objects, Lock Surfaces Movement, Object Isolation, Object Isolation Groups. Each surface has a scale button, a rotate button and four corner handles; Tab moves to the next handle. — [Interface Overview](https://docs.madmapper.com/madmapper/6/2.-the-interface/interface-overview)

**B. Surface types**
- Quad ("Use the Views to adjust the scale, rotation and perspective of a surface"); Line (click-to-draw, Enter to finish); Triangle ("it may sometimes be more effective to slice the object up into triangles instead of using a Quad"); Circle (four handles, perspective via centre handle); Mask ("Masks don't have textures, they are used to hide parts of the composition on the projector"); 3D Surface (import and calibrate .OBJ). — [Surface Types](https://docs.madmapper.com/madmapper/6/4.-surfaces/surface-types)
- Also in the manual: Surface Groups & Masks, FreeDraw & madLine (freehand/animated line drawing), SVG Import & Animation, Advanced 3D & Scanning, Video Wall Setup. **[TOC only]** — [docs TOC](https://docs.madmapper.com/)
- Laser surfaces (since v5; Laser Circle added in v6) and DMX fixtures are separate surface families in their own tabs. — [videomapping.store](https://videomapping.store/madmapper-projection-mapping-software/); [forum t=36371](https://forum.garagecube.com/viewtopic.php?t=36371)

**C. Warping**
- Corner pin: moving a Quad's four corners is a perspective distortion with the "Perspective" checkbox on. — [Warping & Geometry](https://docs.madmapper.com/madmapper/6/4.-surfaces/warping-and-geometry)
- Mesh warp: set horizontal/vertical subdivisions in the Surface Inspector; Alt+click adds a point, Delete removes; right-click removes a whole row/column; advice is to use few points only where the surface curves. A "Sphereize" mesh preset exists. — [Warping & Geometry](https://docs.madmapper.com/madmapper/6/4.-surfaces/warping-and-geometry); [Surface Types](https://docs.madmapper.com/madmapper/6/4.-surfaces/surface-types)
- Bezier: a Bezier slider turns mesh points into curve points with tangent handles; "Unlink Tangents" for sharp corners; a "Precision" slider adds polygons. — [Warping & Geometry](https://docs.madmapper.com/madmapper/6/4.-surfaces/warping-and-geometry)
- Precision editing: multi-select (box or Shift+click), segment and line selection, arrow keys nudge 1 px, Shift+arrow 10 px. — [Warping & Geometry](https://docs.madmapper.com/madmapper/6/4.-surfaces/warping-and-geometry)
- Per-surface masks drawn inside a surface (freeform, or square/triangle/circle presets) with a Feathering value. — [Warping & Geometry](https://docs.madmapper.com/madmapper/6/4.-surfaces/warping-and-geometry); [Soft-Edge Blending](https://docs.madmapper.com/madmapper/6/6.-outputs/soft-edge-blending)

**D. Media**
- Containers: mov, mp4, m4v, mkv, avi, webm, gif and others; images incl. jpg, png, psd, exr, heic, tiff, webp, pdf, svg; audio wav, mp3, aac, flac, m4a etc.; Lottie JSON vector animation. "Not supported: NotchLC and DXV." — [Media Formats & Video Codecs](https://docs.madmapper.com/madmapper/6/3.-media/media-formats-and-video-codecs)
- Codecs: HAP (recommended; GPU-decoded; good for rapid triggering, reverse, scrubbing), HAP Alpha, HAP Q, HAP R (Windows only); ProRes (hardware-accelerated on macOS via VideoToolbox; not recommended on Windows); H.264/HEVC/AV1/H.266 via FFmpeg but CPU-heavy — for non-linear playback export all-intra. — [Media Formats & Video Codecs](https://docs.madmapper.com/madmapper/6/3.-media/media-formats-and-video-codecs)
- **Conflict in vendor guidance:** the older FAQ says H.264 is the standard recommended codec and HAP for very high resolutions; the v6 performance page says "You must render your installation media using the HAP codec family" and that H.264/HEVC "will instantly bottleneck your CPU". — [madmapper.com FAQ](https://madmapper.com/madmapper/faq); [Performance Optimization](https://docs.madmapper.com/madmapper/6/12.-advanced/performance-optimization)
- Image sequences via a Folder Player (loop, ping-pong, hold, scrub). — [Media Formats & Video Codecs](https://docs.madmapper.com/madmapper/6/3.-media/media-formats-and-video-codecs)
- Live sources: "Accepts Syphon, Spout, NDI, and camera feeds." Output sharing: a projector can be published as Syphon/Spout; NDI out exists (FPS cap advice for NDI output). — [MadMapper at a Glance](https://docs.madmapper.com/madmapper/6/1.-introduction/madmapper-at-a-glance); [madmapper.com FAQ](https://madmapper.com/madmapper/faq)
- Video "up to 16K". — [madmapper.com/madmapper/software](https://madmapper.com/madmapper/software)
- Built-in content: "colors, patterns, grids, text, and generative shaders". — [MadMapper at a Glance](https://docs.madmapper.com/madmapper/6/1.-introduction/madmapper-at-a-glance)

**E. Materials (shader generators) and FX**
- Materials are GLSL/ISF shaders: the manual has "Writing Custom GLSL Materials", an "Online Material Library", a live shader editor, and v6 added ISF render-pass support and offline access to the library (downloaded on first launch) with synchronised Favorites. — [docs TOC](https://docs.madmapper.com/); [forum t=36371](https://forum.garagecube.com/viewtopic.php?t=36371); [CDM, 19 Nov 2025](https://cdm.link/madmapper-timelines-clips-v6/)
- Materials are described by a competitor as "generative, resolution-independent materials controllable by audio, MIDI or OSC" and listed among MadMapper's acknowledged strengths. — [SurfaBeam, 7 Aug 2026](https://www.surfabeam.com/blogs/madmapper-alternative)
- Mad AI extension generates realtime materials, laser materials and 2D effects from prompts; it called an external LLM API (Claude Sonnet 4 in summer 2025) rather than a MadMapper model; credits are bought per generation. — [CDM](https://cdm.link/madmapper-timelines-clips-v6/); [videomapping.store](https://videomapping.store/madmapper-projection-mapping-software/)
- Surface FX, blend modes, opacity/colour controls: exist in the Surface Inspector chapter. **[TOC only]** — [docs TOC](https://docs.madmapper.com/)

**F. Show sequencing: scenes, cues, timelines, Conductor**
- Scene = global snapshot of "the exact state of every surface, fixture, and media file". Cue = a selected subset of parameters (example: "just the geometry of one quad"). Both sit in a grid; rows/columns can be inserted. — [Scenes & Cues](https://docs.madmapper.com/madmapper/6/10.-timelines/scenes-and-cues)
- Per-item fade duration (default 0 s) and transition type; "Launch Quantize" locks triggers to the beat; each can get a control ("Add Control") or OSC address. Changes are not saved automatically: use Record or "Update Scene/Cue". — [Scenes & Cues](https://docs.madmapper.com/madmapper/6/10.-timelines/scenes-and-cues)
- Vendor's own caveat: a Scene stores everything, which "can lead to media restarting, or unexpected behavior while fading between Scenes"; Cues are recommended to keep media playing. — [Scenes & Cues](https://docs.madmapper.com/madmapper/6/10.-timelines/scenes-and-cues)
- v6 timelines: every parameter animatable with keyframes (Bezier to Flat interpolation); track types are montage (movies, materials, generators — cut, chop, rearrange, reverse), audio (unlimited multichannel, FFT view, beat tracking, markers on the spectrum), and OSC/MIDI output; markers with follow actions add simple logic; Ableton-Live-style clips with quantised launch. — [CDM](https://cdm.link/madmapper-timelines-clips-v6/); [videomapping.store](https://videomapping.store/madmapper-projection-mapping-software/)
- Conductor = master timeline, can chase external timecode (MIDI MTC, audio LTC, Art-Net). Grid timelines can sync to BPM and Ableton Link (Link does not drive the Conductor). — [CDM](https://cdm.link/madmapper-timelines-clips-v6/); [forum t=36371](https://forum.garagecube.com/viewtopic.php?t=36371)
- Timeline export bakes a movie per video output, an ILDA file per laser, an audio file and a MadLight DMX sequence; whole project or a loop section. — [forum t=36371](https://forum.garagecube.com/viewtopic.php?t=36371); [videomapping.store](https://videomapping.store/madmapper-projection-mapping-software/)
- Scheduling & automation by ICS calendar triggers lives in Master Settings. — [docs TOC](https://docs.madmapper.com/)

**G. Control layer ("learn")**
- Control List (Cmd/Ctrl+L) with tabs: Keyboard, MIDI, DMX, OSC, Audio, Gamepad, MadMapper (internal sources), Other, All. — [Live Performance & Control](https://docs.madmapper.com/madmapper/6/11.-live-performance-and-control)
- Assigning: right-click any slider/button > Add Control, or a Learn toggle that highlights mappable items by protocol colour (keyboard blue, MIDI green, OSC yellow, DMX purple); the assigned note/CC is shown over the control. — [Live Performance & Control](https://docs.madmapper.com/madmapper/6/11.-live-performance-and-control)
- MIDI: class-compliant devices auto-detected; notes, CC, 14-bit pitch bend; "Feedback Device" for motor faders/LED pads. Keyboard: momentary by default, optional toggle. Gamepad: PS3/4/5, Xbox, generic HID, with range/curve/filter per control. — [Live Performance & Control](https://docs.madmapper.com/madmapper/6/11.-live-performance-and-control)
- OSC: input and feedback ports (TouchOSC named), OSCQuery discovery (TouchDesigner, Vezér, Chataigne), "Copy OSC Address" on any parameter, wildcards such as "/surfaces/*/opacity". — [Live Performance & Control](https://docs.madmapper.com/madmapper/6/11.-live-performance-and-control)
- DMX in via Art-Net, sACN or USB DMX to drive master opacity, scenes, media banks (lighting-desk control). — [Live Performance & Control](https://docs.madmapper.com/madmapper/6/11.-live-performance-and-control)
- Audio as a control source: bands (amplitude, bass, mid, treble), BPM, beat count and divisions; internal generators (OscillatorBank, Macro, etc.); Ableton Link and MIDI clock. Audio input and beat detection are configured in Master Settings; v6 added a 4-band EQ and a multichannel routing matrix. — [Live Performance & Control](https://docs.madmapper.com/madmapper/6/11.-live-performance-and-control); [forum t=36371](https://forum.garagecube.com/viewtopic.php?t=36371)

**H. Outputs, multi-projector, blending**
- "Simultaneously playback content to multiple outputs and displays, each with unique parts of your composition"; "as many projectors as the computer can handle". The FAQ gives no maximum. — [madmapper.com/madmapper/software](https://madmapper.com/madmapper/software); [MadMapper at a Glance](https://docs.madmapper.com/madmapper/6/1.-introduction/madmapper-at-a-glance)
- Soft-edge blending "only applies to Quads": select both overlapping quads, enable Soft Edge, click Auto Setup, then tune Width and Power (gamma) per edge; 10–20% overlap recommended; angled or irregular overlaps need feathered masks instead. Luminance/black-level compensation is not described on the page. — [Soft-Edge Blending](https://docs.madmapper.com/madmapper/6/6.-outputs/soft-edge-blending)
- Each projector has a built-in test pattern and a fullscreen toggle; a calibration card image is used for alignment. — [Soft-Edge Blending](https://docs.madmapper.com/madmapper/6/6.-outputs/soft-edge-blending); [Interface Overview](https://docs.madmapper.com/madmapper/6/2.-the-interface/interface-overview)
- For many outputs on Windows the docs recommend one large 4K/8K output split by hardware (Datapath Fx4, Matrox QuadHead2Go), or Quadro + Quadro Sync II for genlock; several outputs from one consumer RTX "will almost always result in frame tearing". — [Performance Optimization](https://docs.madmapper.com/madmapper/6/12.-advanced/performance-optimization)
- Loopback & Advanced Output Techniques chapter exists. **[TOC only]** — [docs TOC](https://docs.madmapper.com/)

**I. Calibration tools**
- Space Scanner ("does not create a 3D model"): projects black-and-white stripe patterns, a camera records their distortion, and MadMapper computes an image from the projector's point of view, "high-resolution, pixel-perfect", used as a background layer to draw the mapping on. Sources: webcam, USB camera or "supported Canon DSLR". Camera should sit as close to the projector lens as possible; nothing may move during the scan. — [Tools: Space Scanner](https://docs.madmapper.com/madmapper/6/4.-surfaces/tools-space-scanner)
- Full-resolution scanning needs a Canon camera, per a reviewer. — [Lime Art Group](https://limeartgroup.com/top-5-video-mapping-software/)
- 3D calibration of OBJ models (match model points to real points). — [madmapper.com/madmapper/software](https://madmapper.com/madmapper/software); [Surface Types](https://docs.madmapper.com/madmapper/6/4.-surfaces/surface-types)
- LED Scanner (camera finds the position of each LED/pixel) and Laser Scanner are sibling tools. **[TOC only]** — [docs TOC](https://docs.madmapper.com/)

**J. DMX / LED pixel mapping (MadLight)**
- Controls lighting over DMX, Art-Net and sACN; pixel-maps video onto LED arrays and fixtures; LED scanner for spatial calibration; moving-light control; MadLight Recorder; fixture definitions and SVG import/export of fixture layouts. — [MadMapper at a Glance](https://docs.madmapper.com/madmapper/6/1.-introduction/madmapper-at-a-glance); [docs TOC](https://docs.madmapper.com/)
- v6 change: fixtures now sit in the output and sample video surfaces directly, removing the old Syphon/Spout loopback workaround. — [forum t=36371](https://forum.garagecube.com/viewtopic.php?t=36371); [videomapping.store](https://videomapping.store/madmapper-projection-mapping-software/)
- Art-Net 4, universes 0–32767 (software-limited to 16384). — [madmapper.com FAQ](https://madmapper.com/madmapper/faq)

**K. Laser (MadLaser, paid extension)**
- ILDA files, real-time video vectorisation, 3D object rendering for laser, laser warping and soft edge, laser scanner, safety zones/visualisation; v6 added Laser Circle, mask feathering, pincushion distortion correction, "Laser FX" generator. — [docs TOC](https://docs.madmapper.com/); [forum t=36371](https://forum.garagecube.com/viewtopic.php?t=36371)

**L. Standalone playback and installation tools**
- MiniMad: Raspberry Pi 2 player, 1× HDMI up to 1080p (mapped video up to 1080p25), 7 buttons to tweak the mapping on location, plays quads/triangles/circles/masks with mesh warp and perspective exported from one projector, up to 30 units synced over Ethernet, restarts automatically after power loss, lighting mode with up to 64 Art-Net universes. €229 + tax. — [madmapper.com/minimad](https://madmapper.com/minimad)
- Auto-start: put the project in OS startup items + Preferences/Misc "fullscreen at startup" + "Silent Mode" to stop prompts. "There's no other way to achieve this unless you use a MiniMad device". — [madmapper.com FAQ](https://madmapper.com/madmapper/faq)
- MadProjectorControl: PJLink power/shutter scheduling. Arduino/Firmata integration for servos and actuators. Mass-deploy installation scripting. — [videomapping.store](https://videomapping.store/madmapper-projection-mapping-software/); [MadMapper at a Glance](https://docs.madmapper.com/madmapper/6/1.-introduction/madmapper-at-a-glance)

**M. Modules**
- "Internal modules for generative content, specialized logic, and interactive routing" (e.g. Timeline Scheduler and Timeline Automation modules). Chapter has no sub-pages listed. — [docs TOC](https://docs.madmapper.com/); [forum t=36343](https://forum.garagecube.com/viewtopic.php?t=36343) **[snippet]**

**N. Project handling**
- Projects live in workspace folders; File Collect gathers all referenced media into one directory to prevent "Missing File" errors; File > Export Project To copies the project (optionally with resources); Merging Projects is documented; autosave and rolling backups (see Q5). — [Project Backup & Recovery](https://docs.madmapper.com/madmapper/6/12.-advanced/project-backup-and-recovery); [docs TOC](https://docs.madmapper.com/)

### Inferences
- The taxonomy divides cleanly into three rings. **Ring 1 (the mapping core):** surfaces + input/output + corner-pin/mesh/bezier + masks + media + test pattern + fullscreen output. **Ring 2 (the show):** scenes/cues, fades, timelines, audio reactivity, learn-anything control. **Ring 3 (other outputs and automation):** multi-projector blending, DMX/LED, laser, scanners, MiniMad, modules, PJLink. Rings 1–2 are what every comparison article describes when it calls MadMapper "precise" and "show-ready"; Ring 3 is what makes it "the reference tool" for installations.
- Soft-edge blending in MadMapper is comparatively basic (quads only, width + gamma, no documented black-level compensation). Its "pro" reputation does not come from blending sophistication.

### Gaps
- Not read (TOC only): Surface Inspector details (blend modes, FX list, colour controls), FreeDraw/madLine, SVG animation, Video Wall Setup, Advanced 3D & Scanning, LED Scanner, DMX Fixtures, MadLaser chapters, Modules list, Toolbar & Workspace, Expert Mode, Keyboard Shortcuts.
- Number and names of built-in Materials and Surface FX; no count found.
- Whether camera input on macOS accepts an iPhone (Continuity Camera) for the Space Scanner: not stated.

---

## 3. Why professionals pick MadMapper over Resolume / HeavyM / Millumin / TouchDesigner; what it is best and weakest at

### Takeaway
Across 2026 comparison pieces and forum posts, MadMapper is chosen when **mapping itself is the job**: complex or irregular geometry, installations, and video + LED + laser in one project, with the Space Scanner and the surface-list/input-output workflow as the named reasons. It is considered weak as a live performance instrument (no A/B mixer, "closer to patching than performing"), weakly documented, and historically weak at playlists/sequencing — the gap v6's timeline was built to close.

### Cited Findings

**Best at (reasons given for choosing it)**
- "The reference tool for mapping specifically." Recommended for "complex architecture, LED or lasers"; with the Space Scanner you can "switch the projector off and keep building the show at home." — [Lime Art Group, 17 Sep 2026](https://limeartgroup.com/top-5-video-mapping-software/) (sells VJ content)
- "MadMapper crushes it in UI/UX for both projection and LED mapping. No contest." and "In our experience of over 12 years with MadMapper is truly reliable" — user Lumenarius, 28 Dec 2024. — [garageCube forum t=36243](https://forum.garagecube.com/viewtopic.php?t=36243)
- "MM6 is certainly a step up in the Game of LED and really leaves resolume behind." — user littlejohn, 4 Jan 2025. — [garageCube forum t=36243](https://forum.garagecube.com/viewtopic.php?t=36243)
- A hands-on reviewer lists MadMapper's strengths as: precision mapping for complex, irregular geometry and multi-projector setups; Space Scanner ("A true game changer for complex installations"); native LED processor mapping, DMX and (only one of the three) native laser; full timeline and cue system; MiniMad export for unattended installs; receiving Syphon/Spout from Resolume. — [Studio Z, 16 May 2026](https://studio-z.ca/madmapper-vs-heavym-vs-resolume/) (author is a MadMapper educator partner and HeavyM ambassador)
- Even a competitor's "alternatives" page concedes most searchers "are not unhappy with MadMapper", and names as its real strengths: live texture input via Syphon/Spout ("that connection is the workflow"), DMX/Art-Net/LED fixtures in the same project, shader materials, and MIDI/OSC control plus a long body of tutorials and forum answers. — [SurfaBeam, 7 Aug 2026](https://www.surfabeam.com/blogs/madmapper-alternative)
- An AlternativeTo commenter: MadMapper lacks Resolume's A/B mixing but has a strong video player, compositing, and cues/timelines triggered by MIDI, OSC or DMX. — [AlternativeTo MadMapper](https://www.alternativeto.net/software/madmapper/)
- Roundups steer architectural, laser and LED installation work to MadMapper; one credits it with the strongest 3D object mapping and LED matrix control. — [Techjockey 2026](https://www.techjockey.com/us/blog/projection-mapping-tools); [ONES](https://ones.com/blog/top-8-projection-mapping-tools-for-stunning-visual-displays/) **[snippet]**
- Historical root of the reputation: a 2011 review attributed MadMapper's popularity to mapping that felt simpler and more intuitive than earlier tools. [OLDER, 2011] — [Skynoise](http://www.skynoise.net/2011/07/15/madmapper-review/) **[snippet]**
- CDM (Nov 2025) calls it "matured into a broadly versatile media tool" and says timelines matter more to paying pros than the AI features. — [CDM](https://cdm.link/madmapper-timelines-clips-v6/)

**Versus Resolume specifically**
- "If your mapping shapes are not that complicated and it's a live show — go for Resolume." Resolume mapping of complex geometry is slower: reference photo, slice creation, per-surface adjustment. — [Studio Z](https://studio-z.ca/madmapper-vs-heavym-vs-resolume/)
- Resolume is "The mapping tool for people who are performing, not installing"; its slow mapping workflow "is the price of a tool designed to perform first and map second." — [Lime Art Group](https://limeartgroup.com/top-5-video-mapping-software/)
- Common hybrid: Resolume (or TouchDesigner) generates content and sends it via Syphon/Spout into MadMapper for the mapping. — [Studio Z](https://studio-z.ca/madmapper-vs-heavym-vs-resolume/); [Lime Art Group](https://limeartgroup.com/top-5-video-mapping-software/)
- Counter-view: a Resolume-blog interviewee keeps mapping inside Resolume for setup speed (Arena advanced output, cross-screen snapping) and fewer apps to run. — [Resolume blog](https://resolume.com/blog/tag/chaser) **[snippet]**

**Weak at**
- "Not a live mixer, with no real-time crossfader for performance"; smaller, less visible community; less layout customisation than Resolume; fragmented tutorials. — [Studio Z](https://studio-z.ca/madmapper-vs-heavym-vs-resolume/)
- "Building a show inside MadMapper feels closer to patching than performing"; interface will feel "cold" to VJs. — [Lime Art Group](https://limeartgroup.com/top-5-video-mapping-software/)
- Playlists/multi-file shows before v6: "MadMapper doesn't really do this well. I have tried lots of ways for years", playlist creation in v5 "either non-existent or kind of hacky" — the "ONLY REASON" that user kept Resolume Avenue. After testing v6: "The new timeline feature is a game changer" and "YES. MadMapper 6 can replace Resolume Avenue in our workflow AND THEN SOME!" — Lumenarius, 28 Dec 2024. — [garageCube forum t=36243](https://forum.garagecube.com/viewtopic.php?t=36243)
- No DXV or NotchLC playback; Resolume's DXV is cited as an advantage for high-frame-rate 4K. — [Media Formats](https://docs.madmapper.com/madmapper/6/3.-media/media-formats-and-video-codecs); [videomapping.store](https://videomapping.store/madmapper-projection-mapping-software/)
- Millumin is rated stronger for cue/timeline handling in one comparison table (MadMapper "only gaining it at v6"). — [search summary of SurfaBeam/Lime Art roundups](https://limeartgroup.com/the-mega-list-of-vj-software-and-tools/) **[snippet]**

### Inferences
- What pros call "professional" in MadMapper is mostly **workflow shape**, not exotic features: (1) a persistent list of named, lockable, groupable surfaces; (2) separation of "what content" (input) from "where it lands" (output) so content can change without touching alignment; (3) pixel-level nudging; (4) everything controllable from outside; (5) one project spanning video, LED and laser. Items 1–4 are fully reproducible on a tablet.
- The Space Scanner's praised benefit is "keep working with the projector off / at home". On an iPad with a built-in camera, a "photo from projector position as editing background" feature targets the same benefit with far less machinery (inference; a true structured-light scan would need camera/projector sync on iPadOS, feasibility not researched here).
- MadMapper's "weak at live mixing" is not a weakness to copy-fix for this product; Lazy-Lighting-style apps and Resolume own that. The under-served combination is "easy" + "precise surfaces" + "reliable cue playback".

### Gaps
- No Reddit, Facebook-group or YouTube-comment testimony (blocked/unreachable). The "why I chose MadMapper" evidence rests on two forum users and several commercially interested reviewers.
- No usage statistics on which features MadMapper users actually use; "rarely used" classifications in Q7 are inference.
- No G2/Capterra review text retrieved (SaaSHub pages are boilerplate and were disregarded).

---

## 4. Complaints and feature requests about MadMapper

### Takeaway
The best-documented complaints are (1) documentation and learnability — a years-long forum thread asking for a real manual; (2) show-logic pitfalls — scenes that restart media or overwrite mapping, and cues that must be re-edited one by one after recalibration; (3) workflow regressions and rough edges during the v5-to-v6 transition (cue grid navigation, pause behaviour, scheduler options); (4) stability sensitivity to drivers, display hot-plug and third-party hooks; and (5) price and version-locked perpetual licences. No complaint specifically about "input vs output view confusion" was found in the sources reachable.

### Cited Findings

**Documentation / learning curve**
- Thread "The lack of learning materials cheapens MadMapper" (Aug 2019–Mar 2022): original poster (4 years of live-event use) was "looking up how to do things in a comically unproductive way". Staff pointed to video playlists; a user called that a "Laughable response to a genuine concern." Another: "PLEASE PLEASE PLEASE hire a technical writer to create a user manual for this powerful, complex program." Staff (franz, Feb 2020): "having a descent MM manual is a real concern for us" / "We're on it .... but that thing takes ages." In 2022 a user found the documentation links dead; another: "The MM OSC Channels guide is particular poor" and GLSL shader writing is hard to get into. [OLDER, 2019–2022] — [garageCube forum t=34892](https://forum.garagecube.com/viewtopic.php?t=34892)
- Status in 2026: a structured v6 manual now exists at docs.madmapper.com with 15 chapters (so the specific "no manual" complaint is at least partly answered). — [docs.madmapper.com](https://docs.madmapper.com/)
- Still in 2025–2026: "the advanced cue settings are not really well documented in the manuals" (littlejohn, Jan 2025); "Fragmented tutorials leave gaps" (Studio Z, May 2026). — [forum t=36243](https://forum.garagecube.com/viewtopic.php?t=36243); [Studio Z](https://studio-z.ca/madmapper-vs-heavym-vs-resolume/)
- "A suite you use rarely is a suite you re-learn every time." and "a lot of real projection work uses only a narrow slice of what a desktop suite offers." — [SurfaBeam, 7 Aug 2026](https://www.surfabeam.com/blogs/madmapper-alternative) (competitor)
- Software is English-only. — [MadMapper docs FAQ](https://docs.madmapper.com/madmapper/6/faqs)

**Scenes/cues vs mapping (the most product-relevant complaint)**
- "if we change the mapping calibration we have to go into every cue instance and update that calibration"; with five shows the problem "compounds vastly." — Lumenarius, Dec 2024. — [forum t=36243](https://forum.garagecube.com/viewtopic.php?t=36243)
- Workaround by another user: "I use seperate video loopbacks for the content which output into individual quads... this way when I change the mapping it doesn't affect the content." And: "don't use scenes unless you want a surprise after you have mapped everything nicely!" — littlejohn, Jan 2025. — [forum t=36243](https://forum.garagecube.com/viewtopic.php?t=36243)
- The manual itself warns that Scenes "can lead to media restarting, or unexpected behavior while fading between Scenes." Live changes to a scene/cue are not saved unless you Record/Update. — [Scenes & Cues](https://docs.madmapper.com/madmapper/6/10.-timelines/scenes-and-cues)

**v6 timeline transition (beta period, Nov 2024–Sep 2025)**
- "Timeline jamming" (Nov 2024): a user who jumped between many scenes with a game controller lost row/column navigation in v6; his marker-based substitute made generative content visibly skip on each jump. Staff: "We'll correct this asap." — [forum t=36224](https://forum.garagecube.com/viewtopic.php?t=36224) **[snippet]**
- No way (at beta) to fire a whole grid column of timelines together. — [forum t=36222](https://forum.garagecube.com/viewtopic.php?t=36222) **[snippet]**
- Spacebar pause/resume snapped back to the start; users asked for a dedicated pause button. — [forum t=36235](https://forum.garagecube.com/viewtopic.php?t=36235) **[snippet]**
- Beta 13 partly walked the redesign back: Cues and Scenes returned as distinct items and animation became opt-in. — [forum t=36325](https://forum.garagecube.com/viewtopic.php?t=36325) **[snippet]**
- "Cue Scheduler, No more From/To time options??" (Sep 2025): time-range automation did not carry over to v6's scheduler modules; workarounds involve chaining or multiple modules. — [forum t=36343](https://forum.garagecube.com/viewtopic.php?t=36343) **[snippet]**

**Stability and performance**
- Forum search shows ~380 hits for "crash"; 2023–2026 release notes repeatedly fix crashes on sleep/wake, audio/network device hot-plug, loading older projects, multi-select of clips, and macOS OpenGL shader compilation (from the October 2026 note). — [garageCube forum search](https://forum.garagecube.com/search.php?keywords=crash)
- Vendor-acknowledged triggers: hot-plugging displays under GPU load (most common crash cause on Windows), OBS "Game Capture" hook, eGPU preference on macOS, missing Media Foundation DLLs on Windows N, Canon Utility interfering with the scanner. — [Requirements](https://docs.madmapper.com/madmapper/6/13.-setup-and-installation/requirements); [madmapper.com FAQ](https://madmapper.com/madmapper/faq)
- A looping fullscreen installation failing after ~25–30 minutes, fixed only by relaunch; a reply blamed the graphics driver. [OLDER, ~2018, v3.x] — [forum t=10444](http://forum.garagecube.com/viewtopic.php?f=21&t=10444) **[snippet]**
- Weak GPUs: "Avoid Intel integrated GPUs"; H.264/HEVC "will instantly bottleneck your CPU"; several outputs from a consumer GPU tear. — [FAQ](https://docs.madmapper.com/madmapper/6/faqs); [Performance Optimization](https://docs.madmapper.com/madmapper/6/12.-advanced/performance-optimization)
- Autosave causes a visible framerate dip (the app shows a 10-second countdown so it can be cancelled when live). — [Project Backup & Recovery](https://docs.madmapper.com/madmapper/6/12.-advanced/project-backup-and-recovery)

**Price, licensing, platform**
- Perpetual licences are locked to 6.xx (next major version is a paid upgrade); the demo cannot save or load, so it is evaluation-only. — [Lime Art Group](https://limeartgroup.com/top-5-video-mapping-software/); [madmapper.com/madmapper/software](https://madmapper.com/madmapper/software)
- Cost is the stated top reason people search for alternatives ("The budget genuinely will not stretch"); desktop-only workflow means a "laptop-to-wall loop" when adjusting a map. — [SurfaBeam](https://www.surfabeam.com/blogs/madmapper-alternative) (competitor)
- Price flagged as a hurdle for hobbyists and small outfits. — [SaaSHub](https://www.saashub.com/compare-touchdesigner-vs-madmapper) **[snippet; low-quality aggregator]**
- Extras cost more: MadLaser, Mad AI credits, MadProjectorControl. Full-resolution Space Scanner needs a Canon camera. — [videomapping.store](https://videomapping.store/madmapper-projection-mapping-software/); [Lime Art Group](https://limeartgroup.com/top-5-video-mapping-software/)

**Small UX requests**
- Typing an output position by hand drops the aspect-ratio lock that Shift-drag keeps (Feb 2022); staff called it "an interesting feature request." — [forum t=35630](https://forum.garagecube.com/viewtopic.php?t=35630) **[snippet]**
- A third-party show-control project could not find any documented OSC or command-line way to switch MadMapper's output to fullscreen; it falls back on the "start fullscreen" preference. — [GitHub LTCPlay PR #176](https://github.com/jholmes09/LTCPlay/pull/176) **[snippet]**

### Inferences
- The cue/recalibration complaint is a direct design lesson: **cues must never store geometry by default.** Keep "mapping" (surfaces, warp, masks, blending) in a layer that cues cannot overwrite unless the user explicitly asks; cues store only content and look. MadMapper users reach this only through loopback workarounds.
- "Scenes restart media" and "live edits aren't saved to the cue" are both surprising behaviours; an easy app should make cue recall non-destructive (media keeps playing unless the cue changes it) and offer an obvious "update this cue" affordance.
- The v6 beta history shows that even expert users resist a timeline-only model: grid-triggered scenes/cues (jamming) and timelines (scripted shows) are different jobs, and both are wanted.
- The "laptop-to-wall loop" is a complaint a tablet removes by construction — the user can stand at the surface. This is the single strongest structural advantage of the iPad form factor against MadMapper.

### Gaps
- No verified complaint about the input/output view concept being confusing (searched; nothing found on reachable sites). HeavyM-side marketing implies it ("no input/output routing to configure"), see Q6.
- No Reddit/Facebook/YouTube user complaints (blocked).
- Whether the v6 beta issues (grid navigation, pause, scheduler ranges) were fixed in 6.0–6.2 is unknown (release notes not readable).

---

## 5. What makes software "show-robust" in practice, and what MadMapper implements

### Takeaway
MadMapper covers robustness mostly with plain, unglamorous mechanisms: non-destructive autosave with crash-recovery prompt, rolling backups on every save, media collect/export for moving shows, per-surface lock and global movement lock, fullscreen-at-startup plus "Silent Mode" for unattended installs, a spare licence seat, and a hardware player (MiniMad) that reboots itself after power loss. It has no documented watchdog, no automatic failover, no show-wide "locked show mode", and no documented output-on-error behaviour (black/freeze).

### Cited Findings

**Implemented in MadMapper**
- AutoSave writes recovery snapshots to the `MadMapperProjectData/` sub-folder at a set interval (e.g. every 5 minutes) without overwriting the real project file: "you can always reload the project to the exact state you manually saved it." — [Project Backup & Recovery](https://docs.madmapper.com/madmapper/6/12.-advanced/project-backup-and-recovery)
- "A countdown will appear 10 seconds before the AutoSave triggers", cancellable if you are live or want to avoid a framerate dip; a toolbar button disables autosave until quit. — [Project Backup & Recovery](https://docs.madmapper.com/madmapper/6/12.-advanced/project-backup-and-recovery)
- Crash recovery: after an unexpected quit, MadMapper offers to recover the autosave state at next launch. — [Project Backup & Recovery](https://docs.madmapper.com/madmapper/6/12.-advanced/project-backup-and-recovery)
- Every manual save backs up the previous version; "Max Backup Count" limits how many are kept. — [Project Backup & Recovery](https://docs.madmapper.com/madmapper/6/12.-advanced/project-backup-and-recovery)
- Workspaces + File Collect + "Export Project To" prevent "Missing File" errors when moving to the show machine. — [Project Backup & Recovery](https://docs.madmapper.com/madmapper/6/12.-advanced/project-backup-and-recovery)
- Locks: per-surface lock, and a toolbar "Lock Surfaces Movement" toggle. — [Surfaces](https://docs.madmapper.com/madmapper/6/4.-surfaces); [Interface Overview](https://docs.madmapper.com/madmapper/6/2.-the-interface/interface-overview)
- Unattended start: project in OS startup items, fullscreen-at-startup preference, Silent Mode "to stop prompts in permanent installations". — [madmapper.com FAQ](https://madmapper.com/madmapper/faq)
- Scheduling via ICS calendar triggers; PJLink projector power/shutter scheduling via MadProjectorControl. — [docs TOC](https://docs.madmapper.com/); [videomapping.store](https://videomapping.store/madmapper-projection-mapping-software/)
- Stable frame rate tools: manual Engine FPS cap; HAP for GPU decode; storage read-rate guidance ("You must mathematically ensure that the sustained read speed of your drive heavily exceeds" the combined data rate). — [madmapper.com FAQ](https://madmapper.com/madmapper/faq); [Performance Optimization](https://docs.madmapper.com/madmapper/6/12.-advanced/performance-optimization)
- Spare seat with every perpetual licence "in case of failure during a show". — [MadMapper docs FAQ](https://docs.madmapper.com/madmapper/6/faqs)
- Timeline export to baked movies per output lets a show run on a dumb player instead of the live app. — [forum t=36371](https://forum.garagecube.com/viewtopic.php?t=36371)
- MiniMad "restarts automatically without user intervention" after a power failure and can run autonomously for long periods. For permanent installs a reviewer says "a computer is the weak link" and recommends it. — [madmapper.com/minimad](https://madmapper.com/minimad); [Lime Art Group](https://limeartgroup.com/top-5-video-mapping-software/)
- Blend tolerance advice: more overlap "gives more tolerance if a projector shifts during an event". — [Soft-Edge Blending](https://docs.madmapper.com/madmapper/6/6.-outputs/soft-edge-blending)

**What pros expect in practice (from the October field-workflow note; not re-researched)**
- UPS on visual computers "so a brief power flicker doesn't turn the screens black"; backup playback path confirmed in pre-production. — [Ticket Fairy](https://www.ticketfairy.com/blog/audio-lighting-and-tech-maintenance-during-the-festival); [Chipshow](https://www.chipshow.com/outdoor-festival-led-spec-guide/)
- Affordable-tier reality: no turnkey failover; VJs carry a spare laptop or a cheap backup player and switch manually. — [VDMX VJ Travel Kit](https://vdmx.vidvox.net/tutorials/vj-travel-kit-whats-in-our-bag)
- A central operator "who can pause or black out" is required on facade shows. — [Ticket Fairy, facades](https://www.ticketfairy.com/blog/lighting-projection-mapping-on-facades-for-urban-festivals)
- General warning that unattended runs can drop out or close overnight. — [Lime Art Group](https://limeartgroup.com/top-5-video-mapping-software/)

**Not found / apparently not implemented in MadMapper**
- No built-in watchdog or auto-relaunch after a crash was mentioned in the FAQ or backup chapter. — [madmapper.com FAQ](https://madmapper.com/madmapper/faq)
- No show-wide kiosk/"locked show" mode found; only surface locks. — [Interface Overview](https://docs.madmapper.com/madmapper/6/2.-the-interface/interface-overview)
- No documented remote OSC/CLI command to force fullscreen output (per a third-party integrator). — [GitHub LTCPlay PR #176](https://github.com/jholmes09/LTCPlay/pull/176) **[snippet]**

### Inferences
- A "show-robust" checklist that a tablet app can implement fully, ranked by how often the sources mention the underlying failure:
  1. External output never shows UI; it is a dedicated clean feed (on iPad, a separate external-display scene rather than mirroring).
  2. Autosave that never overwrites the user's saved state + recovery prompt + rolling versions ("revert to last night's alignment").
  3. Self-contained show package (all media collected) that opens identically on a second device.
  4. Show/lock mode: geometry locked, edits blocked, accidental touches ignored — more important on a touchscreen than on desktop.
  5. Auto-resume: relaunch into the last show, straight to output, no prompts (MadMapper's "Silent Mode" + fullscreen-at-startup equivalent).
  6. Media preflight: warn on codecs/resolutions the device cannot decode smoothly, before the show.
  7. Defined behaviour on display disconnect/reconnect (resume output automatically; hold last frame or black by user choice). MadMapper names display hot-plug as its top Windows crash cause, so handling this gracefully would exceed the benchmark.
  8. Panic controls: instant blackout and freeze.
- iPad-specific robustness risks that MadMapper does not face (unverified here, flag for the platform researcher): the OS may suspend or terminate a backgrounded app, incoming notifications/calls, auto-lock, thermal throttling in a hot booth, and one USB-C port shared between power and video (needs a hub with power pass-through).

### Gaps
- No practitioner source was found that lists "robustness requirements" for prosumer mapping software as such; the list above is assembled from MadMapper's implemented features and the October field notes.
- Whether MadMapper preloads media or how fast large projects load: not documented on the pages read.
- What MadMapper outputs on a missing file or decode error (black? last frame?): not found.

---

## 6. Reference points: HeavyM ("easy desktop"), Resolume Arena advanced output, Millumin, TouchDesigner kantanMapper/stoner

### Takeaway
HeavyM's simplification is to remove the input side and the routing entirely: you draw shapes straight onto the real object and drop ready-made, auto-audio-reactive effects into them. What reviewers say it lacks against MadMapper is exactly the "pro" ring: scripted timeline/cue shows (gated or basic), multi-projector blending (Pro tier), camera scanning, laser, serious LED, and project reuse. Resolume is a performance tool with mapping attached; Millumin is a cue/timeline theatre tool on Mac only; TouchDesigner's kantanMapper/stoner are capable 2D mappers buried in a tool whose learning curve is "the steepest by a wide margin".

### Cited Findings

**HeavyM**
- Simplifications: you "draw shapes directly onto the real-world surface in front of you"; "There is no composition to set up" and no reference photo or input/output routing; sound reactivity is automatic; the snap tool is "fantastic"; CPU/GPU load is lighter; building eight scenes took the least time of the three tools tested. — [VJ Union, 16 May 2026](https://vjun.io/zsabbir/madmapper-vs-heavym-vs-resolume-27ih) (author is a HeavyM ambassador)
- Library size: "over 1,200" effects per that reviewer vs "over 1,000 generative effects" in HeavyM marketing vs "just over 100" in HeavyM's blog (conflicting counts). — [VJ Union](https://vjun.io/zsabbir/madmapper-vs-heavym-vs-resolume-27ih); [heavym.net](https://www.heavym.net/heavym-software/) **[snippet]**
- Sequences are "scenes within a mapping": shapes (Map), transition and whole-output shader effects can differ per sequence. Timeline and Cues are a Pro feature. — [HeavyM help: The Sequencer](https://help.heavym.net/hc/en-us/articles/9172061701138-The-Sequencer) **[snippet]**
- Editions: Live = one video output, music reactivity, MIDI; Pro = unlimited outputs, Timeline, OSC/DMX/NDI; Pro+ = video export, permanent-install features, backup seat. — [heavym.net](https://www.heavym.net/heavym-software/) **[snippet]**
- Limits vs MadMapper per the same reviewer's table: "There is no full timeline for scripted, cued shows" (timeline/cues "Sequence-based, basic"); multi-projector blending "requires the Pro tier"; Space Scanner "No"; Laser "No"; LED mapping "Basic" vs "Native"; DMX "ArtNet partial"; you work "inside its visual vocabulary" unless you import video; project reuse "is not really the workflow". — [VJ Union](https://vjun.io/zsabbir/madmapper-vs-heavym-vs-resolume-27ih)
- "It teaches you HeavyM, not projection mapping as a craft." — [Studio Z, 16 May 2026](https://studio-z.ca/madmapper-vs-heavym-vs-resolume/)
- HeavyM's own blog concedes MadMapper's LED mapping offers more technical routing and that HeavyM's community/plugin ecosystem is smaller. — [heavym.net blog](https://www.heavym.net/best-madmapper-alternatives-for-projection-mapping/) **[snippet; page returned 403]**
- Old manual limits (version unclear): 100 sequences per project, 300 shapes per sequence, no hollow shapes in draw mode. — [Scribd copy of HeavyM manual](https://www.scribd.com/document/751107469/HeavyM-Doc) **[snippet; may be outdated]**
- Roundups: advanced users "may outgrow" HeavyM; weaker 3D model import than MadMapper. — [Techjockey](https://www.techjockey.com/us/blog/projection-mapping-tools); [ONES](https://ones.com/blog/top-8-projection-mapping-tools-for-stunning-visual-displays/) **[snippet]**

**Resolume Arena (Advanced Output)**
- Advanced Output handles projectors, LED processors, capture cards, DMX pixel strips and Syphon/Spout virtual outputs; you choose which parts of the composition go to which output; screen setups are presets independent of compositions, saved as .xml and shared Mac/PC. Chapters: Screens, Input Selection, Output Transformation, Edge Blending, DMX Output, Slice Routing, Fixture Editor, Input Maps. Available in Avenue and Arena, with Arena needed for the full set. — [Resolume Advanced Output](https://resolume.com/support/en/advanced-output)
- Strengths: performance interface ("Resolume feels like an instrument"), plugin ecosystem, edge blending, 360° wrap, DMX, "Match input shape" for slice alignment. Weaknesses: mapping complex objects is slow and tiring; no native timeline for scripted shows, no laser, no LED-processor mapping per one reviewer; "Resolume Avenue cannot do projection mapping" (common purchase mistake). — [Lime Art Group](https://limeartgroup.com/top-5-video-mapping-software/); [Studio Z](https://studio-z.ca/madmapper-vs-heavym-vs-resolume/)
- A user's Avenue installation failed on 3840×3840 content with an unexplained playback problem (Dec 2024). — [garageCube forum t=36243](https://forum.garagecube.com/viewtopic.php?t=36243)

**Millumin**
- "The right tool when the show has a script": cue and timeline programming, up to 16K, ILDA laser, week-long rental (€29). Cons: "macOS only, and the company states it intends to stay that way"; no camera-based scanning, alignment is manual; a timeline is "the wrong shape entirely" for improvised shows. — [Lime Art Group](https://limeartgroup.com/top-5-video-mapping-software/)
- V5 adds editing a show mid-performance unseen by the audience and JavaScript scripting; live After Effects link. — [roundup summaries, e.g. Lime Art mega list](https://limeartgroup.com/the-mega-list-of-vj-software-and-tools/) **[snippet]**

**TouchDesigner (kantanMapper, stoner, CamSchnappr)**
- "Not a mapping application"; learning curve the steepest "by a wide margin"; "The honest downside is time"; typically feeds MadMapper or Resolume over Spout/Syphon. — [Lime Art Group](https://limeartgroup.com/top-5-video-mapping-software/)
- Stoner suits basic keystoning plus grid/mesh warping; complex surfaces call for kantanMapper or CamSchnappr; kantanMapper is a 2D tool (quads or freeform shapes, straight or bezier edges, groups, a TOP per shape, soft edge with width) likened to Resolume/MadMapper workflow and rated fine for simple projects. — [Interactive & Immersive HQ](https://interactiveimmersive.io/blog/touchdesigner-lessons/best-touchdesigner-palette-tools/); [TD_KantanMapper tutorial](https://github.com/LucieMrc/TD_KantanMapper) **[snippet]**
- Known kantanMapper problems (from the October note): freeform shapes that won't close, control points not showing, low frame rate in perform mode, flat-surface approach not covering 3D forms. — [TouchDesigner forum](https://forum.derivative.ca/search.json?q=projection%20mapping%20kantanmapper)

### Inferences
- HeavyM proves that removing the input view is the biggest single ease-of-use win ("draw on the object, drop an effect"). MadMapper proves pros need the input side for real footage (cropping one video across several surfaces). The reconcilable design: **output-first by default** (draw/warp on the object, content auto-fills each surface), with the input crop revealed only when a user wants one piece of media spread across surfaces. This mirrors MadMapper's own default of "Link Input and Output Mesh" being on.
- HeavyM's reported ceiling — shows are "better built fresh", no scripted cue show without Pro — is the gap the brief's "robust like MadMapper" must fill: reusable projects, named cues with fades, reliable ordered playback.
- Resolume's screen-setup presets being independent of compositions is the same lesson as the MadMapper cue complaint: keep **mapping** and **content/show** as separate, separately saved things.
- Tiered paywalls on blending/outputs/timeline (HeavyM, Resolume) are irrelevant on a single-output device; do not import that structure.

### Gaps
- heavym.net was not readable (403): current edition prices and the full edition table are from snippets and third parties (see October note for prices).
- No first-hand "I outgrew HeavyM" user testimony found (reviews only, some by a HeavyM ambassador).
- Resolume Input Selection / Output Transformation chapter details not read; Millumin and TouchDesigner documentation not read directly.

---

## 7. Which MadMapper features need multiple outputs or a desktop OS, which are feasible on a single-output iPad, and a proposed v1 / v2 / out-of-scope cut

### Takeaway
Everything in MadMapper's mapping core and show layer (surfaces, input/output, corner-pin/mesh/bezier, masks, media, generators, cues with fades, audio reactivity, MIDI/OSC learn, autosave/lock/clean fullscreen) is single-output work and has no desktop dependency in principle. What genuinely needs more outputs or a desktop OS is multi-projector blending, Syphon/Spout texture sharing, tethered-DSLR scanning, ILDA laser, large DMX/LED rigs, MiniMad export, and scripting/mass-deploy — these are either out of scope or v2+.

### Cited Findings (facts the cut rests on)
- Multi-projector features are defined by having more than one output: soft-edge blending overlaps "the output of multiple projectors"; MadMapper's own advice for many outputs is external splitters (Datapath Fx4, Matrox QuadHead2Go) or Quadro Sync. — [Soft-Edge Blending](https://docs.madmapper.com/madmapper/6/6.-outputs/soft-edge-blending); [Performance Optimization](https://docs.madmapper.com/madmapper/6/12.-advanced/performance-optimization)
- Syphon is a macOS mechanism and Spout a Windows one ("Syphon on macOS and Spout on Windows"); they are how MadMapper receives live textures from TouchDesigner/Resolume. — [SurfaBeam](https://www.surfabeam.com/blogs/madmapper-alternative)
- Space Scanner full resolution relies on a tethered Canon DSLR; webcams/USB cameras also work. — [Tools: Space Scanner](https://docs.madmapper.com/madmapper/6/4.-surfaces/tools-space-scanner); [Lime Art Group](https://limeartgroup.com/top-5-video-mapping-software/)
- HAP is the codec MadMapper says you "must" use for installations; ProRes is hardware-decoded on Apple platforms via VideoToolbox; H.264/HEVC are CPU-bound in MadMapper's FFmpeg path. — [Performance Optimization](https://docs.madmapper.com/madmapper/6/12.-advanced/performance-optimization); [Media Formats](https://docs.madmapper.com/madmapper/6/3.-media/media-formats-and-video-codecs)
- MiniMad shows the vendor's own idea of a "single-output, no-computer" MadMapper: 1 HDMI at 1080p, quads/triangles/circles/masks with mesh warp and perspective, on-device buttons to tweak mapping, auto-restart. That subset was judged sufficient to sell as an installation product. — [madmapper.com/minimad](https://madmapper.com/minimad)
- HeavyM Live (one output, up to 1920×1200) is likewise sold as a complete product for single-projector users. — [LazyLighting](https://lazylighting.com/blog/madmapper-alternatives)
- Existing mobile mapping apps stop at one output with no DMX/Art-Net, no Syphon/Spout, no blending (October note). — [LazyLighting](https://lazylighting.com/blog/madmapper-alternatives)
- Remote control conventions pros already use and that are network protocols, not desktop features: OSC with feedback (TouchOSC), OSCQuery, MIDI with feedback, Art-Net/sACN in from a lighting desk, Ableton Link. — [Live Performance & Control](https://docs.madmapper.com/madmapper/6/11.-live-performance-and-control)

### Inferences

**Prioritised taxonomy.** "Pro reliance" is my reading of how often and how strongly sources in Q3–Q4 cite the feature; it is a judgement, not measured usage. Feasibility notes marked (bg) rely on general platform knowledge not verified in this session.

| # | MadMapper capability | Pro reliance (evidence) | Single-output iPad feasibility | Proposed cut |
|---|---|---|---|---|
| 1 | Surface list: quads, triangles, circles, lines; name, reorder, show/hide, lock, group, duplicate | Core; "crushes it in UI/UX" | Full | **v1** |
| 2 | Corner-pin (perspective) warp | Core | Full | **v1** |
| 3 | Mesh warp with subdivisions, add/remove points | Core for curved/irregular objects | Full | **v1** |
| 4 | Bezier edges/curves on mesh and masks | High ("bezier masking" is a vendor headline) | Full | **v1** (at least for masks), mesh-bezier can be v1.x |
| 5 | Masks (freeform, feathered, global and per-surface) | Core | Full | **v1** |
| 6 | Precision editing: 1 px / 10 px nudge, multi-select, snap, magnifier | Core to "precise"; touch needs a substitute for arrow keys (nudge pad, loupe, keyboard support) | Full, needs touch-specific design | **v1** |
| 7 | Input vs output separation (crop one media across surfaces) | Core for real footage; hidden complexity for beginners | Full; default to linked/output-first, reveal input on demand | **v1** (progressive disclosure) |
| 8 | Test pattern / calibration grid per output; projector resolution setup | Core | Full | **v1** |
| 9 | Clean fullscreen external output, never UI | Core robustness | Full via external display (bg) | **v1** |
| 10 | Movies + images, loop modes, alpha; hardware-decoded codecs | Core | H.264/HEVC/ProRes hardware decode on M1 (bg); HAP needs a custom decoder (bg, unverified) | **v1** (H.264/HEVC/ProRes); HAP **v2** if pros ask |
| 11 | Built-in generators / shader "Materials" with parameters | High (named strength); also what makes Lazy Lighting easy | Full on Metal (bg) | **v1** (curated library); user-written shaders/ISF import **v2** |
| 12 | Scenes/cues grid with fade time and transition | Core for shows; biggest pitfalls live here | Full | **v1**, with mapping kept separate from cues |
| 13 | Autosave, crash recovery, versioned backups, collect/export show package | Core robustness | Full | **v1** |
| 14 | Lock/show mode, blackout, auto-resume to output | Core robustness (partly beyond MadMapper) | Full | **v1** |
| 15 | Audio reactivity: bands, beat/BPM, map to any parameter | High; HeavyM/Lazy Lighting make it automatic | Mic/line-in on iPad (bg) | **v1** (automatic by default, assignable later) |
| 16 | MIDI learn (notes/CC, feedback) and keyboard shortcuts | High for live operation | CoreMIDI over USB/Bluetooth (bg) | **v1** MIDI learn; feedback **v2** |
| 17 | OSC in/out with addresses, feedback, OSCQuery | High for integration and remote control | Network protocol, feasible | **v2** (basic OSC triggers could be v1.x) |
| 18 | Photo/scan from projector viewpoint as mapping background (Space Scanner benefit) | High praise ("game changer", work "at home") | iPad camera photo as background is easy; true structured-light scan needs research | Photo background **v1/v2**; structured-light scan **v2+** |
| 19 | Timeline with keyframes, audio track, markers, beat tracking | High since v6 ("game changer") for installations/scripted shows | Feasible but large UI on a tablet | **v2** (v1: ordered cue list with durations/auto-follow covers playlists) |
| 20 | Ableton Link, MIDI clock, MTC/LTC/Art-Net timecode chase | Medium (clubs/tours) | Link and MIDI clock feasible (bg); LTC/Art-Net TC niche | Link **v2**; timecode chase out of scope initially |
| 21 | NDI input/output | Medium; substitutes for Syphon/Spout on a tablet | NDI has mobile SDKs (bg, unverified) | **v2** |
| 22 | Live camera input | Medium | Built-in/USB cameras (bg) | **v2** |
| 23 | Baked export (movie of the mapped output) | Medium; installation hand-off to a dumb player | Feasible | **v2** |
| 24 | SVG import, FreeDraw/madLine animated lines, Lottie | Medium-low (designer workflows) | Feasible | **v2** |
| 25 | DMX in from a desk (Art-Net/sACN) to trigger cues | Medium | Network, feasible | **v2** |
| 26 | DMX/LED pixel mapping out (Art-Net/sACN), fixtures | High for MadMapper's identity, but a different product ring | Art-Net over network feasible; fixture editor is a big surface area | **v2+ / separate module** |
| 27 | 3D OBJ surfaces and 3D calibration | Medium-low; specialist | Feasible technically; heavy UX | **v2+** |
| 28 | Scheduling (calendar), PJLink projector control | Medium for permanent installs | Feasible over network; app must stay foreground (bg) | **v2+** |
| 29 | Multi-projector output, soft-edge blending | High on desktop | **Needs more than one output** (only via an external splitter treating several projectors as one wide display) | **Out of scope** (possible later: "wide output + splitter" blending) |
| 30 | Syphon/Spout in/out | High on desktop (the TouchDesigner/Resolume bridge) | **Desktop-only frameworks** | **Out of scope** (NDI is the substitute) |
| 31 | Laser / ILDA (MadLaser) | Niche but valued | Needs laser DAC hardware; safety implications | **Out of scope** |
| 32 | LED Scanner, Laser Scanner, tethered-DSLR scanning | Niche | Depends on desktop camera SDKs / extra outputs | **Out of scope** |
| 33 | MiniMad export, multi-unit sync | Medium for installs | The iPad itself is the player | **Out of scope** (the app's auto-resume replaces it) |
| 34 | Modules, Arduino/Firmata, mass-deploy scripting, custom GLSL editor | Low for the target user | Desktop-style power features | **Out of scope** (shader editor possibly v2+) |
| 35 | Mad AI prompt-to-shader | Unclear; CDM says pros care more about timelines | Feasible (cloud API) | **Not a v1 need**; decide separately |
| 36 | A/B crossfader VJ mixing | Not a MadMapper feature; its absence is MadMapper's known weakness | Feasible | **Out of scope** for the "MadMapper-robust" goal; cue fades cover it |

**Design consequences specific to "easy like Lazy Lighting, robust like MadMapper"**
- The professional bar is met by rows 1–16, and every one of them is single-output. Nothing in MadMapper's praised mapping core requires a second output or a desktop OS.
- Three places where an iPad app can be *better* than the benchmark, each tied to a documented MadMapper pain: (a) mapping stored separately from cues, so recalibration never touches the show (Q4); (b) editing while standing at the surface, removing the "laptop-to-wall loop" (Q4); (c) graceful display disconnect/reconnect and a true locked show mode (Q5).
- Three places where the iPad starts behind and needs explicit decisions: precision input without arrow keys or a mouse (row 6); pro codec expectations around HAP (row 10); and live-texture interop without Syphon/Spout (rows 21, 30).
- Single output still supports a "preview on the iPad screen + clean output on the projector" model, which is how MadMapper's Input/Stage views plus fullscreen projector already work; the iPad screen plays the role of the laptop screen.

### Gaps
- iPad Air (M1) external-display capabilities (maximum resolution/refresh, extended vs mirrored output, behaviour with USB-C hubs and power pass-through) were not researched here; assumed to be covered by the platform/mobile researcher. All "(bg)" feasibility notes in the table are unverified background knowledge.
- No evidence was found on how many surfaces/mesh points/video layers an M1 iPad sustains at 60 fps; needs prototyping.
- HAP decoding on iPadOS, NDI SDK licensing/availability on iPadOS, and Ableton Link on iPadOS were not verified in this session.
- Whether structured-light scanning (Space Scanner-style) is practical with the iPad's own camera while it drives the projector was not researched.
- No quantitative data on which MadMapper features are rarely used; the "Pro reliance" column is inference from qualitative sources.
