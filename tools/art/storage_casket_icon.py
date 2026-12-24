"""Paint the original 32 px casket_of_creation inventory icon."""

from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / "assets/ui/storage/casket_of_creation.png"

PALETTE = {
    ".": None,
    "k": "#0a171d",  # ink outline
    "d": "#0f2229",  # deep jade shadow
    "j": "#123f45",
    "J": "#1d5f63",
    "t": "#2b8782",
    "T": "#48b3a6",
    "f": "#8cdcc8",  # jade glint
    "b": "#2c211f",
    "B": "#49332a",
    "w": "#6a4637",  # rosewood face
    "W": "#8f6348",  # lacquer sheen
    "g": "#7a4a24",
    "G": "#b37b37",
    "a": "#dfa345",
    "l": "#ffd784",  # warm gold edge
    "r": "#5a1d25",
    "R": "#992e34",
    "c": "#d95547",
    "p": "#f0a477",  # cinnabar glint
}

# Jade dome between swept gold shoulders; rosewood cabinet with bound corners.
PIXELS = [
    "................................",
    "................................",
    "................................",
    ".............kkkkkk.............",
    "...........ktTfffTTtk...........",
    ".........klaGTffTtJaGgk.........",
    ".......klaGGtTfTttJjGaggk.......",
    "......klagatTTtttJJJjGaggk......",
    ".....klaGgatTtttJJJjjGGaggk.....",
    "....klaGggtTttttJJJjjdGGaggk....",
    "....klaGgtTttttJJJJjjjdGaggk....",
    "...klaGGtTTttttJJJJJjjjdGGggk...",
    "...klagtTtttttJJJJJjjjjddGggk...",
    "..kgagtTtttttJJJJJJjjjjjddGggk..",
    "..kjjtTttttJJJklakJjjjjjdddddk..",
    ".klaaGGaaaaGGklaGgkGGGGgggggggk.",
    ".kgaaaGGGGGGklaaaGgkggggggggggk.",
    "..kkkkkkkkkkklaaGggkkkkkkkkkkk..",
    "..kllaaGBBBklaaaGGggkBBBaGGggk..",
    "..klaaGwwwwklarccrGgkwwwwaGGgk..",
    "..kaGgwwwwwklacpcRGgkwwwwwGggk..",
    "..kGgwwwWWwklaccRrGgkwwwwBBGgk..",
    "..kgwwwWWWwkaGrRrrggkwwwBBBBgk..",
    "..kWwwWWWwwwkGaGggkwwwwwwwBBbk..",
    "..kawwwWWwwwwkaGggkwwwwBBBBBgk..",
    "..kagwwwwwwwwwkGgkwwwwwwwwBggk..",
    "..kaGgwwwwwwwwwwwwwwwwwwwwGggk..",
    "..kaaGgBBBBBBBBBBBBBBBBBBGGggk..",
    "..klaaGGbbbbbbbbbbbbbbbbGGgggk..",
    "..kkkkkkkkkkkkkkkkkkkkkkkkkkkk..",
    "................................",
    "................................",
]


def rgba(hex_color: str) -> tuple[int, int, int, int]:
    return tuple(int(hex_color[i : i + 2], 16) for i in (1, 3, 5)) + (255,)


def main() -> None:
    assert len(PIXELS) == 32 and all(len(row) == 32 for row in PIXELS)
    image = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    for y, row in enumerate(PIXELS):
        for x, key in enumerate(row):
            if PALETTE[key] is not None:
                image.putpixel((x, y), rgba(PALETTE[key]))
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    image.save(OUTPUT, format="PNG", optimize=True)


if __name__ == "__main__":
    main()
