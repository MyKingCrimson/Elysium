"""Finds the hollows of the tidal beaches that keep their water when the sea draws away, and writes src/shared/SeaPoolData.lua.
python3 tools/pools.py <heights.json of the tidal ground>. Run it again whenever those heights change."""
import heapq, json, os, sys

LOWEST = {"long_strand": -27, "wine_sands": -27, "dalbry_flats": -30, "beleth_skerries": -18, "merfolk_tables": -24, "silent_shore": -14}
DEEP, CELLS, ABOVE, LARGEST = 0.7, 2, 1.0, 60  # least depth in studs, least cells, studs above the lowest water, most cells (a basin larger than this is a lake, not a pool)
AROUND = [(1, 0), (-1, 0), (0, 1), (0, -1)]


def fill(rows, cols, y):
    """The height to which water would stand in every cell if it could only run off over the edge."""
    level, heap = [None] * len(y), []
    for i in range(len(y)):
        r, c = divmod(i, cols)
        if r in (0, rows - 1) or c in (0, cols - 1):
            level[i] = y[i]
            heapq.heappush(heap, (y[i], i))
    while heap:
        v, i = heapq.heappop(heap)
        r, c = divmod(i, cols)
        for dr in (-1, 0, 1):
            for dc in (-1, 0, 1):
                a, b = r + dr, c + dc
                if 0 <= a < rows and 0 <= b < cols and level[a * cols + b] is None:
                    j = a * cols + b
                    level[j] = max(v, y[j])
                    heapq.heappush(heap, (level[j], j))
    return level


def boxes(cells):
    """Covers a set of (row, column) with few rectangles."""
    left, out = set(cells), []
    while left:
        r, c = min(left)
        w = 1
        while (r, c + w) in left:
            w += 1
        h = 1
        while all((r + h, c + k) in left for k in range(w)):
            h += 1
        left -= {(r + i, c + k) for i in range(h) for k in range(w)}
        out.append((r, c, h, w))
    return out


def main(path):
    data = json.load(open(path))
    (x0, z0), size = data["origin"], data["cell"]
    lines, total = [], 0
    for beach in data["beaches"]:
        rows, cols, y, new = beach["rows"], beach["cols"], beach["y"], beach["new"]
        level, seen = fill(rows, cols, y), set()
        for start in range(len(y)):
            if start in seen or level[start] - y[start] < 0.05:
                continue
            stack, cells = [start], []
            seen.add(start)
            while stack:
                k = stack.pop()
                cells.append(k)
                r, c = divmod(k, cols)
                for dr, dc in AROUND:
                    j = (r + dr) * cols + c + dc
                    if 0 <= r + dr < rows and 0 <= c + dc < cols and j not in seen and level[j] - y[j] >= 0.05:
                        seen.add(j)
                        stack.append(j)
            top = level[start]
            low = min(cells, key=lambda k: y[k])
            if not (CELLS <= len(cells) <= LARGEST and top - y[low] >= DEEP and LOWEST[beach["id"]] + ABOVE < top < -1 and new[low]):
                continue
            # one cell of rim, so that the ground itself draws the bank; never out over lower ground
            wide = {divmod(k, cols) for k in cells}
            for r, c in list(wide):
                for dr in (-1, 0, 1):
                    for dc in (-1, 0, 1):
                        a, b = r + dr, c + dc
                        if 0 <= a < rows and 0 <= b < cols and y[a * cols + b] > top + 0.05:
                            wide.add((a, b))
            r, c = divmod(low, cols)
            at = lambda row, col: (x0 + (beach["col0"] + col) * size, z0 + (beach["row0"] + row) * size)
            x, z = at(r + 0.5, c + 0.5)
            parts = []
            for br, bc, h, w in boxes(wide):
                px, pz = at(br + h / 2, bc + w / 2)
                parts.append("{ %g, %g, %g, %g }" % (px, pz, w * size, h * size))
            total += len(parts)
            lines.append("\t{ x = %g, z = %g, y = %.1f, deep = %.1f, boxes = { %s } }," % (x, z, top, top - y[low], ", ".join(parts)))
    here = os.path.dirname(os.path.abspath(__file__))
    with open(here + "/../src/shared/SeaPoolData.lua", "w", newline="\n") as f:
        f.write("--!strict\n-- Purpose: the hollows of the tidal beaches that keep their water at ebb. Written by tools/pools.py, do not edit.\n"
                "-- Dependencies: none. Public: a list; x, z = the deepest spot, y = the water's height, deep = its depth there, boxes = { middle x, middle z, width, length }.\n"
                "return {\n" + "\n".join(lines) + "\n} :: { { x: number, z: number, y: number, deep: number, boxes: { { number } } } }\n")
    print(len(lines), "pools,", total, "pieces")


main(sys.argv[1])
