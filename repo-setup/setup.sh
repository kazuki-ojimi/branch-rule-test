#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APPLY="${SCRIPT_DIR}/apply.sh"

if [[ ! -x "$APPLY" ]]; then
  echo "Error: apply.sh not found or not executable: $APPLY" >&2
  exit 1
fi

prompt_required() {
  # prompt_required <prompt> <var_name> <regex> <error_msg>
  local prompt="$1"
  local var_name="$2"
  local regex="$3"
  local err="$4"
  local value
  while true; do
    read -rp "$prompt" value || { echo; exit 130; }
    if [[ "$value" =~ $regex ]]; then
      printf -v "$var_name" '%s' "$value"
      return
    fi
    echo "  ! $err" >&2
  done
}

prompt_yes_no() {
  # prompt_yes_no <prompt> <default: y|n>
  local prompt="$1"
  local default="$2"
  local hint="[y/N]"
  [[ "$default" == "y" ]] && hint="[Y/n]"
  local ans
  read -rp "$prompt $hint " ans || { echo; exit 130; }
  ans="${ans:-$default}"
  [[ "$ans" =~ ^[Yy]$ ]]
}

select_one() {
  # select_one <var_name> <prompt> <option1> [option2 ...]
  # Sets var_name to the chosen option, or empty string if user skips.
  local var_name="$1"
  local prompt="$2"
  shift 2
  local options=("$@")
  local i
  for i in "${!options[@]}"; do
    printf "  [%d] %s\n" "$((i + 1))" "${options[i]}"
  done
  echo "  [0] (skip)"
  local num
  while true; do
    read -rp "$prompt" num || { echo; exit 130; }
    num="${num:-0}"
    if [[ "$num" =~ ^[0-9]+$ ]] && ((num >= 0 && num <= ${#options[@]})); then
      if ((num == 0)); then
        printf -v "$var_name" '%s' ""
      else
        printf -v "$var_name" '%s' "${options[$((num - 1))]}"
      fi
      return
    fi
    echo "  ! invalid number" >&2
  done
}

select_many() {
  # select_many <array_name> <prompt> <option1> [option2 ...]
  # Populates the named array with chosen options.
  local arr_name="$1"
  local prompt="$2"
  shift 2
  local options=("$@")
  local i
  for i in "${!options[@]}"; do
    printf "  [%d] %s\n" "$((i + 1))" "${options[i]}"
  done
  local input nums chosen=()
  while true; do
    read -rp "$prompt" input || { echo; exit 130; }
    if [[ -z "$input" ]]; then
      eval "$arr_name=()"
      return
    fi
    read -ra nums <<<"$input"
    chosen=()
    local ok=true
    for num in "${nums[@]}"; do
      if [[ "$num" =~ ^[0-9]+$ ]] && ((num >= 1 && num <= ${#options[@]})); then
        chosen+=("${options[$((num - 1))]}")
      else
        echo "  ! invalid number: $num" >&2
        ok=false
        break
      fi
    done
    if $ok; then
      if [[ ${#chosen[@]} -eq 0 ]]; then
        eval "$arr_name=()"
      else
        eval "$arr_name=(\"\${chosen[@]}\")"
      fi
      return
    fi
  done
}

echo "==> repo-setup interactive setup"
echo ""

prompt_required \
  "Target repository (owner/repo): " \
  TARGET \
  '^[A-Za-z0-9][A-Za-z0-9-]*/[A-Za-z0-9][A-Za-z0-9._-]*$' \
  "Invalid format. Expected: owner/repo"

REPO_EXISTS=false
if gh api "repos/${TARGET}" >/dev/null 2>&1; then
  REPO_EXISTS=true
  echo "  -> exists (settings will be updated)"
else
  echo "  -> does not exist (will be created)"
fi
echo ""

TEMPLATE=""
if ! $REPO_EXISTS; then
  if prompt_yes_no "Create from a Template Repository?" n; then
    echo "  Fetching templates owned by you..."
    TEMPLATES=()
    while IFS= read -r line; do
      [[ -n "$line" ]] && TEMPLATES+=("$line")
    done < <(gh api 'user/repos?per_page=100' --paginate --jq '.[] | select(.is_template) | .full_name' 2>/dev/null || true)
    if [[ ${#TEMPLATES[@]} -eq 0 ]]; then
      echo "  ! no template repositories found in your account"
    else
      select_one TEMPLATE "  Select template number [0=skip]: " "${TEMPLATES[@]}"
      if [[ -n "$TEMPLATE" ]]; then
        echo "  -> template: $TEMPLATE"
      fi
    fi
    echo ""
  fi
fi

# Source of truth is apply.sh; pull the DEFAULT_RULESETS declaration from there.
DEFAULT_RULESETS=()
eval "$(grep '^DEFAULT_RULESETS=' "$APPLY" | head -n1)"

is_default() {
  local name="$1"
  local d
  for d in "${DEFAULT_RULESETS[@]}"; do
    [[ "$d" == "$name" ]] && return 0
  done
  return 1
}

ALL_RULESETS=()
while IFS= read -r line; do
  [[ -n "$line" ]] && ALL_RULESETS+=("$line")
done < <(find "${SCRIPT_DIR}/branch-rulesets" -maxdepth 1 -name '*.json' -exec basename {} .json \; 2>/dev/null | sort)

OPTIONAL_AVAILABLE=()
for name in ${ALL_RULESETS[@]+"${ALL_RULESETS[@]}"}; do
  is_default "$name" || OPTIONAL_AVAILABLE+=("$name")
done

echo "Always applied: ${DEFAULT_RULESETS[*]}"
echo ""

SELECTED_OPTIONAL=()
if [[ ${#OPTIONAL_AVAILABLE[@]} -gt 0 ]]; then
  echo "Optional rulesets:"
  select_many SELECTED_OPTIONAL "  Select numbers (space-separated, empty=skip): " "${OPTIONAL_AVAILABLE[@]}"
  if [[ ${#SELECTED_OPTIONAL[@]} -gt 0 ]]; then
    echo "  -> optional rulesets: ${SELECTED_OPTIONAL[*]}"
  fi
  echo ""
else
  echo "  (no optional rulesets beyond the defaults)"
  echo ""
fi

CMD=("$APPLY" "$TARGET")
[[ -n "$TEMPLATE" ]] && CMD+=("--template" "$TEMPLATE")
for p in ${SELECTED_OPTIONAL[@]+"${SELECTED_OPTIONAL[@]}"}; do
  CMD+=("--profile" "$p")
done

echo "==> Planned command:"
printf "    "
printf '%q ' "${CMD[@]}"
echo
echo ""

if prompt_yes_no "Run --dry-run first?" y; then
  echo ""
  "${CMD[@]}" --dry-run
  echo ""
fi

if prompt_yes_no "Apply now?" n; then
  echo ""
  "${CMD[@]}"
else
  echo "Aborted (no API writes performed)."
fi
