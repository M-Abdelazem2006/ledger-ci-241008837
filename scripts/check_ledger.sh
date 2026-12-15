#!/usr/bin/env bash

failures=0

check_structure() {
    local failed=0

    for dir in batches scripts tests/sample_batches; do
        if [[ ! -d "$dir" ]]; then
            echo "[FAIL] Missing directory: $dir"
            ((failed++))
        fi
    done

    if [[ ! -f tests/expected_output.txt ]]; then
        echo "[FAIL] Missing expected_output.txt"
        ((failed++))
    fi

    if (( failed == 0 )); then
        echo "[PASS] Structure"
    fi

    ((failures += failed))
}

check_scripts() {
    local failed=0

    for script in scripts/*.sh; do
        [[ -f "$script" ]] || continue

        local first_line
        first_line=$(head -n 1 "$script")

        if [[ "$first_line" != "#!/usr/bin/env bash" && "$first_line" != "#!/bin/bash" ]]; then
            echo "[FAIL] Invalid shebang: $script"
            ((failed++))
        fi

        if [[ ! -x "$script" ]]; then
            echo "[FAIL] Not executable: $script"
            ((failed++))
        fi

        if ! bash -n "$script"; then
            echo "[FAIL] Syntax error: $script"
            ((failed++))
        fi
    done

    if (( failed == 0 )); then
        echo "[PASS] Script hygiene and syntax"
    fi

    ((failures += failed))
}

check_secrets() {
    local failed=0

    if grep -rnE --exclude="check_ledger.sh" 'CARD_NUMBER=|CVV=|SECRET_KEY=' batches/ scripts/; then
        echo "[FAIL] Secret detected!"
        ((failed++))
    else
        echo "[PASS] Secret scan"
    fi

    ((failures += failed))
}

check_batches() {
    local failed=0

    for file in batches/*.csv; do
        if [[ ! -s "$file" ]]; then
            echo "[FAIL] Empty CSV: $file"
            ((failed++))
            continue
        fi

        while IFS=, read -r tx_id category status amount extra; do
            if [[ -z "$tx_id" || -z "$category" || -n "$extra" ]]; then
                echo "[FAIL] Invalid columns in $file"
                ((failed++))
                continue
            fi

            if [[ ! "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]]; then
                echo "[FAIL] Invalid status in $file: $status"
                ((failed++))
            fi

            if [[ ! "$amount" =~ ^[0-9]+$ ]]; then
                echo "[FAIL] Invalid amount in $file: $amount"
                ((failed++))
            fi

        done < "$file"
    done

    if (( failed == 0 )); then
        echo "[PASS] CSV schema validation"
    fi

    ((failures += failed))
}

check_functional_test() {
    if diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt; then
        echo "[PASS] Functional test"
    else
        echo "[FAIL] Functional test"
        ((failures++))
    fi
}

check_structure
check_scripts
check_secrets
check_batches
check_functional_test

if (( failures == 0 )); then
    echo "RESULT: ALL CHECKS PASSED!"
    exit 0
else
    echo "RESULT: $failures CHECK(S) FAILED!" >&2
    exit 1
fi
