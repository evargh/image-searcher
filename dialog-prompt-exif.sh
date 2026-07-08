#!/usr/bin/env bash
set -euo pipefail

if [ $# -ne 1 ]; then
    echo "Usage: $(basename $0) <file>." >&2
    exit 1
fi

file="$1";
tmpfile=$(mktemp);

# Extract current description
desc=$(exiftool -b -XMP-dc:Description "$file");
printf "%s" "$desc" > "$tmpfile";

# Open text box
newdesc=$(zenity --text-info --editable --filename="$tmpfile" --width=600 --height=400 --title="Edit XMP Description");
echo "$newdesc"
if [ $? -eq 0 ]; then
    exiftool -overwrite_original -XMP-dc:Description="$newdesc" "$file" >/dev/null 2>&1;
else
    echo "Error: exiftool failed on '$file'." <&2
    exit 1
fi
rm -f "$tmpfile";

exit 0
