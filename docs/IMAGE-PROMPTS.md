# Image Generation Pack — Anjuman Gulzar E Qasimi

Generate each image below (Nano Banana / GPT Images / any generator), save it
with the **exact filename** into:

```
C:\Anjuman App\assets\images\
```

Then tell Claude "images are in" — the app picks every one up automatically.
No code changes needed; any slot you skip keeps its painted fallback.

## Global rules — read once, apply to every prompt

1. **Export as JPG**, quality ~80. Keep each file **under 500 KB** (resize to
   the stated resolution before saving — the app has a 25 MB size budget).
2. Every prompt below already ends with the **safety clause** — keep it:
   *"no readable text, no calligraphy, no writing of any kind"*.
   **Why this matters:** AI generators produce garbled fake-Arabic script.
   On a religious app, pseudo-Quranic gibberish on a flag or banner would be
   a serious offense to the community. Blank flags and banners are
   historically authentic and completely safe.
3. Faces: prompts ask for silhouettes / backs of heads only — a launch app
   should not ship recognizable AI-generated faces of "mourners".
4. Palette stays near-black with deep crimson/gold accents — matches the
   app. If a result comes out bright or colorful, regenerate.
5. If a generation adds text/writing anywhere, **regenerate** — do not crop.

---

## The 14 images

### 1. `splash_bg.jpg` — 1080×1920 (9:16)
> Cinematic night photograph, view from below of a grand golden dome and two
> minarets against a deep black sky, the dome softly lit with warm golden
> light, thin atmospheric haze, very dark moody edges fading to pure black at
> top and bottom, deep red-black color grade, subtle film grain, reverent
> solemn atmosphere — no readable text, no calligraphy, no writing of any
> kind, no people.

### 2. `welcome_bg.jpg` — 1080×1920 (9:16)
> Cinematic photograph of a golden shrine dome at night seen between tall
> plain black mourning flags waving softly in the foreground (flags are
> pure black fabric, completely blank), warm golden dome glow against a
> near-black sky, deep crimson-black color grade, film grain, solemn and
> majestic — no readable text, no calligraphy, no writing of any kind, no
> people, flags completely blank.

### 3. `slide_majalis.jpg` — 1080×1920 (9:16)
> Cinematic photograph inside a majlis gathering at night: rows of seated
> silhouetted figures seen from behind, facing a distant stage draped in
> plain black cloth lit by deep red light, atmospheric haze, near-black
> shadows with crimson rim lighting, film grain, mournful reverent mood —
> all people as dark silhouettes from behind only, no visible faces, no
> readable text, no calligraphy, no writing of any kind, all banners and
> drapes completely blank.

### 4. `slide_nohas.jpg` — 1080×1920 (9:16)
> Cinematic close photograph of a vintage microphone on a stand in deep
> darkness, lit by a single shaft of dim silver-white light from above, faint
> deep-red glow in the black background, heavy shadow, film grain, solemn
> atmosphere of a mourning recitation — no readable text, no calligraphy,
> no writing of any kind, no people.

### 5. `slide_gallery.jpg` — 1080×1920 (9:16)
> Cinematic night photograph of a procession seen from behind: many raised
> hands and tall plain black flags against deep darkness, small warm candle
> flames scattered through the crowd, everything in silhouette, deep
> crimson-black color grade, film grain, solemn unity — all people as dark
> silhouettes from behind only, no visible faces, no readable text, no
> calligraphy, no writing of any kind, flags completely blank.

### 6. `home_band.jpg` — 1920×1080 (16:9)
> Wide cinematic photograph of tall plain black mourning flags against a
> near-black night sky with a faint deep-red glow rising from below, gentle
> fabric motion, heavy dark vignette on all edges fading to pure black at the
> bottom, film grain — no readable text, no calligraphy, no writing of any
> kind, no people, flags completely blank.

### 7. `home_banner.jpg` — 1920×1080 (16:9)
> Luxurious macro photograph of black velvet drapery folds catching deep
> crimson light from one side and a thin silver light from above, rich dark
> texture, near-black shadows, elegant and solemn, film grain — no readable
> text, no calligraphy, no writing of any kind, no objects, no people.

### 8. `majalis_hero.jpg` — 1920×1080 (16:9)
> Cinematic wide photograph of an empty majlis stage at night: plain black
> draped backdrop, a single wooden minbar (stepped pulpit) silhouetted in
> deep red side-light, atmospheric haze, near-black frame edges, film grain,
> reverent stillness — no readable text, no calligraphy, no writing of any
> kind, no people, all cloth completely blank.

### 9. `videos_band.jpg` — 1920×1080 (16:9)
> Cinematic photograph of warm lantern flames in rows receding into pure
> darkness, shallow depth of field with soft bokeh, deep red and gold against
> black, heavy dark vignette, film grain — no readable text, no calligraphy,
> no writing of any kind, no people.

### 10. `committee_band.jpg` — 1920×1080 (16:9)
> Distant silhouette of a domed shrine skyline at deep dusk, pure black
> silhouette shapes against a dark crimson-to-black gradient sky, minimal
> and atmospheric, film grain — silhouette only, no architectural detail,
> no readable text, no calligraphy, no writing of any kind, no people.

### 11. `donation_band.jpg` — 1920×1080 (16:9)
> Cinematic photograph of two open hands in silhouette raised gently upward
> in the dark, lit by faint warm candlelight from below, deep crimson-black
> palette, heavy shadow, film grain, giving and prayer-like mood — hands in
> silhouette only, no faces, no readable text, no calligraphy, no writing
> of any kind.

### 12. `notifications_band.jpg` — 1920×1080 (16:9)
> Wide cinematic photograph of a single distant plain black flag on a tall
> pole against a deep dusk sky fading to black, faint crimson horizon glow,
> vast negative space, film grain, quiet and solemn — flag completely blank,
> no readable text, no calligraphy, no writing of any kind, no people.

### 13–14. `gallery_01.jpg` … `gallery_06.jpg` — 1080×1080 (1:1), six images
Use these six variations (one prompt each, same safety clause on all):
1. Plain black flags against night sky, crimson glow
2. Candle flames in cupped silhouetted hands
3. A shrine dome silhouette at dusk
4. Black drapery with deep red light
5. A procession of silhouettes with lanterns from behind
6. A single oil lamp flame in darkness
> Each: cinematic photograph, deep crimson-black palette, film grain, solemn
> reverent mood — all people as silhouettes from behind only, no visible
> faces, no readable text, no calligraphy, no writing of any kind, all
> fabric completely blank.

*(These six are stand-ins for the Gallery demo — the committee's real
photographs replace them the moment the backend is live.)*

---

## Also wanted (not AI): `logo.png`
Save the actual logo image (the one you showed Claude) as
`C:\Anjuman App\assets\brand\logo.png` — it becomes the launcher icon and
store-listing asset. Do not generate this; use the real file.

## Checklist
- [ ] 12 scene images + 6 gallery squares generated and renamed exactly
- [ ] Each under 500 KB
- [ ] Nothing has readable text or garbled script anywhere
- [ ] Files in `C:\Anjuman App\assets\images\`
- [ ] `logo.png` in `C:\Anjuman App\assets\brand\`
- [ ] Tell Claude: **"images are in"**
