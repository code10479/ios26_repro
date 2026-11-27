# ios26_repro

Minimal repro for: **Flutter web (CanvasKit) paints the first frame correctly inside WeChat's WKWebView on iOS 26.4, then one idle repaint (~300ms after the route transition completes) atomically drops the entire body subtree — only solid unclipped backgrounds remain.** Safari and third-party browsers on the same device are fine; Android WeChat is fine; older iPhones are fine. skwasm (`--wasm`) is also affected.

## Environment

| | |
|---|---|
| Flutter | 3.44.9 (pinned in `.fvmrc`) |
| Device | iPhone 17/18, iOS 26.4 |
| Container | WeChat (MicroMessenger 8.0.80) built-in WKWebView |
| Renderer | CanvasKit (local, no gstatic CDN); skwasm also reproduces |
| Viewport | 402×776, dpr 3 |

## Reproduce

```bash
flutter pub get
flutter build web --base-href /repro/ --no-web-resources-cdn
# serve build/web over HTTPS, open in WeChat on iPhone 17/18 (iOS 26.4)
# do not touch the page; within ~2s: everything paints → one flash → only red background remains
```

Routes (hash):

| Path | Purpose |
|---|---|
| `/` Ladder | 9-level nested wrapper ladder (ColoredBox → Text → ClipRRect → Opacity0.99 → FadeTransition@1.0 → AnimatedOpacity → IndexedStack → Card → Opacity0.5). **All rows die together** — no single wrapper is the gate. |
| `/fade` | Replicates home shell: AutoTabsRouter default FadeTransition |
| `/direct` | Same tabs, transitionBuilder = plain child (no fade) — also dies |
| `/pin` | MediaQuery padding/viewInsets/viewPadding pinned to 0 — also dies |

## Observed behavior (30fps screen recording)

- t≈0: all content paints; probe `first=done1.00 now=done1.00` (route animation already finished)
- t≈1.8s (≈300ms idle after animation): **death is atomic — last alive frame and first dead frame are adjacent (≤33ms)**. No gradual fade, no partial corruption.
- After death: only solid backgrounds (red Scaffold body, white AppBar) remain. Layout sizes stay valid (`r1=278x20`) but `localToGlobal` y jumps 64 → 3179 (matches nothing on screen).
- Dart isolate keeps running: `document.title` and a pure-DOM HTML overlay probe keep updating for seconds after the canvas is dead. `setState` on a Text inside the dead subtree never repaints.
- Dragging / scrolling / backgrounding does not restore content. No JS errors, no WebGL context loss.

## Probe

`web/index.html` includes a fixed DOM overlay (`#probe-ov`) written by Dart every second — pure DOM, unaffected by the Flutter raster bug — logging `t/y/p/r1/rsz/w/c/mq/now`. The same values are mirrored into `document.title` (WeChat's title bar survives and is readable in recordings).
