"""Build the research section inputs from a complete benchmark run."""

import argparse
import json
import math
from pathlib import Path
from statistics import median

from steam_data import (FEATURE_COUNT, FEATURE_GROUPS, SAMPLE_SHA256, SCALAR_FEATURES,
                        TRAINING_SIZES as SIZES, VALIDATION_SIZE)


def tex(text):
    escapes = {
        "\\": r"\textbackslash{}", "&": r"\&", "%": r"\%", "$": r"\$",
        "#": r"\#", "_": r"\_", "{": r"\{", "}": r"\}", "~": r"\textasciitilde{}",
        "^": r"\textasciicircum{}",
    }
    return "".join(escapes.get(char, char) for char in text)


def number(value, digits=3):
    return f"{value:.{digits}f}".replace(".", "{,}")


def command(name, body):
    return rf"\newcommand{{\{name}}}{{{body}}}"


def row(*values):
    return " & ".join(map(str, values)) + r" \\ \hline"


def render_dataset():
    groups = []
    start = 0
    for column, values in FEATURE_GROUPS.items():
        end = start + len(values)
        groups.append(row(rf"\texttt{{{tex(column)}}} ({len(values)})",
                          f"{start}--{end - 1}", tex(", ".join(values))))
        start = end
    conditions = ", ".join(rf"\texttt{{{tex(condition)}}}" for condition, _ in SCALAR_FEATURES)
    groups.append(row(f"Условия ({len(SCALAR_FEATURES)})", f"{start}--{FEATURE_COUNT - 1}", conditions))
    return "\n".join([
        command("labfeaturecount", str(FEATURE_COUNT)),
        command("labfeatures", "\n".join(groups)),
    ]) + "\n"


def load_measurements(report):
    if (report.get("sampleSHA256") != SAMPLE_SHA256
            or report.get("features") != FEATURE_COUNT
            or report.get("validationSize") != VALIDATION_SIZE):
        raise ValueError("Замеры должны быть получены на выборке Steam Store Games из отчёта")

    # В прежних файлах число ядер находилось в разделе machine.
    logical = report.get("machine", report)["logicalCores"]
    limit = 8 * logical
    if limit < 8:
        raise ValueError("Число логических ядер должно быть положительным")

    workers = [1]
    while workers[-1] * 2 <= limit:
        workers.append(workers[-1] * 2)
    if workers[-1] != limit:
        workers.append(limit)

    timings = {}
    repetitions = set()
    for measurement in report["measurements"]:
        key = measurement["size"], measurement["workers"]
        samples = measurement["samplesMS"]
        if key in timings or not samples or any(not math.isfinite(v) or v <= 0 for v in samples):
            raise ValueError(f"Некорректные замеры для N, q = {key}")
        repetitions.add(len(samples))
        timings[key] = median(samples)

    expected = {(size, worker) for size in SIZES for worker in [0, *workers]}
    if timings.keys() != expected or len(repetitions) != 1:
        raise ValueError("Нужна полная серия с одинаковым числом повторов для всех конфигураций")
    return workers, timings, repetitions.pop(), logical


