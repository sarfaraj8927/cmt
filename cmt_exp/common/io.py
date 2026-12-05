"""Result files that can be traced back to the run that produced them.

Every experiment in :mod:`cmt_exp` writes its numbers with :func:`write_result`, which stamps the
payload with the git commit, the versions of the libraries that were actually imported, the host
and accelerator, the command line and the wall-clock time.  A results file that cannot say which
code and which device produced it is not evidence, so this is not optional decoration: the
hardware runs in particular are not reproducible bit-for-bit and the calibration set of the day is
part of the measurement.
"""

from __future__ import annotations

import datetime as _dt
import json
import os
import platform
import shutil
import socket
import subprocess
import sys
from typing import Any, Dict, Optional

__all__ = ["ProvenanceError", "environment_report", "git_commit", "write_result", "read_result"]


class ProvenanceError(RuntimeError):
    """Raised when a run is asked for a guarantee the environment cannot give."""


def git_commit(path: Optional[str] = None) -> Dict[str, Any]:
    """The commit the code is running from, and whether the tree was dirty."""
    root = path or os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    out: Dict[str, Any] = {"commit": None, "dirty": None}
    if shutil.which("git") is None:
        return out
    try:
        out["commit"] = subprocess.check_output(
            ["git", "-C", root, "rev-parse", "HEAD"], stderr=subprocess.DEVNULL, text=True
        ).strip()
        status = subprocess.check_output(
            ["git", "-C", root, "status", "--porcelain"], stderr=subprocess.DEVNULL, text=True
        )
        out["dirty"] = bool(status.strip())
    except Exception:  # pragma: no cover - git absent or not a repository
        pass
    return out


def _version(module: str) -> Optional[str]:
    try:
        mod = __import__(module, fromlist=["__version__"])
    except Exception:
        return None
    return str(getattr(mod, "__version__", "unknown"))


def _nvidia_smi() -> Optional[Dict[str, Any]]:
    if shutil.which("nvidia-smi") is None:
        return None
    try:
        raw = subprocess.check_output(
            [
                "nvidia-smi",
                "--query-gpu=name,driver_version,memory.total,compute_cap",
                "--format=csv,noheader",
            ],
            stderr=subprocess.DEVNULL,
            text=True,
            timeout=30,
        )
    except Exception:  # pragma: no cover - driver present but not usable
        return None
    gpus = []
    for line in raw.strip().splitlines():
        parts = [p.strip() for p in line.split(",")]
        if len(parts) >= 4:
            gpus.append(
                {
                    "name": parts[0],
                    "driver": parts[1],
                    "memory_total": parts[2],
                    "compute_capability": parts[3],
                }
            )
    return {"gpus": gpus, "count": len(gpus)}


def environment_report() -> Dict[str, Any]:
    """Everything needed to say what produced a number."""
    report: Dict[str, Any] = {
        "timestamp_utc": _dt.datetime.now(_dt.timezone.utc).isoformat(timespec="seconds"),
        "host": socket.gethostname(),
        "platform": platform.platform(),
        "python": sys.version.split()[0],
        "command": " ".join(sys.argv),
        "git": git_commit(),
        "versions": {
            name: _version(name)
            for name in (
                "numpy",
                "scipy",
                "pennylane",
                "pennylane_lightning",
                "torch",
                "jax",
                "cupy",
                "cuquantum",
                "qiskit",
                "qiskit_aer",
                "iqm.iqm_client",
                "matplotlib",
            )
        },
        "cuda": _nvidia_smi(),
    }
    torch_spec = None
    try:  # pragma: no cover - depends on the environment
        import torch

        torch_spec = {
            "cuda_available": bool(torch.cuda.is_available()),
            "cuda_version": torch.version.cuda,
            "device_count": int(torch.cuda.device_count()) if torch.cuda.is_available() else 0,
            "device_names": [
                torch.cuda.get_device_name(i) for i in range(torch.cuda.device_count())
            ]
            if torch.cuda.is_available()
            else [],
        }
    except Exception:
        pass
    report["torch"] = torch_spec
    return report


def write_result(path: str, payload: Dict[str, Any], *, quiet: bool = False) -> str:
    """Write ``payload`` as JSON with an ``_environment`` block, creating directories as needed."""
    body = dict(payload)
    body["_environment"] = environment_report()
    directory = os.path.dirname(os.path.abspath(path))
    os.makedirs(directory, exist_ok=True)
    with open(path, "w", encoding="utf-8") as handle:
        json.dump(body, handle, indent=2, sort_keys=False, default=_fallback)
        handle.write("\n")
    if not quiet:
        print(f"[write] {path}")
    return path


def read_result(path: str) -> Dict[str, Any]:
    with open(path, encoding="utf-8") as handle:
        return json.load(handle)


def _fallback(obj: Any) -> Any:
    """JSON encoder for numpy scalars/arrays and sets, without importing numpy eagerly."""
    for attr in ("tolist", "item"):
        if hasattr(obj, attr):
            try:
                return getattr(obj, attr)()
            except Exception:
                pass
    if isinstance(obj, (set, frozenset)):
        return sorted(obj)
    return str(obj)
