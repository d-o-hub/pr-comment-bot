#!/usr/bin/env bash
# ============================================================
# address-pr-comments.sh
# Addresses open, unanswered review threads in a GitHub PR
# by posting "@jules ..." as REPLY to EACH review thread
# (matching working pattern from PR #88)
#
# Usage:
#   ./address-pr-comments.sh <OWNER/REPO> <PR_NUMBER>
#
# Dependencies: gh (GitHub CLI), jq
# ============================================================
set -euo pipefail

# ── Load Configuration ───────────────────────────────────────
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_FILE="${SCRIPT_DIR}/config.sh"

if [[ -f "$CONFIG_FILE" ]]; then
  source "$CONFIG_FILE"
fi

# ── Validate ALL required configuration ───────────────────────
validate_config() {
  local errors=0

  for var in JULES_HANDLE JULES_GITHUB_USER COMMENT_BODY GRAPHQL_THREADS_FIRST GRAPHQL_COMMENTS_FIRST; do
    if [[ -z "${!var+x}" ]]; then
      echo "Error: $var is not set."
      echo "  Set in config.sh or export $var='value'"
      errors=$((errors + 1))
    fi
  done

  for var in GRAPHQL_THREADS_FIRST GRAPHQL_COMMENTS_FIRST; do
    if [[ -n "${!var+x}" ]] && ! [[ "${!var}" =~ ^[0-9]+$ ]]; then
      echo "Error: $var must be a number"
      errors=$((errors + 1))
    fi
  done

  if [[ $errors -gt 0 ]]; then
    echo ""
    echo "Run: cat config.sh.example for reference"
    exit 1
  fi
}

validate_config

# ── Optional variables ─────────────────────────────────────
COMMENT_PREVIEW_LENGTH="${COMMENT_PREVIEW_LENGTH:-}"
WATCH_INTERVAL="${WATCH_INTERVAL:-}"
MAX_WAIT="${MAX_WAIT:-}"
RECENT_COMMITS_COUNT="${RECENT_COMMITS_COUNT:-}"
SKIP_WATCH="${SKIP_WATCH:-}"

# ── Config ───────────────────────────────────────────────────
OWNER_REPO="${1}"
PR_NUMBER="${2}"

if [[ -z "$OWNER_REPO" || -z "$PR_NUMBER" ]]; then
  echo "Usage: $0 <owner/repo> <pr-number>"
  echo "Example: $0 d-o-hub/github-template-ai-agents 244"
  exit 1
fi

OWNER="${OWNER_REPO%%/*}"
REPO="${OWNER_REPO##*/}"

# ── 1. Check / set gh CLI user ────────────────────────────────
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Step 1: Verifying gh CLI authentication"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# Capture username, check exit code (not output)
if CURRENT_USER=$(gh api user --jq '.login' 2>/dev/null); then
  echo "Current gh user: ${CURRENT_USER}"
else
  echo "❌ Error: Not logged in as repo owner '$OWNER'."
  echo "   Please run: gh auth login --user $OWNER"
  exit 1
fi

# Verify current user matches repo owner (no switching allowed)
if [[ "$CURRENT_USER" != "$OWNER" ]]; then
  echo "❌ Error: Current user '$CURRENT_USER' does not match repo owner '$OWNER'."
  echo "   Please log in as the repo owner:"
  echo "   gh auth login --user $OWNER"
  exit 1
fi

echo "✅ Authenticated as repo owner: $CURRENT_USER"

# ── 2. Fetch all review threads via GraphQL ───────────────────
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Step 2: Fetching review threads for PR #${PR_NUMBER}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

THREADS_JSON=$(gh api graphql -f query="query(\$owner: String!, \$repo: String!, \$pr: Int!, \$cursor: String) {
  repository(owner: \$owner, name: \$repo) {
    pullRequest(number: \$pr) {
      reviewThreads(first: ${GRAPHQL_THREADS_FIRST}, after: \$cursor) {
        pageInfo { hasNextPage endCursor }
        nodes {
          id
          isResolved
          isOutdated
          comments(first: ${GRAPHQL_COMMENTS_FIRST}) {
            nodes {
              id
              databaseId
              body
              author { login }
              createdAt
              path
              line
              replyTo { id }
            }
          }
        }
      }
    }
  }
}" \
  -f owner="${OWNER}" \
  -f repo="${REPO}" \
  -F pr="${PR_NUMBER}")

