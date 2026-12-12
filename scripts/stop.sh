#!/bin/bash

pid_file="/tmp/fake_csaf_provider.pid"
stop_timeout_seconds=10

if [ ! -f "$pid_file" ]; then
    echo "No PID file found. The fake CSAF server is probably not running."
    exit 0
fi

pid=$(cat "$pid_file")
rm -f "$pid_file"

# Only signal the process if it still is the fake CSAF server; the PID may have
# been reused if the server died in the meantime.
if ! ps -p "$pid" -o args= 2>/dev/null | grep -q "fake_csaf_provider.main"; then
    echo "Fake CSAF server with PID $pid is not running."
    exit 0
fi

echo "Stopping fake CSAF server with PID $pid..."
kill "$pid" 2>/dev/null
for ((i = 0; i < stop_timeout_seconds * 10; i++)); do
    if ! kill -0 "$pid" 2>/dev/null; then
        echo "Fake CSAF server stopped."
        exit 0
    fi
    sleep 0.1
done

echo "Fake CSAF server did not stop within ${stop_timeout_seconds}s, killing it."
kill -9 "$pid" 2>/dev/null
echo "Fake CSAF server stopped."
