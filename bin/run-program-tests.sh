#!/usr/bin/env bash

# Synopsis:
# Test bin/run-program.sh by running the programs in test/program with a
# stand-in for the caller on the other end of the two named pipes.

# Output:
# One line per test, and the differences for each test that fails.

# Example:
# ./bin/run-program-tests.sh

exit_code=0

# Answers each call with the next argument, or "ok" once they run out.
answer() {
    while IFS= read -r line <&3; do
        echo "${line}" >> "${work_dir}/received"
        case "${line}" in @*) continue ;; esac
        printf '%b\n' "${1:-ok}" >&4
        [ $# -gt 0 ] && shift
    done
}

# Runs the program and compares the calls, the output and the exit code.
check() {
    name="$1"
    program_dir=$(realpath "test/program/$2")
    expected_calls=$(printf '%b' "$3")
    expected_output="$4"
    expected_exit_code="$5"
    shift 5
    work_dir=$(mktemp -d)
    mkfifo "${work_dir}/calls" "${work_dir}/replies"

    # The program opens the calls pipe again for each call, so this end stays
    # open for reading and writing until the program has ended.
    exec 3<> "${work_dir}/calls" 4<> "${work_dir}/replies"
    answer "$@" &
    answer_pid=$!

    INTEROP_CALLS="${work_dir}/calls" INTEROP_REPLIES="${work_dir}/replies" \
        bin/run-program.sh "${program_dir}" > "${work_dir}/output" 2>&1
    actual_exit_code=$?

    kill "${answer_pid}"
    wait "${answer_pid}" 2> /dev/null
    exec 3<&- 4>&-
    calls=$(cat "${work_dir}/received")
    output=$(cat "${work_dir}/output")

    if [ "${calls}" = "${expected_calls}" ] && [ "${output}" = "${expected_output}" ] && [ "${actual_exit_code}" = "${expected_exit_code}" ]; then
        echo "${name}: passed"
    else
        echo "${name}: failed"
        echo "calls: expected '${expected_calls}', got '${calls}'"
        echo "output: expected '${expected_output}', got '${output}'"
        echo "exit code: expected ${expected_exit_code}, got ${actual_exit_code}"
        exit_code=1
    fi
}

launched='@launched\ttests.results_per_test\ttests.task_ids\tprograms.stdout\tprograms.structured_errors'

check "calls carry their lines and replies reach the program" maze \
    "${launched}"'\nprogram_started\t0\nmove\t5\ncan_move\t6\nturn_left\t7' "finished" 3 \
    'ok' 'ok' 'ok\ttrue' 'ok'

check "a false reply takes the other branch" maze \
    "${launched}"'\nprogram_started\t0\nmove\t5\ncan_move\t6\nturn_right\t9' "finished" 3 \
    'ok' 'ok' 'ok\tfalse' 'ok'

check "an error reply stops the program with exit code 1" maze \
    "${launched}"'\nprogram_started\t0\nmove\t5' "" 1 \
    'ok' 'error\tYou walked into a wall'

check "a done reply stops the program with exit code 0" maze \
    "${launched}"'\nprogram_started\t0\nmove\t5' "" 0 \
    'ok' 'done'

check "a syntax error is sent with its line, and nothing runs" syntax-error \
    "${launched}"'\nprogram_started\t0\n@error_raised\tsyntax\t6\tsyntax/invalid\tinvalid integer at 12abc\tfile\tmain.red' \
    "*** Syntax Error: (line 6) invalid integer at 12abc" 1

check "a missing header is a syntax error on line 1" no-header \
    "${launched}"'\nprogram_started\t0\n@error_raised\tsyntax\t1\tsyntax/no-header\tscript is missing a Red header: main.red\tfile\tmain.red' \
    "*** Syntax Error: script is missing a Red header: main.red" 1

check "a runtime error is sent with its line and type" runtime-error \
    "${launched}"'\nprogram_started\t0\nmove\t10\n@error_raised\truntime\t6\tmath/zero-divide\tattempt to divide by zero\tfile\tmain.red\n@error_frame_added\t6\tmain.red\t' \
    "$(printf '*** Math Error: attempt to divide by zero\n*** Where: /\n*** Near : steps / turns\n*** Line : 6')" 1

exit ${exit_code}
