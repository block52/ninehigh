#!/usr/bin/env bash
#
# Collects merged PRs, commits and releases across the three Block 52 repos for
# one Monday-to-Sunday week (Australia/Brisbane) and writes week-data.json.
# With no arguments it collects the previous complete week, which is what the
# Monday build-log run wants.
#
# Usage:
#   scripts/collect-week.sh                     # the previous complete week
#   scripts/collect-week.sh --week 2026-09-21   # the week containing that date
#
# --week accepts ANY day in the target week and snaps back to its Monday.
#
# Uses the GitHub REST API only (gh api), so it runs inside Claude cloud
# sessions, where GraphQL (gh pr list) is unavailable. Avoids --paginate,
# whose next-page links use numeric repository ids the session proxy refuses.
#
# Requires: gh (authenticated, with read access to all three repos), jq.
# Prints a summary and exits 0. week-data.json carries "should_write".

set -euo pipefail

TZ_LOCAL="Australia/Brisbane"
REPOS=("block52/ui" "block52/poker-vm" "block52/pokerchain")
declare -A REPO_LABEL=( ["block52/ui"]="UI" ["block52/poker-vm"]="PVM" ["block52/pokerchain"]="Chain" )
declare -A REPO_BLURB=( ["block52/ui"]="the client" ["block52/poker-vm"]="the Poker Virtual Machine" ["block52/pokerchain"]="the settlement chain" )
THRESHOLD="${PR_THRESHOLD:-5}"
MAX_PAGES=5
# Generated files that inflate line counts. Reported separately so the article
# can give an honest "without generated files" figure.
GENERATED_RE='(testdata/.*golden.*\.json$|GOLDEN_CORPUS|package-lock\.json$|yarn\.lock$|pnpm-lock\.yaml$|go\.sum$)'

WEEK_START="${WEEK_START:-}"
while [ $# -gt 0 ]; do
  case "$1" in
    --week) WEEK_START="${2:?--week needs a date}"; shift 2 ;;
    --week=*) WEEK_START="${1#*=}"; shift ;;
    -h|--help) sed -n '3,19p' "$0" | sed 's/^# \?//'; exit 0 ;;
    *) echo "unknown argument '$1'" >&2; exit 2 ;;
  esac
done

today=$(TZ="$TZ_LOCAL" date +%Y-%m-%d)
if [ -n "$WEEK_START" ]; then
  anchor=$(TZ="$TZ_LOCAL" date -d "$WEEK_START" +%Y-%m-%d)
  dow=$(TZ="$TZ_LOCAL" date -d "$anchor" +%u)
  start_date=$(TZ="$TZ_LOCAL" date -d "$anchor -$((dow - 1)) days" +%Y-%m-%d)
else
  dow=$(TZ="$TZ_LOCAL" date -d "$today" +%u)
  start_date=$(TZ="$TZ_LOCAL" date -d "$today -$((dow - 1)) days -7 days" +%Y-%m-%d)
fi
end_date=$(TZ="$TZ_LOCAL" date -d "$start_date +7 days" +%Y-%m-%d)
last_day=$(TZ="$TZ_LOCAL" date -d "$end_date -1 day" +%Y-%m-%d)
START="${start_date}T00:00:00+10:00"; END="${end_date}T00:00:00+10:00"
SU=$(date -u -d "$START" +%Y-%m-%dT%H:%M:%SZ); EU=$(date -u -d "$END" +%Y-%m-%dT%H:%M:%SZ)
LABEL="$(date -d "$start_date" '+%-d %B') to $(date -d "$last_day" '+%-d %B %Y')"
echo "Window: $START -> $END  ($LABEL)"
if [ "$end_date" \> "$today" ]; then
  echo "WARNING: this week is not over yet; totals are partial." >&2
fi

tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT

