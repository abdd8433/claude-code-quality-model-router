#!/usr/bin/env bash
set -euo pipefail

EXPORT_FILE="${1:?Usage: model-router-import.sh <export-file.jsonl>}"
AGGREGATE_DIR="${HOME}/.claude/router-data"
AGGREGATE_FILE="$AGGREGATE_DIR/aggregate.jsonl"

if [ ! -f "$EXPORT_FILE" ]; then
  echo "Export file not found: $EXPORT_FILE"
  exit 1
fi

mkdir -p "$AGGREGATE_DIR"

source_hash=$(echo "$EXPORT_FILE" | sha256sum | cut -c1-12)

jq -c --arg src "$source_hash" '. + {source_hash: $src}' "$EXPORT_FILE" >> "$AGGREGATE_FILE"

count=$(wc -l < "$EXPORT_FILE" | tr -d ' ')
echo "Imported $count records from $EXPORT_FILE (source: $source_hash)"
echo "Aggregate file: $AGGREGATE_FILE"
