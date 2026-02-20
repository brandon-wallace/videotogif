#!/bin/bash

######################################################################
#Copyright (C) 2026 Brandon Wallace

#This program is free software: you can redistribute it and/or modify
#it under the terms of the GNU General Public License as published by
#the Free Software Foundation version 3 of the License.

#This program is distributed in the hope that it will be useful,
#but WITHOUT ANY WARRANTY; without even the implied warranty of
#MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
#GNU General Public License for more details.

#You should have received a copy of the GNU General Public License
#along with this program.  If not, see <http://www.gnu.org/licenses/>.
######################################################################

if [ -z "$1" ] || [ ! -f "$1" ]; then
    echo "Usage: $0 <video-file>"
    exit 1
fi

if ! command -v bc > /dev/null; then
    echo "bc not found"
    exit 1
fi

if ! command -v ffmpeg > /dev/null; then
    echo "ffmpeg not found"
    exit 1
fi

if ! command -v ffprobe > /dev/null; then
    echo "ffprobe not found"
    exit 1
fi

file="$1"                       # Video file
filename=$(basename "$file")    # Full filename
directory=$(dirname "$file")    # Directory name
name="${filename%.*}"           # Filename without extension

seconds=2       # Maximum clip duration in seconds
width=360       # Width in pixels
fps=15          # Frames per second (Lower the number for a smaller file size.)
threshold=0.4   # Threshold

tmpfile=$(mktemp)

echo "Converting $file to GIF files."
echo "Scanning video for scene changes..."

ffmpeg -i "$file" -filter:v "select='gt(scene,${threshold})',showinfo" -f null - 2> "$tmpfile" &
pid=$!
 
while kill -0 $pid 2> /dev/null; do
    echo -n "."
    sleep 0.2
done
wait $pid

printf "\n%s\n" "Done scanning video file."

echo "Searching for the timestamps..."

timestamps=(0)

mapfile -t timestamp < <( grep showinfo "$tmpfile" | grep -o 'pts_time:[0-9]*' | cut -d: -f2 | uniq)

timestamps+=( "${timestamp[@]}" )

timestamps+=($(ffprobe -v error -show_entries format=duration -of default=noprint_wrappers=1:nokey=1 "$file"))

echo "Done searching for the timestamps."

rm -f "$tmpfile"

html="${directory}/${name}.html"

for ((i = 1; i < ${#timestamps[@]}; i++)); do
    start_time="${timestamps[i - 1]}"
    end_time="${timestamps[i]}"

    actual_duration=$(echo "$end_time - $start_time" | bc -l)
    final_duration=$(echo "$actual_duration $seconds" | awk '{if ($1 < $2) print $1; else print $2}')

    printf -v part '%02d' "$i"

    output_file="${directory}/${name}-${part}.gif"

    echo "Processing part $part: start $start_time, duration $final_duration"

    ffmpeg -y -nostdin -ss "$start_time" -t "$final_duration" -i "$file" -vf "fps=${fps},scale=${width}:-1:flags=lanczos,split[s0][s1];[s0]palettegen[p];[s1][p]paletteuse" -loop 0 "$output_file"

    if [ -f "$output_file" ]; then
        cat << EOF >> "$html"
        <a href='$output_file'>
            <img src='$output_file'>
        </a>
EOF
    fi

done

echo "Done! GIF files saved to $directory"
