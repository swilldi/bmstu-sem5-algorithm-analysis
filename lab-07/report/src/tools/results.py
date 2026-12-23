"""Проверка счётчиков по префиксам образца и генерация таблиц и гистограмм."""
import csv
from itertools import product
from pathlib import Path
import sys

LENGTHS = (200, 400, 600, 800, 1000)
PLACES = {"start": "Начало", "middle": "Середина", "end": "Конец"}
WORDS = ("static", "main", "func", "print")
BINARY = "bin_search_1"
RECURSIVE = "bin_search_recursion"
SHARED = {600: 1, 800: 3, 1000: 5}
REPEATED = {200: 1, 400: 2, 600: 3, 800: 5, 1000: 7}


def check(row, root):
    n, p, mode = int(row["n"]), row["pattern"], row["mode"]
    blocks = row["blocks"].split(",")
    code = [(root / (b + ".swift")).read_text(encoding="utf-8") for b in blocks]
    blanks = n + 1 - sum(map(len, code))
    assert 0 <= blanks < len(code)
    text = ("\n".join(code[:blanks + 1]) + "".join(code[blanks + 1:])).removesuffix("\n")
    assert len(text) == n and all(s.endswith("}\n") for s in code)
    m = len(p)
    hits = [i for i in range(n - m + 1) if text.startswith(p, i)]
    if p == BINARY:
        assert blanks == len(blocks) - 1 and blocks.count(RECURSIVE) == SHARED[n]
        index = blocks.index(BINARY)
        assert hits == [sum(map(len, code[:index])) + index + 5]
        assert row["place"] == ("start" if index == 0 else "end" if index == len(blocks) - 1 else "middle")
    elif p == RECURSIVE:
        assert blocks.count(RECURSIVE) == REPEATED[n]
        assert hits[0] == 5 and len(hits) == 2 * REPEATED[n]
    elif p in ("static", "main"):
        assert blanks == 0
        start = sum(map(len, code[:blocks.index("main")]))
        assert hits == [start + (12 if p == "main" else 0)]
        if row["place"] == "middle":
            assert abs(start - n / 2) <= 20
        else:
            assert start == (0 if row["place"] == "start" else n - 37)

    early = int(mode == "first")
    if early:
        hits = hits[:1]
    assert list(map(int, row["positions"].split(","))) == hits
    r = len(hits)
    windows = hits[0] + 1 if early else n - m + 1
    consumed = hits[0] + m if early else n

    # Сумма длин общих префиксов всех просмотренных окон и образца.
    matched = sum(text.startswith(p[:k], i) for k in range(1, m + 1) for i in range(windows))
    standard = matched + windows - r
    assert windows <= standard <= windows * m
    # У этих слов начальная буква уникальна внутри образца. Каждый
    # неудачный старт даёт ровно один откат. Незавершённых префиксов нет.
    assert p[0] not in p[1:] and (early or text[-1] == "}")
    back = text[:consumed].count(p[0]) - r
    success = sum(text.startswith(p[:k], i) for k in range(1, m + 1) for i in range(consumed - k + 1))
    kmp = consumed + back
    assert consumed <= kmp <= 2 * consumed - (m if early else 1)
    if p == BINARY:
        # В каждом ложном старте совпадает 11 символов, КМП делает один возврат.
        assert standard - kmp == 10 * text[:consumed].count(RECURSIVE)
    elif p == RECURSIVE:
        assert standard - kmp == (m - 1) * (r - 1)
    expected = dict(standardC=standard, standardA=1 + 2 * windows + matched - early,
                    prefixC=m - 1, prefixA=2 * m + 1, kmpC=kmp,
                    kmpA=2 + consumed + success + back + r - early)
    for key, value in expected.items():
        if int(row[key]) != value:
            raise ValueError(f"{row}: {key} = {row[key]}, ожидалось {value}")
    return dict(expected, hits=hits, blocks=blocks)


