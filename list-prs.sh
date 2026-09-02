#!/bin/bash
set -e  # exit on error

# Ensure UTF-8 output for Git Bash on Windows
export LANG=C.UTF-8
export LC_ALL=C.UTF-8

# Disable color output from gh CLI to avoid encoding issues
export NO_COLOR=1

# Default values (can be overridden by environment variables)
DEFAULT_REPO="${GITHUB_DEFAULT_REPO:-}"
DEFAULT_BASE_BRANCH="${GITHUB_DEFAULT_BASE_BRANCH:-main}"
DAYS_AGO=7

# Handle top-level --help before subcommand check
if [[ $# -eq 0 ]] || [[ "$1" == "--help" ]]; then
  echo "Usage: $0 <active|merged|released> [--repo REPO] [--since DATE]"
  echo ""
  echo "Subcommands:"
  echo "  active          List open PRs with recent activity"
  echo "  merged          List merged PRs"
  echo "  released        List published releases (drafts excluded, pre-releases included)"
  echo ""
  echo "Options:"
  echo "  --repo REPO     Repository name (default: \$GITHUB_DEFAULT_REPO or required)"
  echo "                  For 'released', may be repeated to combine multiple repos"
  echo "                  into a single date-sorted list"
  echo "  --since DATE    Start date in YYYY-MM-DD format (default: 7 days ago)"
  echo "                  Time is not specified; the current UTC time is appended"
  echo "                  when comparing, so it means 'from this time N days/weeks ago'"
  echo "  --days N        Start N days ago (alternative to --since)"
  echo "  --weeks N       Start N weeks ago (alternative to --since)"
  echo "  --help          Show this help message"
  echo ""
  echo "Environment Variables:"
  echo "  GITHUB_DEFAULT_REPO         Default repository (e.g., owner/repo)"
  echo "  GITHUB_DEFAULT_BASE_BRANCH  Default base branch for merged (default: main)"
  echo ""
  echo "Example:"
  echo "  export GITHUB_DEFAULT_REPO=koizuka/github-tools"
  echo "  export GITHUB_DEFAULT_BASE_BRANCH=main"
  echo "  $0 active --since 2025-12-24"
  echo "  $0 merged --repo owner/repo --since 2025-12-01"
  echo "  $0 active --weeks 2"
  echo "  $0 merged --days 14"
  echo "  $0 released --repo owner/repo-a --repo owner/repo-b --weeks 2"
  [[ $# -eq 0 ]] && exit 1 || exit 0
fi

# Parse subcommand
if [[ "$1" == --* ]]; then
  echo "Error: Subcommand required: active, merged, or released" >&2
  echo "Run '$0 --help' for usage information" >&2
  exit 1
fi

MODE="$1"
shift

if [[ "$MODE" != "active" && "$MODE" != "merged" && "$MODE" != "released" ]]; then
  echo "Error: Unknown subcommand '$MODE'. Use 'active', 'merged', or 'released'" >&2
  echo "Run '$0 --help' for usage information" >&2
  exit 1
fi

# Parse command line arguments
REPO="${DEFAULT_REPO}"
REPO_LIST=()
SINCE=""

while [[ $# -gt 0 ]]; do
  case $1 in
    --repo)
      REPO="$2"
      REPO_LIST+=("$2")
      shift 2
      ;;
    --since)
      SINCE="$2"
      shift 2
      ;;
    --days)
      if ! [[ "$2" =~ ^[0-9]+$ ]]; then
        echo "Error: --days must be a positive integer. Got: $2" >&2
        exit 1
      fi
      DAYS_AGO="$2"
      SINCE=""
      shift 2
      ;;
    --weeks)
      if ! [[ "$2" =~ ^[0-9]+$ ]]; then
        echo "Error: --weeks must be a positive integer. Got: $2" >&2
        exit 1
      fi
      DAYS_AGO=$((10#$2 * 7))
      SINCE=""
      shift 2
      ;;
    --help)
      bash "$0" --help
      exit 0
      ;;
    *)
      echo "Error: Unknown option $1" >&2
      echo "Run '$0 --help' for usage information" >&2
      exit 1
      ;;
  esac
done

# Check if repository is specified
if [[ -z "$REPO" ]]; then
  echo "Error: Repository not specified." >&2
  echo "Please set GITHUB_DEFAULT_REPO environment variable or use --repo option." >&2
  echo "Run '$0 --help' for more information." >&2
  exit 1
fi

# Check if gh command is available
if ! command -v gh &> /dev/null; then
  echo "Error: 'gh' command not found. Please install GitHub CLI." >&2
  exit 1
fi

# 'released' can combine multiple --repo occurrences into one date-sorted list;
# fall back to the single REPO (env default or last --repo) if none were given.
if [[ ${#REPO_LIST[@]} -eq 0 ]]; then
  REPO_LIST=("$REPO")
fi

# Calculate default date if not provided (7 days ago)
if [[ -z "$SINCE" ]]; then
  # Check if running on macOS or Linux/Git Bash
  if date --version &> /dev/null 2>&1; then
    # GNU date (Linux, Git Bash)
    SINCE=$(date -d "$DAYS_AGO days ago" +%Y-%m-%d)
  else
    # BSD date (macOS)
    SINCE=$(date -v-${DAYS_AGO}d +%Y-%m-%d)
  fi
fi

# Validate date format
if ! [[ "$SINCE" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]; then
  echo "Error: Date must be in YYYY-MM-DD format. Got: $SINCE" >&2
  exit 1
fi

# GitHub timestamps are UTC ('...Z'). --since only carries a date, so append the
# current UTC time here to mean "from this time N days/weeks ago" rather than midnight.
SINCE_TS="${SINCE}T$(date -u +%H:%M:%S)Z"

# Fetch data using gh CLI
if [[ "$MODE" == "active" ]]; then
  # Note: commits field is not requested due to GraphQL node limit (authors connection causes explosion)
  # updatedAt reflects any PR update including commits pushed, so it is used as activity indicator
  PR_JSON=$(gh pr list \
    --repo "$REPO" \
    --state open \
    --json number,title,url,updatedAt,comments,reviews,labels \
    --limit 200 2>&1)

  if [[ $? -ne 0 ]]; then
    echo "Error: Failed to fetch PRs from repository '$REPO'" >&2
    echo "$PR_JSON" >&2
    exit 1
  fi
elif [[ "$MODE" == "merged" ]]; then
  # Note: gh pr list doesn't support --search with merged date filter reliably,
  # so we fetch all merged PRs and filter by date in the script
  PR_JSON=$(gh pr list \
    --repo "$REPO" \
    --state merged \
    --base "$DEFAULT_BASE_BRANCH" \
    --json number,title,url,mergedAt,labels \
    --limit 200 2>&1)

  if [[ $? -ne 0 ]]; then
    echo "Error: Failed to fetch PRs from repository '$REPO'" >&2
    echo "$PR_JSON" >&2
    exit 1
  fi
else
  # released: fetch each repo in parallel (gh calls are network-bound and
  # independent), then tag entries with their repo (needed to build the URL,
  # since gh release list's --json output has no repo field)
  TMPFILES=()
  PIDS=()
  for repo in "${REPO_LIST[@]}"; do
    tmpfile=$(mktemp)
    TMPFILES+=("$tmpfile")
    # --limit 10: fetches only the most recent releases (kept small for speed).
    # A --since period reaching further back than that will silently miss older
    # releases; bump this if you regularly query longer periods.
    gh release list \
      --repo "$repo" \
      --exclude-drafts \
      --json tagName,name,publishedAt \
      --limit 10 > "$tmpfile" 2>&1 &
    PIDS+=("$!")
  done

  FAILED=0
  for pid in "${PIDS[@]}"; do
    wait "$pid" || FAILED=1
  done

  if [[ $FAILED -ne 0 ]]; then
    echo "Error: Failed to fetch releases for one or more repositories" >&2
    for tmpfile in "${TMPFILES[@]}"; do
      cat "$tmpfile" >&2
    done
    rm -f "${TMPFILES[@]}"
    exit 1
  fi

  RELEASE_JSON="[]"
  for i in "${!REPO_LIST[@]}"; do
    TAGGED=$(jq -cM --arg repo "${REPO_LIST[$i]}" 'map(. + {repo: $repo})' "${TMPFILES[$i]}")
    RELEASE_JSON=$(jq -cM --argjson new "$TAGGED" '. + $new' <<< "$RELEASE_JSON")
  done
  rm -f "${TMPFILES[@]}"
fi

# Filter, sort, group by category, and format as nested markdown list.
# Groups:
#   - PRs with "dependencies" label -> "依存更新･整理" (shown last)
#   - PRs with "prefix: ..." title  -> prefix as group name
#   - Others                        -> "その他"
# Pipe through cat to work around Git Bash encoding issues on Windows Terminal
if [[ "$MODE" == "active" ]]; then
  echo "$PR_JSON" | jq -rM --arg since "$SINCE_TS" '
    [.[] |
      {
        number, title, url, labels,
        last_comment: ([.comments[].createdAt] | sort | last // null),
        last_review: ([.reviews[].submittedAt] | sort | last // null),
        updatedAt
      } |
      .last_activity = ([.last_comment, .last_review, .updatedAt] | map(select(. != null)) | sort | last // null) |
      select(.updatedAt >= $since)
    ]
    | sort_by(.last_activity)
    | map(
        .group = (
          if ([.labels[].name] | index("dependencies")) then "依存更新･整理"
          elif (.title | test("^[^:]+:")) then (.title | capture("^(?<p>[^:]+):") | .p | gsub("^\\s+|\\s+$"; ""))
          else "その他"
          end
        )
      )
    | group_by(.group)
    | sort_by(if .[0].group == "依存更新･整理" then 1 else 0 end)
    | .[] | "- \(.[0].group)\n\([ .[] | "  - [\(.title)(#\(.number))](\(.url))" ] | join("\n"))"
  ' | cat
elif [[ "$MODE" == "merged" ]]; then
  echo "$PR_JSON" | jq -rM --arg since "$SINCE_TS" '
    map(select(.mergedAt >= $since))
    | sort_by(.mergedAt)
    | map(
        .group = (
          if ([.labels[].name] | index("dependencies")) then "依存更新･整理"
          elif (.title | test("^[^:]+:")) then (.title | capture("^(?<p>[^:]+):") | .p | gsub("^\\s+|\\s+$"; ""))
          else "その他"
          end
        )
      )
    | group_by(.group)
    | sort_by(if .[0].group == "依存更新･整理" then 1 else 0 end)
    | .[] | "- \(.[0].group)\n\([ .[] | "  - [\(.title)(#\(.number))](\(.url))" ] | join("\n"))"
  ' | cat
else
  # released: flat list sorted by publication date (oldest first), no grouping
  echo "$RELEASE_JSON" | jq -rM --arg since "$SINCE_TS" '
    map(select(.publishedAt >= $since))
    | sort_by(.publishedAt)
    | .[] | "- [\(if (.name // "") == "" then .tagName else .name end)](https://github.com/\(.repo)/releases/tag/\(.tagName))"
  ' | cat
fi

if [[ ${PIPESTATUS[1]} -ne 0 ]]; then
  echo "Error: Failed to process data. Is 'jq' installed?" >&2
  exit 1
fi