for repo in "${REPOS[@]}"; do
  safe="${repo//\//_}"
  echo "--- $repo"

  # Merged PR numbers. Closed PRs sorted by last update, newest first; anything
  # merged in the window was updated at or after its merge, so stop paging once
  # a whole page was last updated before the window opened.
  : > "$tmp/$safe.nums"
  for p in $(seq 1 $MAX_PAGES); do
    page=$(gh api "repos/$repo/pulls?state=closed&sort=updated&direction=desc&per_page=100&page=$p")
    echo "$page" | jq -r --arg s "$SU" --arg e "$EU" \
      '.[] | select(.merged_at != null and .merged_at >= $s and .merged_at < $e) | .number' >> "$tmp/$safe.nums"
    [ "$(echo "$page" | jq 'length')" -lt 100 ] && break
    [ "$(echo "$page" | jq -r --arg s "$SU" '[.[] | select(.updated_at >= $s)] | length')" -eq 0 ] && break
  done

  # Per-PR detail and per-file line counts.
  : > "$tmp/$safe.prs.jsonl"
  for n in $(sort -un "$tmp/$safe.nums"); do
    pr=$(gh api "repos/$repo/pulls/$n" --jq '{number, title, url: .html_url, mergedAt: .merged_at,
         additions, deletions, changedFiles: .changed_files, author: .user.login,
         body: ((.body // "") | .[0:4000])}')
    files=$(gh api "repos/$repo/pulls/$n/files?per_page=100" --jq '[.[] | {filename, additions, deletions}]')
    jq -n --argjson pr "$pr" --argjson f "$files" --arg re "$GENERATED_RE" \
      '$pr + {generated: {
          additions: ([$f[] | select(.filename | test($re)) | .additions] | add // 0),
          deletions: ([$f[] | select(.filename | test($re)) | .deletions] | add // 0),
          files: [$f[] | select(.filename | test($re)) | .filename] }}' >> "$tmp/$safe.prs.jsonl"
  done
  jq -s '.' "$tmp/$safe.prs.jsonl" > "$tmp/$safe.prs.json"

  # Commits on the default branch in the window.
  : > "$tmp/$safe.commits.jsonl"
  for p in $(seq 1 $MAX_PAGES); do
    page=$(gh api "repos/$repo/commits?since=$SU&until=$EU&per_page=100&page=$p" \
      --jq '[.[] | {sha: .sha[0:7], message: (.commit.message | split("\n")[0]), author: .commit.author.name, date: .commit.author.date}]')
    echo "$page" >> "$tmp/$safe.commits.jsonl"
    [ "$(echo "$page" | jq 'length')" -lt 100 ] && break
  done
  jq -s 'add // []' "$tmp/$safe.commits.jsonl" > "$tmp/$safe.commits.json"

  # Releases published in the window.
  gh api "repos/$repo/releases?per_page=50" \
    --jq "[.[] | select(.published_at >= \"$SU\" and .published_at < \"$EU\") | {tagName: .tag_name, publishedAt: .published_at}]" \
    > "$tmp/$safe.releases.json" 2>/dev/null || echo '[]' > "$tmp/$safe.releases.json"

  echo "    merged PRs: $(jq length "$tmp/$safe.prs.json")  commits: $(jq length "$tmp/$safe.commits.json")  releases: $(jq length "$tmp/$safe.releases.json")"
done

for repo in "${REPOS[@]}"; do
  safe="${repo//\//_}"
  jq -n --arg repo "$repo" --arg label "${REPO_LABEL[$repo]}" --arg blurb "${REPO_BLURB[$repo]}" \
    --slurpfile prs "$tmp/$safe.prs.json" --slurpfile commits "$tmp/$safe.commits.json" \
    --slurpfile releases "$tmp/$safe.releases.json" \
    '{repo: $repo, label: $label, blurb: $blurb,
      merged_prs: ($prs[0] | length),
      additions: ($prs[0] | map(.additions) | add // 0),
      deletions: ($prs[0] | map(.deletions) | add // 0),
      generated_additions: ($prs[0] | map(.generated.additions) | add // 0),
      generated_deletions: ($prs[0] | map(.generated.deletions) | add // 0),
      files_changed: ($prs[0] | map(.changedFiles) | add // 0),
      commit_count: ($commits[0] | length),
      pull_requests: $prs[0], commits: $commits[0], releases: $releases[0]}'
done | jq -s --arg start "$START" --arg end "$END" --arg label "$LABEL" --arg date "$today" --argjson thr "$THRESHOLD" \
  '{window: {start: $start, end: $end, label: $label, article_date: $date},
    repos: .,
    totals: {
      merged_prs: (map(.merged_prs) | add),
      additions: (map(.additions) | add),
      deletions: (map(.deletions) | add),
      generated_additions: (map(.generated_additions) | add),
      generated_deletions: (map(.generated_deletions) | add)},
    threshold: $thr} | .should_write = (.totals.merged_prs >= $thr)' > week-data.json

echo
echo "## Block 52 week: $LABEL"
echo "| Repository | Merged PRs | Lines added | Lines removed | Generated (+/-) |"
echo "|---|---:|---:|---:|---:|"
jq -r '.repos[] | "| \(.label) | \(.merged_prs) | \(.additions) | \(.deletions) | +\(.generated_additions)/-\(.generated_deletions) |"' week-data.json
jq -r '.totals | "| Total | \(.merged_prs) | \(.additions) | \(.deletions) | +\(.generated_additions)/-\(.generated_deletions) |"' week-data.json
jq -r 'if .should_write then "should_write=true" else "should_write=false (below \(.threshold) merged PRs: quiet week)" end' week-data.json
