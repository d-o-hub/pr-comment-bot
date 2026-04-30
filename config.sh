#!/usr/bin/env bash
# ============================================================
# config.sh - Configuration file for address-pr-comments.sh
# ============================================================

# ── Jules Configuration ──────────────────────────────────
export JULES_HANDLE="@jules"
export COMMENT_BODY="${JULES_HANDLE} address feedback, git commit, git push, verify with gh cli the changes in the pr"
export JULES_GITHUB_USER="google-labs-jules"

# ── GraphQL Pagination ───────────────────────────────────
export GRAPHQL_THREADS_FIRST=50
export GRAPHQL_COMMENTS_FIRST=20

# ── Watch/Polling Configuration ─────────────────────────────
export WATCH_INTERVAL=0
export MAX_WAIT=0
export SKIP_WATCH=true

# ── Display Configuration ────────────────────────────────────
export COMMENT_PREVIEW_LENGTH=80
export RECENT_COMMITS_COUNT=5

# ── Output Configuration ─────────────────────────────────────
export COLOR_OUTPUT=true
export LOG_DIR="./logs"

# ── Issue Comment Reply Check ─────────────────────────────
# Comment IDs to check for replies (space-separated)
# If no reply exists, post @jules as a reply
# export CHECK_COMMENT_IDS="4349431998"
