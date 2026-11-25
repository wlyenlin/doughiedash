# Design & Implementation Plan: Sidewalk Rain Dash (Dog Edition)

## Goal Description
Transform [dino_rain_dodge.html](./dino_rain_dodge.html) into a sidewalk-themed rain-dodging game starring a dog, incorporating your confirmed design choices:
1. **Sidewalk Setting with Physical Tree Cover**: Scrolling sidewalk & grassy verge with leafy trees whose canopies physically block raindrops, creating dry shelter zones you can **Stop in place** under or **Accelerate** between.
2. **Automatic Distance-Based Weather Progression**: Weather transitions automatically with distance across Light Drizzle, Steady Rain, and Heavy Downpour phases (with smooth sky/cloud transitions and a HUD weather indicator).
3. **Procedural Canvas Dog Character**: Self-contained animated dog in the single HTML file (stopped, running/accelerating, and jumping poses).
4. **Jumping + `💩` Ground Obstacles**: Jump physics (`Space` / `ArrowUp` / `W` and canvas tap) to leap over poop obstacles along the sidewalk.

---

## Understanding External Sprite Sheets (Reference)

### What Is an External Sprite Sheet?
A **sprite sheet** is a single external image file (usually a `.png` with a transparent background) that contains multiple animation frames arranged in a grid—for example, Row 1 = idle/stopped frames, Row 2 = running frames 1–4, Row 3 = jumping frames.

Instead of drawing shapes out of rectangles in JavaScript (`ctx.fillRect(...)`), the game loads that PNG file and crops out one frame at a time to display on the `<canvas>`.

### How It Compares to the Current System
Currently, `dino_rain_dodge.html` uses **procedural Canvas drawing**:
- `drawDino()` draws the character directly with `ctx.fillRect()` calls.
- There are **zero external files**—the entire game lives in one `.html` file you can open directly in a browser.

If you switch to an **external sprite sheet** later, here is how it plugs into the existing loop:
1. **Store & load the image**: Place an image next to the HTML file (e.g., `dog_sheet.png`) and load it:
   ```js
   const dogSheet = new Image();
   dogSheet.src = 'dog_sheet.png';
   ```
2. **Pick the current frame**: Map `gameState`, `isStopped`, `dog.isGrounded`, and `dog.runCycle` to a `(col, row)` cell in the grid.
3. **Crop and draw in `drawDog()`** using the 9-argument `ctx.drawImage()`:
   ```js
   const FRAME_W = 48, FRAME_H = 36;
   ctx.drawImage(
     dogSheet,
     col * FRAME_W, row * FRAME_H, FRAME_W, FRAME_H, // source rectangle on PNG
     Math.round(dog.x), Math.round(dog.y - dog.h), dog.w, dog.h // destination on canvas
   );
   ```

| Approach | Pros | Cons |
| :--- | :--- | :--- |
| **External Sprite Sheet (`dog_sheet.png`)** | Rich hand-drawn / pixel-art detail | Requires an extra image file alongside the HTML file and aligned frame grid |
| **Procedural Canvas Art** *(chosen)* | Keeps everything in a single self-contained `.html` file; loads instantly | Simpler geometric/pixel-style visuals |

---

## Proposed Changes

All code changes target [dino_rain_dodge.html](./dino_rain_dodge.html).

```mermaid
flowchart TD
    Dist["Distance Traveled"] --> Weather["Auto Weather Progression (Light / Steady / Heavy)"]
    Weather --> RainSpawn["Rain Rate, Speed, Size & Sky Tint"]
    Input["Stop (Left) | Accelerate (Right) | Jump (Space/Up/W/Tap)"] --> Move["Scroll Speed & Jump Physics"]
    Move --> Trees["Sidewalk Trees (Scroll at dx)"]
    Move --> Poop["💩 Obstacles (Scroll at dx)"]
    RainSpawn --> Drops["Raindrops"]
    Trees -- "Canopy blocks drop" --> LeafSplash["Leaf Splash & Drop Removed"]
    Drops -- "Hits Dog" --> GameOver["Game Over"]
    Poop -- "Hits Dog (if not jumped)" --> GameOver
```

---

### 1. Sidewalk Setting & Physical Tree Cover

- **Sidewalk & Environment**:
  - Replace the plain white canvas with a smooth sky gradient driven by the current weather state.
  - Add a grassy park verge behind the sidewalk, a concrete sidewalk slab with scrolling expansion seams (replacing `pebbles`), and a curb line at `GROUND_Y`.
  - Keep `100m` distance signposts styled as park/street markers.
