#!/usr/bin/env bash
set -euo pipefail

# Controls whether images with existing descriptions should be overwritten
overwrite=false
# Number of parallel jobs (adjust if needed)
parallel_jobs=4
while [[ $# -gt 0 ]]; do
    case "$1" in
        --overwrite)
            overwrite=true
            shift
            ;;
        --jobs)
            parallel_jobs="$2"
            shift 2
            ;;
        *)
            files+=("$1")
            shift
            ;;
    esac
done
export OVERWRITE="$overwrite"

# Function to process a single file
process_file() {
  local file="$1"

  if [[ ! -f "$file" ]]; then
    echo "Error: File '$file' does not exist or is not a regular file." >&2
    return 1
  fi

  if [[ ! -r "$file" ]]; then
    echo "Error: File '$file' is not readable." >&2
    return 1
  fi

  if [[ "$OVERWRITE" != "true" ]]; then
    local existing_description
    existing_description=$(exiftool -s -s -s -XMP-dc:Description "$file")

    if [[ -n "$existing_description" ]]; then
      echo "Skipping '$file': description already exists."
      return 0
    fi
  fi

  local description
  if ! description=$(tesseract "$file" - --oem 1 -c tessedit_char_blacklist="|" 2>/dev/null); then
    echo "Error: tesseract failed on '$file'." >&2
    return 1
  fi

  echo "Processing '$file'."

  if ! exiftool -overwrite_original -XMP-dc:Description="$description" "$file" >/dev/null 2>&1; then
    echo "Error: exiftool failed on '$file'." >&2
    return 1
  fi
  return 0
}

export -f process_file

# Use rush for parallelization on even slightly large sets. 10 is arbitrary
if command -v rush >/dev/null 2>&1 && [[ ${#files[@]} -gt 10 ]]; then
  echo "Processing files in parallel with $parallel_jobs jobs:"
  # for rush: https://github.com/shenwei356/rush/issues/44
  SHELL=/bin/bash
  printf '%s\n' "${files[@]}" | rush -j "$parallel_jobs" 'process_file "{}"'
else
  echo "GNU parallel not found, or small set size, processing files sequentially:"
  for file in "${files[@]}"; do
    # echo "$file"
    process_file "$file"
  done
fi
