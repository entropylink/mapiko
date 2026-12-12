---
version: 1
slug: "app-fuentes-paneldelipad-swift"
primary_target: "App/Fuentes/PanelDelIPad.swift"
related_targets: ["App/Fuentes/EditorDeMapeo.swift","App/Fuentes/PanelDelShow.swift"]
---

# Pantalla del iPad (Montaje y Función)

Mode: Operate. Native iPadOS app (SwiftUI), landscape-first, iPad Air 5.

Audience and job: Francis, mounting and running his own projection-mapping shows. Mounting and live operation weigh equally. The iPad is sometimes in the hand, sometimes on a stand. The show itself usually runs in the dark. Input is finger, Pencil, mouse, keyboard and MIDI.

Constraints:
- Nothing that exists today may get harder to find.
- It must not look like iOS Settings, and it must not look like a dense MadMapper console.
- It must not light up the room.
- Every function stays.

## Direction contract

THESIS: Two halves, Montaje and Función. In each, the canvas leads and only the tools for that job show. This replaces the single 17-section scroll, the category default the old screen fell into.

OWN-WORLD: The entropy.com.mx palette, as pinned by the user:
- Graphite ground #101111, raised #171818, rows #222323.
- White text, secondary #b0b0b0.
- Lime #a8d300 as the only accent: selection, primary action, what goes to the projector. Text on lime is graphite.
- Cyan #00ffff only for the "Aprender MIDI" assigning state.
- SF system type, monospaced digits for readouts, and native controls throughout.

STORY: He opens the app and sees the wall (the canvas), the surfaces, and a status pill that says whether the projector is live. Tabs split the right column into Superficies (where), Contenido (what) and Show (when). Diagnostics live behind the status pill, and file actions in a Proyecto menu.

FIRST VIEWPORT:
- Toolbar: MAPIKO wordmark, projector status pill (center), undo/redo, Proyecto menu, and a lime "Show" button.
- Left: the 16:9 canvas, as large as possible, with a floating bottom bar (selection readout, hold-to-repeat arrow pad, ×10, soldar, vista previa, foto de fondo).
- Right: a 360 pt column with a segmented control [Superficies | Contenido | Show]. The Superficies tab has visible shape buttons to add.

FORM: User-pinned world (entropy.com.mx colors) overrides the roll; native iPadOS structure. seed:18867510d9de45ff

FINISH: unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance
