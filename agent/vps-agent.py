#!/usr/bin/env python3
"""
VPSMonitor agent — a tiny, dependency-free metrics exporter.

Serves a single JSON snapshot matching the app's AgentSnapshotDTO contract.
Standard library only (Python 3.7+). Bind to localhost and put nginx (with TLS
+ this token) in front, OR reach it over an SSH tunnel. Never expose it raw on
the public internet without TLS.

Env vars:
  AGENT_TOKEN     required — bearer token the app must send (Authorization: Bearer ...)
  AGENT_HOST      bind host (default 127.0.0.1)
  AGENT_PORT      bind port (default 9107)
  AGENT_DISK      filesystem path to report disk usage for (default /)
  AGENT_SERVICES  comma-separated systemd units to check (default nginx,docker)
"""

import glob
import json
import os
import shutil
import subprocess
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

TOKEN = os.environ.get("AGENT_TOKEN", "")
HOST = os.environ.get("AGENT_HOST", "127.0.0.1")
PORT = int(os.environ.get("AGENT_PORT", "9107"))
DISK_PATH = os.environ.get("AGENT_DISK", "/")
SERVICES = [s.strip() for s in os.environ.get("AGENT_SERVICES", "nginx,docker").split(",") if s.strip()]


def read_cpu_percent():
    """CPU busy percent sampled over a short interval from /proc/stat."""
    def snapshot():
        with open("/proc/stat") as f:
            parts = f.readline().split()[1:]
        vals = list(map(int, parts))
        idle = vals[3] + (vals[4] if len(vals) > 4 else 0)  # idle + iowait
        total = sum(vals)
        return idle, total

    idle1, total1 = snapshot()
    time.sleep(0.25)
    idle2, total2 = snapshot()
    dt = total2 - total1
    di = idle2 - idle1
    if dt <= 0:
        return 0.0
    return round((1.0 - di / dt) * 100.0, 1)


def read_mem_and_swap():
    info = {}
    with open("/proc/meminfo") as f:
        for line in f:
            key, _, rest = line.partition(":")
            info[key.strip()] = int(rest.strip().split()[0])  # kB
    mem_total = info.get("MemTotal", 0)
    mem_avail = info.get("MemAvailable", info.get("MemFree", 0))
    swap_total = info.get("SwapTotal", 0)
    swap_free = info.get("SwapFree", 0)
    ram = round((1 - mem_avail / mem_total) * 100, 1) if mem_total else 0.0
    swap = round((1 - swap_free / swap_total) * 100, 1) if swap_total else 0.0
    return ram, swap


def read_disk_percent(path):
    total, used, _ = shutil.disk_usage(path)
    return round(used / total * 100, 1) if total else 0.0


def read_load():
    with open("/proc/loadavg") as f:
        one, five, fifteen = f.readline().split()[:3]
    return {"one": float(one), "five": float(five), "fifteen": float(fifteen)}


def read_uptime():
    with open("/proc/uptime") as f:
        return float(f.readline().split()[0])


# Hardware sensors are only present on bare metal — a hypervisor hides them
# from its guests, so every reading below is None on a VM. Never fatal.
_CPU_HWMON_NAMES = ("coretemp", "k10temp", "zenpower", "cpu_thermal")


def _read_millidegrees(path):
    try:
        with open(path) as f:
            return round(int(f.read().strip()) / 1000, 1)
    except Exception:
        return None


def temperatures():
    """(cpu, nvme) in °C, each None when the sensor doesn't exist.

    The CPU package is exposed by coretemp (Intel) or k10temp (AMD) as
    temp1_input; we fall back to the `x86_pkg_temp` thermal zone. An NVMe
    drive publishes its Composite temperature through its own hwmon node.
    Both are world-readable — no root, no lm-sensors needed."""
    cpu = nvme = None
    for hwmon in sorted(glob.glob("/sys/class/hwmon/hwmon*")):
        try:
            with open(os.path.join(hwmon, "name")) as f:
                name = f.read().strip()
        except Exception:
            continue
        if cpu is None and name in _CPU_HWMON_NAMES:
            cpu = _read_millidegrees(os.path.join(hwmon, "temp1_input"))
        elif nvme is None and name == "nvme":
            nvme = _read_millidegrees(os.path.join(hwmon, "temp1_input"))
    if cpu is None:
        for zone in sorted(glob.glob("/sys/class/thermal/thermal_zone*")):
            try:
                with open(os.path.join(zone, "type")) as f:
                    if f.read().strip() != "x86_pkg_temp":
                        continue
            except Exception:
                continue
            cpu = _read_millidegrees(os.path.join(zone, "temp"))
            break
    return cpu, nvme

def read_services(names):
    out = []
    for name in names:
        try:
            r = subprocess.run(
                ["systemctl", "is-active", name],
                capture_output=True, text=True, timeout=3,
            )
            running = r.stdout.strip() == "active"
        except Exception:
            running = False
        out.append({"name": name, "running": running, "detail": None})
    return out


def read_containers():
    if not shutil.which("docker"):
        return []
    try:
        r = subprocess.run(
            ["docker", "ps", "-a", "--format", "{{json .}}"],
            capture_output=True, text=True, timeout=5,
        )
        containers = []
        for line in r.stdout.strip().splitlines():
            if not line:
                continue
            d = json.loads(line)
            state = (d.get("State") or "").lower()
            if not state:
                status = (d.get("Status") or "").lower()
                state = "running" if status.startswith("up") else "exited"
            containers.append({
                "name": d.get("Names", ""),
                "image": d.get("Image", ""),
                "state": state,
                "cpuPercent": None,
                "ramMB": None,
            })
        return containers
    except Exception:
        return []


def build_snapshot():
    ram, swap = read_mem_and_swap()
    cpu_temp, nvme_temp = temperatures()
    return {
        "cpuPercent": read_cpu_percent(),
        "ramUsedPercent": ram,
        "diskUsedPercent": read_disk_percent(DISK_PATH),
        "swapUsedPercent": swap,
        "cpuTempCelsius": cpu_temp,
        "nvmeTempCelsius": nvme_temp,
        "load": read_load(),
        "uptimeSeconds": read_uptime(),
        "services": read_services(SERVICES),
        "containers": read_containers(),
        "jobs": [],
    }


class Handler(BaseHTTPRequestHandler):
    def _unauthorized(self):
        self.send_response(401)
        self.end_headers()

    def do_GET(self):
        if self.path.rstrip("/") not in ("", "/metrics"):
            self.send_response(404)
            self.end_headers()
            return
        auth = self.headers.get("Authorization", "")
        if not TOKEN or auth != f"Bearer {TOKEN}":
            self._unauthorized()
            return
        try:
            body = json.dumps(build_snapshot()).encode()
        except Exception as e:  # degraded but never crash the endpoint
            self.send_response(500)
            self.end_headers()
            self.wfile.write(str(e).encode())
            return
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass  # quiet


def main():
    if not TOKEN:
        raise SystemExit("AGENT_TOKEN is required")
    server = ThreadingHTTPServer((HOST, PORT), Handler)
    print(f"vps-agent listening on {HOST}:{PORT}")
    server.serve_forever()


if __name__ == "__main__":
    main()