THREAD_COUNT=$(echo "$THREADS_JSON" | jq '.data.repository.pullRequest.reviewThreads.nodes | length')
echo "Found ${THREAD_COUNT} review thread(s) total."

# ── 3. Post @jules to EACH unresolved thread ───────────────
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Step 3: Posting @jules to unresolved threads (reply to EACH)"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

POSTED=0
SKIPPED=0

# Iterate each thread
while IFS= read -r THREAD; do
  IS_RESOLVED=$(echo "$THREAD" | jq -r '.isResolved')
  IS_OUTDATED=$(echo "$THREAD" | jq -r '.isOutdated')
  THREAD_ID=$(echo "$THREAD" | jq -r '.id')

  COMMENTS=$(echo "$THREAD" | jq '.comments.nodes')
  COMMENT_COUNT=$(echo "$COMMENTS" | jq 'length')

  FIRST_COMMENT_ID=$(echo "$COMMENTS" | jq -r '.[0].databaseId')
  FIRST_BODY=$(echo "$COMMENTS" | jq -r '.[0].body' | head -c "${COMMENT_PREVIEW_LENGTH:-80}")
  PATH_FILE=$(echo "$COMMENTS" | jq -r '.[0].path // "unknown"')

  # Check whether @jules (Jules bot) already replied
  JULES_REPLIED=$(echo "$COMMENTS" | jq \
    --arg jules_user "${JULES_GITHUB_USER}" \
    '[.[] | select(.author.login == $jules_user)] | length')

  echo ""
  echo "Thread: ${THREAD_ID}"
  echo "  File: ${PATH_FILE}"
  echo "  Resolved: ${IS_RESOLVED} | Outdated: ${IS_OUTDATED}"
  echo "  Comments: ${COMMENT_COUNT} | Jules replied: ${JULES_REPLIED}"
  echo "  First comment: \"${FIRST_BODY}...\""

  # Skip if already resolved
  if [[ "$IS_RESOLVED" == "true" ]]; then
    echo "  ✅ Already resolved — skipping."
    SKIPPED=$((SKIPPED + 1))
    continue
  fi

  # Skip if @jules (google-labs-jules) already replied
  if [[ "$JULES_REPLIED" -gt 0 ]]; then
    echo "  ✅ @jules already replied — skipping."
    SKIPPED=$((SKIPPED + 1))
    continue
  fi

  # Post reply to this thread (matching PR #88 pattern)
  echo "  📝 Posting @jules comment as reply to comment ID ${FIRST_COMMENT_ID}..."

  # Remove leading slash for Windows/Git Bash compatibility
  API_ENDPOINT="repos/${OWNER}/${REPO}/pulls/${PR_NUMBER}/comments/${FIRST_COMMENT_ID}/replies"

  if gh api \
    --method POST \
    "$API_ENDPOINT" \
    -f body="${COMMENT_BODY}" \
    --silent 2>&1; then
    echo "  ✅ Posted successfully."
    POSTED=$((POSTED + 1))
  else
    echo "  ❌ Failed to post reply to comment ${FIRST_COMMENT_ID}."
    echo "  Error: Could not post to ${API_ENDPOINT}"
    echo "  Stopping execution due to failure."
    exit 1
  fi