def table(path, rows):
    lines = [" & ".join(map(str, row)) + r" \\ \hline" for row in rows]
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def histogram(path, groups, step, ticks, lengths=LENGTHS):
    """Каждая группа соответствует длине текста и содержит одну или две пары."""
    double = len(groups[0]) == 2
    height = 33 if double else 46
    result = [r"\begin{tikzpicture}[x=1mm,y=1mm,every node/.style={font=\small,inner sep=1pt}]"]
    for j in range(ticks + 1):
        y = height * j / ticks
        result.append(fr"\draw[black!20] (0,{y}) -- (138,{y});")
        result.append(fr"\node[left] at (-1,{y}) {{{j * step}}};")
    assert len(lengths) == len(groups)
    width = 138 / len(groups)
    for i, (n, pairs) in enumerate(zip(lengths, groups)):
        center = (i + 0.5) * width
        if i:
            result.append(fr"\draw[black!18] ({i*width},0) -- ++(0,{height});")
        for k, (a, b) in enumerate(pairs):
            x = center + (k * 13 - 6.5 if double else 0)
            w = 5.1 if double else min(13, width / 3)
            for shift, v, fill in [(-1, a, "stdbar"), (1, b, "kmpbar")]:
                assert 0 <= v <= step * ticks
                mid = x + shift * (w + 0.6) / 2
                y = height * v / (step * ticks)
                result.append(fr"\draw[fill={fill},draw=black!85,line width=.35pt] "
                              fr"({mid-w/2},0) rectangle ({mid+w/2},{y});")
                if not double:
                    result.append(fr"\node[above] at ({mid},{y+0.4}) {{{v}}};")
            if double:
                label = "С" if k == 0 else "И"
                result.append(fr"\node[below] at ({x},-0.4) {{{label}}};")
        y = -5.5 if double else -0.5
        result.append(fr"\node[below] at ({center},{y}) {{{n}}};")
    result.extend([fr"\draw (0,{height}) |- (138,0);", r"\end{tikzpicture}"])
    path.write_text("\n".join(result) + "\n", encoding="utf-8")


def savings_chart(path, savings):
    """Отрицательное значение означает, что КМП потребовал больше сравнений."""
    lines = [r"\begin{tikzpicture}[x=4.4mm,y=11mm,every node/.style={font=\small}]"]
    for tick in range(0, 21, 5):
        lines.append(fr"\draw[black!20] ({tick},0) -- ({tick},4);")
        lines.append(fr"\node[below] at ({tick},0) {{{tick}}};")
    for i, (label, value) in enumerate(savings):
        y = 3.5 - i
        fill = "kmpbar" if value >= 0 else "stdbar"
        lines.append(fr"\node[left] at (-1,{y}) {{\texttt{{{label}}}}};")
        lines.append(fr"\draw[fill={fill},line width=.35pt] (0,{y-.26}) rectangle ({value},{y+.26});")
        lines.append(fr"\node[right] at ({max(value, 0)},{y}) {{{percent(value)}\,\%}};")
    lines.extend([r"\draw (0,4) |- (20,0);", r"\end{tikzpicture}"])
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def percent(value):
    return f"{value:.1f}".replace(".", ",")


