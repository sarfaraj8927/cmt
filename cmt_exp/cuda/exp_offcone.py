"""CUDA experiment G1: parameters outside the causal cone have zero gradient.

The prediction is not statistical.  If the generator of a parameter acts only on qubits outside
the depth-``L`` cone of the readout, the derivative of ``<Z_readout>`` with respect to it is
*exactly* zero, for every parameter value, every input, and — because a channel supported off the
cone commutes past the Heisenberg evolution of the observable — also in the presence of noise
acting there.  Formally: ``CMT.Cone.suppIn_of_coneReach``, ``CMT.Cone.coneReach_congr_of_agree``,
and for the noisy statement ``CMT.Channels.offcone_channel_preserves_gradients``.

So this run is a falsification test, and the number to look at is the largest off-cone gradient
found over all draws and all off-cone parameters.  It should sit at the floating-point floor
(1e-16 in double precision, and a little above it on a GPU that contracts in a different order),
against on-cone gradients that are O(0.1).  Anything larger means the compiled circuit is not the
circuit the certificate was computed for.

Three modes are run where they apply: exact statevector, exact density matrix at noise ``p``, and
the trajectory unravelling at the same ``p``.  All three must give off-cone zeros; the density and
trajectory runs are the ones that show the zeros survive noise.
"""

from __future__ import annotations

import argparse
from typing import Any, Dict, List, Optional, Sequence

import numpy as np

from cmt_exp.common.designs import ensure_design_set
from cmt_exp.common.io import write_result
from pennylane_cmt.cone import ball
from .backends import resolve_backend
from .circuits import circuit_summary, encode_input, make_node, observable_support
from .gradients import component_mask, gradient, gradient_samples, trajectory_gradient_samples
from .circuits import make_params

__all__ = ["run_offcone", "main"]


def _summary(g: np.ndarray, mask_on: np.ndarray, mask_off: np.ndarray) -> Dict[str, Any]:
    """``g`` has shape ``(S, P)``."""
    on = g[:, mask_on]
    off = g[:, mask_off] if mask_off.any() else np.zeros((g.shape[0], 0))
    return {
        "n_on_cone_parameters": int(mask_on.sum()),
        "n_off_cone_parameters": int(mask_off.sum()),
        "max_abs_off_cone": float(np.max(np.abs(off))) if off.size else None,
        "mean_abs_off_cone": float(np.mean(np.abs(off))) if off.size else None,
        "max_abs_on_cone": float(np.max(np.abs(on))) if on.size else None,
        "mean_abs_on_cone": float(np.mean(np.abs(on))) if on.size else None,
        "ratio_off_to_on": (float(np.max(np.abs(off)) / max(np.mean(np.abs(on)), 1e-300))
                            if off.size and on.size else None),
    }


