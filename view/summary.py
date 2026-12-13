#!/usr/bin/env python3
"""Print a text summary of the training logs of one or more models.

Usage (inside the container): python /view/summary.py MODEL [MODEL...]
Each model's log is cut into 8 equal parts; each line is the average of one part.
"""
import csv, math, sys

AI_DIR = "/root/devel/DevilutionX-AI/ai"


def load(model):
    rows, header = [], None
    with open(f"{AI_DIR}/models/active/{model}/log.csv", newline="") as f:
        for rec in csv.reader(f):
            if not rec:
                continue
            if rec[0] == "update":
                header = rec
                continue
            if header and len(rec) == len(header):
                row = {}
                for k, v in zip(header, rec):
                    try:
                        row[k] = float(v)
                    except ValueError:
                        row[k] = math.nan
                rows.append(row)
    return rows


def mean(xs):
    xs = [x for x in xs if not math.isnan(x)]
    return sum(xs) / len(xs) if xs else math.nan


for model in sys.argv[1:]:
    rows = load(model)
    last = rows[-1]
    print(f"== {model}: {len(rows)} updates, {int(last['frames'])} steps, "
          f"{int(last['duration'] / 60)} min, {last['frames'] / last['duration']:.0f} steps/s overall")
    print("      steps   min | reward | success | ep.len | entropy")
    parts = 8
    for i in range(parts):
        w = rows[i * len(rows) // parts:(i + 1) * len(rows) // parts]
        if not w:
            continue
        print(f"  {int(w[-1]['frames']):>9} {int(w[-1]['duration'] / 60):>5} |"
              f" {mean([r['rreturn0_mean'] for r in w]):6.1f} |"
              f" {100 * mean([r['success_rate'] for r in w]):6.1f}% |"
              f" {mean([r['num_frames_mean'] for r in w]):6.0f} |"
              f" {mean([r['entropy_lvl0'] for r in w]):5.2f}")
