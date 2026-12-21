"""墨青灵脉 · 64×48 青岚谷地貌铺法生成器（纯函数，无运行时依赖）。

外圈三格由崖壁、山石与水岸围合，中央 58×42 格全部可建，与
SimWorld._terrain_buildable() 的 x∈[3,60]、y∈[3,44] 严格一致。
中央苔甸与古石径只是现有 16 种素材的纯装饰重排，不阻挡落位。
"""
from __future__ import annotations

MAP_W = 64
MAP_H = 48

TILE_IDS = [
    "meadow_a", "meadow_b", "meadow_c",
    "rocky_a", "rocky_b",
    "path_a",
    "cliff_top", "cliff_wall_a", "cliff_wall_b", "cliff_base",
    "water_a", "water_b",
    "shore_top", "shore_bottom", "shore_left", "shore_right",
]
IDX = {name: i for i, name in enumerate(TILE_IDS)}

MEADOW_A, MEADOW_B, MEADOW_C = 0, 1, 2
ROCKY_A, ROCKY_B = 3, 4
PATH_A = 5
CLIFF_TOP, CLIFF_WALL_A, CLIFF_WALL_B, CLIFF_BASE = 6, 7, 8, 9
WATER_A, WATER_B = 10, 11
SHORE_TOP, SHORE_BOTTOM, SHORE_LEFT, SHORE_RIGHT = 12, 13, 14, 15


def _h(x: int, y: int, salt: int = 0) -> int:
    return (x * 73 + y * 151 + (x * y) % 17 + salt * 37) % 997


def build_grid() -> list[list[int]]:
    grid: list[list[int]] = [[MEADOW_A for _ in range(MAP_W)] for _ in range(MAP_H)]

    # 1) 可建的青岚谷腹地：只铺苔甸三变体，古石径从谷中穿行。
    for y in range(3, 45):
        for x in range(3, 61):
            h = _h(x, y, 1)
            if h % 13 == 0:
                grid[y][x] = MEADOW_B
            elif h % 17 == 0 or h % 41 == 0:
                grid[y][x] = MEADOW_C
    for x in range(8, 57):
        trail_y = 23 + ((x * 5) // 9) % 3
        grid[trail_y][x] = PATH_A
        if x % 7 == 0:
            grid[trail_y + 1][x] = PATH_A
            grid[trail_y - 1][x + 1] = MEADOW_C

    # 2) 北缘断崖：顶缘、两层参差崖壁、崖脚，共三格。
    for x in range(MAP_W):
        grid[0][x] = CLIFF_TOP
        grid[1][x] = CLIFF_WALL_B if (x + 2) % 5 == 0 else CLIFF_WALL_A
        grid[2][x] = CLIFF_BASE

    # 3) 南缘水岸：上浅岸、两行水纹、下浅岸，共三格。
    for x in range(MAP_W):
        grid[45][x] = SHORE_TOP
        grid[46][x] = WATER_B if (x + 1) % 7 in (0, 1) else WATER_A
        grid[47][x] = SHORE_BOTTOM

    # 4) 东西两侧山石与水渠形水岸，把北崖与南水连成一圈。
    for y in range(3, 45):
        grid[y][0] = ROCKY_B if (y + 1) % 6 in (0, 3) else ROCKY_A
        grid[y][1] = SHORE_LEFT
        grid[y][2] = WATER_B if y % 9 in (0, 1) else WATER_A
        grid[y][61] = WATER_A
        grid[y][62] = WATER_B if y % 9 in (2, 3) else WATER_A
        grid[y][63] = SHORE_RIGHT

    return grid


def layout_payload() -> dict:
    """生成写入 pack/terrain/layout.json 的完全数据（atlas 偏移按 8 列排布）。"""
    cols = 8
    tiles = []
    for i, name in enumerate(TILE_IDS):
        tiles.append({
            "index": i,
            "id": name,
            "atlas_col": i % cols,
            "atlas_row": i // cols,
            "rect": [(i % cols) * 16, (i // cols) * 16, 16, 16],
        })
    return {
        "schema": "inkvein-layout-v1",
        "tile_size": 16,
        "atlas": "terrain/terrain_atlas.png",
        "atlas_size": [128, 32],
        "map_size": [MAP_W, MAP_H],
        "origin": [0, 0],
        "grid_order": "row_major_top_left",
        "tiles": tiles,
        "grid": build_grid(),
    }
