#!/usr/bin/env bash
# SPDX-License-Identifier: LGPL-3.0-only
# Run from the repository root with ImageMagick 7 and Lato installed.
set -euo pipefail

jpeg=(-strip -sampling-factor 4:4:4 -quality 91)
magick assets/maglev/masters/day.png "${jpeg[@]}" portal/gallery/01a-vortizer.jpg
magick assets/maglev/masters/night.png "${jpeg[@]}" portal/gallery/01b-magnetic-road.jpg

# Diagram at 96 px per tile. The south-facing depots have a 3x3 footprint
# directly above their signs on tiles 1, 5 and 10 of the road.
depots=()
add_depot() {
    local x=$((($1 - 1) * 96 - 432))
    printf -v x "%+d" "$x"
    depots+=(
        -font Lato-Heavy -fill "$3" -pointsize 42 -annotate "$x+30" "$4"
        -font Lato-Bold -fill '#dbe7f1' -pointsize 30 -annotate "$x+89" "$5"
        \( "assets/depots/$2/3/sheets/preview.png" -gravity NorthWest -crop 512x512+1024+0 +repage -resize 720x720 -gravity North \)
        -geometry "$x-24" -composite
        mpr:sign -geometry "$x+480" -composite
    )
}
add_depot 1 provider '#ff9688' Provider '100 iron plates'
add_depot 5 fuel '#ffcb76' Fuel '10 carbon'
add_depot 10 request '#85cfff' Request '1 Vortizer'

magick -respect-parentheses -size 96x96 xc:'#16212c' -stroke '#243240' -draw 'line 0,0 95,0 line 0,0 0,95' \
    -stroke none -write mpr:grid +delete -size 1344x672 tile:mpr:grid \
    \( assets/depots/loading-zone/loading-zone.png -resize 96x96 -write mpr:sign +delete \) \
    \( assets/maglev/deck.png -crop 1024x128+0+0 +repage \
       \( assets/maglev/deck.png -crop 256x128+0+128 +repage \) +append -resize 960x96 \
       \( assets/maglev/side.png -crop 512x64+0+0 +repage -duplicate 1 +append \
          -crop 640x64+0+0 +repage -resize 960x96 -write mpr:edge \) -composite \
       \( mpr:edge -rotate 180 \) -composite \) -geometry +192+480 -composite \
    -gravity North -stroke '#8faabe' -strokewidth 3 \
    -draw 'line 192,610 192,638 line 192,624 475,624 line 869,624 1152,624 line 1152,610 1152,638' \
    -stroke none -fill '#c4deef' -font Lato-Bold -pointsize 32 -annotate +0+602 '10 magnetic road tiles' \
    "${depots[@]}" "${jpeg[@]}" portal/images/platform-route.jpg
