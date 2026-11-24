# Projection Mapping & Media Server Software Landscape (state as of October 2026)

Research date: 2026-10-24. Prices are as published on vendor pages on or near that date unless marked otherwise. EUR prices are left in EUR (vendor list currency) because no verified October 2026 EUR/USD rate was gathered; see Inferences for rough conversions. Older or third-party figures are flagged. Method note: the session's shared web-search budget ran out partway through, so several tools (Lightact, Mapio, Lumen, Tagtool, Smode's current price list) could not be verified. They are listed under Gaps, not guessed.

---

## 1. Which tools dominate each tier (and which are discontinued)?

### Takeaway
The market splits into four tiers, priced roughly an order of magnitude apart:
1. **Free / open / hobby:** VPT, MapMap, TouchDesigner Non-Commercial, Smode Community, Ventuz Community, disguise Starter, Pixera Creator.
2. **Mobile apps (2025–2026):** a new wave of iOS/Android apps, roughly free to $130.
3. **Prosumer / VJ desktop (€219–€799 perpetual):** Resolume, MadMapper, HeavyM, Millumin, Isadora, VDMX, plus TouchDesigner Commercial at $600.
4. **Enterprise media servers (by quote, usually bundled with hardware):** disguise, Pixera, WATCHOUT, Hippotizer, Modulo Pi, Pandoras Box.

Resolume and MadMapper are the mainstream pair for festivals and clubs, and each lists the other as its top alternative. Lightform is dead (closed 2022). VPT and MapMap are effectively frozen, though MapMap shows a 2026 restart attempt.

### Cited Findings

