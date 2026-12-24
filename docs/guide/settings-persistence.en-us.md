# ⚙️ Which settings are remembered?

[简体中文](settings-persistence.md) · [Back to the README](../../README.en-us.md)

In the latest version, **neither WebUI nor WinUI saves render settings between sessions**. Adjustments stay in effect when you switch models or Sky clients, or close the settings pane. Refresh or reopen the WebUI, or restart WinUI, to start from the defaults. Older saved lighting, custom presets, and orbit inversions are no longer read.

## 🎛️ Preview cloth in either viewer

Open **Render settings → Model proportions** to adjust width (X) and depth (Z) without changing height. **Default proportions** are 122% / 105% in WebUI and 112% / 105% in WinUI; **Original proportions** are 100% / 100% in both. In **View & guides**, you can frame the model from the front, back, left, right, top, or bottom, toggle axis arrows, and invert orbit controls.

Load a textured model and switch to **Texture**. In the lighting presets, **Default** has its own row for light levels, warmth and direction. The next two rows offer **Day · Cool / Day · Warm** and **Night · Cool / Night · Warm**. All four scene lights support softness, transmission and exposure. **Custom** on the last row recalls your manual lighting adjustments from this session. Toggling **Raw texture (no lighting)** preserves them.

To compare light passing through a sleeve, choose **Night · Cool** and move **Backlight transmission** from **35%** to **0%** and back. Only models with verified thin-fabric regions respond to transmission; the fabric stays opaque.

Verified regions include the sleeves and hems of **Ivory Overalls**, the trim and sash of **Rainbow Dark**, and the shirt of **Rainbow Light**. On other models or when the mask is missing, only transmission has no effect; softness and exposure still work. This changes only the preview, not your local assets, and does not reproduce the game's scene lighting.

## 💾 Remembered preferences

| Setting | WebUI | WinUI |
| --- | --- | --- |
| Theme, font, and interface language | ✅ | ✅ |
| Steam and NetEase installation folders, last used client, and auto-load toggle | ✅ | ✅ |
| Auto-render, show only models with icons, and model list page size | ✅ | ✅ |
| Browser compatibility notice "Don't show again" | ✅ | — |
| Window size | Managed by your browser | ✅ |

The WebUI keeps these preferences in your browser's site data. A local development page and GitHub Pages do not share that data. If your browser did not retain permission to access a saved folder, you may need to grant it again. WinUI stores preferences in `settings.yaml` beside the executable.

## 🔄 Settings that reset

| Render setting | After refreshing or restarting |
| --- | --- |
| Lighting preset, exposure, warmth, fabric softness, and backlighting | Default lighting; Custom is unavailable until you make a manual adjustment |
| Raw texture (no lighting) | Off |
| Model proportions | Width (X): **122%** in WebUI, **112%** in WinUI. Depth (Z) is **105%** and height (Y) is unchanged in both. |
| Axis arrows | On (visible when a model is loaded) |
| Horizontal and vertical orbit inversion | Both off |
| Render settings pane and its expandable sections | Collapsed |

The selected model, search and current page, display mode, and camera orbit, pan, and zoom are not restored either. This does not prevent the app from automatically loading your last used client folder next time.

## 📐 Compare without restarting

- **Model proportions → Original proportions** sets both percentages to **100%** without changing the lighting settings.
- **Reset lighting** restores default lighting and exits raw texture mode. It leaves the proportions and the session's custom lighting intact.
- **View & guides → Front / Back / Left / Right / Top / Bottom** centers and frames the model in all comparison panes. You can still orbit the camera. These perspective views do not necessarily match the game's equipped pose, camera, or scene lighting.
