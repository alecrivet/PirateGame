"""Writes voxel models as binary glTF (.glb) files with vertex colors."""
import json
import struct

FLOAT, USHORT, UINT = 5126, 5123, 5125
VERTICES, INDICES = 34962, 34963


def srgb_to_linear(value):
    """0-255 sRGB to 0-1 linear, which is what glTF vertex colors use."""
    c = value / 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def write_glb(path, root):
    writer = _Writer()
    writer.add_node(root, (0, 0, 0))
    gltf = {
        "asset": {"version": "2.0", "generator": "PirateGame art"},
        # Makes Godot use this node as the scene's root instead of adding another above it.
        "extensionsUsed": ["GODOT_single_root"],
        "extensions": {"GODOT_single_root": {}},
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": writer.nodes,
        "meshes": writer.meshes,
        "materials": [{
            "name": "Voxels",
            "pbrMetallicRoughness": {"metallicFactor": 0, "roughnessFactor": 1},
        }],
        "accessors": writer.accessors,
        "bufferViews": writer.views,
        "buffers": [{"byteLength": len(writer.blob)}],
    }
    text = json.dumps(gltf, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    with open(path, "wb") as file:
        file.write(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(writer.blob)))
        file.write(struct.pack("<I4s", len(text), b"JSON") + text)
        file.write(struct.pack("<I4s", len(writer.blob), b"BIN\0") + writer.blob)


class _Writer:
    def __init__(self):
        self.nodes, self.meshes, self.accessors, self.views = [], [], [], []
        self.blob = bytearray()

    def add_node(self, part, parent_pivot):
        index = len(self.nodes)
        node = {"name": part.name}
        self.nodes.append(node)
        offset = [round(a - b, 6) for a, b in zip(part.pivot, parent_pivot)]
        if any(offset):
            node["translation"] = offset
        if part.model:
            node["mesh"] = self.add_mesh(part)
        children = [self.add_node(child, part.pivot) for child in part.children]
        if children:
            node["children"] = children
        return index

    def add_mesh(self, part):
        size = part.model.voxel_size
        positions, normals, colors, indices = [], [], [], []
        for face in part.model.faces():
            first = len(positions)
            color = [round(srgb_to_linear(c) * 65535) for c in face.color] + [65535]
            for corner in face.corners:
                positions.append([corner[i] * size - part.pivot[i] for i in range(3)])
                normals.append(face.normal)
                colors.append(color)
            indices += [first, first + 1, first + 2, first, first + 2, first + 3]
        # Bounds must match the stored 32-bit values exactly.
        stored = [struct.unpack("<3f", struct.pack("<3f", *p)) for p in positions]
        bounds = {"min": [min(axis) for axis in zip(*stored)], "max": [max(axis) for axis in zip(*stored)]}
        small = len(positions) < 65535
        self.meshes.append({"name": part.name, "primitives": [{
            "attributes": {
                "POSITION": self.add_values(positions, "f", FLOAT, "VEC3", VERTICES, bounds),
                "NORMAL": self.add_values(normals, "f", FLOAT, "VEC3", VERTICES),
                "COLOR_0": self.add_values(colors, "H", USHORT, "VEC4", VERTICES, {"normalized": True}),
            },
            "indices": self.add_values([[i] for i in indices], "H" if small else "I",
                                       USHORT if small else UINT, "SCALAR", INDICES),
            "material": 0,
        }]})
        return len(self.meshes) - 1

    def add_values(self, rows, code, component, shape, target, extra=None):
        data = struct.pack(f"<{len(rows) * len(rows[0])}{code}", *(value for row in rows for value in row))
        self.views.append({"buffer": 0, "byteOffset": len(self.blob), "byteLength": len(data), "target": target})
        self.blob += data + b"\0" * (-len(data) % 4)
        self.accessors.append({"bufferView": len(self.views) - 1, "componentType": component,
                               "count": len(rows), "type": shape, **(extra or {})})
        return len(self.accessors) - 1
