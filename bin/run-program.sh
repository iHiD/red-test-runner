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
    printf '@launched\ttests.results_per_test\ttests.task_ids\tprograms.stdout\n' >&9
fi

cd "$1" || exit 1

exec /usr/local/bin/red run.red < "${INTEROP_REPLIES}"