def long_names(out, data):
    def costs(n, p, place="start", mode="all"):
        row = data[n, place, p, mode]
        return row["standardC"], row["kmpC"] + row["prefixC"]

    rows = []
    for n in SHARED:
        row = [n]
        for place in PLACES:
            first = data[n, place, BINARY, "first"]
            row.extend([first["hits"][0], *costs(n, BINARY, place, "first")])
            assert costs(n, BINARY, place) == costs(n, BINARY)
        rows.append(row)
    table(out / "first-binary.tex", rows)

    for tag, p, lengths, ticks in [("binary", BINARY, SHARED, 6), ("recursive", RECURSIVE, REPEATED, 7)]:
        groups = [[costs(n, p)] for n in lengths]
        histogram(out / f"all-{tag}.tex", groups, 200, ticks, lengths)

    rows = []
    for n, copies in REPEATED.items():
        r = data[n, "start", RECURSIVE, "all"]
        standard, total = costs(n, RECURSIVE)
        rows.append([n, copies, len(r["hits"]), standard, r["kmpC"], total, standard - total,
                     percent(100 * (standard - total) / standard)])
    table(out / "repeated.tex", rows)

    rows, savings = [], []
    for p in ("static", "func", BINARY, RECURSIVE):
        r = data[1000, "start", p, "all"]
        standard, total = costs(1000, p)
        label = p.replace("_", r"\_")
        rows.append([label, len(p), len(r["hits"]), standard, r["kmpC"], r["prefixC"],
                     total, standard - total])
        savings.append((label, 100 * (standard - total) / standard))
    table(out / "comparison.tex", rows)
    savings_chart(out / "savings.tex", savings)


def generate(tsv, root):
    out = tsv.parent
    data = {}
    with tsv.open(encoding="utf-8") as stream:
        for row in csv.DictReader(stream, delimiter="\t"):
            key = (int(row["n"]), row["place"], row["pattern"], row["mode"])
            assert key not in data
            data[key] = check(row, root)
    modes = ("first", "all")
    base = set(product(LENGTHS, PLACES, WORDS, modes))
    shared = set(product(SHARED, PLACES, [BINARY], modes))
    repeated = set(product(REPEATED, ["start"], [RECURSIVE], modes))
    assert set(data) == base | shared | repeated
    for n, place, p, mode in data:
        if mode == "first":
            assert data[n, place, p, mode]["blocks"] == data[n, place, p, "all"]["blocks"]
    print(f"Проверено строк с результатами: {len(data)}")
    long_names(out, data)

    def pair(n, place, p, mode):
        r = data[n, place, p, mode]
        return r["standardC"], r["kmpC"]

    for place, step, ticks in [("start", 5, 4), ("middle", 150, 4), ("end", 250, 4)]:
        groups = [[pair(n, place, p, "first") for p in WORDS[:2]] for n in LENGTHS]
        histogram(out / f"first-{place}.tex", groups, step, ticks)
    for tag, words in [("single", WORDS[:2]), ("multiple", WORDS[2:])]:
        rows = []
        for n, place in product(LENGTHS, PLACES):
            row = [n, PLACES[place]]
            for p in words:
                r = data[n, place, p, "first"]
                row += [r["hits"][0], r["standardC"], r["kmpC"]]
            rows.append(row)
        table(out / f"first-{tag}.tex", rows)

    rows = []
    for p in WORDS:
        groups = []
        for n in LENGTHS:
            assert len({pair(n, place, p, "all") for place in PLACES}) == 1
            r = data[n, "start", p, "all"]
            groups.append([pair(n, "start", p, "all")])
            total = r["kmpC"] + r["prefixC"]
            rows.append([fr"\texttt{{{p}}}", n, len(r["hits"]), r["standardC"], r["kmpC"],
                         total, r["standardC"] - total, r["standardA"], r["kmpA"]])
        histogram(out / f"all-{p}.tex", groups, 200, 6)
    table(out / "all-results.tex", rows)

    rows = []
    for mode, title in [("first", "Первое"), ("all", "Все")]:
        for prep, label in [(False, "Поиск"), (True, "С подготовкой")]:
            diff = [r["standardC"] - r["kmpC"] - (r["prefixC"] if prep else 0)
                    for key, r in data.items() if key in base and key[3] == mode]
            rows.append([title, label, sum(d < 0 for d in diff), diff.count(0),
                         sum(d > 0 for d in diff), sum(diff)])
    table(out / "summary.tex", rows)


if __name__ == "__main__":
    generate(Path(sys.argv[1]), Path(sys.argv[2]))
