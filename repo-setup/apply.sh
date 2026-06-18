#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RULESETS_DIR="${SCRIPT_DIR}/branch-rulesets"

# Rulesets applied unconditionally (without --profile).
DEFAULT_RULESETS=("main-protection")

usage() {
  cat >&2 <<EOF
Usage: $(basename "$0") <owner>/<repo> [--template <owner>/<repo>] [--profile <name>]... [--dry-run]

Apply repo-setup GitHub repository settings to the target repository.
Specify --profile multiple times to layer optional rulesets on top of the
default ones. Each ruleset JSON lives at branch-rulesets/<name>.json and
may declare one or more rulesets that are upserted in order.

With --template, the repository is created from the specified Template
Repository (must be marked as a template on GitHub). Only used when the
target repository does not yet exist.

With --dry-run, no API write is performed. General settings show an actual
diff against the live repository; other steps print what would happen.

Requires the gh CLI to be authenticated with the 'repo' scope.
EOF
  exit 1
}

TARGET=""
TEMPLATE=""
PROFILES=()
DRY_RUN=false

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h | --help)
      usage
      ;;
    --dry-run)
      DRY_RUN=true
      shift
      ;;
    --template)
      [[ $# -ge 2 ]] || usage
      TEMPLATE="$2"
      shift 2
      ;;
    --template=*)
      TEMPLATE="${1#--template=}"
      shift
      ;;
    --profile)
      [[ $# -ge 2 ]] || usage
      PROFILES+=("$2")
      shift 2
      ;;
    --profile=*)
      PROFILES+=("${1#--profile=}")
      shift
      ;;
    --*)
      echo "Error: unknown option: $1" >&2
      exit 1
      ;;
    *)
      if [[ -z "$TARGET" ]]; then
        TARGET="$1"
        shift
      else
        echo "Error: unexpected argument: $1" >&2
        exit 1
      fi
      ;;
  esac
done

if [[ -z "$TARGET" ]]; then
  usage
fi

