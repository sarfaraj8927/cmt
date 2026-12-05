"""Turn the JSON written by both stacks into one readable Markdown report.

    python -m cmt_exp.report --cuda results/cuda --iqm results/iqm --out results/REPORT_RUNS.md

The report is deliberately plain: the tables the manuscript needs, the provenance of each number,
and an explicit list of what was *not* run or did not pass, so that a missing experiment is visible
rather than absent.  Nothing is recomputed here; every figure is read from a results file.
"""

from __future__ import annotations

import argparse
import json
import os
from typing import Any, Dict, List, Optional, Sequence

__all__ = ["build_report", "main"]


def _load(path: str) -> Optional[Dict[str, Any]]:
    if not os.path.exists(path):
        return None
    with open(path, encoding="utf-8") as handle:
        return json.load(handle)


def _env_line(payload: Dict[str, Any]) -> str:
    env = payload.get("_environment", {})
    git = (env.get("git") or {}).get("commit") or "unknown commit"
    dirty = " (dirty tree)" if (env.get("git") or {}).get("dirty") else ""
    cuda = env.get("cuda")
    gpu = cuda["gpus"][0]["name"] if cuda and cuda.get("gpus") else "no GPU"
    return (f"`{git[:10]}`{dirty}, {env.get('timestamp_utc', '?')}, {env.get('host', '?')}, "
            f"{gpu}, PennyLane {(env.get('versions') or {}).get('pennylane')}")


