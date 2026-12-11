#!/usr/bin/env bash
#
# check_ledger.sh - 5-phase CI quality gate for the payment ledger repository.
# Usage: ./scripts/check_ledger.sh

failures=0

fail() {
    echo "[FAIL] $*"
    failures=$((failures + 1))
}

pass() {
    echo "[PASS] $*"
}

# --- Phase 1: repository structure -------------------------------------------
check_structure() {
    echo "== Phase 1: Repository structure =="

    local dir
    for dir in batches scripts tests/sample_batches; do
        if [[ -d "$dir" ]]; then
            pass "directory exists: $dir"
        else
            fail "missing directory: $dir"
        fi
    done

    if [[ -f tests/expected_output.txt ]]; then
        pass "file exists: tests/expected_output.txt"
    else
        fail "missing file: tests/expected_output.txt"
    fi
}

# --- Phase 2: script hygiene and syntax --------------------------------------
check_scripts() {
    echo "== Phase 2: Script hygiene & syntax =="

    local script first_line found=0
    for script in scripts/*.sh; do
        if [[ ! -e "$script" ]]; then
            continue
        fi
        found=1

        first_line="$(head -n 1 "$script")"
        if [[ "$first_line" == "#!/usr/bin/env bash" || "$first_line" == "#!/bin/bash" ]]; then
            pass "shebang ok: $script"
        else
            fail "missing or wrong shebang: $script"
        fi

        if [[ -x "$script" ]]; then
            pass "executable: $script"
        else
            fail "not executable: $script"
        fi

        if bash -n "$script" 2>/dev/null; then
            pass "syntax ok: $script"
        else
            fail "syntax error: $script"
        fi
    done

    if (( found == 0 )); then
        fail "no shell scripts found in scripts/"
    fi
}

# --- Phase 3: secret scan -----------------------------------------------------
check_secrets() {
    echo "== Phase 3: Secret scan =="

    local hits
    hits="$(grep -rnE --exclude="check_ledger.sh" 'CARD_NUMBER=|CVV=|SECRET_KEY=' batches/ scripts/ 2>/dev/null)"

    if [[ -n "$hits" ]]; then
        echo "$hits"
        fail "hardcoded secret pattern found in batches/ or scripts/"
    else
        pass "no hardcoded secret patterns found"
    fi
}

# --- Phase 4: CSV schema validation -------------------------------------------
check_batches() {
    echo "== Phase 4: CSV schema validation =="

    local filepath tx_id category status amount extra line_no found=0
    for filepath in batches/*.csv; do
        if [[ ! -e "$filepath" ]]; then
            continue
        fi
        found=1

        if [[ -s "$filepath" ]]; then
            pass "non-empty file: $filepath"
        else
            fail "empty CSV file: $filepath"
        fi

        line_no=0
        while IFS=, read -r tx_id category status amount extra; do
            line_no=$((line_no + 1))

            if [[ -z "$tx_id" || -z "$category" || -n "$extra" ]]; then
                fail "$filepath line $line_no: expected exactly 4 columns"
                continue
            fi

            if [[ ! "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]]; then
                fail "$filepath line $line_no: invalid status '$status'"
            fi

            if [[ ! "$amount" =~ ^[0-9]+$ ]]; then
                fail "$filepath line $line_no: invalid amount '$amount'"
            fi
        done < "$filepath"
    done

    if (( found == 0 )); then
        fail "no CSV files found in batches/"
    fi
}

# --- Phase 5: automated functional test ---------------------------------------
check_functional_test() {
    echo "== Phase 5: Automated functional test =="

    local diff_output
    diff_output="$(diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt)"

    if [[ -z "$diff_output" ]]; then
        pass "generated report matches tests/expected_output.txt"
    else
        echo "$diff_output"
        fail "generated report does not match tests/expected_output.txt"
    fi
}

check_structure
check_scripts
check_secrets
check_batches
check_functional_test
echo ""
if (( failures == 0 )); then
    echo "RESULT: ALL CHECKS PASSED!"
    exit 0
else
    echo "RESULT: $failures CHECK(S) FAILED!" >&2
    exit 1
fi
