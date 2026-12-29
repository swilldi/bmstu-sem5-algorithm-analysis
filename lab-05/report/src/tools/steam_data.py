"""Prepare the fixed Steam Store Games sample used in lab 04."""

import argparse
import csv
import hashlib
import io
from decimal import Decimal
from pathlib import Path
from tempfile import NamedTemporaryFile


SOURCE_SHA256 = "783087562c9bab27faf7c4c1c8040269489ab2fc2054549971be01eb6c007f99"
SAMPLE_SHA256 = "b7370c5c5cbb88dbd0e6f6406febbccfb181fb2792064cad038849ddb41ac417"
TRAINING_SIZES = (500, 1000, 1500, 2000, 2500)
VALIDATION_SIZE = 256
SEED = 42
MIN_REVIEWS = 20

# The order is part of the experiment because feature indices break ties in the tree.
FEATURE_GROUPS = {
    "platforms": ("windows", "mac", "linux"),
    "genres": (
        "Action", "Adventure", "Casual", "Early Access", "Free to Play", "Gore",
        "Indie", "Massively Multiplayer", "Racing", "RPG", "Simulation", "Sports",
        "Strategy", "Violent",
    ),
    "categories": (
        "Single-player", "Multi-player", "Online Multi-Player", "Local Multi-Player",
        "Cross-Platform Multiplayer", "Co-op", "Online Co-op", "Local Co-op",
        "Shared/Split Screen", "Full controller support", "Partial Controller Support",
        "Steam Cloud", "Steam Workshop", "Steam Leaderboards", "Steam Trading Cards",
        "Includes level editor", "VR Support",
    ),
    "steamspy_tags": (
        "2D", "Anime", "Arcade", "Atmospheric", "Board Game", "Bullet Hell",
        "Card Game", "City Builder", "Classic", "Comedy", "Exploration", "Fantasy",
        "Female Protagonist", "Fighting", "First-Person", "FPS", "Great Soundtrack",
        "Hack and Slash", "Hidden Object", "Horror", "JRPG", "Management", "Mystery",
        "Open World", "Pixel Graphics", "Platformer", "Point & Click", "Puzzle",
        "Retro", "Rogue-like", "RTS", "Sandbox", "Sci-fi", "Shoot 'Em Up", "Shooter",
        "Space", "Stealth", "Story Rich", "Survival", "Tactical", "Tower Defense",
        "Turn-Based", "Turn-Based Strategy", "Visual Novel", "VR", "Walking Simulator",
        "World War II", "Zombies",
    ),
}

SCALAR_FEATURES = (
    ("english = 1", lambda row: row["english"] == "1"),
    ("price = 0", lambda row: Decimal(row["price"]) == 0),
    ("price >= 10", lambda row: Decimal(row["price"]) >= 10),
    ("required_age >= 18", lambda row: int(row["required_age"]) >= 18),
    ("achievements >= 10", lambda row: int(row["achievements"]) >= 10),
)

FEATURE_COUNT = sum(map(len, FEATURE_GROUPS.values())) + len(SCALAR_FEATURES)


def row_features(row):
    for column, vocabulary in FEATURE_GROUPS.items():
        values = set(row[column].split(";"))
        yield from (value in values for value in vocabulary)
    yield from (predicate(row) for _, predicate in SCALAR_FEATURES)


def sampling_key(row):
    app_id = int(row["appid"])
    digest = hashlib.sha256(f"{SEED}:{app_id}".encode("ascii")).digest()
    return digest, app_id


def prepare(source, destination):
    raw = source.read_bytes()
    if hashlib.sha256(raw).hexdigest() != SOURCE_SHA256:
        raise ValueError("Ожидается исходный steam.csv из Steam Store Games, версия 3 (Kaggle)")

    by_class = ([], [])
    reader = csv.DictReader(io.StringIO(raw.decode("utf-8-sig"), newline=""))
    for row in reader:
        positive = int(row["positive_ratings"])
        total = positive + int(row["negative_ratings"])
        if total >= MIN_REVIEWS:
            label = int(5 * positive >= 4 * total)
            by_class[label].append(row)

    per_class = (TRAINING_SIZES[-1] + VALIDATION_SIZE) // 2
    for games in by_class:
        if len(games) < per_class:
            raise ValueError("Недостаточно игр одного из классов")
        games.sort(key=sampling_key)

    destination.parent.mkdir(parents=True, exist_ok=True)
    with NamedTemporaryFile(dir=destination.parent, delete=False) as stream:
        temporary = Path(stream.name)
    try:
        with temporary.open("w", encoding="ascii", newline="") as stream:
            writer = csv.writer(stream, lineterminator="\n")
            for negative, positive in zip(by_class[0][:per_class], by_class[1][:per_class]):
                writer.writerow([0, *map(int, row_features(negative))])
                writer.writerow([1, *map(int, row_features(positive))])
        if hashlib.sha256(temporary.read_bytes()).hexdigest() != SAMPLE_SHA256:
            raise ValueError("Подготовленная выборка отличается от описанной в отчёте")
        temporary.replace(destination)
    finally:
        temporary.unlink(missing_ok=True)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    parser.add_argument("destination", type=Path)
    arguments = parser.parse_args()
    try:
        prepare(arguments.source, arguments.destination)
    except (OSError, ValueError) as error:
        parser.exit(1, f"Ошибка подготовки Steam Store Games: {error}\n")


if __name__ == "__main__":
    main()
