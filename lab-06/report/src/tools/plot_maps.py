"""Build the flight maps and time tables from the report's graph data."""

import argparse
import json
import math
from fractions import Fraction
from itertools import permutations
from pathlib import Path

import matplotlib

matplotlib.use("Agg")

import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle
from matplotlib.ticker import MultipleLocator


Point = tuple[float, float]
Bounds = tuple[Point, Point]
DETOUR_START = 3
DETOUR_END = 4


def avoids_interior(start: Point, end: Point, bounds: Bounds) -> bool:
    # Intersect the open parameter intervals in which each coordinate is inside.
    lower, upper = Fraction(0), Fraction(1)
    for origin, destination, left, right in zip(start, end, *bounds):
        delta = Fraction(destination) - Fraction(origin)
        if delta == 0:
            if not left < origin < right:
                return True
            continue
        crossings = sorted(
            (Fraction(bound) - Fraction(origin)) / delta for bound in (left, right)
        )
        lower = max(lower, crossings[0])
        upper = min(upper, crossings[1])
    return lower >= upper


def flight_seconds(start: Point, end: Point, airspeed: float, wind: Point) -> float:
    dx, dy = end[0] - start[0], end[1] - start[1]
    length = math.hypot(dx, dy)
    wind_along = (wind[0] * dx + wind[1] * dy) / length
    wind_across = (wind[0] * dy - wind[1] * dx) / length
    ground_speed = wind_along + math.sqrt(airspeed**2 - wind_across**2)
    return 1000 * length / ground_speed


def shortest_flight(
    start: Point, end: Point, bounds: Bounds, airspeed: float, wind: Point
) -> tuple[Point, ...]:
    (west, south), (east, north) = bounds
    corners = [(west, south), (east, south), (east, north), (west, north)]
    best_time = math.inf
    best_route = ()
    for count in range(len(corners) + 1):
        for via in permutations(corners, count):
            route = (start, *via, end)
            legs = list(zip(route, route[1:]))
            if not all(avoids_interior(a, b, bounds) for a, b in legs):
                continue
            seconds = sum(flight_seconds(a, b, airspeed, wind) for a, b in legs)
            if seconds < best_time:
                best_time = seconds
                best_route = route

    if not best_route:
        raise ValueError("Не найден путь вокруг горной зоны.")
    return best_route


def write_map(
    path: Path,
    cities: list[Point],
    bounds: Bounds,
    detour: tuple[Point, ...],
    wind: Point,
    plot_bounds: Bounds,
) -> None:
    (west, south), (east, north) = bounds
    (min_x, min_y), (max_x, max_y) = plot_bounds
    figure, axes = plt.subplots(figsize=(150 / 25.4, 64 / 25.4))
    figure.subplots_adjust(left=0.08, bottom=0.15, right=0.97, top=0.91)
    axes.set(xlim=(min_x - 1.3, max_x + 1.5), ylim=(min_y - 1.0, max_y + 2.7))
    axes.set_aspect("equal", adjustable="box")
    axes.xaxis.set_major_locator(MultipleLocator(5))
    axes.yaxis.set_major_locator(MultipleLocator(5))
    axes.tick_params(length=2.5, width=0.6, pad=2.5)
    for edge in ("top", "right"):
        axes.spines[edge].set_visible(False)
    for edge in ("bottom", "left"):
        axes.spines[edge].set_linewidth(0.6)
    axes.set_axisbelow(True)
    axes.grid(color="0.87", linewidth=0.55)
    axes.text(1.015, -0.02, r"$x$", transform=axes.transAxes, ha="left", va="top")
    axes.text(0, 1.015, r"$y$", transform=axes.transAxes, ha="center", va="bottom")

    mountain = Rectangle(
        (west, south), east - west, north - south,
        facecolor="0.83", edgecolor="0.35", linewidth=0.7, zorder=2,
    )
    axes.add_patch(mountain)
    if len(detour) > 2:
        direct = (detour[0], detour[-1])
        axes.plot(*zip(*direct), color="0.38", linewidth=0.8, linestyle=(0, (3, 2)), zorder=3)

    axes.plot(*zip(*detour[:-1]), color="black", linewidth=1.1, zorder=4)
    axes.annotate(
        "", xy=detour[-1], xytext=detour[-2],
        arrowprops={
            "arrowstyle": "-|>", "color": "black", "lw": 1.1,
            "shrinkA": 0, "shrinkB": 3, "mutation_scale": 7,
        },
        zorder=4,
    )
    axes.scatter(*zip(*cities), color="black", s=11, linewidths=0, zorder=5)
    for city, point in enumerate(cities):
        x_offset = {0: -3, 1: 3, DETOUR_START: -4, DETOUR_END: 4}.get(city, 0)
        axes.annotate(
            str(city), point, xytext=(x_offset, 4), textcoords="offset points",
            ha="center", va="bottom", zorder=5,
        )

    wind_speed = math.hypot(*wind)
    if wind_speed:
        # Give the wind indicator its own arrow and use the actual wind direction.
        wind_x, wind_y = (2 * component / wind_speed for component in wind)
        center_x, center_y = max_x - 2.8, max_y + 1.1
        axes.annotate(
            "", xy=(center_x + wind_x, center_y + wind_y),
            xytext=(center_x - wind_x, center_y - wind_y),
            arrowprops={"arrowstyle": "-|>", "color": "black", "lw": 0.7},
            annotation_clip=False,
        )
        axes.text(center_x - abs(wind_y) / 2, center_y + 0.26, "ветер", ha="center", va="bottom")

    figure.savefig(path, metadata={"CreationDate": None})
    plt.close(figure)


def write_times(path: Path, matrix: list[list[int]]) -> None:
    size = len(matrix)
    lines = [
        r"\begin{tabular}{|c|*{" + str(size) + r"}{c|}}",
        r"\hline",
        " & ".join([r"$i\backslash j$", *map(str, range(size))]) + r" \\",
        r"\hhline{|" + ":".join(["="] * (size + 1)) + "|}",
    ]
    lines.extend(
        " & ".join(map(str, [i, *row])) + r" \\ \hline"
        for i, row in enumerate(matrix)
    )
    lines.append(r"\end{tabular}")
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("graphs", type=Path)
    parser.add_argument("output_dir", type=Path)
    options = parser.parse_args()

    data = json.loads(options.graphs.read_text(encoding="utf-8"))
    airspeed = data["airspeed"]
    wind = tuple(data["wind"])
    if airspeed <= math.hypot(*wind):
        parser.error("Скорость аппарата должна превышать скорость ветра.")

    graphs = data["graphs"]
    x, y = zip(*(point for graph in graphs for point in graph["cities"] + graph["mountainBounds"]))
    plot_bounds = ((min(x), min(y)), (max(x), max(y)))
    options.output_dir.mkdir(parents=True, exist_ok=True)
    plt.rcParams.update({"font.family": "DejaVu Serif", "font.size": 9, "pdf.fonttype": 42})
    for graph in graphs:
        number = graph["id"]
        cities = [tuple(point) for point in graph["cities"]]
        bounds = tuple(tuple(point) for point in graph["mountainBounds"])
        detour = shortest_flight(cities[DETOUR_START], cities[DETOUR_END], bounds, airspeed, wind)
        write_map(options.output_dir / f"map-{number}.pdf", cities, bounds, detour, wind, plot_bounds)
        write_times(options.output_dir / f"times-{number}.tex", graph["times"])


if __name__ == "__main__":
    main()
