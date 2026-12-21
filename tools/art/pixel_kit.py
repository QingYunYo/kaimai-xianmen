"""墨青灵脉 · 资产绘制工具箱（原创像素画，无抗锯齿）。

只负责像素级绘制与基础轮廓，不参与运行时逻辑。所有颜色必须来自 PALETTE，
保证三组资产与未来新增资产共享同一套视觉语言。
"""
from __future__ import annotations

from pathlib import Path
from typing import Iterable

from PIL import Image, ImageDraw

# ---- 墨青灵脉全局调色板（RGB；alpha 由画布决定） ----
HEX: dict[str, str] = {
    "ink": "#0a171d",
    "deep": "#0f2229",
    "night": "#16323a",
    "slate_d": "#1c3b43",
    "slate": "#274b53",
    "stone_d": "#346166",
    "stone": "#4a7c79",
    "stone_l": "#6ea497",
    "stone_h": "#9bcab7",
    "moss_d": "#1b3a35",
    "moss": "#2c5346",
    "moss_l": "#417058",
    "moss_h": "#628c68",
    "moss_deep": "#122c2a",
    "moss_mid": "#23473f",
    "jade_d": "#123f45",
    "jade": "#1d5f63",
    "teal": "#2b8782",
    "teal_l": "#48b3a6",
    "foam": "#8cdcc8",
    "ice": "#d6f4e4",
    "white": "#fff7df",
    "blue_d": "#1b4763",
    "blue": "#2d7295",
    "cyan": "#54b0cb",
    "cyan_l": "#9ce3e2",
    "brown_d": "#2c211f",
    "brown": "#49332a",
    "wood": "#6a4637",
    "wood_l": "#8f6348",
    "clay_d": "#6a3129",
    "clay": "#9b4c3a",
    "clay_l": "#ca714f",
    "peach": "#f0a477",
    "plaster_d": "#9e9684",
    "plaster": "#cfc7ae",
    "plaster_l": "#f1ead7",
    "gold_d": "#7a4a24",
    "gold": "#b37b37",
    "amber": "#dfa345",
    "gold_l": "#ffd784",
    "plum_d": "#30263f",
    "plum": "#50385e",
    "plum_l": "#78517e",
    "lilac": "#a777ad",
    "lav_l": "#d6aed8",
    "leaf_d": "#1b3f2b",
    "leaf": "#2c653c",
    "leaf_l": "#529b4f",
    "lime": "#a6d467",
    "lime_l": "#e0f09c",
    "red_d": "#5a1d25",
    "red": "#992e34",
    "red_l": "#d95547",
}

PALETTE: dict[str, tuple[int, int, int]] = {
    name: tuple(int(h[i : i + 2], 16) for i in (1, 3, 5)) for name, h in HEX.items()
}


def rgba(color: str) -> tuple[int, int, int, int]:
    """把调色板名转成不透明 RGBA；未知颜色直接报错，防止手工十六进制漂移。"""
    if color not in PALETTE:
        raise KeyError(f"未登记的调色板颜色：{color}（请先加入 pixel_kit.HEX）")
    r, g, b = PALETTE[color]
    return (r, g, b, 255)


def from_hex(color: str) -> tuple[int, int, int, int]:
    value = color.lstrip("#")
    return (int(value[0:2], 16), int(value[2:4], 16), int(value[4:6], 16), 255)


