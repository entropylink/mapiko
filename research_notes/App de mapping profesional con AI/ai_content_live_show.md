# AI for the content and live-show side of projection mapping, LED mapping and VJing (state as of October 2026)

Scope note: research done 2026-10-24. Items older than ~12 months are marked [older]. Vendor and SEO-blog numbers are labelled as such. Hardware numbers are only quoted where a source gave them; extrapolations are in Inferences.

---

## 1. Real-time generative visuals: tools, frame rates, resolutions, latency on consumer GPUs and Apple Silicon

### Takeaway
On consumer hardware, real-time AI for live visuals in 2026 still splits into two tiers. Tier 1 is **image-diffusion img2img per frame** (StreamDiffusion / StreamDiffusionTD with SD-Turbo, SDXL-Turbo, SDXS). It runs at ~90-100+ fps at 512px on an RTX 4090 and ~15-23 fps on top Apple Silicon, but it flickers because each frame is generated independently. Tier 2 is **autoregressive video diffusion** (StreamDiffusionV2, LongLive, Krea Realtime 14B, MirageLSD, Runway GWM). It is temporally coherent but needs 24-32GB+ VRAM, runs at low resolution (roughly 320x576 to 832x480), and gives about 10-20+ fps on a single 4090/5090. The headline 58-64 fps figures come from 4xH100 setups. No published real-time AI model outputs native 4K live; everything gets upscaled.

### Cited Findings

