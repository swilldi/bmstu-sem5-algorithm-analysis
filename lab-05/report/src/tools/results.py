"""Generate LaTeX from measured series and the original event log."""
import json
import sys
from pathlib import Path
from statistics import median

source, output = map(Path, sys.argv[1:])
data = json.loads((source / "results.json").read_text())
modes = ("single", "sequential", "pipeline")
parts = []
figures = []


def define(name, value):
    parts.append(r"\newcommand{\%s}{%s}" % (name, value))


def number(value, places=2):
    return f"{value:.{places}f}".replace(".", "{,}")


def samples(n, m, mode):
    rows = [r for r in data["measurements"] if (r["size"], r["count"], r["mode"]) == (n, m, mode)]
    if sorted(r["repetition"] for r in rows) != list(range(1, data["repeats"] + 1)):
        raise ValueError("Неполная серия замеров")
    return rows


def experiment(name, pairs):
    values, rows = [], []
    for n, m in pairs:
        x = n if name == "sizes" else m
        times = [median(r["elapsedMS"] for r in samples(n, m, mode)) for mode in modes]
        ratio = times[1] / times[2]
        values.append((x, *times, ratio))
        rows.append(" & ".join([str(x), *(number(t) for t in times), number(ratio, 3)]) + r" \\ \hline")
        # При N = 1500 и M = 8 замер входит в обе таблицы.
        if name == "counts" and m == 8:
            continue
        if (name == "sizes" and n == 1500) or (name == "counts" and m == 1):
            figures.append(r"\clearpage")
        coords = " ".join(f"({i},{t:.9g})" for i, t in enumerate(times, 1))
        figures.extend([r"\begin{figure}[H]", r"\centering",
                        rf"\timechart{{{n}}}{{{m}}}{{{coords}}}", r"\end{figure}"])
    define(name + "rows", "\n".join(rows))
    return values


define("repeats", data["repeats"])
define("workers", data["workers"])
sizes = experiment("sizes", [(n, 8) for n in (500, 1000, 1500, 2000, 2500)])
counts = experiment("counts", [(1500, m) for m in (1, 4, 8, 16)])
define("labcharts", "\n".join(figures))
ratios = [row[-1] for row in sizes]
define("speedrange", "от %s до %s" % (number(min(ratios), 3), number(max(ratios), 3)))
define("singlecomparison", "На всех пяти выборках наименьшее время показал однопоточный режим."
       if all(row[1] < min(row[2:4]) for row in sizes) else
       "Выбор режима зависит от размера выборки и накладных расходов на создание потоков.")
define("speedone", number(counts[0][-1], 3))
define("speedlast", number(counts[-1][-1], 3))
service = [median(r["serviceMS"][i] / 8 for r in samples(1500, 8, "pipeline")) for i in range(3)]
for key, value in zip(("readtime", "traintime", "writetime"), service):
    define(key, number(value))
define("boundvalue", number(sum(service) / max(service)))

events, stats = [], []
for line in (source / "events.log").read_text().splitlines():
    # В старых журналах разделитель — |, в новых — рамка из символов │.
    fields = [s.strip() for s in line.strip("│").replace("│", "|").split("|")]
    if len(fields) == 5 and fields[3] in ("начало", "конец"):
        if fields[4] == "—":
            fields[4] = ""
        events.append(fields)
    elif len(fields) == 4 and fields[0] != "Время, мс":
        stats.append(fields)
if len(events) != 48:
    raise ValueError("Для примера требуется журнал восьми заявок")
if len(stats) != 4:
    raise ValueError("Неполная статистика в журнале")
simultaneous = next((i for i, e in enumerate(events) if "," in e[4]), None)
start = max(0, simultaneous - 10) if simultaneous is not None else 0
excerpt = []
for t, job, stage, action, active in events[start:start+13]:
    text = t.replace(".", ",").ljust(11)
    excerpt.append(f"{text} {job:>3}   {stage}   {action:6}   {active}".rstrip())
(output / "excerpt.txt").write_text("Время, мс    №   ОУ  Событие  Другие ОУ и заявки\n" +
                                    "\n".join(excerpt) + "\n")
if simultaneous is not None:
    t, job, stage, action, active = events[simultaneous]
    comment = (f"В момент {t.rstrip('*').replace('.', ',')}~мс ОУ{stage} "
               + ("начало" if action == "начало" else "закончило")
               + f" обработку заявки №~{job}. В это же время "
               + " и ".join(f"{device} обслуживало заявку №~{j}"
                            for device, j in (item.split("/№") for item in active.split(", "))) + ". "
               + "Таким образом, интервалы работы всех трёх устройств перекрылись.")
else:
    comment = "В этом запуске одновременная работа всех трёх устройств не зарегистрирована."
define("overlap", comment)
define("statsrows", "\n".join(" & ".join(row).replace(".", ",") + r" \\ \hline"
                              for row in stats))
(output / "results.tex").write_text("\n".join(parts) + "\n")