class Art:
    """一张纯像素画布：所有写入像素的 alpha 固定 255，空白保持 (0,0,0,0)。"""

    def __init__(self, width: int, height: int):
        self.width = width
        self.height = height
        self.img = Image.new("RGBA", (width, height), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.img)

    # ---- 基础像素 ----
    def px(self, x: int, y: int, color: str) -> None:
        if 0 <= x < self.width and 0 <= y < self.height:
            self.img.putpixel((x, y), rgba(color))

    def rect(self, x0: int, y0: int, x1: int, y1: int, color: str) -> None:
        """闭区间矩形（含边界）；自动裁剪到画布内。"""
        x0, x1 = sorted((x0, x1))
        y0, y1 = sorted((y0, y1))
        x0, y0 = max(0, x0), max(0, y0)
        x1, y1 = min(self.width - 1, x1), min(self.height - 1, y1)
        if x0 > x1 or y0 > y1:
            return
        self.d.rectangle([x0, y0, x1, y1], fill=rgba(color))

    def hline(self, x0: int, x1: int, y: int, color: str) -> None:
        self.rect(x0, y, x1, y, color)

    def vline(self, x: int, y0: int, y1: int, color: str) -> None:
        self.rect(x, y0, x, y1, color)

    def poly(self, points: Iterable[tuple[int, int]], color: str) -> None:
        pts = list(points)
        if pts:
            self.d.polygon(pts, fill=rgba(color))

    def ellipse(self, x0: int, y0: int, x1: int, y1: int, color: str, outline: str | None = None) -> None:
        box = [min(x0, x1), min(y0, y1), max(x0, x1), max(y0, y1)]
        if outline is None:
            self.d.ellipse(box, fill=rgba(color))
        else:
            self.d.ellipse(box, fill=rgba(color), outline=rgba(outline))

    def ring(self, x0: int, y0: int, x1: int, y1: int, color: str) -> None:
        self.d.ellipse([min(x0, x1), min(y0, y1), max(x0, x1), max(y0, y1)], outline=rgba(color), width=1)

    def line(self, points: Iterable[tuple[int, int]], color: str, width: int = 1) -> None:
        self.d.line(list(points), fill=rgba(color), width=width)

    def circle_px(self, cx: int, cy: int, radius: float) -> list[tuple[int, int]]:
        """返回粗糙但干净的整数圆盘像素（用于法阵、眼睛、炉口）。"""
        out: list[tuple[int, int]] = []
        r2 = radius * radius
        for y in range(self.height):
            for x in range(self.width):
                if (x - cx) ** 2 + (y - cy) ** 2 <= r2:
                    out.append((x, y))
        return out

    def disc(self, cx: int, cy: int, radius: float, color: str) -> None:
        for x, y in self.circle_px(cx, cy, radius):
            self.px(x, y, color)

    def arc_px(self, cx: float, cy: float, radius: float, start_deg: float, end_deg: float, color: str, thickness: float = 0.8) -> None:
        """按角度步进画无抗锯齿像素弧（法阵纹/炉耳/涟漪）。"""
        steps = max(8, int(abs(end_deg - start_deg) * radius / 18.0))
        for i in range(steps + 1):
            deg = start_deg + (end_deg - start_deg) * i / steps
            import math

            rad = math.radians(deg)
            x = int(round(cx + math.cos(rad) * radius))
            y = int(round(cy + math.sin(rad) * radius))
            if thickness <= 1.0:
                self.px(x, y, color)
            else:
                for dy in range(-int(thickness), int(thickness) + 1):
                    for dx in range(-int(thickness), int(thickness) + 1):
                        if dx * dx + dy * dy <= thickness * thickness + 0.5:
                            self.px(x + dx, y + dy, color)

    # ---- ASCII 精灵（物品 / 图标） ----
    def stamp_ascii(self, rows: list[str], cmap: dict[str, str], ox: int = 0, oy: int = 0) -> None:
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                if ch not in ". ":
                    if ch not in cmap:
                        raise KeyError(f"ASCII 第 {y} 行用了未映射的字符 {ch!r}")
                    self.px(ox + x, oy + y, cmap[ch])

    # ---- 轮廓 / 阴影 / 输出 ----
    def opaque(self, x: int, y: int) -> bool:
        if not (0 <= x < self.width and 0 <= y < self.height):
            return False
        return self.img.getpixel((x, y))[3] == 255

    def outline(self, color: str = "ink", eight_way: bool = False) -> None:
        """给所有不透明像素外侧加 1px 深墨描边（只写空白像素，不覆盖已有绘制）。"""
        targets: list[tuple[int, int]] = []
        nbrs = [(-1, 0), (1, 0), (0, -1), (0, 1)]
        if eight_way:
            nbrs += [(-1, -1), (1, -1), (-1, 1), (1, 1)]
        for y in range(self.height):
            for x in range(self.width):
                if self.opaque(x, y):
                    continue
                for dx, dy in nbrs:
                    if self.opaque(x + dx, y + dy):
                        targets.append((x, y))
                        break
        for x, y in targets:
            self.px(x, y, color)

    def cast(self, dx: int = 2, dy: int = 2, color: str = "ink", max_alpha: float = 0.35) -> None:
        """可选投影烘焙（alpha 曲线仅作用于写出的影像素）。用于 2x2 建筑外扩的少量落影。"""
        r, g, b = PALETTE[color]
        alpha = int(round(255 * max_alpha))
        for y in range(self.height):
            for x in range(self.width):
                sx, sy = x - dx, y - dy
                if self.opaque(sx, sy) and not self.opaque(x, y):
                    self.img.putpixel((x, y), (r, g, b, alpha))

    def add_pixels(self, pixels: Iterable[tuple[int, int]], color: str) -> None:
        for x, y in pixels:
            self.px(x, y, color)

    def save(self, path: Path) -> None:
        path.parent.mkdir(parents=True, exist_ok=True)
        self.img.save(path, "PNG", optimize=True)

    def copy(self) -> "Art":
        other = Art(self.width, self.height)
        other.img = self.img.copy()
        other.d = ImageDraw.Draw(other.img)
        return other

    def mirror_x(self) -> "Art":
        other = Art(self.width, self.height)
        other.img = self.img.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        other.d = ImageDraw.Draw(other.img)
        return other

    def fit_display(self, width: int, height: int) -> "Art":
        """Keep the drawn silhouette and palette, but resample to the on-screen pixel frame."""
        other = Art(width, height)
        other.img = self.img.resize((width, height), Image.Resampling.NEAREST)
        other.d = ImageDraw.Draw(other.img)
        return other


def from_ascii(width: int, height: int, rows: list[str], cmap: dict[str, str], auto_outline: bool = False, outline_color: str = "ink") -> Art:
    if len(rows) != height:
        raise ValueError(f"ASCII 精灵应有 {height} 行，实际 {len(rows)} 行")
    for i, row in enumerate(rows):
        if len(row) != width:
            raise ValueError(f"ASCII 第 {i} 行长度应为 {width}，实际 {len(row)}：{row!r}")
    art = Art(width, height)
    art.stamp_ascii(rows, cmap)
    if auto_outline:
        art.outline(outline_color)
    return art


def quantize_alpha(img: Image.Image, threshold: int = 128) -> Image.Image:
    """二值透明：alpha>=threshold -> 255，其余 -> 0 并把透明像素归一为 (0,0,0,0)。"""
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    src = img.load()
    dst = out.load()
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, a = src[x, y]
            if a >= threshold:
                dst[x, y] = (r, g, b, 255)
    return out