**StreamDiffusion (original, image diffusion) [older, Dec 2023 paper]**
- Paper reports up to 91.07 fps image generation on one RTX 4090, up to 59.6x faster than the Diffusers AutoPipeline. The stochastic similarity filter cuts GPU power 2.39x on an RTX 3090 and 1.99x on an RTX 4090. — [arXiv 2312.12491](https://arxiv.org/html/2312.12491v2)
- README benchmark on a 4090: SD-turbo 1 step, 106.16 fps txt2img and 93.9 fps img2img. LCM-LoRA + KohakuV2 4 steps, ~38 / 37 fps. — [sina-cb/StreamDiffusionTD fork README](https://github.com/sina-cb/StreamDiffusionTD)
- No StreamDiffusionTD fps benchmark on an RTX 5090 or RTX 3060 was found. Only general spec deltas: 5090 vs 4090 has +32.8% CUDA cores and +77.8% memory bandwidth (~1,792 vs ~1,008 GB/s). — [tech-insider.org (low-quality SEO source)](https://tech-insider.org/rtx-5090-vs-4090-2026/)

**StreamDiffusionTD (dotsimulate, the de-facto TouchDesigner plugin)**
- Current version is v0.4.1, a maintenance release on v0.4.0. In v0.4.x, ControlNet (multiple), IP-Adapter/FaceID, StreamV2V (cached attention, on by default) and live LoRA weight all run together on TensorRT. TensorRT is *required* for ControlNet, IP-Adapter and StreamV2V. The stack is TensorRT 10.16, torch 2.11 and CUDA 12.8. v0.4 frame transport is GPU-to-GPU "cuda-link"; v0.3.1 used CPU shared memory. — [dotsimulate docs](https://dotsimulate.com/docs/streamdiffusiontd)
- Local requirements: Windows 10/11, an NVIDIA GPU with 6GB+ VRAM (24GB recommended for all SDXL features), Python 3.11.9 only, CUDA 12.8. **Local mode is Windows-only. Mac users must use the Daydream Cloud backend, which needs internet.** Distributed via Patreon; no price listed. The docs page gives no fps figures. — [dotsimulate docs](https://dotsimulate.com/docs/streamdiffusiontd)
- In v0.3.1, TensorRT engines cover 384-1024px without a rebuild, and step count can change without a rebuild. The default model is sdxl-turbo (options: sd-turbo, sdxl-turbo, openjourney-v4). — [StreamDiffusionTD parameters v0.3.1](https://dotsimulate.com/docs/streamdiffusiontd/parameters)
- Version history: v0.1.11 had ControlNet only on SD1.5 with no TensorRT. v0.2.0 added ControlNet for sd-turbo, sdxs and sdxl-turbo. v0.2.3 added SDXL ControlNets (openpose, canny, scribble, depth). v0.2.99 added the Daydream cloud backend with multi-ControlNet + TensorRT. — [Patreon changelogs 0.1.11](https://www.patreon.com/posts/streamdiffusiont-104339324), [0.2.0](https://www.patreon.com/posts/streamdiffusiont-109087864), [0.2.3](https://www.patreon.com/posts/streamdiffusiont-113644471), [0.2.99](https://www.patreon.com/posts/streamdiffusiont-137019242)
- Flicker is the #1 complaint: "every frame is unique from the last". Fixes are V2V cached attention (more VRAM), fixed seeds (seed -1 = random per frame = flicker), and TouchDesigner feedback/smoothing. One practitioner blog (Interactive & Immersive HQ) says enabling V2V disabled TensorRT; current dotsimulate docs say V2V now *requires* TensorRT. That is a conflict, probably resolved by a version change. — [Interactive & Immersive HQ](https://interactiveimmersive.io/blog/artificial-intelligence/using-streamdiffusion-with-touchdesigner-tips-and-tricks-for-advanced-users/); [dotsimulate params](https://dotsimulate.com/docs/streamdiffusiontd/parameters)
- An open "StreamTurbo" spec (a real-time sd-turbo runtime with NDI/Spout and TensorRT) lists artist requests: adjustable temporal smoothing against flicker, and always processing the newest frame while dropping stale ones so delay never builds up. — [tedliou/StreamTurbo issue #2](https://github.com/tedliou/StreamTurbo/issues/2)
- Alternative TD integration: TouchDiffusion by olegchomp. — [GitHub](https://github.com/olegchomp/TouchDiffusion)

**StreamDiffusionV2 (video diffusion, Wan2.1-based, MLSys 2026)**
- TTFF is 0.47 s at 16 fps and 0.37 s at 30 fps with 2-step denoising on H100. 58.28 fps with a 14B model and 64.52 fps with 1.3B on **4x H100**, without TensorRT or quantization. Uses SLO-aware batching, a rolling KV cache with RoPE refresh, and a motion-aware noise controller. — [MLSys 2026 paper](https://proceedings.mlsys.org/paper_files/paper/2026/file/698cfaf72a208aef2e78bcac55b74328-Paper-Conference.pdf); [arXiv 2511.07399](https://www.alphaxiv.org/abs/2511.07399)
- On consumer cards: ~16.6 fps on **2x RTX 4090** (1-step), per an X summary of the paper. The paper notes no batching on the 4090 due to memory. — [Vibor Cipan on X](https://x.com/viborc/status/1976003862306996506); [arXiv html](https://arxiv.org/html/2511.07399v1)
- An unofficial curated list puts StreamDiffusionV2 at 20+ fps on an RTX 4090 (24GB) with <500 ms TTFF. — [awesome-realtime-video-generation](https://github.com/yepicaiaaron/awesome-realtime-video-generation)
- A community user runs it on an 8GB GPU at only 144x144 (LightVAE, 2 steps). — [search summary of Daydream community](https://github.com/daydreamlive/scope?tab=readme-ov-file) (weak source)

**Daydream Scope (Livepeer)**
- Announced Nov 6, 2025 as an "open-source development environment for real-time AI workflows". The same day it added SDXL StreamDiffusion to the Daydream API and released a StreamDiffusionTD component. — [Yahoo Finance / press release](https://finance.yahoo.com/news/daydream-launches-scope-expands-streamdiffusion-134800995.html)
- Pipelines: StreamDiffusionV2 (t2v, v2v), LongLive (t2v, v2v), Krea Realtime (t2v), RewardForcing, MemFlow, Waypoint-1 and others via plugins (incl. LTX-2 and Causal Forcing plugins). VACE control (depth, scribble, optical flow, reference images). I/O: Spout (Win), Syphon (macOS), NDI, WebRTC API. Cloud via a Runpod template / Docker. — [GitHub daydreamlive/scope](https://github.com/daydreamlive/scope); [scope-ltx-2](https://github.com/daydreamlive/scope-ltx-2)
- **License: CC BY-NC-SA 4.0 (alpha), non-commercial.** The team "will consider a more permissive license". — [GitHub](https://github.com/daydreamlive/scope)
- Requires an NVIDIA GPU with >=24GB VRAM and CUDA >=12.8 (RTX 3090/4090/5090 baseline), plus ~50GB disk for weights. Krea Realtime needs >=32GB VRAM and Linux: at 320x576, an RTX 5090 runs it with fp8. At 480x832, >40GB is needed (H100 / RTX 6000 Pro). — [Scope README](https://github.com/daydreamlive/scope?tab=readme-ov-file); [DeepWiki install](https://deepwiki.com/daydreamlive/scope/1.1-installation-and-setup)
- The Causal Forcing plugin (successor to Self-Forcing, the method behind LongLive) runs ~17 fps on H100 and ~10 fps on RTX 4090, needing 20+GB VRAM. — [scope-causal-forcing](https://github.com/daydreamlive/scope-causal-forcing)
- Creator example: a "Voice to Vision" speech-to-visual pipeline in Scope. — [Daydream creators](https://app.daydream.live/creators/Eicos73/voice-to-vision-building-a-real-time-speech-to-visual-pipeline-in-daydream-scope)

**Krea Realtime 14B**
- Open-sourced Oct 20, 2025 under Apache-2.0. Distilled from Wan 2.1 14B via Self-Forcing. 11 fps at 4 steps on a single **B200**, with ~1 s to first frames. The repo recommends 40GB+ VRAM and lists RTX 5xxx as supported, with no fps given; example resolution is 832x480. fal hosting costs $0.025 per output second. — [Krea blog](https://www.krea.ai/blog/krea-realtime-14b); [GitHub](https://github.com/krea-ai/realtime-video); [Hugging Face](https://huggingface.co/krea/krea-realtime-video); [Krea on X](https://x.com/krea_ai/status/1980358158376988747)

**Decart MirageLSD (closed, cloud) [older, Jul 2025]**
- Live video-to-video ("live-stream diffusion"). Decart claims 24 fps and <40 ms latency with infinite length. Wired (via ETCentric) measured 20 fps at 768x432 and ~100 ms per frame. Crusoe says 30 fps. Tuned for Hopper (H100) GPUs; cloud only. — [Decart on X](https://x.com/DecartAI/status/1945947692871692667); [ETCentric](https://www.etcentric.org/decart-ais-mirage-transforms-live-stream-video-in-real-time/); [Crusoe](https://www.crusoe.ai/resources/blog/miragelsd-decarts-real-time-ai-video-model-is-now-available-on-crusoe-cloud)

**Runway real-time (closed, cloud)**
- GWM-1 (Dec 11, 2025): frame-by-frame real-time world model at 24 fps and 720p, interactive for several minutes, built on Gen-4.5. Variants are Worlds, Avatars and Robotics. — [Runway research GWM-1](https://runway.com/research/introducing-runway-gwm-1)
- GWM Worlds 2 (Sep 3, 2026): continuous 720p at 24 fps with 48 kHz synchronized audio, a persistent "WorldPrompt" plus a timestamped text-action event stream, and sliding-window attention for in-principle unbounded sessions. Research preview; reportedly no public API. — [Runway research GWM Worlds 2](https://runway.com/research/introducing-gwm-worlds-2); [Runway on X](https://x.com/runwayml/status/2095540014645920040); [hermes-ai](https://hermes-ai.net/news/runway-s-gwm-worlds-2-streams-interactive-ai-worlds-at-720p-in-real-time/)
- A Runway streaming avatar (May 2026) ran at 24 fps HD with ~1.75 s end-to-end latency (as reported by a VJ-industry article). — [Lime Art Group](https://limeartgroup.com/the-future-of-vjing/)

**Other real-time models (from an unofficial curated list; treat as indicative)**
- MonarchRT (Feb 2026): 16 fps, <300 ms TTFF on an **RTX 5090**, code "coming soon". StreamDiT (Jul 2025): 16 fps, <400 ms on an RTX 4090. Live2Diff: 512x512 streaming on an RTX 4090. MotionStream: 29 fps on H100. S2DiT: 10 fps on mobile NPUs (iPhone 17 Pro), not released. — [awesome-realtime-video-generation](https://github.com/yepicaiaaron/awesome-realtime-video-generation)

**Near-real-time "fast batch" (useful for between-songs generation, not frame-live)**
- LTX-2 (Lightricks, 19B: 14B video + 5B audio, up to 20 s of 4K at 50 fps). 121 frames at 512x768 take ~6 s on an RTX 5090 (NVFP4) and ~11 s on an RTX 4090. 4K is far slower: ~3-12 min per 5-10 s clip on a 4090. Showcased in NVIDIA "RTX AI Garage" at CES 2026. — [compute-market (blog)](https://www.compute-market.com/blog/best-gpu-for-ai-video-generation-2026); [AIFilms (blog)](https://studio.aifilms.ai/blog/ltx-2-4k-rtx-gpu-tutorial-ces-2026); [MindStudio](https://www.mindstudio.ai/blog/what-is-ltx-2-19b-lightricks-video)

**Apple Silicon**
- ochyai/streamdiffusion-mac (CoreML, 2026), 512x512: **M3 Ultra + SDXS-512 = 22.7 fps** (24.4 ms UNet). M3 Ultra + SD-Turbo = 13.8 fps. **M4 Max (40-core) + SDXS = ~15.4 fps**. Estimates (not measured): M1/M2 ~5-8 fps, M1/M2 Max ~12-18. CoreML was the only working UNet accelerator (+64%). ANE was slower (-19% to -520%), and quantization gave 0% (compute-bound). The conclusion is that "CUDA-era optimizations largely don't transfer to Apple Silicon". — [GitHub ochyai/streamdiffusion-mac](https://github.com/ochyai/streamdiffusion-mac)
- arXiv paper on the same work: CoreML UNet at 53.4 ms (18.7 fps) on M3 Ultra, vs >100 fps for the original StreamDiffusion on NVIDIA. StreamDiffusion depends on CUDA Streams, TensorRT and xformers. — [arXiv 2605.16259](https://arxiv.org/html/2605.16259)
- MPS fork (patrickhartono/StreamDiffusion-Mac): only img2img verified. — [GitHub](https://github.com/patrickhartono/StreamDiffusion-Mac)

**NVIDIA tooling inside VJ software**
- TouchDesigner ships an NVIDIA Upscaler TOP (Maxine VFX SDK: Upscale and Super-Resolution modes, RTX 20-50 series, Windows only, models downloaded separately, conflicts with ZED/TensorRT versions). It also ships an NVIDIA RTX Video TOP (RTX Video SDK: VSR super-resolution and TrueHDR SDR-to-HDR, quality Bicubic to Ultra). — [Derivative: NVIDIA Upscaler TOP](https://docs.derivative.ca/NVIDIA_Upscaler_TOP); [Derivative: NVIDIA RTX Video TOP](https://docs.derivative.ca/NVIDIA_RTX_Video_TOP)
- Resolume 7.28 added computer-vision nodes and effects: Human Segmentation and Depth Estimation in Wire, and Background Removal, Depth Blur/Field/Displace/Pixelation/Shift and a Depth blend mode in Arena/Avenue. Latest release is 7.28.1 (6 Oct 2026). — [Resolume blog](https://resolume.com/blog); [Resolume download](https://resolume.com/download/)

**Browser / consumer "AI VJ" generators**
- Freebeat: browser-based live generative visuals with 3-5 s latency (vendor claim), real-time structure/beat/energy analysis, prompt scene control and credits. Yamaha Creator Pass partner since March 2026. — [Freebeat for DJs](https://freebeat.ai/for-djs)
- MadMapper MadAI (since 5.7 beta, June 2025): prompts generate parametric real-time Materials, Laser Materials and Surface 2D FX (shader-style, not diffusion video). One credit per prompt; a paid extension in MadMapper 6. — [garageCube forum](https://forum.garagecube.com/viewtopic.php?t=36316); [Lime Art mega list](https://limeartgroup.com/the-mega-list-of-vj-software-and-tools/)

### Inferences
- For a mapping app that must run offline on a laptop, the only robust local real-time AI today is Tier 1 (SD-Turbo/SDXS/SDXL-Turbo img2img + TensorRT). It is feasible on RTX 3060-class cards at 512px, but no 3060 fps figure was found. Tier-2 video models need a desktop 4090/5090 (24-32GB) and give ~10-20 fps at sub-720p.
- Scaling the 4090 numbers by ~25-35% gives a rough guess of ~115-140 fps for a 5090 at 512px 1-step img2img. This is an extrapolation, not measured.
- Since no live model outputs >720p, a mapping app should treat AI output as a low-res texture source. Feed it through a real-time upscaler (NVIDIA VSR/Maxine-style) and/or use it as a modulation layer (displacement, color, mask) rather than as the full 4K/8K canvas.
- The integration path most pros already use is **Spout/Syphon/NDI in and out**. Scope, StreamDiffusionTD, Resolume and TouchDesigner all speak these, so the app should be a first-class Spout/Syphon/NDI citizen before it embeds any model.
- On Mac, real-time diffusion is roughly 4-6x slower than on NVIDIA. A cross-platform app should plan for "NVIDIA = local AI live; Mac = lighter models at ~15 fps or pre-generated content".

### Gaps
- No measured fps for StreamDiffusionTD, StreamDiffusionV2, LongLive or Krea Realtime on a single RTX 3060, 4090 or 5090 from an official source. Scope's docs give requirements but no fps tables.
- No end-to-end (camera-in to projector-out) latency measurements on consumer setups were found.
- Krea's real-time web product (pricing, latency) and Runway's live/real-time pricing were not verified.
- No info found on AMD GPU (ROCm) support for any of these real-time pipelines.
- No 2026 AI features were found for disguise or Notch.

---

## 2. Offline generative content for mapping: geometry-conforming generation, seamless loops, upscaling to 4K/8K, odd aspect ratios

### Takeaway
The production pattern for mapped surfaces is now well established. Export a **UV template, depth map, edge/line-art map or projector-POV render** of the building, use it as ControlNet/VACE conditioning in ComfyUI, mask the output to the surface, generate low-res "scaffolds", then outpaint, inpaint and upscale to the canvas. A 2026 ACM paper validated this at 18K across 17 projectors. Commercial video models (Kling 3.0, Veo 3.1, Seedance 2.0, Runway, Luma) give the best motion quality, but they cap at 8-15 s clips and roughly 1080p-4K, with conflicting specs. Seamless loops rely on the first frame = last frame trick. Odd aspect ratios and >4K canvases always require outpainting, tiling or upscaling.

### Cited Findings

**Geometry-conforming workflows**
- ACM paper "When Diffusion Hits the Wall: Scaling Generative Workflows for Architectural Projection Mapping" (published ~mid-2026). It describes a production-tested workflow validated at **25 Broadway, NYC: an 18K-resolution interior canvas mapped with 17 projectors**. The modular ComfyUI pipeline combines diffusion with **UV templates, panoramic wraps, projector-frustum projections, depth maps, edge maps, ControlNet, LoRA, outpainting and localized inpainting**. "Low-resolution generations act as controllable scaffolds" before high-res multi-projector prep. The named problems are template fidelity, point-of-view distortion, panoramic continuity, pixel density, and localized detail breakdown. — [ACM DL 10.1145/3799818.3812113](https://dl.acm.org/doi/10.1145/3799818.3812113) (abstract only; full text returned 403)
- CREATE.eu "Waves" (Wintergloed festival, Bruges, 2023 edition) [older]: AnimateDiff + ControlNet with **line-art traced from the facade** as guide, plus a second ControlNet fed by rendered contour trails. The problem was that the animation "had the tendency to extend beyond the projection surface", fixed by ComfyUI masking of the diffusion region. FILM interpolation morphs guided AnimateDiff for scene transitions. The page gives no resolution, fps or render time. — [CREATE.eu](https://www.create.eu/post/wintergloed-waves-ai-production)
- FacadeLab (commercial Windows app for home-facade projection): generate, cut out, "depth-lock" and animate on your own GPU, using Depth Anything v2 and a depth-aware ControlNet to lock art to the building geometry. — [digitalartdynamics.com](https://digitalartdynamics.com/)
- Research on facades: Blender camera renders produce depth maps per facade segment, SD generates textures, and they are re-projected onto the 3D model. — [arXiv 2601.13846](https://arxiv.org/pdf/2601.13846). A comparison of Canny, Seg, Depth and MLSD control on facades found depth gives better spatial orientation. — [arXiv 2303.12755](https://arxiv.org/pdf/2303.12755) [older]
- Scope/VACE allows real-time control-video conditioning (depth, scribble, optical flow), so the same conditioning maps can drive live generation. — [Daydream Scope GitHub](https://github.com/daydreamlive/scope)

**Commercial video models (specs conflict heavily; mostly third-party blogs)**
- Kling 3.0 (Feb 4, 2026): reportedly native 3840x2160 at 60 fps and 15 s native clips (stitching >60 s). A 5 s HQ clip takes ~2 min. Others list it at 1080p only. — [Lushbinary](https://lushbinary.com/blog/ai-video-generation-sora-veo-kling-seedance-comparison/); contradicted by [WaveSpeed](https://wavespeed.ai/blog/posts/seedance-2-0-vs-kling-3-0-sora-2-veo-3-1-video-generation-comparison-2026/) and [Pixo](https://pixo.video/blog/seedance-vs-veo-vs-kling). Lime Art Group also cites Kling 3.0 at native 4K up to 60 fps. — [Lime Art](https://limeartgroup.com/the-future-of-vjing/)
- Veo 3.1: 4/6/8 s at 24 fps, 16:9 or 9:16, first+last frame, up to 3 reference images, "up to 4K" (disputed: some say 1080p + upscale). ~$0.40/s Standard on the Gemini API. — [3D AI Studio](https://www.3daistudio.com/blog/best-ai-video-generator-2026); [Lushbinary](https://lushbinary.com/blog/ai-video-generation-sora-veo-kling-seedance-comparison/)
- Seedance 2.0 (Feb 2026): 12-file multimodal input (9 images, 3 videos, 3 audio), 4-15 s at 24 fps, 1080p default and up to 2K. — [WaveSpeed](https://wavespeed.ai/blog/posts/seedance-2-0-vs-kling-3-0-sora-2-veo-3-1-video-generation-comparison-2026/)
- Only 16:9 / 9:16 (and similar) are offered natively. None of the sources mention arbitrary aspect ratios like 32:9 or a 10:1 LED strip, so odd canvases require outpainting or tiling. — [3D AI Studio](https://www.3daistudio.com/blog/best-ai-video-generator-2026)

**Local open models for offline generation**
- Wan 2.2 is Apache-2.0 with no field-of-use or revenue limits. LTX-2.x is free under $10M annual revenue (paid license above). — [fuser.studio](https://fuser.studio/articles/best-open-source-video-models); [magichour](https://magichour.ai/blog/ltx-2-3-vs-wan-2-2)
- LTX-2 on an RTX 4090: 10 s of 4K at 30-36 steps takes ~9-12 min (20-25 min on a 3090), and 1080p drafts take ~2-4 min. 4K fp16 for the distilled LTX-2.3 needs ~44GB (official spec 32GB). The workflow is to draft at 768x512 in seconds, then upscale picks with the built-in 4K spatial upscaler. — [AIFilms](https://studio.aifilms.ai/blog/ltx-2-open-source-ai-video-model); [InsiderLLM](https://insiderllm.com/guides/local-ai-video-generation/)
- Comparative 4090 times for a 5 s clip: LTX-Video ~90 s, Wan 2.2 ~4.5 min, HunyuanVideo ~6 min. — [LocalAIMaster](https://localaimaster.com/blog/local-ai-video-generation)

**Seamless looping**
- The standard method is the same image as first and last frame: Runway Gen-3 Alpha/Turbo (Gen-4.5 reportedly first-frame only), Kling "Add End Frame", and Veo 3/Flow "Frames to Video". Luma has a "Loop" checkbox. Tips: keep motion at ~5/10, a static camera, and negative prompts against new objects or lighting changes. Retime with optical flow, and hide residual seams with a short crossfade. — [chillframe](https://chillframe.com/blog/ai-video-loop-generator); [veo3ai guide](https://www.veo3ai.io/blog/veo-3-seamless-looping-video-guide-2026); [myup.ai](https://myup.ai/blog/ai-looping-animation-workflow)
- VJ-targeted loop services: MotionLab (4-20 s phrase-length loops, 1080p/4K export, a loop switch that trims the duplicate closing frame, Upscale Lab), Loopro ("Frame Lock" first/last continuity for LED walls) and Chillframe (dissolve-loop, 1440p/4K upscale). — [MotionLab VJ loops](https://www.motionlab.art/vj-loops); [Loopro](https://www.loopro.net/); [chillframe](https://chillframe.com/blog/ai-video-loop-generator)

**Upscaling for big canvases**
- The ACM 25 Broadway paper treats pixel density and localized detail breakdown at 18K as core problems. Its answer is scaffold, then refine, outpaint and inpaint. — [ACM](https://dl.acm.org/doi/10.1145/3799818.3812113)
- Real-time upscalers inside TouchDesigner (NVIDIA Maxine Upscaler TOP and RTX Video VSR TOP) cover playback-time upscaling. — [Derivative docs](https://docs.derivative.ca/NVIDIA_RTX_Video_TOP)
- AI output arrives as "flat frames": no alpha channel, no guaranteed loops, no registration to architecture. — [Lime Art Group (Sept 2026)](https://limeartgroup.com/the-future-of-vjing/)

### Inferences
- The highest-value AI feature a mapping app can add is a **"conditioning pack" exporter**. For each mapped surface or projector, export the UV template, a projector-POV depth map, edge/line-art, a surface mask and the exact canvas resolution as files or a ComfyUI-ready bundle. Then re-import generated content and auto-warp it back. The ACM paper and CREATE.eu show pros build this by hand today.
- Because video models output 16:9 / 9:16 at <=4K, the app should handle **tiling and outpainting orchestration**: split the canvas into model-friendly tiles with overlap, generate, then blend. It should also handle **per-surface masking** so content doesn't spill.
- A loop-fixer tool (crossfade seam, optical-flow retime, frame-trim of duplicate end frames) is cheap to build and directly addresses the "no guaranteed loops" complaint.
- Alpha remains a gap. The app could offer AI matting / background removal (Resolume 7.28 now does this live) to turn flat generations into layered content.

### Gaps
- Full text of the ACM paper (authors, venue, measured times, upscaler used) was not accessible (403).
- No source documented an upscaler workflow (Topaz, SeedVR2, ComfyUI) that preserves the loop point at 8K.
- Official vendor spec pages for Kling, Veo, Seedance and Luma resolution and duration were not verified; the third-party blogs conflict.
- No data was found on generating directly into non-standard aspect ratios (e.g., 12:1 LED ribbons) with commercial models.

---

## 3. Audio-reactive and music-aware AI: beat/downbeat/tempo, stems, structure/drops, genre/energy, DJ-gear sync

### Takeaway
For live use, **causal** trackers (BeatNet/BeatNet+, BEAST) are the right tools. The most accurate model, **Beat This!** (ISMIR 2024), is offline or chunked and suits pre-analysing tracks. **Real-time stem separation for visuals is still mostly research**. DJ apps (Serato, rekordbox, djay, VirtualDJ) do it, but with CPU spikes and load delays, and open-source Demucs is not causal. **Hard sync to DJ gear is a solved, non-AI problem** (Pioneer Pro DJ Link via the Pro DJ Link Bridge or beat-link, Denon StageLinQ, Ableton Link, MIDI clock, SMPTE, OSC). It gives exact beat, phrase and track metadata, which beats audio inference whenever the gear is reachable. Genre and mood classification runs in real time with Essentia models.

### Cited Findings

**Beat/downbeat/tempo tracking**
- Beat This! (CPJKU, ISMIR 2024): accurate without DBN post-processing (DBN optional via madmom). final0-2 models are ~78MB each and small0-2 are ~8.1MB each. madmom on PyPI only supports Python <3.10 and numpy <1.20, so it must be installed from GitHub. — [GitHub CPJKU/beat_this](https://github.com/CPJKU/beat_this)
- A C++ / ONNX Runtime port of Beat This runs chunked (1500 frames, 6-frame border) with peak detection or a madmom-style DBN. — [beat_this_cpp](https://github.com/mosynthkey/beat_this_cpp)
- BeatNet (ISMIR 2021) does real-time and offline joint beat, downbeat, tempo and meter tracking (CRNN + particle filtering) [older]. Follow-up BeatNet+ (TISMIR vol. 7, 2024) is "real-time rhythm analysis for diverse music audio". — [BeatNet arXiv 2108.03576](https://arxiv.org/pdf/2108.03576); [BeatNet+ reference via beat_this README](https://github.com/CPJKU/beat_this)
- BEAST does online joint beat/downbeat tracking with a streaming Transformer, with latency controllable via block processing. — [arXiv 2312.17156](https://arxiv.org/pdf/2312.17156)

**Structure / drop / energy**
- UPV WAVES 2018 [older]: EDM-specific real-time segmentation in C, ~98% event-detection accuracy (trained on 100 songs), integrated in a commercial real-time 3D engine for visuals. — [UPV paper](https://www.iteam.upv.es/waves/2018/03-waves2018.pdf)
- ISMIR 2014 drop detection [older] uses a two-stage approach: segmentation, then classification of which boundaries are drops. — [ISMIR 2014](https://archives.ismir.net/ismir2014/paper/000297.pdf)
- Intelligent-Lighting-System (open source) is a real-time EDM lighting engine whose DrumIntelligence outputs per-frame 0-1 values for kick pattern, snare rolls, hi-hat density, fills and drum power. It drives a 44-fixture DMX rig. — [GitHub](https://github.com/KHREATIVE-SOLUTIONS/Intelligent-Lighting-System)
- In 2026 real-time AI setups, audio analysis drives parameter changes and style triggers (e.g., beat detection triggering style or LoRA changes, MIDI controlling prompts and LoRA weights in TouchDesigner). — [Lime Art Group](https://limeartgroup.com/the-future-of-vjing/)

**Genre / mood / danceability**
- Essentia TensorFlow models (MusiCNN/VGGish transfer) include genre (dortmund, gtzan, rosamerica), mood (aggressive, happy, party, relaxed, sad...) and danceability. All heads share one backbone, so multiple classifiers run simultaneously at no extra cost. The streaming mode uses ring buffers, with a real-time tutorial (16 kHz, frame 512, hop 256). Essentia.js runs in the browser. Newer Effnet-Discogs (400 styles) and MAEST models are available [core papers older, 2020-21]. — [Essentia real-time tutorial](https://essentia.upf.edu/tutorial_tensorflow_real-time_simultaneous_classifiers.html); [arXiv 2003.07393](https://arxiv.org/pdf/2003.07393); [Essentia demos](https://essentia.upf.edu/demos.html)

**Stem separation**
- HS-TasNet (L-Acoustics, ICASSP 2024) is a hybrid inspired by Hybrid Demucs and targets 23 ms latency. Real-time adaptation causes "artifacts and a considerable drop in separation quality". — [arXiv 2402.17701](https://arxiv.org/pdf/2402.17701)
- 2025-26 research: "Towards Practical Real-Time Low-Latency MSS" (arXiv 2511.13146) and "Real-Time MSS on a Low-Power Audio DSP" (arXiv 2609.12201), citing Moises-Light (WASPAA 2025) and SCNet. There are also live-separation datasets (CrowdioSet / PaRIRset, arXiv 2607.27828) citing Meta SAM Audio. — [arXiv 2511.13146](https://arxiv.org/pdf/2511.13146); [arXiv 2609.12201](https://arxiv.org/pdf/2609.12201); [arXiv 2607.27828](https://arxiv.org/pdf/2607.27828)
- Mixxx GSoC 2025 exported Demucs v4 (HTDemucs) to ONNX toward real-time stems in Mixxx, presented at ADC 2025. — [Mixxx discourse](https://mixxx.discourse.group/t/gsoc-2025-converting-demucs-v4-hybrid-transformer-ai-model-to-onnx-format/32874)
- Practitioner blog view: Demucs's bidirectional processing adds substantial latency; real-time stems in 2026 are "still mostly a research area"; htdemucs_ft is the offline-quality default. — [dev.to (blog)](https://dev.to/stevecase430/spleeter-is-dead-heres-why-everyones-switching-to-demucs-in-2026-j6e)
- DJ apps (vendor blog, no ms figures): Serato, rekordbox, djay and VirtualDJ all do real-time 3-4 stem separation. Serato says it "requires significant CPU power". rekordbox Track Separation can spike CPU, cause stutters on low-spec systems and add seconds to track load. — [DJ.Studio](https://dj.studio/blog/stem-separation-djs-methods-metrics); [DJ.Studio guide](https://dj.studio/blog/easy-stem-separation-djs-buyers-guide)

**Sync to DJ gear and other apps**
- Resolume has built-in guides for syncing video to the DJ's track via **Denon StageLinQ** and **Pioneer Pro DJ Link**. — [Resolume support](https://resolume.com/support)
- Pioneer licensed Pro DJ Link data to VFX vendors in 2019 (ArKaos, Avolites, BLCKBOOK, Green Hippo, Resolume) via the **Pro DJ Link Bridge** app plus firmware [older, 2019]. — [Pioneer DJ news](https://www.pioneerdj.com/en/news/2019/pro-dj-link-network-information-licensed-to-vfx-companies/); [DJ TechTools](https://djtechtools.com/2019/03/28/pro-dj-link-bridge-connect-nxs2-hardware-to-visual-lighting/)
- Forum tip: name clips "Artist - TrackTitle.wav.mov" so Pioneer-synced clips map to tracks automatically. Device support lists differ between tools (e.g., XDJ-1000mk2). — [Resolume forum](https://resolume.com/forum/viewtopic.php?t=21795)
- Beat Link Trigger (Deep Symmetry, open source, built on the beat-link Java library): full CDJ-3000 support (precise position packets, loops, reverse) since 7.3. v8.0.0 (2025-07-21) added 3-band waveforms. Phrase info (start/loop/end/fill) can be sent to TouchDesigner, triggers are written in Clojure and send OSC, and it can output Ableton Link to Resolume. — [GitHub beat-link-trigger](https://github.com/Deep-Symmetry/beat-link-trigger); [CHANGELOG](https://github.com/Deep-Symmetry/beat-link-trigger/blob/main/CHANGELOG.md); [BLT user guide](https://blt-guide.deepsymmetry.org/beat-link-trigger/8.0.0/Integration_TouchOSC.html)
- xdj-midi-beat (open source) bridges Pro DJ Link to MIDI clock, MTC, CC and OSC. Messages carry beat, BPM float, phrase name, NO_BASS state and track title; it supports CDJ-3000 and XDJ-AZ absolute position. — [GitHub strikeout/xdj-midi-beat](https://github.com/strikeout/xdj-midi-beat)
- ProDJLink (third-party app) offers three ways to sync Resolume: SMPTE timecode over audio (handles pitch and reverse), Ableton Link and MIDI beat clock. — [prodjlink.com](https://www.prodjlink.com/help/resolume)
- Ableton Link is supported in Resolume, GrandVJ and VDMX. Pioneer's Stagehand iPad app (DJM-A9, CDJ-3000/3000X) uses beatgrid, BPM and time data for lighting. — [DJ.Studio VJ software](https://dj.studio/blog/best-vj-software); [App Store Stagehand](https://apps.apple.com/br/app/id1607782551)
- AI-VJ (Steam) syncs via live audio or Ableton Link to VirtualDJ, rekordbox, Traktor and Serato. — [ai-vj.com](https://ai-vj.com/)

### Inferences
- Recommended layering for the app:
  1. **Gear sync first.** Pro DJ Link via beat-link-style parsing, StageLinQ, Ableton Link SDK, MIDI clock/MTC, OSC in. This gives exact beat, phrase and track ID with zero inference error.
  2. **Causal audio AI as fallback** when only a line-in exists: BeatNet+/BEAST for beat and downbeat, Essentia-style heads for energy, mood and genre, plus lightweight onset/band energies.
  3. **Offline pre-analysis** of the DJ's known tracks (Beat This!, offline Demucs/htdemucs stems, drop and section detection) to build a cue map keyed by track ID. Pro DJ Link track metadata then selects the pre-analysed map live. This sidesteps real-time stem latency.
- Real-time stems are only worth adding as a "beta/visual-quality" feature (e.g., drums-only reactivity). Artifacts matter less for visuals than for audio, but CPU/GPU contention with real-time diffusion on the same machine is a risk.
- Note: Pro DJ Link officially requires Pioneer's licence/Bridge for vendors. Open-source beat-link reverse-engineers the protocol. The app vendor should check licensing before shipping a Pro DJ Link implementation (see Gaps).

### Gaps
- No head-to-head 2025-26 benchmark of BeatNet+, BEAST and Beat This for live latency and accuracy on EDM was found.
- No measured latency or CPU figures for DJ-app real-time stems; the only sources are vendor blogs.
- Current Pioneer licensing terms for new Pro DJ Link integrations (2026), and whether the beat-link approach is acceptable commercially, are unverified.
- Current StageLinQ developer documentation and terms were not found.
- No modern deep-learning real-time drop/phrase detector designed for live visuals was found (All-In-One and similar music-structure models were not searched).

---

## 4. AI assistants for operators: LLM show programming, auto-VJ, existing products, voice control, MCP servers

### Takeaway
2026's real progress is **MCP servers that let an LLM build and edit shows during prep**: Resolume 7.26 ships official local MCP servers for Arena/Avenue and Wire, and TouchDesigner has 5+ community MCP servers. Practitioners describe them as "a very quick junior operator", good for repetitive edits and scaffolding, not for live performance. True "auto-VJ" is mostly consumer-grade: AI-VJ (Steam), Freebeat and offline BeatSync PRO. Voice and natural-language control exists for lighting (Showcaller AI, open-source grandMA3 LLM bridges) but not, apparently, as a mainstream VJ/mapping feature.

### Cited Findings

**Resolume (official)**
- 7.26 released "local Resolume MCP servers" for Arena/Avenue and Wire, usable from Claude, OpenAI Codex, Google Antigravity or any MCP client. Arena MCP builds and manages compositions (load files and sources, add and remove effects, layers, columns, groups). Example uses: find clips not encoded in DXV, add hue rotate to every layer, generate repetitive clip sets from one example (a DJ lineup). It is "mostly used for building and modifying your composition, not so much during live performances". Wire MCP creates and wires nodes, sets inlets, color-codes, groups dashboards, writes ISF shaders and explains patches. — [Resolume 7.26 blog](https://resolume.com/blog/34484)
- The 7.26 REST API added audio-effect management, a **monitors endpoint returning PNG/JPEG snapshots of outputs** (lets an agent "see" the output), parameter animation (Timeline, BPM sync, FFT), clip/column/layer swap and merge, and Wire API v2 with batch operations. Resolume explicitly says the focus is automating tedious work, not generating AI images or video. — [Resolume 7.26 blog](https://resolume.com/blog/34484)

**TouchDesigner (community)**
- MCP servers: 8beeeaaat/touchdesigner-mcp (npm `touchdesigner-mcp-server`, via the WebServer DAT, with a Claude Code plugin with skills and a verification hook), Pantani/tdmcp "MindDesigner" (builds playable audio-reactive, particle or 3D networks with knobs and MIDI/OSC/DMX, then error-checks and previews), twozero (built-in MCP inside TD over HTTP, captures screenshots), aliphi/touchdesigner-mcp (Web Server DAT on port 9980) and michaelslain/touchdesigner-mcp (via touchdesigner-cli TCP on 9005). — [8beeeaaat install](https://github.com/8beeeaaat/touchdesigner-mcp/blob/main/docs/installation.md); [Pantani/tdmcp](https://github.com/Pantani/tdmcp); [twozero](https://twozero.ai/docs/mcp); [aliphi](https://github.com/aliphi/touchdesigner-mcp); [michaelslain](https://github.com/michaelslain/touchdesigner-mcp); [Derivative forum thread](https://forum.derivative.ca/t/i-created-a-touchdesigner-mcp-server/747858)
- Honest assessment (2026 guide): good for learning operators, scaffolding known network shapes, debugging red nodes and repetitive parameter edits. A broad prompt ("audio-reactive particle visual") produced half-wired operators and version mismatches, and it hallucinates node types or parameters. `execute_python_script` is "a loaded gun". Advice: work on a copy, use version control, review tool calls. Skip it with a locked production file. It exposes 12 tools (node CRUD, errors, exec, introspection). — [mcp.directory guide](https://mcp.directory/blog/touchdesigner-mcp-complete-guide-2026)

**Auto-VJ / AI-VJ products**
- AI-VJ (Intuition Technology): free on Steam, full release Sep 28, 2026 (Early Access from Jun 21, 2024). Plays curated pre-generated AI visuals that react to audio, syncs via audio or Ableton Link, accepts your own loops, and sells paid DLC packs (e.g., Cyber Punk pack with 450+ visuals, Oct 7, 2026). — [Steam](https://store.steampowered.com/app/2893580/AIVJ/); [ai-vj.com](https://ai-vj.com/)
- Freebeat: browser, live generation with 3-5 s latency, structure/beat/energy analysis, prompt scene control, MP4 export of sets. Claims 1M+ creators (vendor claim). — [Freebeat VJ software](https://freebeat.ai/vj-software)
- BeatSync PRO: offline auto-edit of beat-synced videos with "AI clip selection" (±5 ms beat detection claim). Not live. — [itch.io](https://beatsyncpro.itch.io)
- DJ-Jerry921/AI-VJ (GitHub): only audio analysis exists; auto visual matching is planned. — [GitHub](https://github.com/DJ-Jerry921/AI-VJ)
- MadMapper MadAI: prompt to real-time parametric materials and FX, credit-based. — [garageCube forum](https://forum.garagecube.com/viewtopic.php?t=36316)

**Lighting-side NL and voice control (closest analogues)**
- Showcaller AI (commercial): voice or chat to grandMA3 cues, executors and pages over OSC via a Bridge App. Limitation: grandMA3 doesn't answer OSC, so it only confirms "sent", not "executed". — [Showcaller AI](https://showcaller.ai/integrations/ma-lighting-grandma3/grandma3-light/)
- Open-source LLM bridges for grandMA3: AIMA ("Talk to Light", updated Apr 2026) and boardop (Claude/Gemini agents, updated Aug 2026). No official AI assistant from MA Lighting or ChamSys was found. — [GitHub topic grandma3](https://github.com/topics/grandma3-lighting-console)
- Voice-to-visual in real-time AI: the Daydream Scope "Voice to Vision" pipeline. — [Daydream](https://app.daydream.live/creators/Eicos73/voice-to-vision-building-a-real-time-speech-to-visual-pipeline-in-daydream-scope)

### Inferences
- Shipping an **MCP server (plus a REST/OSC API) for the mapping app** is now table stakes; Resolume did it in 7.26. Valuable tools include: list and inspect surfaces and projectors, create and warp surfaces, assign content, build cue lists from natural language, batch operations, plus **output snapshots** so the agent can verify visually (the Resolume monitors endpoint, the twozero screenshots).
- Position LLM features as **prep-time** (programming, cue generation from a setlist, media audits like codec checks, repetitive edits). For live use, constrain them to a safe whitelist (trigger cue N, change intensity) with confirmation, given the "loaded gun" risks and no execution feedback (the Showcaller limitation).
- The unmet auto-VJ niche is **clip selection from the user's own library** driven by track structure and energy. It could combine Pro DJ Link track ID, a pre-analysed phrase map and embedding-based clip tagging (CLIP-style tags on the user's clips). None of the found products does this for pro mapping.

### Gaps
- No evidence found of AI features in disguise, Notch, Millumin, HeavyM or Modul8 in 2026.
- No published measurements of LLM/MCP operation latency for show-control tasks.
- No data on voice control reliability in loud venues.
- No source evaluated CLIP-style semantic tagging of VJ libraries in production tools.

---

## 5. Licensing and legal issues for AI content at commercial events

### Takeaway
The legal risk sits mostly in (a) **model licenses** (many popular "open" weights are non-commercial or revenue-capped), (b) **service ToS revenue thresholds** (Midjourney requires Pro/Mega above $1M company revenue), (c) **non-copyrightability** of purely AI output in the US, which means clients may not get exclusive rights, and (d) **disclosure duties**: EU AI Act Art. 50 applies from 2 Aug 2026, with a lighter but not zero regime for evidently artistic works, and Burning Man grants require AI disclosure. For an app that embeds models, it matters that **Daydream Scope is CC BY-NC-SA** and FLUX.1 [dev] is non-commercial, while Wan 2.2 and Krea Realtime are Apache-2.0.

### Cited Findings

**Model licenses**
- FLUX.1 [dev] uses a non-commercial license (v1.1.1 / newer v2.0). A paid "Self-Hosted Commercial License" exists (rev. June 26, 2025). Sources **conflict** on whether outputs can be sold: DeepWiki says outputs are usable commercially; 2026 guides say client deliverables violate the license without a commercial license. FLUX.1 [schnell] and FLUX.2 [klein] 4B are Apache-2.0. One source says FLUX 3 weights need a license above $5M revenue. — [layer3labs](https://www.layer3labs.io/guides/flux-explained); [DeepWiki BFL](https://deepwiki.com/black-forest-labs/flux/5.1-model-licenses-and-restrictions); [artificialguy](https://artificialguy.com/blog/flux-licensing-commercial-use/); [digitalapplied](https://www.digitalapplied.com/blog/local-image-generation-flux-stable-diffusion-comfyui-2026)
- Wan 2.2 is Apache-2.0 with no field-of-use, revenue or territory limits. — [fuser.studio](https://fuser.studio/articles/best-open-source-video-models)
- LTX-2.x Community License: entities with >=$10M annual revenue need a paid license. — [fuser.studio](https://fuser.studio/articles/best-open-source-video-models); [magichour](https://magichour.ai/blog/ltx-2-3-vs-wan-2-2)
- MiniMax H3: >$20M revenue needs authorisation, products must display "MiniMax H3", and the license excludes the EU, UK, South Korea and US. — [fuser.studio](https://fuser.studio/articles/best-open-source-video-models)
- Krea Realtime 14B is Apache-2.0. — [Hugging Face](https://huggingface.co/krea/krea-realtime-video)
- Daydream Scope (alpha) is CC BY-NC-SA 4.0, non-commercial. — [GitHub](https://github.com/daydreamlive/scope)

**Service terms**
- Midjourney ToS (effective May 27, 2026): companies or their employees with >$1M/yr revenue must be on Pro ($60/mo) or Mega ($120/mo) to own assets. Midjourney disclaims IP warranties and gives no indemnification. Pro is the cheapest plan with Stealth mode. — [terms.law](https://terms.law/2026/01/15/midjourney-commercial-use-rights-complete-2026-guide/); [terms.law policy](https://terms.law/ai-output-rights/midjourney/)
- Topaz Labs also cuts commercial rights above $1M revenue, and Recraft and Magnific give free tiers no commercial rights (comparison article, Aug 2026). — [pikes.ai](https://pikes.ai/blog/ai-image-commercial-use-licence)
- Cloud models refuse or filter content (e.g., nudity), which affects art projects. Some cloud providers store queries. — [olena.art](https://olena.art/notes-on-building-interactive-art-with-gpus-at-burning-man/)

**Copyright of outputs (US)**
- SCOTUS denied cert in Thaler v. Perlmutter on **Mar 2, 2026**, leaving the D.C. Circuit's rule (Mar 18, 2025) that human authorship is required. The Copyright Office has registered works by humans using AI. Its Part 2 Copyrightability report (Jan/Feb 2025; sources differ on month) affirms the human authorship requirement. How much human contribution suffices remains open. — [IPWatchdog](https://ipwatchdog.com/2026/03/02/supreme-court-denies-thalers-latest-attempt-register-copyright-ai-generated-image/); [Baker Donelson](https://www.bakerdonelson.com/supreme-court-denies-certiorari-in-thaler-v-perlmutter-ai-cannot-be-an-author-under-the-copyright-act); [Munck Wilson](https://www.munckwilson.com/news-insights/supreme-court-denies-certiorari-in-thaler-v-perlmutter-human-authorship-still-required/); [Finnegan](https://www.finnegan.com/en/insights/ip-updates/supreme-court-declines-to-hear-thaler-v-perlmutter-leaving-human-authorship-requirement-intact.html)

**Disclosure / festival requirements**
- EU AI Act Art. 50 has applied since **2 Aug 2026**. Commission guidelines and a code of practice on marking and labelling were adopted 20 July 2026. Machine-readable marking (Art. 50(2)) has a grace period only until 2 Dec 2026, for systems on the market before Aug 2. Deepfake disclosure by deployers applied immediately. — [Orrick (Aug 2026)](https://www.orrick.com/en/Insights/2026/08/EU-AI-Act-Transparency-Obligations-for-AI-Generated-Content-Article-50); [CSA research note](https://labs.cloudsecurityalliance.org/research/csa-research-note-eu-ai-act-article-50-transparency-20260729/)
- Art. 50(4) artistic exception: for "evidently artistic, creative, satirical, fictional" works, the duty is limited to disclosure "in an appropriate manner that does not hamper the display or enjoyment". It is strictly interpreted. Disclosure is due at first exposure, and end credits alone are insufficient. Purely commercial or informative content can't claim it, so advertisers should assume the full regime applies. Closed-loop production outputs are excluded from 50(2) (guidelines para. 68). — [Orrick](https://www.orrick.com/en/Insights/2026/08/EU-AI-Act-Transparency-Obligations-for-AI-Generated-Content-Article-50); [Numonic](https://www.numonic.ai/blog/eu-ai-act-article-50-content-creators); [SEJ](https://www.searchenginejournal.com/eu-commission-article-50-ai-transparency-law-has-four-exemptions/584528/)
- Burning Man: AI art is not banned, but **artists applying for Burning Man grant money must disclose AI use**. There is community debate about "AI slop" (Forbes, Aug 30, 2026). — [Forbes](https://www.forbes.com/sites/annatong/2026/08/30/prompts-on-the-playa-ai-invades-burning-man/)
- Festival backlash example: Korea's AGF anime festival drew fan backlash in Oct 2026 for an AI-generated teaser, after it had promised a "human-centered festival". — [Inven Global](https://www.invenglobal.com/articles/26883/after-promising-a-human-centered-festival-agf-sparks-fan-backlash-with-ai-generated-teaser-video)

### Inferences
- For models bundled in a commercial app, prefer **Apache-2.0** weights (Wan 2.2 family, FLUX.1 schnell / FLUX.2 klein 4B, Krea Realtime). Avoid embedding Scope (NC) or FLUX.1 dev without a license. Check revenue-capped licenses (LTX-2 at $10M) against the app vendor's *and* end users' revenue.
- An app feature to **log provenance** (which model, prompt, seed, license per clip) and generate an **AI-use disclosure** (an on-screen bug or program note) would help users meet EU Art. 50 "first exposure" and Burning Man grant rules, and handle client questions.
- Because pure AI output isn't copyrightable in the US, clients commissioning mapping content may want contracts that document human authorship (compositing, editing, mapping). Provenance logs support this.

### Gaps
- License status of **SD-Turbo / SDXL-Turbo / SDXS**, the models StreamDiffusionTD runs by default, was not verified. They have historically been under Stability AI non-commercial or community terms; this needs checking before bundling.
- Runway, Kling, Luma, Pika and Seedance commercial-use terms (free vs paid tiers, watermarks, indemnity) were not retrieved.
- No festival-specific (Coachella, EDC, Boiler Room) written AI-content policies were found.
- Training-data litigation status (e.g., Getty v. Stability, Disney v. Midjourney) as it affects event use was not researched in depth; terms.law mentions a Disney lawsuit only in a title.
- No info on C2PA/watermark requirements for projected or live content specifically (vs files).

---

## 6. Practical reliability: running AI live at a rave or offline (GPU load, failover, model stalls, no internet)

### Takeaway
Field reports favour **local inference**: lower latency, no network downtime, and "Radical Self-Reliance". The costs are heat, dust and power engineering, smaller models, and more ops work. Cloud and Starlink degrade as more Starlinks arrive and add 20-40 W. Cloud models also censor content. No pro-grade failover pattern for AI layers was documented. Practitioners treat real-time AI as one input in a rig, with feedback and smoothing hiding hiccups. The "strongest results need server hardware, not a booth laptop".

### Cited Findings
- MIRA (interactive GPU/LLM art, Burning Man 2023-2025): 2023 cloud, **2024 all-local ("most successful")**, 2025 mixed. Local gave lower latency, no connection-related downtime and better interactivity, but needs more technical work, costs more and limits model size. — [olena.art](https://olena.art/notes-on-building-interactive-art-with-gpus-at-burning-man/)
- Heat: consumer electronics are often rated to ~95°F. The team picked parts rated >=150°F/65°C. The enclosure reached 140°F (screen) and 113°F (computer + batteries). In 2024, batteries auto-shut at 114°F; 2025 used 150°F-rated batteries. Running only at night is an option. — [olena.art](https://olena.art/notes-on-building-interactive-art-with-gpus-at-burning-man/)
- Dust: positive pressure with MERV-13 filters on inflow, and the outflow fan PWM-limited to 25%. Rain killed the 2023 build. — [olena.art](https://olena.art/notes-on-building-interactive-art-with-gpus-at-burning-man/)
- Connectivity: Starlink Mini draws 20-40 W and its reliability dropped through the week. Burning Man Internet (8.5 W, line of sight to Center Camp) is OK for telemetry, not content. — [olena.art](https://olena.art/notes-on-building-interactive-art-with-gpus-at-burning-man/)
- Ops: the team spent hours daily re-prompting. 2023 had many breakdowns and live code fixes; 2024-25 turned on first try, but the piece still took ≥50% of team time. The advice is full end-to-end testing at home. — [olena.art](https://olena.art/notes-on-building-interactive-art-with-gpus-at-burning-man/)
- Cloud content filters refused nudity, and an image API errored whenever nudity appeared in frame. — [olena.art](https://olena.art/notes-on-building-interactive-art-with-gpus-at-burning-man/)
- StreamDiffusionTD's cloud backend (Daydream) requires internet, and local mode is Windows+NVIDIA only. — [dotsimulate docs](https://dotsimulate.com/docs/streamdiffusiontd)
- Live-safety design requests from TD artists: always process the newest frame and drop stale ones (no accumulating delay), plus temporal smoothing. — [StreamTurbo spec](https://github.com/tedliou/StreamTurbo/issues/2)
- TD practitioners use feedback and data smoothing to calm "hiccups and sudden transformations" from real-time diffusion. — [Interactive & Immersive HQ](https://interactiveimmersive.io/blog/artificial-intelligence/using-streamdiffusion-with-touchdesigner-tips-and-tricks-for-advanced-users/)
- The StreamDiffusion similarity filter skips near-identical frames, cutting GPU power ~2x on 3090/4090. Relevant for thermals and power budgets. — [arXiv 2312.12491](https://arxiv.org/html/2312.12491v2)
- Portability limit: "the strongest results need server hardware, not a booth laptop". Long-sequence temporal stability is unsolved: a 4 s loop works, an 8-minute show doesn't. — [Lime Art Group](https://limeartgroup.com/the-future-of-vjing/)
- Resource contention: DJ-app real-time stems already strain CPUs (rekordbox stutters on low-spec machines). — [DJ.Studio](https://dj.studio/blog/stem-separation-djs-methods-metrics)
- Version fragility: the TD NVIDIA Upscaler TOP conflicts with ZED (TensorRT versions). StreamDiffusionTD pins Python 3.11.9, CUDA 12.8 and TensorRT 10.16. Scope on Runpod requires CUDA 12.8 (12.9 fails on H100). — [Derivative](https://docs.derivative.ca/NVIDIA_Upscaler_TOP); [dotsimulate](https://dotsimulate.com/docs/streamdiffusiontd); [Scope README](https://github.com/daydreamlive/scope?tab=readme-ov-file)

### Inferences
- The app should run AI as an **isolated, optional layer**: a separate process or GPU, with a **watchdog** that measures frame age and FPS. When AI frames go stale (e.g., >2-3 frame intervals) or the process crashes, it should **auto-crossfade to a fallback** (the last good frame frozen with feedback, a pre-rendered clip or a procedural shader). The mapping and output engine must never block on AI.
- Ship **offline-first**: bundled local models, prebuilt TensorRT engines per GPU arch, and a pre-flight "show check" (VRAM, temps, engine presence, fallback clips assigned). Cloud (Daydream, fal, Runway) should be an optional booster, never a dependency.
- Dual-GPU or two-machine setups (AI box feeding the mapping box via NDI/Spout-over-network) isolate failures and thermals. This matches how the StreamDiffusionV2 paper scales and how TD and Resolume rigs are wired.
- Pinned dependency stacks (CUDA, TensorRT, Python) are a support burden. Packaging inference as a self-contained runtime matters more than raw speed.

### Gaps
- No published failover or watchdog practice from festival VJs using real-time AI (EDC, Coachella, Boiler Room) was found.
- No measured GPU power draw or thermals for StreamDiffusion or Scope during multi-hour shows.
- No reports found of specific art cars or stages running StreamDiffusion offline at Burning Man.
- No data on how long TensorRT engine builds take per GPU (a relevant on-site setup cost).

---

## 7. Where the gaps are: what pros wish existed

### Takeaway
Pros' recurring complaints are: no alpha, no guaranteed loops, no registration to architecture, flicker and poor long-form temporal stability, no awareness of the room or show, server-class hardware for the best results, pinned and fragile stacks, and LLM agents that hallucinate operators. Pros say AI replaced *generic stock loops* but not the live VJ. Value moved to surface-registered content, coherent visual identity, and real-time models "played as instruments".

### Cited Findings
- "AI has not replaced the VJ. It has replaced generic content." Anonymous filler loops "no longer [have] a defensible price". Value rose for live response, coherent identity, **surface-registered content** and editorial judgement. VJs should play real-time models "as instruments". — [Lime Art Group, updated Aug/Sep 2026](https://limeartgroup.com/the-future-of-vjing/)
- Still failing in 2026 (same source): no alpha channels, no guaranteed loops, no registration (content on architecture "still needs a human"), no reading of the room, long-sequence temporal instability, and the best results need server hardware. Festival-scale personalised interaction has "no working mechanism". — [Lime Art Group](https://limeartgroup.com/the-future-of-vjing/)
- Content and production distinction: "artists confuse VJing (live performance) with content production" [older, ~2025]. — [Alexander Kuiava](https://alexanderkuiava.com/the-future-of-vjing-will-artificial-intelligence-kill-the-vjs/)
- Architectural mapping pain points: template fidelity, POV distortion, panoramic continuity, pixel density, and localized detail breakdown at 18K. — [ACM 2026](https://dl.acm.org/doi/10.1145/3799818.3812113)
- Spill outside the projection surface needs manual masking. — [CREATE.eu](https://www.create.eu/post/wintergloed-waves-ai-production)
- Artist feature requests for real-time runtimes: adjustable temporal smoothing, newest-frame processing / no delay accumulation, and NDI/Spout plus a web panel. — [StreamTurbo spec](https://github.com/tedliou/StreamTurbo/issues/2)
- Flicker ("jumpy", "skippy") is the most common StreamDiffusion complaint. — [Interactive & Immersive HQ](https://interactiveimmersive.io/blog/artificial-intelligence/using-streamdiffusion-with-touchdesigner-tips-and-tricks-for-advanced-users/)
- LLM/MCP agents produce half-wired networks and hallucinated params, and arbitrary Python exec is risky. They are a "junior operator who needs direction". — [mcp.directory](https://mcp.directory/blog/touchdesigner-mcp-complete-guide-2026)
- Resolume's MCP is explicitly not for live performance, and its ISF-shader writing is still in progress. — [Resolume 7.26](https://resolume.com/blog/34484)
- Mac users are locked out of local StreamDiffusionTD (Windows-only), and Scope needs NVIDIA with 24GB+. — [dotsimulate](https://dotsimulate.com/docs/streamdiffusiontd); [Scope](https://github.com/daydreamlive/scope?tab=readme-ov-file)
- Real-time stems remain a research problem with quality loss at low latency. — [arXiv 2402.17701](https://arxiv.org/pdf/2402.17701)
- Community and cultural friction: Burning Man "AI slop" debate and the AGF teaser backlash. — [Forbes](https://www.forbes.com/sites/annatong/2026/08/30/prompts-on-the-playa-ai-invades-burning-man/); [Inven Global](https://www.invenglobal.com/articles/26883/after-promising-a-human-centered-festival-agf-sparks-fan-backlash-with-ai-generated-teaser-video)

### Inferences (opportunities for a new mapping app)
1. **Geometry-aware generation built in.** Export and import UV, depth, edge, mask and projector-POV conditioning per surface, with auto-warp of results back onto surfaces. This directly attacks "no registration" and "spill".
2. **Loop and alpha toolkit.** Loop-seam repair, duplicate-frame trim, AI matting and segmentation for alpha (Resolume 7.28 shows segmentation and depth are now real-time-viable).
3. **Live AI layer with guardrails.** Spout/Syphon/NDI input from any AI tool (Scope, StreamDiffusionTD, ComfyUI), plus an optional embedded light model. Add temporal smoothing, newest-frame-only, stale-frame watchdog with auto-fallback, and power/thermal-aware frame skipping.
4. **Music-aware control without AI fragility.** Pro DJ Link, StageLinQ, Ableton Link, MIDI clock and OSC sync, with pre-analysed track maps (beats, phrases, drops, energy) keyed by track ID, and causal AI beat tracking only as fallback.
5. **Library-aware auto-VJ.** Semantic tagging of the user's own clips plus phrase and energy matching. No pro product found does this.
6. **MCP/API for prep.** Natural language to surfaces, cues and setlists, with output snapshots for agent self-verification and a constrained, confirm-before-execute live mode.
7. **Provenance and disclosure.** Per-clip model, license and prompt logs, and an auto-generated AI disclosure for EU Art. 50 and festival or grant rules.
8. **Mac path.** CoreML-optimised small models (SDXS ~15 fps on M4 Max at 512px) or pre-generation, since CUDA-only stacks exclude a large part of the VJ community.

### Gaps
- No first-hand r/vjing, r/TouchDesigner or Resolume-forum threads were retrieved. Search did not surface Reddit content, so "pro wishes" lean on one industry article (Lime Art Group, a content vendor with its own incentives), one GitHub spec, and practitioner blogs.
- No interviews or talks from named festival VJs (Coachella, EDC, Boiler Room) about AI workflows were found.
- No survey data on client or festival acceptance of AI visuals.