def _cuda_section(outdir: str) -> List[str]:
    lines: List[str] = ["## NVIDIA CUDA stack", ""]

    validation = _load(f"{outdir}/g5_validation.json")
    if validation:
        lines += [f"**Validation** ({_env_line(validation)}): "
                  f"{'all checks pass' if validation['all_pass'] else 'FAILURES PRESENT'}.", ""]
        lines += ["| check | pass | detail |", "|---|---|---|"]
        for name, check in validation["checks"].items():
            detail = {k: v for k, v in check.items() if k not in ("pass", "devices", "gradients")}
            lines.append(f"| {name} | {'yes' if check['pass'] else '**no**'} | "
                         f"{json.dumps(detail)[:180]} |")
        lines.append("")

    bench = _load(f"{outdir}/g0_bench.json")
    if bench:
        lines += ["**Gradient timing** (seconds per full gradient).", "",
                  "| device | " + " | ".join(f"n={n}" for n in bench["widths"]) + " |",
                  "|---" * (len(bench["widths"]) + 1) + "|"]
        for name, entry in bench["devices"].items():
            if "points" not in entry:
                continue
            cells = []
            for pt in entry["points"]:
                cells.append(f"{pt['seconds_mean'] * 1e3:.1f} ms" if "seconds_mean" in pt
                             else "failed")
            lines.append(f"| `{name}` | " + " | ".join(cells) + " |")
        if bench.get("gpu_over_cpu_speedup"):
            lines.append("")
            lines.append("GPU/CPU speedup: " + ", ".join(
                f"n={k}: {v:.1f}x" for k, v in bench["gpu_over_cpu_speedup"].items()))
        lines.append("")

    offcone = _load(f"{outdir}/g1_offcone.json")
    if offcone:
        lines += ["**Off-cone gradients** (exact simulation; the prediction is exact zero).", "",
                  "| family | cone | max abs off-cone gradient | mean abs on-cone | verdict |",
                  "|---|---|---|---|---|"]
        for fam, entry in offcone["results"].items():
            lines.append(
                f"| {fam} | {entry['cone_size']} | "
                f"{entry['max_abs_off_cone_over_modes']:.3e} | "
                f"{entry['statevector']['mean_abs_on_cone']:.3e} | "
                f"{'zero' if entry['off_cone_zero_to_machine_precision'] else '**non-zero**'} |")
        lines.append("")

    variance = _load(f"{outdir}/g2_variance.json")
    if variance:
        lines += [f"**Gradient variance** ({variance['mode']} mode, "
                  f"{variance['samples']} parameter draws, baseline `{variance['baseline']}`).", ""]
        for key, rec in variance["records"].items():
            lines += [f"*{key}*", "",
                      "| family | edges | cone | dim g_cone | dim g | variance | ratio to baseline |",
                      "|---|---|---|---|---|---|---|"]
            for fam, entry in rec["families"].items():
                ratio = entry.get("ratio_to_baseline")
                shown = (f"{ratio['ratio']:.3g} [{ratio['ci_low']:.3g}, {ratio['ci_high']:.3g}]"
                         if ratio else "—")
                lines.append(
                    f"| {fam} | {entry['n_edges']} | {entry['cone_size']} | "
                    f"{entry['cone_dla_dimension']} | {entry['global_dla_dimension']} | "
                    f"{entry['statistics']['variance']:.4e} | {shown} |")
            cone = rec["ordering"]["cone_pairs_correct"]
            glob = rec["ordering"]["global_pairs_correct"]
            lines += ["",
                      f"Ordering: cone {cone['correct']}/{cone['comparable_pairs']} pairs, "
                      f"global algebra {glob['correct']}/{glob['comparable_pairs']} pairs "
                      f"({glob['ties']} ties, i.e. pairs the global algebra cannot separate).", ""]

    scaling = _load(f"{outdir}/g3_scaling.json")
    if scaling:
        lines += ["**Scaling in the number of qubits** (fit `Var = A b^n`).", "",
                  "| family | fitted b | R^2 | cone constant in n | points |", "|---|---|---|---|---|"]
        for fam, entry in scaling["families"].items():
            fit = entry["fit"]
            pts = " ".join(f"{p['n_qubits']}:{p['variance_clipped']:.2e}" for p in entry["points"])
            base = "n/a" if fit["base"] is None else f"{fit['base']:.4f}"
            r2 = "n/a" if fit["r_squared"] is None else f"{fit['r_squared']:.3f}"
            lines.append(f"| {fam} | {base} | {r2} | {entry['cone_constant_in_n']} | {pts} |")
        lines.append("")

    training = _load(f"{outdir}/g4_training.json")
    if training:
        lines += [f"**Training** ({training['epochs']} epochs, identical budget, "
                  f"data source `{training['data_source']}`).", "",
                  "| family | edges | cone | final train loss | train acc | test acc | epochs to target |",
                  "|---|---|---|---|---|---|---|"]
        for fam, run in training["runs"].items():
            f = run["final"]
            lines.append(f"| {fam} | {run['n_edges']} | {run['cone_size']} | "
                         f"{f['train_loss']:.4f} | {f['train_accuracy']:.3f} | "
                         f"{f['test_accuracy']:.3f} | {run['epochs_to_target_loss']} |")
        lines.append("")
    return lines


