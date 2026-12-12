#!/bin/bash
#
# Starts the fake CSAF server in the background.
# All of its output (stdout and stderr, including request logs) goes to a log
# file instead of the terminal, so it does not clutter the output of whatever
# runs afterwards. Set FAKE_CSAF_LOG_FILE to use a different log file.

set -e

cd "$(git rev-parse --show-toplevel)"

pid_file="/tmp/fake_csaf_provider.pid"
log_file="${FAKE_CSAF_LOG_FILE:-/tmp/fake_csaf_provider.log}"
port="${FAKE_CSAF_PORT:-34443}"
startup_timeout_seconds=15

if [ -f "$pid_file" ]; then
    ./scripts/stop.sh
fi

venv_py=$(./scripts/get_python_cmd.sh)

PYTHONUNBUFFERED=1 nohup "$venv_py" -m fake_csaf_provider.main </dev/null >"$log_file" 2>&1 &
pid=$!
echo "$pid" > "$pid_file"
echo "Started fake CSAF server with PID $pid, logging to $log_file"

# Wait until the server accepts connections, or report if it died.
for ((i = 0; i < startup_timeout_seconds * 10; i++)); do
    if ! kill -0 "$pid" 2>/dev/null; then
        rm -f "$pid_file"
        echo "ERROR: Fake CSAF server failed to start. Output from $log_file:" >&2
        cat "$log_file" >&2
        exit 1
    fi
    if (exec 3<>"/dev/tcp/127.0.0.1/$port") 2>/dev/null; then
        exit 0
    fi
    sleep 0.1
done

echo "ERROR: Fake CSAF server did not accept connections on port $port within ${startup_timeout_seconds}s. See $log_file" >&2
./scripts/stop.sh >&2
exit 1
