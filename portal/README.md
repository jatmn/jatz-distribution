# Mod Portal page

This folder is the mod's page on the [Factorio Mod Portal](https://mods.factorio.com/mod/jatz-distribution). Each release brings the live page in line with it. Nothing here goes into the mod package.

| File | On the portal |
| --- | --- |
| `summary.txt` | The short summary, shown in mod listings and search. 500 characters at most |
| `description.md` | The long description on the mod's page, in Markdown |
| `gallery/` | The gallery of screenshots in filename order. PNG or JPEG, 5 MiB at most each |
| `images/` | Pictures used inside `description.md` only. They are not uploaded to the gallery |
| `README.md` | This file. Not published |

## Writing the description

Link to files in this repository with paths relative to this folder, such as `images/freighters.png`, `../docs/guide.md#fuel` or `../assets/depots/provider/3/previews/four-directions.png`, so the page previews correctly on GitHub. For the portal, `tools/portal_page.py` turns them into GitHub URLs pinned to the release tag: pictures (`.png`, `.jpg`, `.jpeg`, `.gif`, `.webp`) as raw image URLs, other files as GitHub pages. Each release's page keeps showing that release's pictures even after they change on `main`.

- Use inline links (`[text](path)`). Reference-style links and paths with spaces are refused, since they wouldn't be rewritten.
- Every linked file must be committed, or GitHub can't serve it.
- The portal doesn't render HTML, so use Markdown only.
- Keep pictures for the description reasonably small (well under 1 MB where possible): every visitor downloads them.

## Capturing the page

These pictures come from Factorio 2.1.28 with Space Age and the packaged mod. Use the [isolated graphical client](../docs/testing.md#screenshots) with debug overlays off. When the vehicles, depots or roads change, recapture the shared header and recording, the gallery and its smaller inline copies, and the [README pictures](../docs/images/).

| Picture | How to capture it |
| --- | --- |
| `freighters.png` | Pair close-ups of a Quinityn on ordinary road and a Vortizer on magnetic road. Frame each vehicle separately. |
| `jatz-distribution-in-game.gif` | Record both deliveries every five ticks. Stack the ground route above the platform route and encode a looping GIF at 12 fps. The current 200 frames show a Quinityn crossing under four belts and a Vortizer hauling sulfur. |
| `depots-on-road.jpg`, `road-tunnel.jpg`, `fuel-depot-flush.jpg` | Resize gallery shots 01, 01c and 09 to 1,000–1,080 px wide. Keep the full-size originals linked. |
| `recipes-*.jpg` | Open each recipe in Factoriopedia. Crop the right panel from the title through the crafting time and place related recipes side by side. Include the Space Age recipes. |
| `milestones.png` | Crop the Progress group in Milestones 1.5.2 with the Space Age preset. |
| `signal-*.png` | Crop each 40 px in-game signal slot and double it without smoothing. |

The recipe sheets show the recipes and descriptions as they are in game, so take them again whenever a recipe, a crafting time or an entity description changes.

## The gallery

Each file in `gallery/` is uploaded once. The portal names images by their SHA-1, so an unchanged file is never uploaded again, and renaming files only changes their order. Removing a file removes it from the live gallery at the next sync. While `gallery/` is empty or missing, the live gallery is left alone, so screenshots uploaded by hand on the portal survive until the folder has some.

The gallery opens with all eight depots, a Vortizer on a platform in daylight, a close-up at dusk and a Quinityn leaving a road tunnel. The remaining shots show all eight depot windows, the fuel flush warning, the road network monitor and the Factoriopedia rows. Open the request panel during a trip so the status light, load rules, fuel and number of freighters out are visible.

Other useful views include cargo icons in alt mode, a refuelling stop with the fuel tooltip, a Quinityn driving through biters and the shared upgrade technologies with Space Age enabled.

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
