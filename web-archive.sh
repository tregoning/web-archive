#!/usr/bin/env bash

set -Eeuo pipefail

# Change this line, or set ARCHIVE_ROOT when invoking the script.
ARCHIVE_ROOT="${ARCHIVE_ROOT:-$HOME/web-archives}"

# "page" archives only each supplied page and its loaded resources.
# Set CRAWL_SCOPE=host to follow every page on the same host.
CRAWL_SCOPE="${CRAWL_SCOPE:-page}"

# Pin this to a published tag if you need reproducible captures.
BROWSERTRIX_IMAGE="${BROWSERTRIX_IMAGE:-webrecorder/browsertrix-crawler}"

usage() {
  cat <<'EOF'
Usage:
  archive-site.sh URL [URL ...]

Examples:
  ./archive-site.sh \
    https://v1.benbarry.com/project/facebook-analog-research-laboratory

  ./archive-site.sh https://example.com/page-one https://example.org/page-two

  ARCHIVE_ROOT=/Volumes/Archive/web CRAWL_SCOPE=host \
    ./archive-site.sh https://example.com/

Environment variables:
  ARCHIVE_ROOT         Destination root. Default: $HOME/web-archives
  CRAWL_SCOPE          Browsertrix scope. Default: page
  BROWSERTRIX_IMAGE    Docker image or pinned image tag
  SKIP_IMAGE_PULL      Set to 1 to skip docker pull
EOF
}

die() {
  printf 'Error: %s\n' "$*" >&2
  exit 1
}

slugify() {
  LC_ALL=C sed \
    -e 's/[^[:alnum:]._-][^[:alnum:]._-]*/-/g' \
    -e 's/^-//' \
    -e 's/-$//' \
    | cut -c 1-120
}

next_available_directory() {
  local parent="$1"
  local timestamp="$2"
  local candidate="$parent/$timestamp"
  local suffix=2

  while [[ -e "$candidate" ]]; do
    candidate="$parent/$timestamp-$suffix"
    suffix=$((suffix + 1))
  done

  printf '%s\n' "$candidate"
}

archive_url() {
  local url="$1"
  local after_scheme authority host url_label page_slug timestamp page_root capture_dir

  case "$url" in
    http://*|https://*) ;;
    *)
      printf 'Error: URL must begin with http:// or https://: %s\n' "$url" >&2
      return 1
      ;;
  esac

  after_scheme="${url#*://}"
  authority="${after_scheme%%[/?#]*}"
  if [[ -z "$authority" ]]; then
    printf 'Error: Could not determine the host from: %s\n' "$url" >&2
    return 1
  fi

  # Remove optional credentials and port, then make the result path-safe.
  host="${authority##*@}"
  host="${host%%:*}"
  host="$(printf '%s' "$host" | tr '[:upper:]' '[:lower:]' | slugify)"
  if [[ -z "$host" ]]; then
    printf 'Error: Could not create a host directory for: %s\n' "$url" >&2
    return 1
  fi

  # Include the path, query, and fragment in the label so similar URLs remain distinct.
  url_label="${after_scheme#"$authority"}"
  url_label="${url_label#/}"
  page_slug="$(printf '%s' "$url_label" | slugify)"
  [[ -n "$page_slug" ]] || page_slug="root"

  timestamp="$(date -u '+%Y-%m-%dT%H-%M-%SZ')"
  page_root="$ARCHIVE_ROOT/$host/$page_slug"
  capture_dir="$(next_available_directory "$page_root" "$timestamp")"
  mkdir -p "$capture_dir"

  cat > "$capture_dir/capture-info.txt" <<EOF
URL: $url
Captured at: $timestamp
Scope: $CRAWL_SCOPE
Browsertrix image: $BROWSERTRIX_IMAGE
EOF

  printf '\nArchiving: %s\n' "$url"
  printf 'Destination: %s\n\n' "$capture_dir"

  local docker_flags=(--rm)
  if [[ -t 0 && -t 1 ]]; then
    docker_flags+=(-it)
  fi

  docker run \
    "${docker_flags[@]}" \
    -v "$capture_dir:/crawls/" \
    "$BROWSERTRIX_IMAGE" crawl \
    --url "$url" \
    --scopeType "$CRAWL_SCOPE" \
    --generateWACZ \
    --text to-warc \
    --screenshot view \
    --screenshot fullPageFinal \
    --collection capture \
    --title "$host/$page_slug" \
    --description "Capture of $url at $timestamp"

  local wacz="$capture_dir/collections/capture/capture.wacz"
  if [[ -f "$wacz" ]]; then
    printf '\nArchive complete: %s\n' "$wacz"
  else
    printf '\nCapture finished, but the expected WACZ was not found.\n' >&2
    printf 'Inspect the Browsertrix output in: %s\n' "$capture_dir" >&2
    return 1
  fi
}

if [[ $# -eq 0 ]]; then
  usage
  exit 1
fi

command -v docker >/dev/null 2>&1 || die "Docker is not installed or is not on PATH."
docker info >/dev/null 2>&1 || die "Docker is installed, but the Docker daemon is not running."

mkdir -p "$ARCHIVE_ROOT"

case "$CRAWL_SCOPE" in
  page|page-spa|prefix|host|domain|any|custom) ;;
  *) die "Unsupported CRAWL_SCOPE: $CRAWL_SCOPE" ;;
esac

if [[ "${SKIP_IMAGE_PULL:-0}" != "1" ]]; then
  printf 'Updating Browsertrix image: %s\n' "$BROWSERTRIX_IMAGE"
  docker pull "$BROWSERTRIX_IMAGE"
fi

failures=0
for url in "$@"; do
  if ! archive_url "$url"; then
    failures=$((failures + 1))
  fi
done

if ((failures > 0)); then
  die "$failures capture(s) failed."
fi

printf '\nAll captures completed successfully.\n'