def _iqm_section(outdir: str) -> List[str]:
    lines: List[str] = ["## IQM hardware stack", ""]

    device = _load(f"{outdir}/h0_device.json")
    if device:
        backend = device["backend"]
        ds = device["design_set"]
        lines += [f"**Device** `{backend['name']}` ({backend['kind']}), {backend['n_qubits']} "
                  f"qubits, {len(backend['coupling'])} couplings. {_env_line(device)}", "",
                  f"Layout logical -> physical: `{ds['layout']}`, readout on physical qubit "
                  f"{ds['readout_physical']}.", "",
                  "| family | edges | cone | proved bound | compiled depth | cz | r | cone preserved |",
                  "|---|---|---|---|---|---|---|---|"]
        for fam, comp in device["compiled"].items():
            rec = device["designs"][fam]
            ops = comp["compiled_ops"]
            lines.append(f"| {fam} | {rec['n_edges']} | {rec['cone_size']} | "
                         f"{rec['proved_cone_bound']} | {comp['compiled_depth']} | "
                         f"{ops.get('cz', 0)} | {ops.get('r', 0)} | "
                         f"{comp['cone']['cone_preserved']} |")
        cal = (device.get("budget") or {}).get("readout_calibration")
        if cal:
            lines += ["", f"Readout calibration: P(1|0) = {cal['p1_given_0']}, "
                          f"P(0|1) = {cal['p0_given_1']}, contrast {cal['contrast']:.4f}.", ""]

    offcone = _load(f"{outdir}/h1_offcone.json")
    if offcone:
        lines += ["**Off-cone gradients on the device** (parameter shift, "
                  f"{offcone['shots_per_circuit']} shots per circuit).", "",
                  "| family | cone | max abs off-cone | max off-cone z | mean abs on-cone | "
                  "mean on-cone z | pooled off-cone estimate | verdict |",
                  "|---|---|---|---|---|---|---|---|"]
        for fam, entry in offcone["results"].items():
            if "skipped" in entry:
                continue
            off, on = entry["off_cone"], entry["on_cone"]
            lines.append(
                f"| {fam} | {entry['cone_size']} | {off['max_abs_gradient']:.4f} | "
                f"{off['max_abs_z']:.2f} | {on['mean_abs_gradient']:.4f} | "
                f"{on['mean_abs_z']:.2f} | {off['pooled_estimate']:.4f} ± "
                f"{off['pooled_sigma']:.4f} | "
                f"{'consistent with zero' if entry['verdict']['off_cone_consistent_with_zero'] else '**not consistent with zero**'} |")
        lines.append("")

    variance = _load(f"{outdir}/h2_variance.json")
    if variance:
        lines += [f"**Measured gradient variance** ({variance['draws']} parameter draws, "
                  f"{variance['shots_per_circuit']} shots, baseline `{variance['baseline']}`, "
                  f"shot floor subtracted).", "",
                  "| family | edges | cone | variance | shot floor | ratio to baseline |",
                  "|---|---|---|---|---|---|"]
        for fam, entry in variance["families"].items():
            ratio = entry.get("ratio_to_baseline")
            shown = (f"{ratio['ratio']:.3g} [{ratio['ci_low']:.3g}, {ratio['ci_high']:.3g}]"
                     if ratio else "—")
            lines.append(f"| {fam} | {entry['n_edges']} | {entry['cone_size']} | "
                         f"{entry['variance']:.4e} | {entry['shot_noise_floor']:.2e} | {shown} |")
        cone = variance["ordering"]["cone_pairs_correct"]
        glob = variance["ordering"]["global_pairs_correct"]
        lines += ["", f"Ordering: cone {cone['correct']}/{cone['comparable_pairs']}, "
                      f"global algebra {glob['correct']}/{glob['comparable_pairs']} "
                      f"({glob['ties']} ties).", ""]

    cross = _load(f"{outdir}/h4_crosscheck.json")
    if cross:
        lines += ["**Device against the exact simulator.**", "",
                  "| family | RMS deviation | correlation | contraction lambda | effective p | "
                  "residual after contraction |", "|---|---|---|---|---|---|"]
        for fam, entry in cross["results"].items():
            p_eff = ("n/a" if entry["effective_depolarising_p"] is None
                     else f"{entry['effective_depolarising_p']:.4f}")
            lines.append(f"| {fam} | {entry['rms_deviation']:.4f} | {entry['correlation']:.3f} | "
                         f"{entry['contraction_lambda']:.3f} | {p_eff} | "
                         f"{entry['residual_rms_after_contraction']:.4f} |")
        lines.append("")

    training = _load(f"{outdir}/h3_training.json")
    if training:
        opt = training["optimiser"]
        lines += [f"**Training on the device** (SPSA, {opt['iterations']} iterations, batch "
                  f"{opt['batch_size']}, {training['shots_per_circuit']} shots).", "",
                  "| family | first batch loss | last batch loss | train acc | test acc |",
                  "|---|---|---|---|---|"]
        for fam, run in training["runs"].items():
            lines.append(f"| {fam} | {run['initial_batch_loss']:.4f} | "
                         f"{run['final_batch_loss']:.4f} | {run['train_accuracy']:.3f} | "
                         f"{run['test_accuracy']:.3f} |")
        lines.append("")

    summary = _load(f"{outdir}/run_summary.json")
    if summary:
        lines += [f"**Session cost**: {summary['total_circuits']} circuits, "
                  f"{summary['total_shots']} shots"
                  + (" (dry run: nothing submitted)"
                     if summary["arguments"].get("dry_run") else "") + ".", ""]
    return lines


