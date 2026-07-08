#!/usr/bin/env bash
set -euo pipefail

if [ $# -ne 1 ]; then
  echo "Usage: $(basename $0) <query>" >&2
  exit 1
fi

query=$(printf '%s\n' "$1" | sed 's/[\/&]/\\&/g')
exiftool -if "\$description =~ /$query/i" -filepath -T -s3 . | feh --filelist -