done < <(echo "$THREADS_JSON" | jq -c '.data.repository.pullRequest.reviewThreads.nodes[]')

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Summary: ${POSTED} comment(s) posted, ${SKIPPED} skipped."
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# ── 3b. Check specific issue comments for missing replies ──────────
if [[ -n "${CHECK_COMMENT_IDS:-}" ]]; then
  echo ""
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  echo "Step 3b: Checking issue comments for missing replies"
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

  for CID in ${CHECK_COMMENT_IDS}; do
    echo "Checking comment ID ${CID}..."
    # Check if any reply exists by listing comments with in_reply_to_id = CID
    REPLY_COUNT=$(gh api "repos/${OWNER}/${REPO}/issues/${PR_NUMBER}/comments" \
      --jq "[.[] | select(.in_reply_to_id == ${CID})] | length" 2>/dev/null) || REPLY_COUNT=0
    # Ensure numeric
    if ! [[ "$REPLY_COUNT" =~ ^[0-9]+$ ]]; then
      REPLY_COUNT=0
    fi
    if [[ "$REPLY_COUNT" -eq 0 ]]; then
      echo "  No replies found. Posting @jules..."
      if gh api --method POST "repos/${OWNER}/${REPO}/issues/${PR_NUMBER}/comments/${CID}/replies" \
        -f body="${COMMENT_BODY}" --silent 2>&1; then
        echo "  ✅ Posted @jules to comment ${CID}."
        POSTED=$((POSTED + 1))
      else
        echo "  ❌ Failed to post to comment ${CID}."
      fi
    else
      echo "  ✅ Already has replies (${REPLY_COUNT}). Skipping."
    fi
  done
fi

# ── 4. Watch for Jules commits (optional) ─────────────────────
if [[ "$SKIP_WATCH" != "true" ]]; then
  echo ""
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  echo "Step 4: Watching PR for new commits (Ctrl+C to skip)"
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

  ELAPSED=0
  INITIAL_SHA=$(gh pr view "${PR_NUMBER}" --repo "${OWNER_REPO}" --json headRefOid -q '.headRefOid')
  echo "Current HEAD: ${INITIAL_SHA}"
  echo "Polling every ${WATCH_INTERVAL}s (max ${MAX_WAIT}s)..."

  while [[ $ELAPSED -lt $MAX_WAIT ]]; do
    sleep "${WATCH_INTERVAL}"
    ELAPSED=$((ELAPSED + WATCH_INTERVAL))
    CURRENT_SHA=$(gh pr view "${PR_NUMBER}" --repo "${OWNER_REPO}" --json headRefOid -q '.headRefOid' 2>/dev/null || echo "$INITIAL_SHA")

    if [[ "$CURRENT_SHA" != "$INITIAL_SHA" ]]; then
      echo ""
      echo "  🎉 New commit detected! New HEAD: ${CURRENT_SHA}"
      break
    fi
    echo "  [${ELAPSED}s] No new commits yet..."
  done
else
  echo ""
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  echo "Step 4: Skipping watch loop (SKIP_WATCH=true)"
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
fi

# ── 5. Final verification ─────────────────────────────────────
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Step 5: Final PR verification"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

echo ""
echo "── PR details ──"
gh pr view "${PR_NUMBER}" --repo "${OWNER_REPO}"

echo ""
echo "── Recent commits on branch ──"
gh pr view "${PR_NUMBER}" --repo "${OWNER_REPO}" --json commits \
  --jq ".commits[-${RECENT_COMMITS_COUNT}:] | .[] | \"  \(.oid[0:8]) \(.authors[0].name // \"unknown\") — \(.messageHeadline)\""

echo ""
echo "── Open review threads remaining ──"
gh api graphql -f query="query(\$owner: String!, \$repo: String!, \$pr: Int!) {
  repository(owner: \$owner, name: \$repo) {
    pullRequest(number: \$pr) {
      reviewThreads(first: ${GRAPHQL_THREADS_FIRST}) {
        nodes { isResolved isOutdated }
      }
    }
  }
}" \
  -f owner="${OWNER}" \
  -f repo="${REPO}" \
  -F pr="${PR_NUMBER}" \
  --jq '.data.repository.pullRequest.reviewThreads.nodes | map(select(.isResolved == false)) | length | "  Open (unresolved) threads: \(.)"'

echo ""
echo "── CI check runs ──"
gh pr checks "${PR_NUMBER}" --repo "${OWNER_REPO}" 2>/dev/null || echo "  No check runs found."

echo ""
echo "✅ Done!"