def _provenance_notes(cuda_dir: str, iqm_dir: str) -> List[str]:
    """Say plainly whether these numbers came from a GPU and from a real device."""
    notes: List[str] = []
    for name in ("g2_variance.json", "g3_scaling.json", "g5_validation.json"):
        payload = _load(f"{cuda_dir}/{name}")
        if not payload:
            continue
        cuda = (payload.get("_environment") or {}).get("cuda")
        backend = payload.get("backend") or {}
        if not (cuda and cuda.get("gpus")):
            notes.append("The simulated results in this report were produced on the CPU fallback "
                         f"(`{backend.get('device', 'lightning.qubit')}`), not on a GPU; the same "
                         "commands on a CUDA machine use `lightning.gpu` and reach larger widths.")
        break
    device = _load(f"{iqm_dir}/h0_device.json")
    if device:
        kind = (device.get("backend") or {}).get("kind")
        name = (device.get("backend") or {}).get("name")
        if kind != "hardware":
            notes.append(f"The hardware results in this report were produced against `{name}` "
                         f"({kind}), i.e. a rehearsal of the session, not a measurement on a chip; "
                         "rerun with `--backend iqm:<device>` and an IQM token for the real one.")
        else:
            notes.append(f"The hardware results were measured on `{name}`.")
    return notes


def build_report(cuda_dir: str, iqm_dir: str) -> str:
    lines = ["# CMT-QNN experimental runs", "",
             "Generated by `python -m cmt_exp.report` from the JSON files in "
             f"`{cuda_dir}` and `{iqm_dir}`.  Every number below is read from a results file that "
             "records the commit, the library versions and the device it was produced on.", ""]
    notes = _provenance_notes(cuda_dir, iqm_dir)
    if notes:
        lines += ["> **How this particular report was produced.**", ">"]
        lines += [f"> * {note}" for note in notes]
        lines.append("")
    lines += _cuda_section(cuda_dir)
    lines += _iqm_section(iqm_dir)
    missing = [p for p in (
        f"{cuda_dir}/g1_offcone.json", f"{cuda_dir}/g2_variance.json",
        f"{cuda_dir}/g3_scaling.json", f"{cuda_dir}/g4_training.json",
        f"{iqm_dir}/h1_offcone.json", f"{iqm_dir}/h2_variance.json",
    ) if not os.path.exists(p)]
    if missing:
        lines += ["## Not run", "",
                  "The following results files are absent, so the corresponding claims are not "
                  "supported by this report:", ""]
        lines += [f"* `{p}`" for p in missing]
        lines.append("")
    return "\n".join(lines)


def main(argv: Optional[Sequence[str]] = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--cuda", default="results/cuda")
    ap.add_argument("--iqm", default="results/iqm")
    ap.add_argument("--out", default="results/REPORT_RUNS.md")
    args = ap.parse_args(argv)

    text = build_report(args.cuda, args.iqm)
    os.makedirs(os.path.dirname(os.path.abspath(args.out)), exist_ok=True)
    with open(args.out, "w", encoding="utf-8") as handle:
        handle.write(text + "\n")
    print(f"[write] {args.out} ({len(text.splitlines())} lines)")
    return 0


if __name__ == "__main__":  # pragma: no cover
    raise SystemExit(main())
