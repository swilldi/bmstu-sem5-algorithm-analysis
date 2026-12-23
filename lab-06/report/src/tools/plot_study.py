"""Build the study plot and appendix rows from the output of lab06 --study."""

import argparse
import sys
from decimal import Decimal, InvalidOperation
from itertools import cycle
from pathlib import Path
from tempfile import TemporaryDirectory

from matplotlib import rc_context
from matplotlib.figure import Figure
from matplotlib.ticker import MaxNLocator


HEADER = "α\tρ\tДни\tГраф 1\tГраф 2\tГраф 3\tВесь класс"


def read_results(source):
    """Read the TSV data block between the detailed header and summary."""
    lines = iter(enumerate(source.splitlines(), start=1))
    for _, line in lines:
        if line == HEADER:
            break
    else:
        raise ValueError("Не найдена таблица отклонений для графов 1, 2 и 3.")

    results = {}
    for line_number, line in lines:
        if not line.strip():
            break
        try:
            alpha_text, evaporation_text, days_text, *deviations_text = line.split("\t")
            alpha = Decimal(alpha_text)
            evaporation = Decimal(evaporation_text)
            days = int(days_text)
            deviations = tuple(map(int, deviations_text))
            if (
                not alpha.is_finite()
                or not 0 <= alpha <= 1
                or not evaporation.is_finite()
                or not 0 < evaporation < 1
                or days < 1
                or len(deviations) != 4
                or min(deviations) < 0
                or max(deviations[:3]) != deviations[3]
            ):
                raise ValueError
        except (InvalidOperation, ValueError) as error:
            raise ValueError(f"Строка {line_number} содержит неверные результаты.") from error

        setting = (alpha, evaporation, days)
        if setting in results:
            raise ValueError(f"Строка {line_number} повторяет набор параметров.")
        results[setting] = deviations

    if not results:
        raise ValueError("Таблица отклонений пуста.")
    alphas = sorted({alpha for alpha, _, _ in results})
    evaporations = sorted({evaporation for _, evaporation, _ in results})
    day_counts = sorted({days for _, _, days in results})
    if len(results) != len(alphas) * len(evaporations) * len(day_counts):
        raise ValueError("В таблице отклонений отсутствуют комбинации параметров.")
    return results, alphas, evaporations, day_counts


def format_decimal(value, separator):
    return format(value.normalize(), "f").replace(".", separator)


def write_table_rows(results, days, output):
    lines = []
    for (alpha, evaporation, day_count), deviations in sorted(results.items()):
        if day_count == days:
            columns = [
                f"${format_decimal(alpha, '{,}')}$",
                f"${format_decimal(evaporation, '{,}')}$",
                *(str(value) for value in deviations),
            ]
            lines.append(" & ".join(columns) + r" \\ \hline")
    output.write_text("\n".join(lines) + "\n", encoding="utf-8")


def plot_profile(results, alphas, evaporations, day_counts, output):
    with rc_context({
        "font.family": "DejaVu Serif",
        "font.size": 11,
        "mathtext.fontset": "dejavuserif",
        "pdf.fonttype": 42,
    }):
        figure = Figure(figsize=(6, 2.85), layout="constrained")
        axes = figure.subplots()
        styles = cycle((("o", "-"), ("s", "--"), ("^", ":"), ("D", "-.")))
        for days, (marker, line_style) in zip(day_counts, styles):
            profile = [
                min(results[alpha, evaporation, days][-1] for evaporation in evaporations)
                for alpha in alphas
            ]
            axes.plot(
                [float(alpha) for alpha in alphas],
                profile,
                label=rf"$t_{{\max}}={days}$",
                color="black",
                marker=marker,
                markersize=4,
                linestyle=line_style,
                linewidth=1.2,
            )

        axes.set_xlabel(r"$\alpha$")
        axes.set_ylabel("Отклонение по классу, с")
        axes.set_xticks(
            [float(alpha) for alpha in alphas],
            [format_decimal(alpha, ",") for alpha in alphas],
        )
        axes.set_xlim(-0.04, 1.04)
        axes.yaxis.set_major_locator(MaxNLocator(nbins=6, integer=True))
        axes.grid(axis="y", color="0.86", linewidth=0.6)
        axes.set_axisbelow(True)
        axes.legend(framealpha=1, edgecolor="0.65", fontsize=10)
        figure.savefig(
            output,
            metadata={"Title": "Отклонение по классу", "CreationDate": None},
        )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input", type=Path, help="output of lab06 --study, or - for stdin")
    parser.add_argument("output_dir", type=Path, help="directory for PDF and TeX rows")
    args = parser.parse_args()

    try:
        if args.input == Path("-"):
            source = sys.stdin.read()
        else:
            source = args.input.read_text(encoding="utf-8")
        results, alphas, evaporations, day_counts = read_results(source)
        args.output_dir.mkdir(parents=True, exist_ok=True)
        with TemporaryDirectory(dir=args.output_dir) as staging_dir:
            staging = Path(staging_dir)
            plot_profile(results, alphas, evaporations, day_counts, staging / "study-profile.pdf")
            for days in day_counts:
                write_table_rows(results, days, staging / f"study-{days}.tex")
            for output in staging.iterdir():
                output.replace(args.output_dir / output.name)
    except (OSError, ValueError) as error:
        parser.error(str(error))


if __name__ == "__main__":
    main()
