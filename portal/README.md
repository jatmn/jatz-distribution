# Mod Portal page

This folder is the mod's page on the [Factorio Mod Portal](https://mods.factorio.com/mod/jatz-distribution). Each release brings the live page in line with it. Nothing here goes into the mod package.

| File | On the portal |
| --- | --- |
| `summary.txt` | The short summary, shown in mod listings and search. 500 characters at most |
| `description.md` | The long description on the mod's page, in Markdown |
| `gallery/` | The gallery of screenshots and renders in filename order. PNG or JPEG, 5 MiB at most each |
| `images/` | Pictures used inside `description.md` only. They are not uploaded to the gallery |
| `README.md` | This file. Not published |

## Writing the description

Link to files in this repository with paths relative to this folder, such as `images/freighters.png`, `../docs/guide.md#fuel` or `../assets/depots/provider/3/previews/four-directions.png`, so the page previews correctly on GitHub. For the portal, `tools/portal_page.py` turns them into GitHub URLs pinned to the release tag: pictures (`.png`, `.jpg`, `.jpeg`, `.gif`, `.webp`) as raw image URLs, other files as GitHub pages. Each release's page keeps showing that release's pictures even after they change on `main`.

- Use inline links (`[text](path)`). Reference-style links and paths with spaces are refused, since they wouldn't be rewritten.
- Every linked file must be committed, or GitHub can't serve it.
- The portal doesn't render HTML, so use Markdown only.
- Keep pictures for the description reasonably small (well under 1 MB where possible): every visitor downloads them.

The README and portal share `images/freighters.png`. Render it from the repository root with Blender 4.3.2 and ImageMagick whenever either freighter changes. The script brings the Quinityn into the Vortizer's lighting rig without saving either master.

```sh
blender -b assets/maglev/source/truss.blend --python-exit-code 1 -P assets/maglev/tools/render_fleet.py
convert .local/freighters.png -strip -define png:compression-level=9 portal/images/freighters.png
```

The two Vortizer gallery pictures are Blender renders. The description uses the same JPEGs and links to the full PNGs. After changing the [maglev renders](../assets/maglev/README.md), depot sprites or loading zone sign, regenerate these three pictures from the repository root with ImageMagick 7 and the Lato fonts installed.

```sh
bash portal/render-vortizer.sh
```

| Picture | Source |
| --- | --- |
| [Vortizer by day](gallery/01a-vortizer.jpg) | [Daylight render](../assets/maglev/masters/day.png) of the cab, copper winding and induction rails |
| [Magnetic junction at night](gallery/01b-magnetic-road.jpg) | [Night render](../assets/maglev/masters/night.png) of the single lane joining a three-tile road |
| [First route diagram](images/platform-route.jpg) | South-facing depot sprites, the loading zone sign and magnetic road tiles. Keep the sign positions and quantities in sync with the [walkthrough](../docs/guide.md#space-platform-freight) |

The remaining pictures come from in-game screenshots (Factorio 2.1.24, graphical client, unless noted).

| Picture | Made from |
| --- | --- |
| `jatz-distribution-in-game.gif` | The whole 87-second gameplay recording, uncropped, scaled from 3440 to 1600 px wide at 10 fps so panel text stays readable (`ffmpeg -vf "fps=10,scale=1600:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=160:stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle"`). About 26 MB |
| `depots-on-road.jpg`, `fuel-depot-flush.jpg` | `gallery/01-depots-on-road.png` and `gallery/09-fuel-depot-flush.png`, 1000 px wide, JPEG quality 88 to 90 |
| `recipes-*.jpg` | Factoriopedia screenshots of each recipe, cropped to the right-hand panel and set side by side (`montage -tile x1`), JPEG quality 92 |
| `milestones.png` | The chat message Milestones prints when it loads our milestones |
| `signal-requested.png`, `signal-freighters.png`, `signal-freighters-wanted.png` | The three depot signals in a signal list (Factorio 2.1.25, graphical client), each slot cropped to 39 px and doubled without smoothing (`convert -crop 39x39+X+Y -filter point -resize 200%`). Take them again if the signal icons change |

The recipe sheets show the recipes and descriptions as they are in game, so take them again whenever a recipe, a crafting time or an entity description changes.

## The gallery

Each file in `gallery/` is uploaded once. The portal names images by their SHA-1, so an unchanged file is never uploaded again, and renaming files only changes their order. Removing a file removes it from the live gallery at the next sync. While `gallery/` is empty or missing, the live gallery is left alone, so screenshots uploaded by hand on the portal survive until the folder has some.

The gallery opens with the ground depots and the two Vortizer renders, followed by the depot windows, road network monitor and Factoriopedia row. For new screenshots, use the graphical client with default graphics settings and no debug overlays. Useful additions include

1. Freighters at work in a real factory, rather than on lab tiles.
2. A request depot's window with a request set and freighters out: the "out" count, fuel line and green status light.
3. Loaded freighters in different cargo colors, with alt mode on to show their cargo icons.
4. A freighter stopping at a fuel depot, with its fuel shown on hover.
5. The technology tree.
6. A freighter driving through biters.
7. A road tunnel's two portals with a Quinityn going underground.
8. The platform route in game with a loaded Vortizer returning to the request depot and its fleet slot visible.
9. The Maglev freight and shared upgrade technologies with Space Age enabled.

## Checking and previewing

```sh
cd tools
python3 portal_page.py --check                       # the rules above; CI runs this too
python3 portal_page.py --check --print               # the summary and description as the portal will get them
python3 portal_page.py --tag vX.Y.Z --dry-run        # what a sync would change on the live page (no API key needed)
```

## How it reaches the portal

The **Publish stable mod** workflow (`.github/workflows/publish.yml`) uploads a release's package, then runs `python3 tools/portal_page.py --tag <tag>` from that same tag. It compares the live page with this folder and changes only what differs: the summary and description through the [Mod details API](https://wiki.factorio.com/Mod_details_API), and the gallery through the [Mod images API](https://wiki.factorio.com/Mod_images_API). An unchanged page sends nothing.

So changes here reach the portal with the next release. Retrying a release (**Actions → Release** with an existing tag) syncs the page as it was in that tag. The sync only sets the page from the release the portal serves: it refuses a tag older than the portal's newest release, and one not uploaded yet, since the page links to that tag. `--dry-run` still previews an unpublished tag, but it too refuses a tag older than the portal's newest release.

It needs `FACTORIO_API_KEY` to have the **ModPortal: Edit Mods** permission as well as the upload permissions; see [docs/releases.md](../docs/releases.md). Without the key, it is skipped like the upload.
