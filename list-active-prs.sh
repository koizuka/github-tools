#!/bin/bash
set -e  # exit on error

# Ensure UTF-8 output for Git Bash on Windows
export LANG=C.UTF-8
export LC_ALL=C.UTF-8

# Disable color output from gh CLI to avoid encoding issues
export NO_COLOR=1

# Default values (can be overridden by environment variables)
DEFAULT_REPO="${GITHUB_DEFAULT_REPO:-}"
DAYS_AGO=7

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
      echo "Usage: $0 [--repo REPO] [--since DATE]"
      echo ""
      echo "Options:"
      echo "  --repo REPO     Repository name (default: \$GITHUB_DEFAULT_REPO or required)"
      echo "  --since DATE    Start date in YYYY-MM-DD format (default: 7 days ago)"
      echo "  --help          Show this help message"
      echo ""
      echo "Environment Variables:"
      echo "  GITHUB_DEFAULT_REPO         Default repository (e.g., owner/repo)"
      echo ""
      echo "Example:"
      echo "  export GITHUB_DEFAULT_REPO=koizuka/github-tools"
      echo "  $0 --since 2025-12-24"
      echo "  $0 --repo owner/repo --since 2025-12-01"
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

# Fetch open PRs using gh CLI
# Note: commits field is not requested due to GraphQL node limit (authors connection causes explosion)
# updatedAt reflects any PR update including commits pushed, so it is used as activity indicator
PR_JSON=$(gh pr list \
  --repo "$REPO" \
  --state open \
  --json number,title,url,updatedAt,comments,reviews \
  --limit 200 2>&1)

if [[ $? -ne 0 ]]; then
  echo "Error: Failed to fetch PRs from repository '$REPO'" >&2
  echo "$PR_JSON" >&2
  exit 1
fi

# Filter by activity (updatedAt covers commits pushed; also check comments and reviews),
# sort by last activity (oldest first), and format as markdown.
# Pipe through cat to work around Git Bash encoding issues on Windows Terminal
echo "$PR_JSON" | jq -rM --arg since "$SINCE" '
  [.[] |
    {
      number, title, url,
      last_comment: ([.comments[].createdAt] | sort | last // null),
      last_review: ([.reviews[].submittedAt] | sort | last // null),
      updatedAt
    } |
    .last_activity = ([.last_comment, .last_review, .updatedAt] | map(select(. != null)) | sort | last // null) |
    select(.updatedAt >= $since)
  ]
  | sort_by(.last_activity)
  | .[] | "- [\(.title)(#\(.number))](\(.url))"
' | cat

if [[ ${PIPESTATUS[1]} -ne 0 ]]; then
  echo "Error: Failed to process PR data. Is 'jq' installed?" >&2
  exit 1
fi
