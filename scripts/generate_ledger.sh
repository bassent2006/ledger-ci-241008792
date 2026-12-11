#!/usr/bin/env bash
#
# generate_ledger.sh - build a Markdown audit report from a directory of CSV batches.
# Usage: ./scripts/generate_ledger.sh [target_dir]      (default target_dir: batches)

target_dir="${1:-batches}"
maintainer_id="241008792"
high_value_limit=600

# --- Validate the target directory -------------------------------------------
if [[ ! -d "$target_dir" ]]; then
    echo "ERROR: target directory '$target_dir' does not exist." >&2
    exit 1
fi

csv_files=("$target_dir"/*.csv)

if [[ ! -e "${csv_files[0]}" ]]; then
    echo "ERROR: no .csv files found in '$target_dir'." >&2
    exit 1
fi

# --- Accumulators -------------------------------------------------------------
declare -A cat_tx=()
declare -A cat_approved=()
declare -A cat_issues=()

total_tx=0
approved_volume=0
total_issues=0
high_value_tx=0

# --- Read every CSV file, line by line ---------------------------------------
for filepath in "${csv_files[@]}"; do
    while IFS=, read -r tx_id category status amount; do
        [[ -z "$tx_id" ]] && continue

        total_tx=$((total_tx + 1))
        cat_tx["$category"]=$(( ${cat_tx["$category"]:-0} + 1 ))

        if [[ "$status" == "APPROVED" ]]; then
            approved_volume=$((approved_volume + amount))
            cat_approved["$category"]=$(( ${cat_approved["$category"]:-0} + amount ))
        fi

        if [[ "$status" == "FLAGGED" || "$status" == "DECLINED" ]]; then
            total_issues=$((total_issues + 1))
            cat_issues["$category"]=$(( ${cat_issues["$category"]:-0} + 1 ))
        fi

        if (( amount > high_value_limit )); then
            high_value_tx=$((high_value_tx + 1))
        fi
    done < "$filepath"
done

# --- Emit the Markdown report -------------------------------------------------
echo "# Payment Ledger Audit Report"
echo "-Maintainer ID: ${maintainer_id}"
echo "-Total Transactions: ${total_tx}"
echo "-Approved Volume: \$${approved_volume}"
echo "-Flagged or Declined: ${total_issues}"
echo "-High-Value Transactions (>${high_value_limit}): ${high_value_tx}"
echo ""
echo "## Breakdown by Category"

for category in "${!cat_tx[@]}"; do
    tx_count="${cat_tx[$category]}"
    approved="${cat_approved[$category]:-0}"
    issues="${cat_issues[$category]:-0}"

    if (( issues > 0 )); then
        flag="[REVIEW]"
    else
        flag="[CLEAR]"
    fi

    echo "-${category}: ${tx_count} transactions (\$${approved} approved, ${issues} issues) ${flag}"
done | sort
CARD_NUMBER=4111-2222-3333-4444