**Mainstream prosumer pair**
- On AlternativeTo, Resolume Avenue is the top-listed alternative on the pages for MadMapper, MapMap, VPT, Millumin and MAPIO. It is described as suited to "both newbies and pro VJs in varied venues, from clubs to stadiums." — [AlternativeTo Resolume](https://www.alternativeto.net/software/resolume-avenue/)
- MadMapper is in turn the top-listed alternative to Resolume Avenue. — [AlternativeTo MadMapper](https://www.alternativeto.net/software/madmapper/)
- A user comment there distinguishes the two: MadMapper lacks Resolume's A/B mixing style, but it has a strong video player, compositing, and cues/timelines triggered from MIDI, OSC or DMX. — [AlternativeTo MadMapper](https://www.alternativeto.net/software/madmapper/)
- TouchDesigner forum threads show a common hybrid workflow: TouchDesigner for generative content, capture and sync, sent over Spout/NDI to Resolume Arena for compositing, mapping and DMX pixel sampling. Examples:
  - "Resolume Arena Replacement?" (2024)
  - "Best workflow? Touchdesigner - Resolume - DMX Light fixture" (2022)
  - "Machine for large scale 3D mapping" (2025), where TouchDesigner is the primary tool and Resolume is "plan B"

  — [TouchDesigner forum search](https://forum.derivative.ca/search.json?q=resolume%20vs%20touchdesigner%20mapping)

**Enterprise tier activity in 2026 (from vendor news)**
- **Hippotizer:**
  - 14 Green Hippo servers drove the LED network at WrestleMania 42 (Aug 2026). — [invidis](https://invidis.com/news/2026/09/events-hippotizer-powers-two-visual-worlds-for-wrestlemania-42/)
  - Hippotizer powered the Sherwood Court stage at Electric Forest 2026, a festival use case. — [Green Hippo news](https://www.green-hippo.com/news/)
- **Modulo Pi:** Modulo Kinetic V7 was released May 20, 2026, after a preview at ISE in February 2026. — [Modulo Kinetic V7 manual](https://support.modulo-pi.com/modulo-kinetic-manual/v7/en/topic/version-7-0); [Modulo Pi ISE 2026](https://www.modulo-pi.com/ise2026/)
- **WATCHOUT:** WATCHOUT 7.8 shipped in June 2026. — [Dataton downloads](https://www.dataton.com/downloads/watchout7)

**Discontinued or frozen products**
- **Lightform: discontinued.**
  - Feb 7, 2022: announced it was halting hardware production indefinitely and winding down.
  - Aug 12, 2022: support ended.
  - Oct 13, 2022: declared officially out of business.
  - Final software: Lightform Creator 2.4.1, firmware 2.4.1.0.
  - Products affected: LF1, LFC Kit, LF2, LF2+.
  - Reason given: COVID-19 shut down its events, hospitality and entertainment markets. A pivot to in-home mapping (LF2+) and cost cuts were not enough, and the company needed more funding for supply chains and new products.
  - LF2/LF2+ owners were told to update firmware because of a potential fire risk (the fan may fail to turn on).

  — [Lightform close of business](https://lightform.com/blog/close-of-business); [Lightform's Sunset](https://lightform.com/blog/lightforms-sunset)
- **VPT (HC Gilje): frozen.**
  - VPT 8 (May 2018) is stated as "the last release of VPT."
  - Later builds: a Big Sur build (Oct 2021) and an Apple Silicon beta (May 2023).
  - Free and open source, but editing the source requires Max.

  — [VPT page](https://hcgilje.wordpress.com/vpt/)
- **MapMap (open source): stalled, with a 2026 restart attempt.**
  - Last tagged release: 0.6.2 (2018).
  - Development restarted on GitHub in 2026, but Mac and Windows installers are still listed as "coming soon."
  - The old mapmap.info address no longer leads to the project. My own fetch of mapmap.info failed with a certificate error.

  — [LazyLighting alternatives article, Oct 21, 2026](https://lazylighting.com/blog/madmapper-alternatives)
- **Christie Pandoras Box: not discontinued, but divested.**
  - Christie sold the product line (media servers, software, Widget Designer, AirScan) to twoloox GmbH on Oct 15, 2025.
  - twoloox was formed by coolux co-founder Daniel Schäfer, consultant Daniel Kaminski and long-time user Andre Maier.
  - Latest version: 8.11.3 (Sep 22, 2025).

  — [Christie press release](https://www.christiedigital.com/press-releases/christie-sells-pandoras-box/); [invidis](https://invidis.com/news/2025/07/germans-to-buy-back-christie-pandoras-box/); [Christie download center](https://www.christiedigital.com/products/media-servers-and-players/pandoras-box-download-center/)
- **Resolume: no "Resolume 8" is expected.** At the v7 launch Resolume said version 7 is "the last major version upgrade you'll ever be able to buy from us," with optional yearly renewals after that. As of Oct 6, 2026, it was still shipping 7.x point releases (7.28.1). — [Resolume 7 launch blog](https://resolume.com/blog/18695); [Resolume download](https://resolume.com/download/)

### Inferences
- For the target segment (festivals, raves, art installations, Burning Man scale), Resolume Arena and MadMapper are the default tools, with TouchDesigner as the generative and interactive layer. Enterprise servers (disguise, Hippotizer, Pixera, WATCHOUT) appear at stadium and broadcast scale (WrestleMania, Eurovision, arena tours) and at large festival main stages (Electric Forest).
- Lightform is the clearest precedent for a "consumer-friendly auto-mapping" company failing. Hardware dependency plus an event-market shock killed it, which argues for a software-only, cross-platform model.

### Gaps
- I could not access Reddit (r/projectionmapping, r/vjing, r/TouchDesigner), because the fetch tool is blocked there. The Resolume forum also returned 403. So I have no quantitative usage-share or survey data. Resolume runs a 2026 user survey, but no results were published. — [Resolume blog](https://resolume.com/blog)
- Not verified this session: Lightact, Mapio/MAPIO2, Lumen (Paracosm), Tagtool, ArKaos, and Splash (open-source Linux mapper). Their status and pricing are unknown here.

---

## 2. Per-tool specifications: OS, licensing/price, outputs, warping, blending, auto-calibration, LED/DMX, timecode, codecs, video sharing, scripting

### Takeaway
- **Platforms:** Windows dominates the high end. Notch is Windows-only, and the disguise, Pixera and WATCHOUT servers run on Windows hardware (OS not stated on their pages; see Gaps). macOS-only tools are Millumin and VDMX. Cross-platform Mac/Windows tools are Resolume, MadMapper, TouchDesigner, HeavyM, Isadora and VPT.
- **No mobile or Linux at the pro level:** no professional tool runs on iPadOS, iOS or Android. Linux appears only in Hive's embedded players and nDisplay's "preliminary" support.
- **Licensing is moving toward subscriptions and paid update access:**
  - Subscriptions: disguise (2025), Notch, Ventuz, Smode.
  - Paid update packages: Pixera UAP (2026); TouchDesigner, Resolume and Isadora charge annual update renewals.
- **Still perpetual:** Resolume, MadMapper (per major version), Millumin, HeavyM, Isadora and TouchDesigner remain perpetual-first.

### Cited Findings

#### Resolume Avenue / Arena (Resolume, NL)
- **Price:**
  - Avenue: €299. Arena: €799. Wire: €399. Priced per computer.
  - Includes 12 months of free updates, then optional renewal. "Your last eligible update will always continue working."
  - No subscription or rental option.
  - Education: 50% off.
  - Trial: unlimited time, but output carries a watermark and the audio a "robot voice."

  — [Resolume shop](https://resolume.com/shop)
- **OS:** One serial works on macOS and Windows. — [Resolume shop](https://resolume.com/shop)
- **Mapping:**
  - Arena-specific features: projection mapping onto any surface, edge blending for multi-projector setups (including 360° wrap-around), DMX output to fixtures and control from a lighting desk, and the Resolume API for network control. — [Resolume Avenue/Arena page](https://resolume.com/software/avenue-arena)
  - Advanced Output exists in both Avenue and Arena, but Arena is needed for the full feature set. It handles projectors, LED screens, capture cards, DMX pixel strips, and Syphon/Spout virtual outputs. Screen setups are saved as .xml presets shared between Mac and PC. — [Resolume Advanced Output](https://resolume.com/support/en/advanced-output)
  - A third-party article states that Avenue lacks the mapping and blending tools. — [LazyLighting](https://lazylighting.com/blog/madmapper-alternatives)
- **I/O:**
  - Supports Syphon, Spout and NDI, plus Blackmagic, AJA and Datapath capture. — [Resolume Avenue/Arena page](https://resolume.com/software/avenue-arena)
  - 7.24 updated NDI to 6.1.1 and added 10-bit output and capture. — [Resolume blog](https://resolume.com/blog); [CDM](https://cdm.link/resolume-7-24/)
- **Release cadence in 2026:**
  - 7.24.0: Jan 27, 2026
  - 7.25.0: Mar 19, 2026
  - 7.26.0: Apr 29, 2026
  - 7.28.1: Oct 6, 2026

  — [Resolume 7.24 forum post](https://www.resolume.com/forum/viewtopic.php?t=32999); [Resolume download](https://resolume.com/download/)
- **Recent features:**
  - 7.25: per-clip transitions; Scale/Position for Slice Transform.
  - 7.26: local MCP servers for Arena/Avenue and Wire, usable with Claude and OpenAI Codex. The Arena server is aimed at building compositions, not live performance. The REST API gained an output-snapshot (monitors) endpoint, and the Wire REST API v2 added node creation.
  - 7.27: Autopilot transition compensation.
  - 7.28: Human Segmentation and Depth Estimation nodes, Background Removal, depth effects, and a Depth blend mode.
  - 7.29 (previewed): FFT audio reactivity in Arena.

  — [Resolume blog](https://resolume.com/blog)

#### MadMapper (GarageCube, CH)
- **Price:**
  - Perpetual "Artist" license: from €399 ex-tax. Valid for the current 6.xx version, with one extra seat for a spare computer.
  - Rental: from €39/month ex-tax, valid for current and future versions. Rentals never auto-renew.
  - MadBundle (with the MadLaser extension): €519 perpetual or €49/month.
  - Free version: all features, but watermarked video input and output, DMX blackout every 30 seconds, and the space scanner limited to 1/4 resolution.

  — [MadMapper software](https://madmapper.com/madmapper/software); [MadBundle](https://madmapper.com/madbundle)
  - Third-party guides list €479 perpetual and €44/month, probably VAT-inclusive (€399 + 20% VAT ≈ €479). — [videomapping.store guide](https://videomapping.store/madmapper-projection-mapping-software/)
  - The free version also cannot save or load projects, and exports are disabled. — [LazyLighting](https://lazylighting.com/blog/madmapper-alternatives)
- **OS:** macOS 11+ and Windows 10+. No iOS or Android version. — [MadMapper software](https://madmapper.com/madmapper/software); [LazyLighting](https://lazylighting.com/blog/madmapper-alternatives)
- **Features listed by the vendor:**
  - 3D calibration, space scanning and LED scanning
  - Bezier masking
  - Video up to 16K
  - Multiple outputs, each showing a different part of the composition
  - Real-time LED array and DMX fixture control, with pixel mapping
  - Cueing system and live shader editing
  - Timelines built into MadMapper 6, to animate any parameter

  — [MadMapper software](https://madmapper.com/madmapper/software); [madmapper.com](https://madmapper.com/)
- **Related products:** MadLaser (laser extension), "Mad AI" (an extension, no details on the page), and MiniMad (a playback device). — [madmapper.com](https://madmapper.com/)
- **Versions:**
  - MadMapper 6 released Nov 19, 2025. Patch releases: 6.0.3 (Dec 2025), 6.0.8 (Feb 2026), 6.1.1 (Apr 2026).
  - 6.2.0 Beta 2: Oct 16, 2026.
  - The 5.7.1 notes (Sep 2025) mention compiling "AI-generated code," which points to AI shader generation.

  — [GarageCube forum](https://forum.garagecube.com/search.php?keywords=crash)

#### TouchDesigner (Derivative, CA)
- **Editions:**

  | Edition | Price (USD) | Notes |
  |---|---|---|
  | Non-Commercial | Free | Resolution capped at 1280×1280; 10 one-time keys |
  | Educational | $300 ($450 floating cloud) | Same features as Commercial |
  | Commercial | $600 ($900 floating cloud) | Any resolution |
  | Pro | $2,200 ($3,300 floating cloud) | Adds Pro-only features below |

  — [TouchDesigner Products](https://derivative.ca/UserGuide/TouchDesigner_Products); [TouchDesigner Pro](https://derivative.ca/product/touchdesigner-pro/36)
- **Licensing terms:**
  - Perpetual, with 1 year of updates. Renewal: $300/yr Commercial, $400/yr Pro.
  - USB dongle: $180.
  - Some of these wiki pages are several years old.

  — [TouchDesigner Updates wiki](https://derivative.ca/UserGuide/Updates)
- **Pro-only features:**
  - Vioso and Scalable Display TOPs (projector auto-calibration)
  - Hardware frame-lock
  - Stype and BlackTrax tracking, Sync In/Out
  - Unlimited-resolution Notch operators (Commercial allows 2 at 1080p)
  - Private .tox/.toe files
  - Pro support

  — [TouchDesigner Products](https://derivative.ca/UserGuide/TouchDesigner_Products)
- **OS:** Windows 10/11 and macOS 13+. Apple Silicon is recommended; Intel Macs need a discrete AMD GPU. No Linux. Current build 2025.33230 (Sep 1, 2026). — [Derivative download](https://derivative.ca/download)
- **Mapping tools:** Native mapping comes through KantanMapper (flat surfaces) and CamSchnappr, according to forum threads. — [TouchDesigner forum](https://forum.derivative.ca/search.json?q=projection%20mapping%20kantanmapper)

#### Millumin (Anomes, FR)
- **OS:** macOS only. "For now, we are focused on the Mac version." V5 requires Big Sur 11 or later; Intel and Apple Silicon are supported. MilluNode (beta) is a separate player for Windows and macOS.
- **Price:**
  - Lifetime: from €399, covering V1 to V5.
  - V5 upgrade: from €85. V4 buyers from 2024 got V5 free.
  - Rental: €29 for 7 days, €69 for 30 days, €199 per year.
  - Trial: 30 days unlimited, then watermarked.

  — [Millumin buy](https://www.millumin.com/v5/index.php/en/buy)
- **Features:** mesh warping, perspective, masks, output warping, multiple displays up to 16K at 8/10-bit, DMX control of lights, timecode (as an input and as a generator), OSC and MIDI. — [Millumin](https://www.millumin.com/v5/index.php/en/)

#### HeavyM (Digital Essence, FR)
- **Editions:** Live, Pro, and Pro+. Pro+ is aimed at permanent installs and adds video export plus a backup seat.
- **Purchase options:** Pay once (perpetual, 1 year of updates) or rent-to-own (6 monthly payments, after which you own it). Both include 150 AI tokens. Prices are quoted ex-tax, and payment goes through FastSpring.
- **Published price data:** The order page metadata shows a single "€299.00," with no edition specified.

  — [HeavyM order](https://www.heavym.net/order/); [HeavyM legal](https://www.heavym.net/legal/)
- **Per-edition prices (third party, checked Oct 21, 2026):**

  | Edition | Price | Key limits / additions |
  |---|---|---|
  | Live | €219 (stated as US$219) | One output, up to 1920×1200 |
  | Pro | €439 | Unlimited outputs, edge blending, timeline, DMX via Art-Net, NDI |
  | Pro+ | €539 | Pro features plus permanent-install features |

  - OS: Mac and Windows.

  — [LazyLighting](https://lazylighting.com/blog/madmapper-alternatives)
  - Older third-party figures ($229 / $499 / $599, about 5 years old) are outdated. — [Techjockey](https://www.techjockey.com/us/detail/heavym)

#### disguise (UK): Designer, servers, OmniCal
- **Designer licensing since Apr 1, 2025:**
  - Free **Starter**:
    - Watermarked, with an intermittent blue flash.
    - Feed and stage movies capped at 2K UHD.
    - Can only join sessions with other Starter instances.
    - Projects saved in Starter cannot be opened in other license types.
    - Requires a Disguise Cloud login.
    - No Ask AId3n AI tool.
  - **Pro**, at $159/month or $1,500/year:
    - Feed movies up to 4K, still watermarked; stage movies unwatermarked.
    - Live sessions with disguise servers.
    - Optional Ask AId3n AI plugin.
    - Monthly subscriptions must check their license online at least once a month.

  — [Designer pricing](https://www.disguise.one/en/products/designer/pricing); [Starter vs Pro](https://www.disguise.one/en/products/designer-starter-vs-pro)
  - All Designer licenses issued before April 2025 expired at midnight Mar 31, 2025, which ended the old free Disguise Cloud license.
  - disguise media servers come with a perpetual Designer license.
  - disguise justifies the price: $125/month in 2020 is about $159 after inflation.

  — [Designer Licensing FAQs](https://www.disguise.one/en/designer-licensing-faqs)
- **OmniCal:** camera-based auto-calibration.
  - Uses structured light to build a 3D point cloud of the surface, then updates the screen meshes to pixel accuracy rather than just warping outputs. The vendor says this removes the need for masks and spill.
  - Ships as kits of pre-configured Ethernet cameras: 5MP machine-vision cameras with 6, 8 or 12mm lenses.
  - Must be re-aligned if the cameras or the surface move.
  - Price on request.

  — [disguise OmniCal](https://www.disguise.one/en/products/omnical)
- **Integrations:** Unreal Engine, Notch, Unity, TouchDesigner, Mo-Sys and stYpe (via RenderStream). — [Tubes listing, data checked Sep 19, 2026](https://www.tubes.media/software/disguise-designer/)

#### Pixera (AV Stumpfl, AT)
- **Licensing model:**
  - Perpetual or subscription.
  - Software-only licenses include 1 year (or 3 years) of updates. After that an Update Access Package (UAP) is required; you keep any versions released before the UAP expired.
  - From Jan 1, 2026, a valid UAP is mandatory for updates.
  - A dongle moved to third-party hardware becomes a software dongle that needs a UAP.
  - PIXERA Control is exempt.

  — [Pixera EULA](https://help.pixera.one/end-user-license-agreement); [Pixera UAP](https://pixera.one/en/software/uap/)
- **Free tier:** the Creator license builds and saves projects without limit, but output is watermarked. — [Pixera brochure, Jan 2025](https://pixera.one/fileadmin/user_upload/downloads/en/pixera_brochures/Software&Hardware%20Overview%20Brochure/2025-01%20Software&Hardware%20Brochure_Final%20-%20GEN2_EN-WEB.pdf)
- **Paid tiers:** Player, Server and Director. Server adds unlimited timelines and image-sequence import over Player. — [Pixera EULA](https://help.pixera.one/end-user-license-agreement)
- **No official public MSRP.** Used-market examples:
  - Director 2.0 dongle plus Quad Server 2.0 license (4 channels): €8,799 net
  - Pixera Two Octo bundle with Penta license: $14,796.81
  - Pixera Two Quad server with Quad license: sold at $11,830

  — [used-stage-equipment](https://used-stage-equipment.com/ad-912686-AV+Stumpfl+Pixera+Director+License+Version+20+Dongle+Pixera+Quad+Server+License+Version+20+4Channels+all+functions); [GearSource](https://gearsource.com/product/av-stumpfl-media-server-pixera/006844); [10kused](https://www.10kused.com/product/av-stumpfl-pixera-two-quad-vl-253616434396/)
- **Hardware line:** PIXERA zero, ONE, TWO, TWO RS, FOUR and FOUR RS.
- **Features:** Screens / Mapping (warp, soft edge, routing) / Compositing tabs; 3D pre-visualization; playback "beyond uncompressed 8K," HDR and 12-bit.

  — [Pixera software](https://pixera.one/en/software/)
- **Releases:** Pixera moved to year-based rolling releases.
  - 25.1: projector aspect ratios, LUT effect.
  - 25.2: real-time LUT color correction for projectors, displays and LEDs; inner loops; SP Lens integration.
  - 26.1: 3D gizmo, Mapping Multi-View, quad subdivision after warp, DMX-controlled color correction.

  — [Pixera 25.1](https://help.pixera.one/en_US/pixera-251/pixera-251overview); [Pixera 25.2](https://help.pixera.one/en_US/changelogs-version-overviews/pixera-252-overview-changelog); [Pixera 26.1](https://help.pixera.one/pixera-261-overview-changelog)

#### WATCHOUT 7 (Dataton, SE)
- **Licensing:**
  - Only media servers need a license. WATCHOUT Producer is free.
  - One license per server, covering up to 8× DCI 4K (70.8 Mpx) across GPU, SDI or NDI outputs.
  - Asset Manager is free for HAP and stills. ProRes, H.264, 3D models and audio require a license.
  - WATCHPAX hardware ships with the license built in.

  — [Dataton KB, updated Feb 2026](https://knowledge.dataton.com/knowledge/how-many-watchout-7-licenses-do-i-need-in-my-setup)
  - Conflict: Dataton's download page says self-built systems need licenses for both the Producer machine and the server. The KB is the more recent source. — [Dataton downloads](https://www.dataton.com/downloads/watchout7)
- **Price:**
  - No public list price; sold through dealers.
  - Used: 4 v7 keys for $9,000 ($2,250 each). GearSource lists license keys at $1,052–$5,800 (may include v6 keys).
  - Dataton Academy training: $250 per person.

  — [GearSource](https://gearsource.com/product/watchout-license-key-v7-lot-of-4/013776); [Dataton Academy](https://www.dataton.com/dataton-academy/dataton-academy-digital-training-us-july-2026-waitlist)
- **Architecture:** rewritten from scratch as 64-bit with 16-bit internal color. — [presentation-technologies.de](https://presentation-technologies.de/en_dataton.html)
- **7.7 features:**
  - Spout capture (32-bit float RGBA)
  - NDI discovery by IP
  - PosiStageNet tracking input
  - HTTP output cues and cue hit-tests
  - 16-bit output mode
  - GPU temperature and memory diagnostics

  — [Dataton new in WATCHOUT](https://www.dataton.com/watchout/new-in-watchout)
- **Version 7.8:** out since June 2026. — [Dataton downloads](https://www.dataton.com/downloads/watchout7)

#### Hippotizer (Green Hippo, UK; owned by ACT Entertainment)
- **Hardware-centric line:**
  - MX servers: HYCO MX, MEUSE MX, KASAI MX, TAGUS MX, TEKA MX.
  - New Estuary Series Media Controllers: MC1, MC2, MC4.
  - Software: Hippotizer PLAY (licensed, with a "Try Hippotizer" link) and PREP.
  - No public prices ("Request a quote").

  — [Green Hippo products](https://www.green-hippo.com/products/)
- **Estuary:**
  - Announced at InfoComm 2026 (May 27, 2026). MC1 and MC2 shipping since Sep 30, 2026.
  - Built on tvONE's CALICO Video Engine.
  - Green Hippo news now appears on ACT Entertainment's site.

  — [Green Hippo news](https://www.green-hippo.com/news/); [ACT Entertainment](https://actentertainment.com/news/green-hippo-debuts-handson-hippotizer-media-server-training-at-pixel-academy/)
- **Training:** Pixel Academy hands-on courses in Maidenhead, UK, from April 2026. — [LightSoundJournal](https://www.lightsoundjournal.com/2026/03/24/green-hippo-debuts-hands-on-hippotizer-media-server-training-at-pixel-academy/)

#### Modulo Pi: Modulo Kinetic / Modulo Player (FR)
- **V7, released May 20, 2026:**
  - Native Cinema 4D and SketchUp import; point clouds (PLY, E57, LAS, LAZ); Gaussian splatting.
  - Database of 800+ projector models with full 3D projector, lens and frame models; direct 3D pre-warp.
  - Optional 3D auto-calibration module for multi-projector warp and blend.
  - LED study and simulation with 2,000+ panel models from 60+ manufacturers.
  - HAP Q Alpha and HAP HDR; embedded audio.
  - FileSync remote deployment and content versioning.
  - 150+ GPU effects; node-based interactivity; LiDAR and crowd simulation.
  - Web panels, user and PIN management, ISAAC integration.

  — [Modulo Pi V7](https://www.modulo-pi.com/modulokinetic-version7/); [Inavate](https://www.inavateonthenet.net/products/article/modulo-pi-releases-version-7-of-modulo-kinetic-media-server)
- **2D auto-calibration:** a separate module that works with both Modulo Player and Kinetic, demoed on a dome at ISE 2026. — [Modulo Pi ISE 2026](https://www.modulo-pi.com/ise2026/)

#### Notch (10bes, UK): real-time content engine
- **OS:** Windows only ("available for Windows").
- **Subscription-only plans (USD):**

  | Plan | Price | What it adds / limits |
  |---|---|---|
  | Indie | $279/yr | Non-commercial; exports limited to 1080p; no NDI/Spout, no Blocks, no tracking |
  | VFX | $1,399/yr or $139/mo | NDI, Spout, HDR, 16k export |
  | RFX | $2,589/yr or $315/mo | Notch Blocks for media servers, standalone exe, tracking, Art-Net; USB dongle only; yearly plan includes 1 render node |
  | Render Nodes | $249/yr or $50/mo | Floating CodeMeter licenses |

- **Playback licensing:** weekly unlimited, or fixed-location in HD, 4K or Unlimited. Price not listed.
- **Versions:** current builds 2026.2 and 2026.1; legacy 0.9.23 has an end-of-life schedule.

  — [Notch pricing](https://www.notch.one/pricing/)
- **Codec:** WATCHOUT 7 can transcode ProRes to NotchLC. One forum user called "the Notch LC transcoding … not great." — [Dataton forum](https://forum.dataton.com/topic/68733-watchout-7-screen-issue/)

#### Smode (Smode Tech, FR)
- **Smode Community:** launched September 2023 as a free, non-commercial license, unwatermarked up to 1920×1080. — [TPi](https://www.tpimagazine.com/smode-tech-launches-free-version-of-smode/); [Smode Community](https://www.smode.io/en/product/community-visual-art)
- **Commercial model (older information, about 4 years old):**
  - Designer licenses from €60.
  - I/O and DMX/Art-Net/sACN outputs watermarked until you buy I/O channels, from €120/month.
  - Wibu CodeMeter dongle (the same dongle used by Notch and TouchDesigner).

  — [CDM](https://cdm.link/smode-the-all-in-one-live-show-visual-designer-gets-a-big-update-unreal-grant-in-videos/)
- **Other old figure:** AlternativeTo (about 5 years old) lists $100–$800/month. — [AlternativeTo Smode](https://alternativeto.net/software/smode-studio/about/)

#### Isadora 4 (TroikaTronix, DE)
- **Prices (USD, ex-VAT):**
  - Perpetual: $725 ($875 with USB key)
  - Yearly subscription: $199
  - Rentals: $17.50 for 7 days, $30 for 30 days
  - Upgrade from Isadora 3: $325
- **Terms:** Perpetual includes 2 years of updates; the next major version is a paid upgrade. Licenses work on Mac and Windows. Demo mode does everything except save.

  — [TroikaTronix pricing](https://support.troikatronix.com/support/solutions/articles/13000106528-pricing-for-isadora-4-and-izzycast)

#### Ventuz (DE)
- **Version:** 8.3 adds Gaussian Splats, Particles 2.0, SMPTE ST 2110 and an Extensions API.
- **Editions (Germany view, ex-VAT):**

  | Edition | Price | Limits |
  |---|---|---|
  | Community | Free | 500 nodes, 4K, watermark, 1 warped tile |
  | Core Studio | €100/mo or €1,200/yr | Dual 4K; 4 canvases |
  | Core Runtime | €600/yr | Standalone runtime |
  | Enterprise | On request | Unlimited canvases; 4 SDI; up to 4 synced GPUs |

- **Mapping:** screen warping in all editions.

  — [Ventuz pricing](https://www.ventuz.com/pricing/)

#### Unreal Engine nDisplay (Epic)
- Multi-PC cluster rendering with a primary node and secondary nodes.
- Projection policies for curved and arbitrary surfaces: Scalable Display, VIOSO, DomeProjection, MPCDI.
- Mesh-based output mapping; nvSwapLock sync; failover drop of unresponsive nodes.
- Custom policies require C++.
- Windows fully supported. Linux support is "preliminary," with no ray tracing and some third-party projection policies unvalidated.

  — [Epic nDisplay docs](https://dev.epicgames.com/documentation/en-us/unreal-engine/ndisplay-overview-for-unreal-engine)

#### Hive (UK): low-cost, Linux-embedded players
- Beeblade (an SDM slot-in media engine), Beebox, Beehive and other players, using an embedded Linux render engine.
- Codecs: H.264, H.265, NotchLC, Avolites AiM.
- Timecode cue lists; browser-based software; HIVE Cloud subscriptions.
- Target markets include festivals and projection mapping.

  — [Hive](https://www.hive.run/)

#### VDMX6 (VIDVOX, US)
- **OS:** macOS 13+ only.
- **Price:** VDMX6 $199; VDMX6 Plus $349.
- **Mapping:** perspective warp only; no mesh warp mentioned.
- **Video and shaders:** Syphon, NDI, HAP / HAP Q / HAP Alpha, ISF shaders.
- **No iPad version.**

  — [VIDVOX](https://vidvox.net/)

#### Mobile mapping apps (iOS / iPadOS / Android): new 2025–2026 wave
- **ProMapper:**
  - Platforms: iPhone, iPad, Mac (M1+), Android.
  - Pricing: free tier; Pro subscription (monthly, 6-month or annual; amounts not listed).
  - Features: perspective/corner warp, multi-surface projects, surface slicer, object-detection shapes, 3D portal with head tracking, rotation in 90° steps.
  - Output: AirPlay or HDMI.

  — [ProMapper site](https://projectionmapping.app/); [App Store](https://apps.apple.com/us/app/pro-mapper-projection-mapping/id6756812601); [Google Play](https://play.google.com/store/apps/details?id=com.cemur.promapper)
- **Lazy Lighting:**
  - Platforms: iPhone, iPad, Android.
  - Features: corner warp for quads, circles, cubes and text; masks and curves; 100+ generated visuals; BPM, mic, LFO and MIDI modulation.
  - Output: USB-C/Lightning to HDMI, AirPlay, Miracast, and a "Link" mode for Android/Google TV projectors.
  - Traction: 4.6 rating from 1,000+ App Store reviews; claims 3.5M+ mappings created.

  — [Lazy Lighting](https://lazylighting.com/)
  - Pro pricing: about $20/yr or about $130 lifetime. — [SurfaBeam blog, Apr 9, 2026](https://www.surfabeam.com/blogs/best-projection-mapping-app-android)
  - Limits: one projector output; no DMX, Art-Net, Syphon/Spout or edge blending. — [LazyLighting](https://lazylighting.com/blog/madmapper-alternatives)
- **SurfaBeam:**
  - Platforms: Android, iOS, macOS, Windows.
  - Free tier is watermarked; Pro adds save, load and export.
  - Warping: corner pin, Bezier edge warp, polygon masks.
  - Limits: no cloud sync; projects don't transfer between platforms.

  — [SurfaBeam blog](https://www.surfabeam.com/blogs/best-projection-mapping-app-android)
  - Third-party description: mesh warping and an After Effects map export. — [videomapping.store](https://videomapping.store/projection-mapping-app/)
- **Other iOS / iPadOS apps:**
  - **ProjectX:** iPadOS 17.6+; free with in-app purchases; 4.6 rating (79 ratings); auto-detects HDMI and AirPlay projectors. — [App Store](https://apps.apple.com/us/app/projectx-projection-mapping/id6757382096)
  - **Viso:** free with in-app purchases; iPad; 3.6 rating (11 ratings). — [App Store](https://apps.apple.com/us/app/viso-projection-mapping/id6757417584)
  - **EasyMapper Studio:** iOS 15.1+; free; corner-drag layers; video or shaders. — [EasyMapper](https://easy-mapper.xyz/)
  - **Reality Augmenter:** $5.99; quad warp only; older engine, with stability issues reported on newer iOS. — [App Store](https://apps.apple.com/us/app/reality-augmenter/id1031404103); [videomapping.store](https://videomapping.store/projection-mapping-app/)
  - **TouchViZ:** a 2-channel VJ mixer with no mapping. — [videomapping.store](https://videomapping.store/projection-mapping-app/)
- **Optoma Projection Mapper (formerly DynaMapper):**
  - Platforms: iOS, Android, Amazon Fire.
  - One-time purchase plus paid content packs.
  - Rectangles with bendable sides only.

  — [Optoma](https://www.optomaeurope.com/press/press-releases/98); [SurfaBeam blog](https://www.surfabeam.com/blogs/best-projection-mapping-app-android)

### Inferences
- **Rough USD conversions** (assumed ~1.15 USD/EUR, not verified for Oct 2026):

  | Product | EUR | ≈ USD |
  |---|---|---|
  | Resolume Avenue | €299 | $345 |
  | Resolume Arena | €799 | $920 |
  | MadMapper (perpetual) | €399 | $460 |
  | Millumin (lifetime) | €399 | $460 |
  | HeavyM Live / Pro / Pro+ | €219 / €439 / €539 | $250 / $505 / $620 |
  | Ventuz Core Studio | €1,200/yr | $1,380/yr |

- MadMapper's vendor page lists "3D calibration" and space scanning at €399, so basic 3D-aware and camera-assisted mapping exists in the prosumer tier. True structured-light, mesh-reconstructing auto-calibration (OmniCal, Modulo 3D auto-cal, Vioso/Scalable via TouchDesigner Pro or nDisplay) is enterprise-only.
- The App Store IDs of ProMapper, ProjectX, Viso and SurfaBeam (id675x/id6757x, versus id1031… for Reality Augmenter) suggest most mobile mapping apps appeared in late 2025 or early 2026. The app-ID-to-date mapping is my inference, not a published fact.
- Every mobile app reviewed is single-output, corner/bezier-warp-only, with no DMX/Art-Net, no edge blending, no NDI and no timecode. That is a clear gap between "phone toy" and "€400 desktop tool."

### Gaps
- **Not verified this session (search budget exhausted), so treat as unconfirmed background:**
  - Resolume's DXV codec and SMPTE timecode input (believed Arena-only).
  - Whether Resolume lacks 3D-model (OBJ) mapping.
  - MadMapper's HAP, NDI, Syphon and Spout support.
  - Millumin 3D-object mapping and NDI.
  - HeavyM camera-based auto face detection.
  - Hippotizer V4 feature set and OS.
  - disguise server OS and price list.
  - Modulo Pi OS and pricing.
  - WATCHOUT DMX/Art-Net and LTC specifics.
- **Not found at all:** official MSRPs for Pixera, WATCHOUT, Hippotizer, disguise servers and Modulo Pi (all quote-only). Lightact's pricing page was behind a bot check.
- **No comparable per-tool output-count matrix.** Only some figures were found: WATCHOUT 8× DCI 4K per server; HeavyM Live 1 output; Ventuz Core 4 canvases.

---

## 3. Most common documented complaints and limitations

### Takeaway
Documented pain points cluster into five groups:
1. **Licensing and cost changes:** disguise moved to subscription and expired the old free licenses; Pixera made its UAP mandatory; Notch went subscription-only with a dongle-only RFX tier; MadMapper's perpetual license is tied to the major version; TouchDesigner's per-seat cost is a problem at scale.
2. **Platform lock-in:** Millumin and VDMX are Mac-only; Notch is Windows-only; nothing professional runs on mobile.
3. **Stability:** recurring crash fixes in MadMapper, and Apple-silicon rendering bugs in TouchDesigner.
4. **Learning curve and DIY mapping in TouchDesigner.**
5. **Rewrite regressions in WATCHOUT 7.**

Mobile apps are cheap but stop at one output with basic warping.

### Cited Findings
- **disguise:**
  - Starter projects cannot be used with any other license type (a one-way lock-in).
  - Starter can only collaborate with Starter.
  - Starter adds a watermark and an intermittent blue flash.
  - Monthly Pro needs an online license check at least monthly.
  - Older licenses were forcibly expired Mar 31, 2025.

  — [Starter vs Pro](https://www.disguise.one/en/products/designer-starter-vs-pro); [Licensing FAQs](https://www.disguise.one/en/designer-licensing-faqs)
  - The FAQ goes out of its way to argue the price is inflation-equivalent to 2020. A search found no public user backlash coverage (absence of evidence, not evidence). — [Licensing FAQs](https://www.disguise.one/en/designer-licensing-faqs)
- **Pixera:**
  - From 2026, no updates without a paid UAP. Renewals after a lapse carry a prorated back-fee for the gap.
  - Moving a hardware dongle to third-party hardware converts it to a software dongle and forces a UAP purchase.

  — [Pixera UAP](https://pixera.one/en/software/uap/)
- **Notch:**
  - Subscription-only.
  - Media-server use (Notch Blocks) requires RFX at $2,589/yr, dongle-only.
  - Windows-only.

  — [Notch pricing](https://www.notch.one/pricing/)
- **WATCHOUT 7:**
  - No offline mode: every edit propagates to the Runners live.
  - v6 show import skips or only partly supports display masks and some tween types.
  - At launch, v6 shows could not be imported at all.

  — [Dataton WO6 vs WO7](https://docs.dataton.com/guide/watchout/getting-started/architectural-differences-watchout-6-vs-7.html); [Dataton forum](https://forum.dataton.com/topic/43429-when-can-i-hear-about-watchout-7/)
  - A reseller FAQ (date unknown) says Blackmagic capture cards and video-DMX are not supported. — [presentation-technologies.de](https://presentation-technologies.de/en_dataton.html)
  - A user reported a ProRes file that played fine in v6 looked "very broken" in v7 because of NotchLC transcoding. — [Dataton forum](https://forum.dataton.com/topic/68733-watchout-7-screen-issue/)
- **MadMapper stability:** the GarageCube forum shows about 380 search hits for "crash." 2023–2026 release notes repeatedly fix crashes on:
  - sleep/wake
  - audio or network device hot-plug
  - ShowNET network changes
  - loading older or offline projects
  - Shift-multi-select of clips
  - OpenGL/macOS driver crashes during shader compilation

  — [GarageCube forum](https://forum.garagecube.com/search.php?keywords=crash)
- **MadMapper licensing:**
  - The perpetual license covers only 6.xx; 7.x would be a new purchase.
  - The free version cannot save.

  — [MadMapper software](https://madmapper.com/madmapper/software); [LazyLighting](https://lazylighting.com/blog/madmapper-alternatives)
- **TouchDesigner mapping:**
  - KantanMapper bugs: freeform shapes can't close and control points don't show.
  - Low frame rate in perform mode.
  - Rendering bugs on M2 MacBook Air.
  - Colors change after reopening a project.
  - Confusion setting up 2+ projectors.
  - No Resolume-style LED slice mapping.
  - KantanMapper's flat-surface approach doesn't cover slopes or 3D forms.
  - Many beginner learning-curve threads.

  — [TouchDesigner forum](https://forum.derivative.ca/search.json?q=projection%20mapping%20kantanmapper)
  - A third-party writer describes TouchDesigner as a poor fit for quick projects because "the user builds the mapping setup." — [LazyLighting](https://lazylighting.com/blog/madmapper-alternatives)
- **TouchDesigner licensing:**
  - Per-seat cost worries for 300+ site rollouts.
  - Calls for an enterprise or cheaper player tier.
  - Licensing documentation described as "scattered, inconsistent."
  - Free tier capped at 1280×1280.
  - Auto-calibration (Vioso/Scalable) locked to Pro ($2,200).

  — [TouchDesigner forum](https://forum.derivative.ca/search.json?q=license%20price%20expensive); [TouchDesigner Products](https://derivative.ca/UserGuide/TouchDesigner_Products)
- **Mac-only and Windows-only tools:**
  - Millumin: macOS only ("For now, we are focused on the Mac version"). — [Millumin buy](https://www.millumin.com/v5/index.php/en/buy)
  - VDMX: macOS only. — [VIDVOX](https://vidvox.net/)
  - Notch: Windows only. — [Notch pricing](https://www.notch.one/pricing/)
- **No mobile:** MadMapper is "Not available on iPhone, iPad, or Android." — [LazyLighting](https://lazylighting.com/blog/madmapper-alternatives)
- **Resolume:**
  - Avenue lacks mapping and blending, so mapping needs Arena at €799. — [LazyLighting](https://lazylighting.com/blog/madmapper-alternatives)
  - Updates last only 12 months before renewal. — [Resolume shop](https://resolume.com/shop)
- **HeavyM:** the Live tier is limited to one output at up to 1920×1200; edge blending, DMX and NDI need Pro (€439). — [LazyLighting](https://lazylighting.com/blog/madmapper-alternatives)
- **Mobile apps:**
  - Single output; no DMX, Art-Net, Syphon/Spout or blending (Lazy Lighting). — [LazyLighting](https://lazylighting.com/blog/madmapper-alternatives)
  - Quad-only warping and instability on new iOS (Reality Augmenter). — [videomapping.store](https://videomapping.store/projection-mapping-app/)
  - Rectangles only (Optoma). — [SurfaBeam blog](https://www.surfabeam.com/blogs/best-projection-mapping-app-android)
  - No cloud sync and no cross-platform project transfer; wireless casting lags on fast animation (SurfaBeam). — [SurfaBeam blog](https://www.surfabeam.com/blogs/best-projection-mapping-app-android)
  - USB-C display output is unsupported on many budget and mid-range Android phones and on older Pixels. — [SurfaBeam blog via search summary](https://www.surfabeam.com/blogs/best-projection-mapping-app-android)
- **Abandonware risk:**
  - VPT's Apple Silicon build is still a beta from 2023. — [VPT](https://hcgilje.wordpress.com/vpt/)
  - Lightform warned it "cannot guarantee" Creator will work on new OSes. — [Lightform](https://lightform.com/blog/close-of-business)

### Inferences
- The recurring structural complaints are:
  - **Recurring cost creep:** subscriptions and paid update gates across disguise, Notch, Pixera, Ventuz and Smode.
  - **Platform lock-in.**
  - **Mapping UX:** TouchDesigner forces DIY; Resolume puts mapping behind Arena.
  - **Hardware-tied licensing:** dongles for Notch RFX, Smode, TouchDesigner, Isadora USB and Pixera.
- A cross-platform app (Windows/macOS/Linux/iPad/Android) with a perpetual or cheap license, built-in multi-projector blending, and camera-based auto-calibration would address documented pain directly.

### Gaps
- Without Reddit or the Resolume forum (blocked), I have no documented Resolume-specific crash or complaint data, and no first-hand user quotes on disguise or Hippotizer pricing.
- I found no published reviews from Live Design, TPi, LSi or AV Magazine comparing tools head-to-head in 2025–2026.

---

## 4. Features only in expensive tiers (disguise, Pixera, WATCHOUT, etc.) and absent from affordable tools

### Takeaway
The expensive tier's moat is camera-based structured-light auto-calibration with mesh reconstruction. Other features found only at the top:
- 3D projector and lens databases with pre-visualization
- tracking integration (BlackTrax, stYpe, PSN)
- hardware frame-lock and genlock across nodes
- multi-user collaborative show programming
- render-node streaming (RenderStream, Notch Blocks)
- high-bit-depth pipelines (16-bit) with very high pixel counts per node
- LED-panel libraries
- content versioning and remote deployment
- vendor hardware with warranties and redundancy

Affordable tools now cover 2D warp, blending, DMX pixel mapping, timecode and NDI/Spout/Syphon reasonably well.

### Cited Findings
- **Auto-calibration:**
  - disguise OmniCal: structured light, 3D point cloud, pixel-accurate screen mesh update, and camera kits. — [OmniCal](https://www.disguise.one/en/products/omnical)
  - Modulo Pi: optional 3D auto-calibration for multi-projector warp and blend, plus a 2D auto-calibration module. — [Modulo Pi V7](https://www.modulo-pi.com/modulokinetic-version7/); [ISE 2026](https://www.modulo-pi.com/ise2026/)
  - TouchDesigner: Vioso and Scalable integration only in Pro ($2,200). — [TouchDesigner Products](https://derivative.ca/UserGuide/TouchDesigner_Products)
  - nDisplay: Scalable, VIOSO and DomeProjection policies. — [Epic nDisplay](https://dev.epicgames.com/documentation/en-us/unreal-engine/ndisplay-overview-for-unreal-engine)
- **3D pre-visualization and projector databases:**
  - Modulo Pi: 800+ projector models, full 3D projector and lens models, Cinema 4D and SketchUp import, point clouds and Gaussian splats, and a LiDAR simulator. — [Modulo Pi V7](https://www.modulo-pi.com/modulokinetic-version7/)
  - Pixera: 3D pre-visualization and SP Lens integration. — [Pixera software](https://pixera.one/en/software/); [Pixera 25.2](https://help.pixera.one/en_US/changelogs-version-overviews/pixera-252-overview-changelog)
- **LED panel libraries:** Modulo Pi has 2,000+ LED panel models. — [Modulo Pi V7](https://www.modulo-pi.com/modulokinetic-version7/)
- **Tracking:**
  - TouchDesigner Pro: Stype and BlackTrax. — [TouchDesigner Products](https://derivative.ca/UserGuide/TouchDesigner_Products)
  - WATCHOUT 7.7: PSN. — [Dataton](https://www.dataton.com/watchout/new-in-watchout)
  - Notch RFX: tracking. — [Notch pricing](https://www.notch.one/pricing/)
  - disguise: stYpe and Mo-Sys. — [Tubes](https://www.tubes.media/software/disguise-designer/)
- **Frame-lock and sync:**
  - TouchDesigner Pro: hardware frame-lock (G-Sync / S400). — [TouchDesigner Products](https://derivative.ca/UserGuide/TouchDesigner_Products)
  - nDisplay: nvSwapLock. — [Epic nDisplay](https://dev.epicgames.com/documentation/en-us/unreal-engine/ndisplay-overview-for-unreal-engine)
- **Collaboration:** disguise Pro supports multi-user, real-time sessions with servers, and those sessions are blocked in Starter. — [Designer pricing](https://www.disguise.one/en/products/designer/pricing)
- **Render streaming:**
  - disguise RenderStream (Unreal, Notch, Unity, TouchDesigner). — [Starter vs Pro](https://www.disguise.one/en/products/designer-starter-vs-pro); [Tubes](https://www.tubes.media/software/disguise-designer/)
  - Notch Blocks require RFX. — [Notch pricing](https://www.notch.one/pricing/)
- **Pixel capacity and bit depth:**
  - WATCHOUT: 8× DCI 4K per server and a 16-bit internal pipeline. — [Dataton KB](https://knowledge.dataton.com/knowledge/how-many-watchout-7-licenses-do-i-need-in-my-setup); [presentation-technologies.de](https://presentation-technologies.de/en_dataton.html)
  - Pixera: "beyond uncompressed 8K," 12-bit. — [Pixera software](https://pixera.one/en/software/)
- **Deployment and ops:**
  - Modulo Pi: FileSync remote deploy, content versioning, user/PIN management, ISAAC monitoring. — [Modulo Pi V7](https://www.modulo-pi.com/modulokinetic-version7/)
  - WATCHOUT 7.7: GPU temperature and memory diagnostics. — [Dataton](https://www.dataton.com/watchout/new-in-watchout)
  - nDisplay: failover drop of unresponsive nodes. — [Epic nDisplay](https://dev.epicgames.com/documentation/en-us/unreal-engine/ndisplay-overview-for-unreal-engine)
- **Broadcast I/O:** Ventuz 8.3 SMPTE ST 2110; 4× SDI only in Enterprise. — [Ventuz pricing](https://www.ventuz.com/pricing/)
- **What affordable tools do include:**
  - Resolume Arena (€799): edge blending, DMX output, API. — [Resolume](https://resolume.com/software/avenue-arena)
  - HeavyM Pro (€439): unlimited outputs, blending, timeline, Art-Net, NDI. — [LazyLighting](https://lazylighting.com/blog/madmapper-alternatives)
  - MadMapper (€399): 3D calibration, space and LED scanning, pixel mapping, cues, timelines. — [MadMapper](https://madmapper.com/madmapper/software)
  - Millumin (€399): mesh warp, timecode, DMX. — [Millumin](https://www.millumin.com/v5/index.php/en/)

### Inferences
- The gap between roughly €400–€800 and roughly $10k+ comes down mainly to:
  1. True automatic camera calibration that rebuilds a 3D mesh. This is the single most "enterprise-only" feature, and the most obvious target for an AI-assisted, phone-camera-based approach.
  2. 3D pre-visualization with real projector and lens physics.
  3. Multi-node sync, frame-lock and redundancy.
  4. Vendor hardware and support contracts.
- Items 1 and 2 are software problems a new app could attack with commodity cameras or phone LiDAR. Items 3 and 4 are harder for a startup.

### Gaps
- OmniCal pricing and Modulo auto-calibration pricing are not public.
- I found no data on whether MadMapper's "3D calibration" and space scanner match structured-light mesh reconstruction in accuracy; only the vendor's feature list was found.

---

## 5. Market: buyers, price bands, 2024–2026 trends (consolidation, new entrants, AI features)

### Takeaway
**Trends, 2024–2026:**
- Business models are converging on subscriptions and paid update access: disguise subscription (Apr 2025), Pixera mandatory UAP (2026), Notch subscriptions, Ventuz subscriptions.
- The enterprise tier is consolidating and divesting: Christie sold Pandoras Box to twoloox (Oct 2025); Green Hippo sits under ACT Entertainment and launched a new Estuary line on tvONE's engine (2026).
- Low-end mobile apps are surging (2025–2026).
- AI features shipped in 2025–2026: Resolume MCP servers (Apr 2026) plus AI segmentation and depth effects (2026); disguise Ask AId3n (Pro); HeavyM AI tokens; MadMapper "Mad AI" extension and AI-generated shader code; Gaussian splats in Modulo Pi and Ventuz.

**Price bands:** free (watermarked or non-commercial), then mobile at about $0–130, then about €200–€800 perpetual, then about $1.4k–$3.8k per year in subscriptions, then $10k+ server bundles.

### Cited Findings

**Consolidation and ownership**
- Christie sold Pandoras Box to twoloox GmbH (LOI July 15, 2025; closed Oct 15, 2025) to "re-focus on its core strengths." — [Christie press release](https://www.christiedigital.com/press-releases/christie-sells-pandoras-box/); [invidis](https://invidis.com/news/2025/07/germans-to-buy-back-christie-pandoras-box/)
- Green Hippo news now appears on ACT Entertainment's site. The Estuary Series (InfoComm 2026) is built on tvONE's CALICO Video Engine. — [ACT Entertainment](https://actentertainment.com/news/green-hippo-debuts-handson-hippotizer-media-server-training-at-pixel-academy/); [Green Hippo news](https://www.green-hippo.com/news/)
- Lightform closed (2022). — [Lightform](https://lightform.com/blog/close-of-business)

**Business-model shifts**
- disguise expired all pre-April-2025 Designer licenses, introduced Starter (free) and Pro ($1,500/yr), and said revenue would fund "new AI capabilities." — [Licensing FAQs](https://www.disguise.one/en/designer-licensing-faqs)
- Pixera: UAP required from Jan 1, 2026; rolling year-based releases (25.x, 26.x). — [Pixera UAP](https://pixera.one/en/software/uap/); [Pixera 25.1](https://help.pixera.one/en_US/pixera-251/pixera-251overview)
- Notch: subscription plans from $279/yr up to $3,780/yr (RFX monthly). — [Notch pricing](https://www.notch.one/pricing/)
- Isadora replaced its monthly subscription with a 30-day rental because monthly subscribers mostly used it short-term. — [TroikaTronix](https://support.troikatronix.com/support/solutions/articles/13000106528-pricing-for-isadora-4-and-izzycast)
- Free entry tiers are now universal:
  - Smode Community (2023) — [TPi](https://www.tpimagazine.com/smode-tech-launches-free-version-of-smode/)
  - Ventuz Community — [Ventuz](https://www.ventuz.com/pricing/)
  - Pixera Creator — [Pixera brochure](https://pixera.one/fileadmin/user_upload/downloads/en/pixera_brochures/Software&Hardware%20Overview%20Brochure/2025-01%20Software&Hardware%20Brochure_Final%20-%20GEN2_EN-WEB.pdf)
  - WATCHOUT Producer — [Dataton KB](https://knowledge.dataton.com/knowledge/how-many-watchout-7-licenses-do-i-need-in-my-setup)
  - disguise Starter — [Starter vs Pro](https://www.disguise.one/en/products/designer-starter-vs-pro)

**AI features announced or shipped**
- **Resolume:**
  - 7.26 (Apr 29, 2026): local MCP servers for Arena/Avenue and Wire, "usable with MCP-compatible AI tools such as Claude and OpenAI Codex." The Arena server builds compositions; the Wire server creates nodes and writes ISF shaders.
  - 7.28: Human Segmentation and Depth Estimation, Background Removal, Depth effects.

  — [Resolume blog](https://resolume.com/blog); [Resolume download](https://resolume.com/download/)
- **disguise:** Ask AId3n, an "AI workflow tool" available only in Designer Pro. — [Starter vs Pro](https://www.disguise.one/en/products/designer-starter-vs-pro)
- **HeavyM:** all purchases include 150 AI tokens. — [HeavyM order](https://www.heavym.net/order/)
- **MadMapper:**
  - The "Mad AI" extension is listed on the homepage. — [madmapper.com](https://madmapper.com/)
  - 5.7.1 notes reference compiling "AI-generated code." — [GarageCube forum](https://forum.garagecube.com/search.php?keywords=crash)
- **Gaussian splatting and point clouds:**
  - Modulo Kinetic V7 — [Modulo Pi V7](https://www.modulo-pi.com/modulokinetic-version7/)
  - Ventuz 8.3 — [Ventuz](https://www.ventuz.com/pricing/)

**New entrants (mobile)**
- ProMapper (iOS, Android, Mac), ProjectX, Viso, EasyMapper, SurfaBeam and Lazy Lighting are all marketed as "no computer required" mapping.
- Lazy Lighting claims 1,000+ App Store ratings and 3.5M+ mappings.

  — [ProMapper](https://projectionmapping.app/); [Lazy Lighting](https://lazylighting.com/); [SurfaBeam blog](https://www.surfabeam.com/blogs/best-projection-mapping-app-android)
- An April 2026 vendor article says Android now has "three genuine choices — fewer than iOS." — [SurfaBeam blog](https://www.surfabeam.com/blogs/best-projection-mapping-app-android)

**Who buys (from use cases in vendor news)**
- **Enterprise servers:** stadium sports entertainment (WrestleMania 42), song contests (Junior Eurovision on MEUSE MX), arena tours (Lionel Richie, Hayley Williams), national theaters, museums, festivals (Electric Forest), and Middle East rental houses. — [Green Hippo news](https://www.green-hippo.com/news/); [invidis](https://invidis.com/news/2026/09/events-hippotizer-powers-two-visual-worlds-for-wrestlemania-42/)
- **Hive:** themed attractions, immersive experiences, festivals and touring, retail and corporate. — [Hive](https://www.hive.run/)
- **Modulo Pi V7:** interactive LiDAR installations, domes and themed experiences (ISE 2026 demo). — [Modulo Pi ISE 2026](https://www.modulo-pi.com/ise2026/)

**Price bands (compiled from the sources above)**

| Band | Typical price | Examples |
|---|---|---|
| Free | $0 (watermarked or non-commercial) | VPT, MapMap, TD Non-Commercial, Smode Community, Ventuz Community, disguise Starter, Pixera Creator, WATCHOUT Producer |
| Mobile | $0 to ~$20/yr, ~$130 lifetime | Lazy Lighting, ProMapper subscriptions |
| Prosumer perpetual | €219–€799 | HeavyM, Avenue, MadMapper, Millumin, Arena |
| Prosumer, USD-priced | $199–$725 | VDMX, TouchDesigner Commercial $600, Isadora $725 |
| Pro software | ~$1.2k–$3.8k/yr, or $2,200 perpetual | TD Pro $2,200; disguise Pro $1,500/yr; Notch VFX $1,399 and RFX $2,589/yr; Ventuz Core €1,200/yr |
| Enterprise servers | ~$2.2k per WATCHOUT key (used) to $8.8k–$14.8k for used Pixera bundles; new disguise, Hippotizer and Modulo by quote | WATCHOUT, Pixera, disguise, Hippotizer, Modulo Pi |

### Inferences
- **Positioning room:** between single-output mobile apps (~$20/yr) and €400–€800 desktop tools, there is no product that is cross-platform including mobile and Linux, multi-output, with blending and DMX. There is also nothing affordable with AI or camera auto-calibration below TouchDesigner Pro or enterprise servers.
- **Incumbents are adding AI quickly:** Resolume's MCP servers and AI depth and segmentation tools shipped within 2026, so "AI features" alone will not differentiate for long. AI-driven calibration and auto-mapping (surface detection, mesh fitting) is not yet offered by any affordable tool found.
- **Subscription fatigue is an opening:** disguise, Notch, Pixera and Ventuz have all moved toward recurring fees. Perpetual-plus-optional-updates (the Resolume and Millumin model) remains popular at the prosumer end.

### Gaps
- No credible market-size or CAGR figures were obtained. The Grand View Research page returned no data, and the search budget ran out before other analyst reports could be checked.
- No data on unit sales, user counts or revenue for any vendor, beyond Lazy Lighting's self-reported 3.5M mappings.
- No 2024–2026 press coverage (Live Design, TPi, LSi, AV Magazine) of disguise corporate events (funding, acquisitions, layoffs) was retrieved; not verified this session.
- No information found on whether Pixera, WATCHOUT, Hippotizer or Modulo Pi have announced generative-AI features.