def run_offcone(
    design_path: Optional[str] = None,
    *,
    n: int = 8,
    n_layers: int = 4,
    readout: Sequence[int] = (0,),
    families: Sequence[str] = ("cone_sparse", "cone_expressive", "chain", "pairs"),
    samples: int = 20,
    noise: float = 0.05,
    trajectories: int = 8,
    seed: int = 0,
    require_gpu: bool = False,
    prefer_device: Optional[str] = None,
    density_max_qubits: int = 13,
    obs: str = "z0",
) -> Dict[str, Any]:
    design_set, design_file = ensure_design_set(design_path, n=n, n_layers=n_layers,
                                                readout=tuple(readout))
    n = design_set["n_qubits"]
    n_layers = design_set["n_layers"]
    depth = design_set["cone_depth"]
    support = observable_support(obs, n)

    sv = resolve_backend("statevector", prefer=prefer_device, require_gpu=require_gpu)
    traj = resolve_backend("trajectory", prefer=prefer_device, require_gpu=require_gpu)
    dens = None
    if n <= density_max_qubits:
        try:
            dens = resolve_backend("density", require_gpu=require_gpu)
        except Exception as exc:  # pragma: no cover - environment dependent
            dens = None
            print(f"[offcone] density mode unavailable: {exc}")

    rng = np.random.default_rng(seed)
    x = rng.uniform(0.0, np.pi, size=n)

    results: Dict[str, Any] = {}
    for fam in families:
        if fam not in design_set["designs"]:
            continue
        rec = design_set["designs"][fam]
        edges = [tuple(e) for e in rec["edges"]]
        cone = sorted(ball(n, edges, support, depth))
        off = [q for q in range(n) if q not in cone]
        mask_on = component_mask(n, n_layers, cone)
        mask_off = component_mask(n, n_layers, off)

        entry: Dict[str, Any] = {
            "cone": cone,
            "cone_size": len(cone),
            "off_cone_qubits": off,
            "circuit": circuit_summary(n, edges, n_layers, obs, 0.0, 0),
            "cone_dla_dimension": rec["cone_dla_dimension"],
            "global_dla_dimension": rec["global_dla_dimension"],
            "proved_cone_bound": rec["proved_cone_bound"],
        }

        node = make_node(sv, n, edges, n_layers, obs=obs)
        g, secs = gradient_samples(sv, node, n, n_layers, encode_input(sv, x), samples, rng)
        entry["statevector"] = {**_summary(g, mask_on, mask_off), "seconds": secs,
                                "backend": sv.to_dict()}

        if dens is not None and noise > 0:
            dnode = make_node(dens, n, edges, n_layers, obs=obs, noise=noise)
            gd, secsd = gradient_samples(dens, dnode, n, n_layers, encode_input(dens, x),
                                         max(4, samples // 4), rng)
            entry["density"] = {**_summary(gd, mask_on, mask_off), "seconds": secsd,
                                "noise": noise, "backend": dens.to_dict()}

        if noise > 0:
            tnode = make_node(traj, n, edges, n_layers, obs=obs)
            gt, secst = trajectory_gradient_samples(
                traj, tnode, n, edges, n_layers, encode_input(traj, x),
                p=noise, n_samples=max(4, samples // 4), trajectories=trajectories, rng=rng,
            )
            flat = gt.reshape(-1, gt.shape[-1])
            entry["trajectory"] = {**_summary(flat, mask_on, mask_off), "seconds": secst,
                                   "noise": noise, "trajectories": trajectories,
                                   "backend": traj.to_dict()}

        checks = [entry[m]["max_abs_off_cone"] for m in ("statevector", "density", "trajectory")
                  if m in entry and entry[m]["max_abs_off_cone"] is not None]
        entry["off_cone_zero_to_machine_precision"] = bool(all(c <= 1e-10 for c in checks))
        entry["max_abs_off_cone_over_modes"] = max(checks) if checks else None
        results[fam] = entry

    return {
        "experiment": "cuda/G1-off-cone-gradients",
        "claim": "parameters whose generator acts outside the depth-L causal cone of the readout "
                 "have exactly zero gradient, with and without noise",
        "design_file": design_file,
        "n_qubits": n,
        "n_layers": n_layers,
        "cone_depth": depth,
        "observable": obs,
        "observable_support": support,
        "samples": samples,
        "noise": noise,
        "seed": seed,
        "input": x.tolist(),
        "results": results,
        "verdict": {
            "families_checked": list(results),
            "all_off_cone_zero": bool(all(v["off_cone_zero_to_machine_precision"]
                                          for v in results.values())),
        },
    }


def main(argv: Optional[Sequence[str]] = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--design", default=None, help="design-set JSON (built if absent)")
    ap.add_argument("--n", type=int, default=8)
    ap.add_argument("--layers", type=int, default=4)
    ap.add_argument("--readout", type=int, nargs="+", default=[0])
    ap.add_argument("--families", nargs="+",
                    default=["cone_sparse", "cone_expressive", "chain", "pairs"])
    ap.add_argument("--samples", type=int, default=20)
    ap.add_argument("--noise", type=float, default=0.05)
    ap.add_argument("--trajectories", type=int, default=8)
    ap.add_argument("--seed", type=int, default=0)
    ap.add_argument("--require-gpu", action="store_true")
    ap.add_argument("--device", default=None, help="pin a PennyLane device, e.g. lightning.gpu")
    ap.add_argument("--observable", default="z0", choices=["z0", "zlast", "z0z1"])
    ap.add_argument("--out", default="results/cuda/g1_offcone.json")
    args = ap.parse_args(argv)

    payload = run_offcone(
        args.design,
        n=args.n,
        n_layers=args.layers,
        readout=tuple(args.readout),
        families=args.families,
        samples=args.samples,
        noise=args.noise,
        trajectories=args.trajectories,
        seed=args.seed,
        require_gpu=args.require_gpu,
        prefer_device=args.device,
        obs=args.observable,
    )
    write_result(args.out, payload)
    print(f"{'family':<18}{'cone':>6}{'max|g| off':>14}{'mean|g| on':>14}  verdict")
    for fam, entry in payload["results"].items():
        m = entry["max_abs_off_cone_over_modes"]
        on = entry["statevector"]["mean_abs_on_cone"]
        ok = "zero" if entry["off_cone_zero_to_machine_precision"] else "NON-ZERO"
        shown = "n/a" if m is None else f"{m:.3e}"
        print(f"{fam:<18}{entry['cone_size']:>6}{shown:>14}{on:>14.3e}  {ok}")
    return 0


if __name__ == "__main__":  # pragma: no cover
    raise SystemExit(main())