def render(report):
    workers, timings, repetitions, logical = load_measurements(report)
    best_workers = {size: min(workers, key=lambda q: timings[size, q]) for size in SIZES}
    ratios = [timings[size, 1] / timings[size, 0] for size in SIZES]
    ratio_range = f'от ${number(min(ratios), 2)}$ до ${number(max(ratios), 2)}$'
    ratio_text = f'Отношение $T_1/T_{{\\mathrm{{посл}}}}$ лежит в диапазоне {ratio_range}. '
    if min(ratios) > 1:
        ratio_text += (
            'При всех размерах выборки версия с одним рабочим потоком выполнялась дольше. '
            'При $q=1$ все признаки оценивает один поток. '
            'Диспетчер при каждом поиске разбиения создаёт этот поток и ждёт его завершения.'
        )
    elif max(ratios) < 1:
        ratio_text += (
            'Для всех размеров выборки медиана при одном рабочем потоке оказалась меньше. '
            'Замер отражает различие полных путей выполнения двух реализаций.'
        )
    else:
        ratio_text += 'Соотношение времени двух реализаций зависит от размера выборки.'

    best_counts = list(best_workers.values())
    if set(best_counts) == {1}:
        scaling = (
            'Для всех $N$ минимум получен при $q=1$. '
            f'При $q={workers[-1]}$ в корне дерева на поток приходится '
            f'в среднем $ {FEATURE_COUNT}/{workers[-1]}\\approx '
            f'{number(FEATURE_COUNT / workers[-1], 2)}$ признака. '
            'В дочерних узлах меньше документов и доступных признаков, '
            'но диспетчер запускает те же $q$ потоков при каждом поиске разбиения. '
            f'При $q>{logical}$ рабочих потоков больше, чем логических ядер. '
            'Выигрыш от разделения работы не компенсирует затраты на создание '
            'и присоединение потоков.'
        )
    elif max(best_counts) <= logical:
        scaling = (
            f'Минимумы получены при числе потоков не более {logical} логических ядер. '
            'При дальнейшем увеличении числа потоков возрастает число операций запуска и '
            'присоединения, а при превышении числа логических ядер часть потоков '
            'может ждать процессорного времени.'
        )
    else:
        scaling = (
            f'Для части выборок минимум получен при числе потоков больше '
            f'{logical} логических ядер. Одновременно выполняется не более '
            f'{logical} потоков. Значение минимума зависит также от распределения '
            'диапазонов признаков и затрат на планирование и синхронизацию.'
        )

    if len(set(best_counts)) == 1:
        conclusion = (
            'На всех пяти выборках время параллельного обучения '
            f'было минимальным при $q={best_counts[0]}$'
        )
    else:
        conclusion = (
            "Для выборок в порядке возрастания размера минимумы среди "
            "параллельных конфигураций получены при $q="
            + ", ".join(map(str, best_counts)) + "$ соответственно"
        )
    if all(timings[size, 0] < timings[size, q] for size, q in best_workers.items()):
        conclusion += ". Во всех случаях последовательная версия работала быстрее"

    figures = []
    x_labels = ",".join(map(str, workers))
    for index, size in enumerate(SIZES):
        if index == 2:
            figures.append(r"\clearpage")
        coordinates = " ".join(f"({q},{timings[size, q]:.9g})" for q in workers)
        figures.append(
            "\n".join([r"\begin{figure}[H]", r"\centering",
                       rf"\timechart{{{size}}}{{{x_labels}}}{{{coordinates}}}", r"\end{figure}"])
        )

    return "\n".join([
        r"\labmeasuredtrue",
        r"\labverifiedtrue" if report["functionalTestsPassed"] else "",
        command("labcores", str(logical)),
        command("labworkers", x_labels),
        command("labrepeats", str(repetitions)),
        command("labcomparison", "\n".join(
            row(size, f"${number(timings[size, 0])}$", f"${number(timings[size, 1])}$",
                f"${number(ratio, 2)}$") for size, ratio in zip(SIZES, ratios)
        )),
        command("labcomparisontext", ratio_text),
        command("labratiorange", ratio_range),
        command("labscalingtext", scaling),
        command("labcharts", "\n".join(figures)),
        command("labbest", "\n".join(
            row(size, q, f"${number(timings[size, q])}$",
                f"${number(timings[size, 0] / timings[size, q], 2)}$")
            for size, q in best_workers.items()
        )),
        command("labconclusion", conclusion),
    ]) + "\n"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("results", type=Path)
    parser.add_argument("output", type=Path)
    arguments = parser.parse_args()
    contents = render_dataset()
    if arguments.results.exists():
        report = json.loads(arguments.results.read_text(encoding="utf-8"))
        contents += render(report)
    arguments.output.write_text(contents, encoding="utf-8")


if __name__ == "__main__":
    main()
