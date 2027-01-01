# Choose the Immich album that each TV shows. KIOSK_BASE_CONFIG,
# KIOSK_DEFAULT_ALBUMS, KIOSK_ENV_FILE, and IMMICH_URL come from immich.nix.
state=${KIOSK_STATE:-/opt/homelab/immich-kiosk/albums.json}
config_dir=${KIOSK_CONFIG_DIR:-/run/immich-kiosk}

usage() {
  cat >&2 <<'USAGE'
Usage:
  kiosk-album list                 List the Immich albums
  kiosk-album show                 Show the album on each TV
  kiosk-album set <tv|all> <album> Put an album on a TV, by name or ID
USAGE
  exit 2
}

render() {
  install -d -m 0755 "$config_dir" "$(dirname "$state")"
  if [ ! -e "$state" ]; then
    install -m 0644 "$KIOSK_DEFAULT_ALBUMS" "$state"
  fi
  # The kiosk watches this file. Replace it in one step, so that the kiosk
  # never reads a partial config.
  jq --slurpfile albums "$state" '
    .redirects.items = ($albums[0] | to_entries
      | map({name: .key, url: "/?album=\(.value)", type: "internal"}))
  ' "$KIOSK_BASE_CONFIG" >"$config_dir/.new"
  chmod 0644 "$config_dir/.new"
  mv -f "$config_dir/.new" "$config_dir/config.yaml"
}

albums() {
  # The header goes through a pipe to keep the key out of the process list.
  sed -n 's/^KIOSK_IMMICH_API_KEY=/x-api-key: /p' "$KIOSK_ENV_FILE" |
    curl -fsS --max-time 20 -H @- "$IMMICH_URL/api/albums"
}

case "${1:-}" in
  render)
    render
    ;;
  list)
    albums | jq -r 'sort_by(.albumName | ascii_downcase)[]
      | "\(.id)  \(.albumName) (\(.assetCount))"'
    ;;
  show)
    albums | jq -r --slurpfile state "$state" '. as $all | $state[0] | to_entries[]
      | .value as $id
      | "\(.key): \(first($all[] | select(.id == $id) | .albumName) // "unknown album") (\($id))"'
    ;;
  set)
    [ $# -eq 3 ] || usage
    tv=$2
    if [ "$tv" != all ] && ! jq -e --arg tv "$tv" 'has($tv)' "$state" >/dev/null; then
      echo "Unknown TV: $tv. Use all, or one of: $(jq -r 'keys | join(", ")' "$state")" >&2
      exit 1
    fi
    # An exact name or ID wins over a partial name.
    matches=$(albums | jq -c --arg q "$3" '($q | ascii_downcase) as $q
      | map(select(.id == $q or (.albumName | ascii_downcase) == $q)) as $exact
      | if $exact != [] then $exact
        else map(select(.albumName | ascii_downcase | contains($q))) end')
    if [ "$(jq length <<<"$matches")" -ne 1 ]; then
      echo "Need exactly one album for \"$3\". Matches:" >&2
      jq -r 'if . == [] then "  none" else .[] | "  \(.id)  \(.albumName) (\(.assetCount))" end' <<<"$matches" >&2
      exit 1
    fi
    jq --arg tv "$tv" --arg id "$(jq -r '.[0].id' <<<"$matches")" \
      'with_entries(if $tv == "all" or .key == $tv then .value = $id else . end)' \
      "$state" >"$state.new"
    mv -f "$state.new" "$state"
    render
    echo "$tv: $(jq -r '.[0] | "\(.albumName) (\(.assetCount))"' <<<"$matches")"
    ;;
  *)
    usage
    ;;
esac