- **Trees for Cover (`trees` array)**:
  - Spawn spaced trees along the verge (`{ x, trunkW, trunkH, canopyY, canopyRx, canopyRy }`) scrolling left at `dx`.
  - Draw trunks/canopies cleanly so the dog runs along the sidewalk underneath the canopy overhang.
  - **Rain-Blocking Canopy Collision**: In `update(dt)`, test each falling raindrop against nearby tree canopies using an ellipse check:
    ```js
    const cx = t.x;
    const cy = t.canopyY;
    const nx = (d.x - cx) / t.canopyRx;
    const ny = (d.y - cy) / t.canopyRy;
    if (nx * nx + ny * ny <= 1) {
      addSplash(d.x, d.y);
      raindrops.splice(i, 1);
      continue;
    }
    ```
    Drops hitting the leaves splash and disappear, shielding the sidewalk underneath so stopping under a tree protects the dog while gaps between trees require timing or acceleration.

---

### 2. Automatic Weather Progression

- **Weather Phases (`WEATHER_STAGES`)**:
  Progress automatically with `distance` (cycling after `850m` while retaining distance scaling so storms stay exciting):
  - **Light Drizzle** (`0–200m`, and periodic lulls): sparser drops (`intervalMult: 1.55`), slower fall (`speedMult: 0.84`), lighter sky (`#dbeafe` → `#f1f5f9`).
  - **Steady Rain** (`200–500m`): balanced rate (`intervalMult: 1.0`, `speedMult: 1.0`), overcast sky (`#cbd5e1` → `#e2e8f0`).
  - **Heavy Downpour** (`500–850m`): dense fast rain (`intervalMult: 0.56`, `speedMult: 1.28`), darker storm sky (`#64748b` → `#94a3b8`) and darker clouds.
- **Smooth Transitions & HUD**:
  - Smoothly interpolate sky and cloud colors when entering a new weather phase.
  - Show the active weather label in `#hud` (e.g., `LIGHT`, `STEADY`, `HEAVY`) alongside high score and distance.

---

### 3. Procedural Dog Character

- **Refactor `dino` → `dog`**: Quadruped dimensions (`w: 48`, `h: 34`), `vy: 0`, `isGrounded: true`, `tailCycle: 0`.
- **Replace `drawDino()` with `drawDog()`**:
  - Draw a friendly pixel/geometric pup (warm tan/brown coat, darker ear & nose, red collar, wagging tail, 4 legs).
  - **Stopped (`isStopped && isGrounded`)**: All 4 paws planted on `GROUND_Y`, upright head, gentle tail wag.
  - **Running / Accelerating (`isGrounded && !isStopped`)**: 4-leg gallop cycle driven by `dog.runCycle`, slight forward lean when accelerating.
  - **Jumping (`!isGrounded`)**: Front legs tucked/raised, back legs extended, ear swept slightly back.
- **Hitbox**: Adjusted inner AABB (`hbX = dog.x + 8`, `hbY = dog.y - dog.h + 6`, `hbW = dog.w - 14`, `hbH = dog.h - 8`).

---

### 4. Jumping & `💩` Ground Obstacles

- **Jump Physics**:
  - `JUMP_VELOCITY = -560` px/s, `GRAVITY = 1650` px/s², supporting short hops on early release (`vy < -200` damped by `0.55`).
  - Works from standstill (`isStopped`) or while running/accelerating.
- **Controls**:
  - **Keyboard**: `Space`, `ArrowUp`, `W` to jump (ignoring `e.repeat`), plus existing `A`/`ArrowLeft` (Stop) and `D`/`ArrowRight` (Accelerate).
  - **Touch / Mobile**: Existing 2 bottom buttons (`■ STOP` and `ACCELERATE ▶`) plus **tap canvas to jump** during `PLAYING` (start/game-over tap still starts/restarts).
- **Poop (`💩`) Ground Obstacles**:
  - Spawn along the sidewalk ahead of `W` with guaranteed minimum spacing (avoiding overlapping hazards) and scroll left at `dx`.
  - Render on the sidewalk at `GROUND_Y` using `ctx.fillText('💩', ...)` with a subtle ground shadow.
  - Trigger `GAMEOVER` if the dog's hitbox overlaps the poop hitbox without jumping over it.

---

## Verification Plan

### Automated Checks
- Run `node` syntax validation on the `<script>` block inside `dino_rain_dodge.html` after editing.

### Browser & Manual Verification
- Open `dino_rain_dodge.html` in Chrome and verify:
  - Zero console errors and clean layout across desktop/mobile widths.
  - Trees scroll with the sidewalk and physically block raindrops overhead while leaving gaps exposed.
  - Weather indicator and rain intensity progress smoothly with distance.
  - Dog renders and animates properly across stopped, running, accelerating, and jumping states.
  - Jumping (`Space`/`ArrowUp`/`W` or canvas tap) cleanly clears `💩` obstacles, while colliding ends the run.
