# address-pr-comments.sh

Automatically addresses open, unanswered review threads in a GitHub PR by posting a `@jules` mention to trigger the Jules AI agent.

## Features

- **Cross-platform**: Works on Windows (Git Bash), macOS, Linux, and GitHub Codespaces
- Fetches all review threads via GitHub GraphQL API (up to 50 threads per page)
- Automatically skips:
  - Resolved threads
  - Threads where `google-labs-jules` already replied
  - Threads where you already mentioned `@jules`
- Posts standardized `@jules address feedback, git commit, git push, verify with gh cli the changes in the pr` comment
- Optional watch loop for Jules' commits (polls every 30s for up to 10 minutes)
- Final verification with PR details, recent commits, open threads, and CI status

## Prerequisites

| Dependency | Purpose | Installation |
|------------|---------|--------------|
| GitHub CLI (`gh`) | GitHub API access | https://cli.github.com/ |
| `jq` | JSON processing | https://stedolan.github.io/jq/ |
| Bash | Script execution | Git Bash (Windows), default (macOS/Linux/Codespaces) |

## Installation

1. Download the script:
   ```bash
   curl -O https://raw.githubusercontent.com/your-repo/address-pr-comments.sh
   # or clone the repository
   ```

2. Make it executable (macOS/Linux/Codespaces):
   ```bash
   chmod +x address-pr-comments.sh
   ```

## Usage

### Windows (Git Bash)
```bash
bash address-pr-comments.sh d-o-hub/github-template-ai-agents 244
```

### macOS/Linux/Codespaces
```bash
./address-pr-comments.sh d-o-hub/github-template-ai-agents 244
```

### Command Line Arguments
- `$1`: Owner/repository (e.g., `d-o-hub/github-template-ai-agents`)
- `$2`: PR number (e.g., `244`)

## Workflow Steps

1. **Authentication Check**: Verifies `gh` CLI is authenticated, prompts to switch accounts if needed
2. **Fetch Threads**: Retrieves all review threads via GraphQL
3. **Process Threads**: Posts `@jules` comments to unresolved, unreplied threads
4. **Watch for Commits**: Polls PR for new commits (Ctrl+C to skip)
5. **Final Verification**: Shows PR status, commits, open threads, and CI checks

## Running Tests

Tests use [Bats](https://github.com/bats-core/bats-core) (Bash Automated Testing System):

```bash
# Install Bats
brew install bats-core          # macOS
sudo apt install bats           # Linux
pip install bats                # Alternative

# Run tests
bats tests/
```

## Evaluation

Run the evaluation script to verify behavior with mock data:

```bash
bash evals/run-eval.sh
```

## Cross-Platform Notes

- **Windows**: Requires Git Bash (not CMD/PowerShell) - download from https://git-scm.com/
- **macOS**: Compatible with default bash 3.2+ (avoids bash 4+ features like `${var,,}`)
- **Codespaces**: Works natively (Linux environment)
- **All platforms**: Authenticate with `gh auth login` before first use

## Example Output

```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Step 3: Processing threads — posting @jules where no reply yet
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

Thread: PR_kwDOOZugMc5qA2pB:r123456789
  File: src/utils.js
  Resolved: false | Outdated: false
  Comments: 1 | Jules replied: 0
  First comment: "Consider using a literal instead of regex..."
  📝 Posting @jules comment as reply to comment ID 12345...
  ✅ Posted successfully.

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Summary: 3 comment(s) posted, 3 skipped.
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

## License

MIT License - feel free to modify and distribute.