if ! [[ "$TARGET" =~ ^[A-Za-z0-9][A-Za-z0-9-]*/[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then
  echo "Error: invalid target format. Expected: <owner>/<repo>" >&2
  exit 1
fi

if [[ -n "$TEMPLATE" ]] && ! [[ "$TEMPLATE" =~ ^[A-Za-z0-9][A-Za-z0-9-]*/[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then
  echo "Error: invalid template format. Expected: <owner>/<repo>" >&2
  exit 1
fi

for profile in ${PROFILES[@]+"${PROFILES[@]}"}; do
  if ! [[ "$profile" =~ ^[A-Za-z0-9][A-Za-z0-9_-]*$ ]]; then
    echo "Error: invalid profile name: $profile" >&2
    exit 1
  fi
  if [[ ! -f "${RULESETS_DIR}/${profile}.json" ]]; then
    echo "Error: ruleset not found: branch-rulesets/${profile}.json" >&2
    exit 1
  fi
done

check_rulesets_api_access() {
  local response
  if response="$(gh api "repos/${TARGET}/rulesets" 2>&1)"; then
    return 0
  fi
  if echo "$response" | grep -q "Upgrade to GitHub Pro"; then
    cat >&2 <<EOF
Error: Rulesets API is not available for ${TARGET}.
       GitHub Free does not support rulesets on private repositories.
       Either upgrade to GitHub Pro or make ${TARGET} public.
EOF
  else
    echo "Error: failed to query rulesets API:" >&2
    echo "$response" >&2
  fi
  exit 1
}

upsert_ruleset() {
  local name="$1"
  local json="$2"
  local existing_id
  existing_id="$(gh api "repos/${TARGET}/rulesets" | jq -r --arg name "$name" '.[] | select(.name == $name) | .id')"

  if $DRY_RUN; then
    if [[ -z "$existing_id" ]]; then
      echo "    (would create: $name)"
    else
      echo "    (would update: $name, id=${existing_id})"
    fi
    return
  fi

  if [[ -z "$existing_id" ]]; then
    printf '%s' "$json" | gh api -X POST "repos/${TARGET}/rulesets" --input - >/dev/null
    echo "    (created: $name)"
  else
    printf '%s' "$json" | gh api -X PUT "repos/${TARGET}/rulesets/${existing_id}" --input - >/dev/null
    echo "    (updated: $name, id=${existing_id})"
  fi
}

apply_rulesets_in_file() {
  local file="$1"
  local label="$2"
  local repo_exists="${3:-false}"
  local count
  count="$(jq '.rulesets | length' "$file")"
  if [[ "$count" -eq 0 ]]; then
    echo "    ${label}: (no rulesets defined)"
    return
  fi
  local i rs_json rs_name
  for i in $(seq 0 $((count - 1))); do
    rs_json="$(jq -c ".rulesets[$i]" "$file")"
    rs_name="$(jq -r ".rulesets[$i].name" "$file")"
    if [[ "$repo_exists" == "true" ]]; then
      upsert_ruleset "$rs_name" "$rs_json"
    else
      echo "    (would create: ${rs_name} after repo creation)"
    fi
  done
}

echo "==> Applying repo-setup to: ${TARGET}"
if $DRY_RUN; then
  echo "    DRY-RUN MODE (no API writes)"
fi
if [[ ${#PROFILES[@]} -gt 0 ]]; then
  echo "    profiles: ${PROFILES[*]}"
fi

REPO_EXISTS=false
echo "--> 1/6 Ensure repository exists"
if gh api "repos/${TARGET}" >/dev/null 2>&1; then
  REPO_EXISTS=true
  echo "    (already exists)"
  if [[ -n "$TEMPLATE" ]]; then
    echo "    Warning: --template ignored because the repository already exists" >&2
  fi
else
  if $DRY_RUN; then
    if [[ -n "$TEMPLATE" ]]; then
      echo "    (would create from template: ${TEMPLATE} -> ${TARGET})"
    else
      echo "    (would create: ${TARGET})"
    fi
  else
    OWNER="${TARGET%%/*}"
    REPO="${TARGET##*/}"
    if [[ -n "$TEMPLATE" ]]; then
      gh api -X POST "repos/${TEMPLATE}/generate" \
        -f "owner=${OWNER}" \
        -f "name=${REPO}" \
        -F private=false >/dev/null
      echo "    (created from template: ${TEMPLATE})"
    else
      CURRENT_USER="$(gh api user --jq .login)"
      if [[ "$OWNER" == "$CURRENT_USER" ]]; then
        gh api -X POST user/repos -f "name=${REPO}" -f "visibility=public" -F auto_init=true >/dev/null
      else
        gh api -X POST "orgs/${OWNER}/repos" -f "name=${REPO}" -f "visibility=public" -F auto_init=true >/dev/null
      fi
      echo "    (created)"
    fi
    REPO_EXISTS=true
  fi
fi

echo "--> 2/6 General settings"
if $DRY_RUN; then
  if $REPO_EXISTS; then
    DESIRED_JSON="$(jq -S . "${SCRIPT_DIR}/settings.json")"
    CURRENT_FILTERED="$(gh api "repos/${TARGET}" | jq -S --argjson desired "$DESIRED_JSON" '
      def fill_from($src):
        if type == "object" then
          to_entries
          | map(
              ($src[.key]) as $child
              | .value = (.value | fill_from($child))
            )
          | from_entries
        else
          $src
        end;
      . as $repo | $desired | fill_from($repo)
    ')"
    if [[ "$CURRENT_FILTERED" == "$DESIRED_JSON" ]]; then
      echo "    (no diff)"
    else
      diff -u <(echo "$CURRENT_FILTERED") <(echo "$DESIRED_JSON") | sed 's/^/    /' || true
    fi
  else
    echo "    (would PATCH settings.json after repo creation)"
  fi
else
  gh api -X PATCH "repos/${TARGET}" --input "${SCRIPT_DIR}/settings.json" >/dev/null
fi

echo "--> 3/6 Dependabot alerts"
if $DRY_RUN; then
  echo "    (would PUT /repos/${TARGET}/vulnerability-alerts)"
else
  gh api -X PUT "repos/${TARGET}/vulnerability-alerts" >/dev/null
fi

echo "--> 4/6 Dependabot security updates"
if $DRY_RUN; then
  echo "    (would PUT /repos/${TARGET}/automated-security-fixes)"
else
  gh api -X PUT "repos/${TARGET}/automated-security-fixes" >/dev/null
fi

echo "--> 5/6 Actions permissions"
if $DRY_RUN; then
  echo "    (would PUT /repos/${TARGET}/actions/permissions with actions.json)"
else
  gh api -X PUT "repos/${TARGET}/actions/permissions" --input "${SCRIPT_DIR}/actions.json" >/dev/null
fi

SELECTED_RULESETS=("${DEFAULT_RULESETS[@]}")
for profile in ${PROFILES[@]+"${PROFILES[@]}"}; do
  duplicate=false
  for existing in "${SELECTED_RULESETS[@]}"; do
    if [[ "$existing" == "$profile" ]]; then
      duplicate=true
      break
    fi
  done
  $duplicate || SELECTED_RULESETS+=("$profile")
done

echo "--> 6/6 Rulesets"
if $REPO_EXISTS; then
  check_rulesets_api_access
fi
for name in "${SELECTED_RULESETS[@]}"; do
  apply_rulesets_in_file "${RULESETS_DIR}/${name}.json" "$name" "$REPO_EXISTS"
done

echo "==> Done."
