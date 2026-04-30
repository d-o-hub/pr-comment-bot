#!/usr/bin/env bats

setup() {
  SCRIPT_PATH="$BATS_TEST_DIRNAME/../address-pr-comments.sh"
}

@test "Script displays usage when no arguments provided" {
  run bash "$SCRIPT_PATH"
  [ "$status" -eq 1 ]
  [[ "$output" =~ "Usage:" ]]
}

@test "Script displays usage when only owner/repo provided" {
  run bash "$SCRIPT_PATH" "d-o-hub/test"
  [ "$status" -eq 1 ]
  [[ "$output" =~ "Usage:" ]]
}

@test "Script has valid bash syntax" {
  run bash -n "$SCRIPT_PATH"
  [ "$status" -eq 0 ]
}

@test "Script checks for gh CLI dependency" {
  # Create a temporary PATH without gh
  export PATH="/usr/invalid:$PATH"
  run bash "$SCRIPT_PATH" "d-o-hub/test" "123"
  [ "$status" -eq 1 ]
  [[ "$output" =~ "gh (GitHub CLI) is not installed" ]]
}

@test "Script checks for jq dependency" {
  # Mock gh to be present but jq missing
  export PATH="$BATS_TEST_DIRNAME/mocks:$PATH"
  run bash "$SCRIPT_PATH" "d-o-hub/test" "123"
  [ "$status" -eq 1 ]
  [[ "$output" =~ "jq is not installed" ]]
}
