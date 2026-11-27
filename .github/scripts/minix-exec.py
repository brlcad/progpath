#!/usr/bin/env python3
"""Run CTest executables through the MINIX serial console."""

import errno
import os
from pathlib import Path
import re
import shlex
import socket
import sys
import time


BOOT_TIMEOUT_SECONDS = 180
TEST_TIMEOUT_SECONDS = 60
READ_SIZE = 4096


def connect_console(path, deadline):
    while time.monotonic() < deadline:
        console = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        try:
            console.connect(path)
            return console
        except OSError as error:
            console.close()
            if error.errno not in (errno.ENOENT, errno.ECONNREFUSED):
                raise
            time.sleep(0.1)
    raise TimeoutError("serial console did not become available")


def receive_until(console, pattern, deadline, pending=b""):
    while True:
        match = re.search(pattern, pending)
        if match:
            return match, pending[match.end():]
        remaining = deadline - time.monotonic()
        if remaining <= 0:
            raise TimeoutError("guest did not report completion")
        console.settimeout(remaining)
        chunk = console.recv(READ_SIZE)
        if not chunk:
            raise RuntimeError("serial console disconnected before completion")
        # Keep diagnostics visible even when the guest stalls or crashes.
        sys.stdout.buffer.write(chunk)
        sys.stdout.buffer.flush()
        # Earlier output is already streamed; only marker-sized overlap is needed.
        pending = (pending + chunk)[-2 * READ_SIZE:]


def boot(path):
    deadline = time.monotonic() + BOOT_TIMEOUT_SECONDS
    with connect_console(path, deadline) as console:
        match, pending = receive_until(
            console, rb"MINIX_CI_PAYLOAD_(READY|FAILED)", deadline
        )
        if match[1] != b"READY":
            raise RuntimeError("guest could not extract the test payload")
        _, pending = receive_until(console, rb"login: ?", deadline, pending)
        console.sendall(b"root\n")
        _, pending = receive_until(console, rb"(?:^|\n)[^\r\n]*# ", deadline, pending)
        # Disable input echo so command text cannot masquerade as a result marker.
        console.sendall(
            b"PS1=; export PS1; stty -echo && "
            b"printf '\\n%s%s\\n' '__MINIX_' 'SHELL_READY'\n"
        )
        receive_until(console, rb"\r?\n__MINIX_SHELL_READY\r?\n", deadline, pending)
    return 0


def run(path, build_dir, arguments):
    if not Path(build_dir).is_absolute() or not Path(arguments[0]).is_absolute():
        raise ValueError("build directory and test executable must be absolute")
    build_dir = Path(build_dir).resolve()
    cwd = Path.cwd().resolve()
    executable = Path(arguments[0]).resolve()
    try:
        cwd.relative_to(build_dir)
        executable.relative_to(build_dir)
    except ValueError as error:
        raise ValueError("test cwd and executable must be inside the build directory") from error
    if not executable.is_file():
        raise ValueError("test executable is missing")

    marker = "__MINIX_STATUS_" + os.urandom(8).hex()
    debug = os.environ.get("PROGPATH_DEBUG", "0")
    command = (
        f"(cd {shlex.quote(str(cwd))} && "
        f"PWD={shlex.quote(str(cwd))} PROGPATH_DEBUG={shlex.quote(debug)} "
        f"exec {shlex.join([str(executable), *arguments[1:]])}); "
        f"result=$?; printf '\\n%s:%d\\n' {shlex.quote(marker)} \"$result\"\n"
    )
    deadline = time.monotonic() + TEST_TIMEOUT_SECONDS
    with connect_console(path, deadline) as console:
        console.sendall(command.encode("utf-8"))
        match, _ = receive_until(
            console, rb"\r?\n" + marker.encode("ascii") + rb":([0-9]+)\r?\n", deadline
        )
    result = int(match[1])
    if result > 255:
        raise ValueError("guest reported an invalid exit status")
    return result


if __name__ == "__main__":
    try:
        if len(sys.argv) == 3 and sys.argv[1] == "--boot":
            status = boot(sys.argv[2])
        elif len(sys.argv) >= 4:
            status = run(sys.argv[1], sys.argv[2], sys.argv[3:])
        else:
            raise ValueError("usage: minix-exec.py --boot SOCKET | SOCKET BUILD_DIR EXECUTABLE [ARGS...]")
    except TimeoutError as error:
        print(f"MINIX: {error}", file=sys.stderr)
        status = 124
    except (OSError, RuntimeError, ValueError) as error:
        print(f"MINIX: {error}", file=sys.stderr)
        status = 1
    sys.exit(status)
