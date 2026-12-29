#!/usr/bin/env sh

# Synopsis:
# Run a program once.
# The caller sets INTEROP_CALLS and INTEROP_REPLIES to the paths of two named
# pipes. The program's library writes its calls to the first. Red can't read
# from a named pipe, so the replies reach the program on its stdin.

# Arguments:
# $1: path to the folder that holds run.red

# Output:
# The program's stdout and stderr. Exits with the program's exit code.

# Example:
# ./bin/run-program.sh path/to/program/folder/

if [ -z "$1" ]; then
    echo "usage: ./bin/run-program.sh path/to/program/folder/"
    exit 1
fi

# The program inherits this open end of the calls pipe, so a caller that reads
# the pipe until it closes also reads the program's calls.
if [ -n "${INTEROP_CALLS:-}" ]; then
    exec 9> "${INTEROP_CALLS}"
    printf '@launched\ttests.results_per_test\ttests.task_ids\tprograms.stdout\tprograms.executed_lines\tprograms.structured_errors\tprograms.stdout_per_line\n' >&9
fi

program_support=$(cd "$(dirname "$0")/../program" && pwd)

cd "$1" || exit 1

# The world's interop layer loads these scripts before main.red.
# lines.red sends each line of main.red as it runs, with the values it sets.
# errors.red sends the error that stops the program, with its line, its type and where it happened.
# stdout.red sends what the program prints, with the line that printed it.
export INTEROP_SCRIPTS="${program_support}/lines.red ${program_support}/errors.red ${program_support}/stdout.red"

exec /usr/local/bin/red run.red < "${INTEROP_REPLIES}"
