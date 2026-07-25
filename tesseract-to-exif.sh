#!/usr/bin/env bash
set -euo pipefail

# Controls whether images with existing descriptions should be overwritten
overwrite=false
# Controls whether to enter subdirectories
recurse=false
# Number of parallel jobs (adjust if needed)
parallel_jobs=4

files=()
if [[ $# -eq 0 ]]; then
  echo "Usage: $(basename $0) [--overwrite] [--jobs N] [-R] <file>" >&2
  exit 1
fi

while [[ $# -gt 0 ]]; do
  case "$1" in
    --overwrite)
      overwrite=true
      shift
      ;;
    --jobs)
      if [[ $# -lt 2 ]]; then
        echo "Error: --jobs requires a number." >&2
        exit 1
      fi
      parallel_jobs="$2"
      shift 2
      ;;
    -R)
      recurse=true
      shift
      ;;
    *)
      files+=("$1")
      shift
      ;;
  esac
done

export OVERWRITE="$overwrite"
export RECURSE="$recurse"

# LLM-generated
# Test if code is a dir, if so expand 
expanded_files=()
for path in "${files[@]}"; do
  if [[ -d "$path" ]]; then
    if [[ "$RECURSE" == "true" ]]; then
      while IFS= read -r -d '' file; do
        expanded_files+=("$file")
      done < <(find "$path" -type f \( \
        -iname '*.jpg' -o \
        -iname '*.jpeg' -o \
        -iname '*.png' -o \
        -iname '*.tif' -o \
        -iname '*.tiff' \
      \) -print0)
    fi
  else
    expanded_files+=("$path")
  fi
done
files=("${expanded_files[@]}")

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
  if ! description=$(tesseract "$file" - --oem 1 -c tessedit_char_blacklist="|" ); then
    echo "Error: tesseract failed on '$file'." >&2
    return 1
  fi

  echo "Processing '$file'."
  

  if ! exiftool -overwrite_original -XMP-dc:Description="$description" "$file" ; then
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
