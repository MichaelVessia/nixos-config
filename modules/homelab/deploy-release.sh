set -euo pipefail

# Only the final status goes back to the runner. Deployment logs go to the journal.
exec 3>&1 1>&2
IFS= read -rt 10 run_id
IFS= read -rt 10 attempt
IFS= read -rt 10 -n 1024 read_token
[[ "$run_id" =~ ^[0-9]{1,20}$ && "$attempt" =~ ^[0-9]{1,8}$ && -n "$read_token" ]]

repo=MichaelVessia/homelab-apps
api() {
  GH_TOKEN="$read_token" gh api "repos/$repo/$1"
}

exec 9>"$STATE_DIRECTORY/lock"
flock -w 30 9
run="actions/runs/$run_id"
head=$(api branches/main | jq -er '.commit.sha')
api "$run" | jq -e --arg repo "$repo" --arg head "$head" --argjson attempt "$attempt" '
  .path == ".github/workflows/deploy.yml" and .head_repository.full_name == $repo
  and .head_branch == "main" and .head_sha == $head and .run_attempt == $attempt
  and (.event == "push" or .event == "workflow_dispatch") and .status == "in_progress"
' >/dev/null

# GitHub sets this job name from the immutable artifact IDs of its prerequisite jobs.
artifacts=$(api "$run/jobs?filter=latest" | jq -er '
  select(any(.jobs[]; .name == "deploy" and .status == "in_progress"))
  | [.jobs[] | select(.conclusion == "success" and (.labels | index("ubuntu-24.04")))
   | .name | capture("^approve (?<release>[0-9]+) (?<credentials>[0-9]+)$")]
  | select(length == 1) | .[0] | [.release, .credentials] | @tsv
')
read -r release_id credentials_id <<< "$artifacts"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"
api "actions/artifacts/$release_id/zip" > release.zip
unzip -p release.zip release.tar.gz | tar -xz --no-same-owner
if jq -e '.apps' targets.json >/dev/null; then
  api "actions/artifacts/$credentials_id/zip" > credentials.zip
  credentials=$(unzip -p credentials.zip credentials | age -d -i "$CREDENTIALS_DIRECTORY/identity")
fi
unset read_token
export HOME="$STATE_DIRECTORY"
export HOMELAB_TOPOLOGY_PATH=/etc/homelab/topology.json

bun install --frozen-lockfile --ignore-scripts
if jq -e '.apps' targets.json >/dev/null; then
  account=$(jq -er '.account | select(length > 0)' <<< "$credentials")
  token=$(jq -er '.token | select(length > 0)' <<< "$credentials")
  CLOUDFLARE_ACCOUNT_ID="$account" CLOUDFLARE_API_TOKEN="$token" \
    HOMELAB_DOCKER_HOST=unix:///var/run/docker.sock HOMELAB_HOST_IP=192.168.1.200 \
    HOMELAB_BIND_IP=127.0.0.1 HOMELAB_ENABLE_DRI=true bun run deploy:prod
  unset account token credentials
fi
if jq -e '.frame' targets.json >/dev/null; then
  cd apps/frame
  mkdir -p "$STATE_DIRECTORY/frame-state"
  ln -s "$STATE_DIRECTORY/frame-state" .alchemy
  FRAME_DOCKER_HOST=unix:///var/run/docker.sock FRAME_OTLP_ENDPOINT=http://host.docker.internal:14318 \
    bun run alchemy deploy --stage prod --yes
  FRAME_URL=http://127.0.0.1:8080 bun scripts/verify-deploy.ts
fi
echo deployed >&3
