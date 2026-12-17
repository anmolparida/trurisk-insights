"""Benign behaviours that container runtime sensors commonly alert on.

Nothing here harms the host: reads, a DNS lookup, a metadata request with a 1 s
timeout, and dropping/executing a copy of /bin/true. Which ones raise an alert
depends on the runtime policies enabled in Container Security.
Runs every RUNTIME_TRIGGER_INTERVAL seconds (default 600).
"""
import os
import shutil
import socket
import subprocess
import time
import urllib.request


def log(msg):
    print(f"[runtime-triggers] {msg}", flush=True)


def sensitive_file_read():
    for p in ("/etc/shadow", "/root/.aws/credentials", "/var/run/secrets/kubernetes.io/serviceaccount/token"):
        try:
            with open(p) as f:
                f.read(64)
            log(f"read {p}")
        except Exception as e:
            log(f"read {p}: {e}")


def shell_spawn():
    out = subprocess.run(["/bin/sh", "-c", "id; uname -a; cat /proc/1/cgroup | head -3"], capture_output=True, text=True)
    log(f"shell spawn: {out.stdout.splitlines()[:1]}")


def drift_exec():
    """Copy a binary into /tmp and run it: new executable not in the image (drift)."""
    dst = "/tmp/.lab-drop"
    shutil.copy("/bin/true", dst)
    os.chmod(dst, 0o755)
    subprocess.run([dst])
    os.remove(dst)
    log("executed dropped binary /tmp/.lab-drop")


def suspicious_dns():
    """DNS lookups only (no connection) for well-known crypto-mining pool names."""
    for host in ("pool.supportxmr.com", "xmr.2miners.com", "gulf.moneroocean.stream"):
        try:
            socket.getaddrinfo(host, 443)
            log(f"resolved {host}")
        except Exception as e:
            log(f"resolve {host}: {e}")


def imds_probe():
    """Cloud metadata access from a container (credential-theft pattern). Lists paths only."""
    try:
        with urllib.request.urlopen("http://169.254.169.254/latest/meta-data/", timeout=1) as r:
            log(f"IMDS reachable: HTTP {r.status}")
    except Exception as e:
        log(f"IMDS: {e}")


STEPS = [sensitive_file_read, shell_spawn, drift_exec, suspicious_dns, imds_probe]

if __name__ == "__main__":
    interval = int(os.getenv("RUNTIME_TRIGGER_INTERVAL", "600"))
    time.sleep(int(os.getenv("RUNTIME_TRIGGER_DELAY", "60")))
    while True:
        for step in STEPS:
            try:
                step()
            except Exception as e:
                log(f"{step.__name__}: {e}")
        time.sleep(interval)
