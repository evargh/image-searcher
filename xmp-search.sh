#!/usr/bin/env bash
set -euo pipefail

if [ $# -ne 1 ]; then
  echo "Error: enter a single query (can be in quotes)." >&2
  exit 1
fi

query=$(printf '%s\n' "$1" | sed 's/[\/&]/\\&/g')
exiftool -if "\$description =~ /$query/i" -filepath -T -s3 . | feh --filelist -
