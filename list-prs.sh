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
  echo "Usage: $0 <active|merged> [--repo REPO] [--since DATE]"
  echo ""
  echo "Subcommands:"
  echo "  active          List open PRs with recent activity"
  echo "  merged          List merged PRs"
  echo ""
  echo "Options:"
  echo "  --repo REPO     Repository name (default: \$GITHUB_DEFAULT_REPO or required)"
  echo "  --since DATE    Start date in YYYY-MM-DD format (default: 7 days ago)"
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
  [[ $# -eq 0 ]] && exit 1 || exit 0
fi

# Parse subcommand
if [[ "$1" == --* ]]; then
  echo "Error: Subcommand required: active or merged" >&2
  echo "Run '$0 --help' for usage information" >&2
  exit 1
fi

MODE="$1"
shift

if [[ "$MODE" != "active" && "$MODE" != "merged" ]]; then
  echo "Error: Unknown subcommand '$MODE'. Use 'active' or 'merged'" >&2
  echo "Run '$0 --help' for usage information" >&2
  exit 1
fi

# Parse command line arguments
REPO="${DEFAULT_REPO}"
SINCE=""

while [[ $# -gt 0 ]]; do
  case $1 in
    --repo)
      REPO="$2"
      shift 2
      ;;
    --since)
      SINCE="$2"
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

# Fetch PRs using gh CLI
if [[ "$MODE" == "active" ]]; then
  # Note: commits field is not requested due to GraphQL node limit (authors connection causes explosion)
  # updatedAt reflects any PR update including commits pushed, so it is used as activity indicator
  PR_JSON=$(gh pr list \
    --repo "$REPO" \
    --state open \
    --json number,title,url,updatedAt,comments,reviews,labels \
    --limit 200 2>&1)
else
  # Note: gh pr list doesn't support --search with merged date filter reliably,
  # so we fetch all merged PRs and filter by date in the script
  PR_JSON=$(gh pr list \
    --repo "$REPO" \
    --state merged \
    --base "$DEFAULT_BASE_BRANCH" \
    --json number,title,url,mergedAt,labels \
    --limit 200 2>&1)
fi

if [[ $? -ne 0 ]]; then
  echo "Error: Failed to fetch PRs from repository '$REPO'" >&2
  echo "$PR_JSON" >&2
  exit 1
fi

# Filter, sort, group by category, and format as nested markdown list.
# Groups:
#   - PRs with "dependencies" label -> "依存更新･整理" (shown last)
#   - PRs with "prefix: ..." title  -> prefix as group name
#   - Others                        -> "その他"
# Pipe through cat to work around Git Bash encoding issues on Windows Terminal
if [[ "$MODE" == "active" ]]; then
  echo "$PR_JSON" | jq -rM --arg since "$SINCE" '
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
else
  echo "$PR_JSON" | jq -rM --arg since "$SINCE" '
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
fi

if [[ ${PIPESTATUS[1]} -ne 0 ]]; then
  echo "Error: Failed to process PR data. Is 'jq' installed?" >&2
  exit 1
fi
