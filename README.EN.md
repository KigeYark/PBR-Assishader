## What is this thing?

**PBR Assishader** (显影) is a Minecraft shader pack for people who make LabPBR resource packs. It lets you inspect your normal, specular, and color textures right in the world, see what the normals look like after they've been transformed, and flag normals that are about to point away from the camera or already do.

There's also a basic PBR renderer. For the world's shortest quick-start guide: turn the shader pack on and crouch. That's it. Well, turn on the features you actually want, too.

### The basics

> Now with authentic LabPBR flavor.

- Normal-mapped lighting (`_n.RG`)
- Smoothness and F₀ / metal IDs (`_s.RG`)

### The extra LabPBR bits

> PBR-flavored PBR. Fancy.

- Texture-space ambient occlusion and height (`_n.BA`)
- Porosity (`_s.B`, 0–64)
- Subsurface scattering (`_s.B`, 65–255)
- Emission (`_s.A`, 1–254)
- Preset metals (`_s.G`, 230–237)
- F₀ modes for the metal presets

### A few more tricks

- Screen-space reflections, with optional extra bounces.
- Real-time texture-space ambient occlusion from the height map. It looks pretty damn good, if I do say so myself. The [SPBR](https://modrinth.com/resourcepack/spbr) author has been trying it out and likes it, too... At least the ancient version with only basic CNCS (Contain Normal, Color and Specular) [^1] preview. He looks pretty happy to use the old one, and more is better so. EVERYONE LIKE MORE UH?
- Browse the color, normal, and specular texture atlases on screen. My Dot the little dragon made me put this here: go to **Texture Atlas** and turn on **Show Atlas When HUD Is Hidden**. Then hit **F1**. If you skip either step, there's nothing to see.

Things you will **not** find in this pack:

- Parallax. The height map is already busy making ambient occlusion. Parallax is a maybe-later thing.
- Atmospheric effects beyond the sky itself.
- Nether or End rendering.
- A dedicated water renderer.
- Camera effects of any kind.
- A clean survival run from punching your first tree to beating the Ender Dragon. To be honest, outside the material renderer, all bets are off.

## How do I use it?

Drop the ZIP into Iris's shader pack folder and select it in-game. Same drill as any other shader pack.

> [!TIP]
> I haven't tested OptiFine. My Dot just reminded me that this thing uses Iris's **Custom Images** feature, so yeah, OptiFine probably isn't happening. Would've been nice to know that earlier…
>
> Use Iris with support for `CUSTOM_IMAGES`. I couldn't find when it was added in the Iris docs, so even pretty old versions might work.

## The fine print, sort of

The original normal preview and warning markers were written by hand. Codex wrote roughly 80% of the code for the later effects, some of it from implementation notes I'd written myself.

This ate about a week's worth of my Plus allowance, mostly on GPT‑6.3 Astra. The logs came to 177.8 million ~~reasons to go outside~~ tokens, most of them cached input. Then I found out I could've handed the review to my Dot (aka "哈基龙" the little dragon, go ask YOUR agent what it means) instead of spending more Codex quota on it. Not that the little guy comes entirely free; I still needed Plus to get him. Anyway, after all that, I was not about to leave the pack sitting on my drive. So here it is.

I used [Vibris](https://github.com/Luna5ama/vibris) for pretty much all the testing. It's genuinely good. If you're going to vibe-code shaders, make your agent set up the test environment, tell it what you want, and let it cook.

There's a [license](LICENSE). Allegedly. Read it anyway. Yes, all the way to the end.

Three dragons reviewed this thing [^2] , so there probably aren't any rendering bugs. Probably. [I hope so](https://www.dailymotion.com/video/xabfb50?start=299).

[^1]: <https://liquipedia.net/counterstrike/TYLOO> Sent home already. Maybe never go out.
[^2]: Codex, my Dot (哈基龙), and me. English version of README translated by Dot.