"""Audit the checked-in glTF snapshot without running Blender or changing models.

Run from the project root: python3 tools/yongchang/audit_models.py --output ...
Requires Pillow for embedded/external texture dimensions.
"""
import argparse
import hashlib
import io
import json
import struct
from pathlib import Path
from urllib.parse import unquote, urlparse

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]


def fingerprint(path):
    return {"bytes": path.stat().st_size,
            "sha256": hashlib.sha256(path.read_bytes()).hexdigest()}


def inspect_model(path):
    raw = path.read_bytes()
    binary = None
    if path.suffix == ".glb":
        magic, version, length = struct.unpack_from("<4sII", raw)
        if magic != b"glTF" or version != 2 or length != len(raw):
            raise ValueError("invalid GLB header")
        cursor = 12
        document = None
        while cursor < len(raw):
            size, kind = struct.unpack_from("<II", raw, cursor)
            cursor += 8
            chunk = raw[cursor:cursor + size]
            if len(chunk) != size:
                raise ValueError("truncated GLB chunk")
            if kind == 0x4E4F534A:
                document = json.loads(chunk)
            elif kind == 0x004E4942:
                binary = chunk
            cursor += size
        if document is None:
            raise ValueError("missing GLB JSON")
    else:
        document = json.loads(raw)

    dependencies = set()

    def resolve(uri):
        if urlparse(uri).scheme or uri.startswith("/"):
            raise ValueError("non-local URI: " + uri)
        target = (path.parent / unquote(uri)).resolve()
        target.relative_to(ROOT)
        dependencies.add(target.relative_to(ROOT).as_posix())
        return target.read_bytes()

    buffers = []
    for buffer in document.get("buffers", []):
        payload = resolve(buffer["uri"]) if "uri" in buffer else binary
        if payload is None or len(payload) < buffer["byteLength"]:
            raise ValueError("missing/truncated buffer")
        buffers.append(payload)

    images = []
    for item in document.get("images", []):
        if "uri" in item:
            payload = resolve(item["uri"])
        else:
            view = document["bufferViews"][item["bufferView"]]
            offset = view.get("byteOffset", 0)
            payload = buffers[view["buffer"]][offset:offset + view["byteLength"]]
        with Image.open(io.BytesIO(payload)) as texture:
            images.append({"name": item.get("name", item.get("uri", "embedded")),
                           "width": texture.width, "height": texture.height,
                           "encoded_bytes": len(payload)})

    triangle_counts = []
    for mesh in document.get("meshes", []):
        triangles = 0
        for primitive in mesh["primitives"]:
            if primitive.get("mode", 4) != 4:
                raise ValueError("non-triangle primitive; extend audit before counting")
            accessor = primitive.get("indices", primitive["attributes"]["POSITION"])
            count = document["accessors"][accessor]["count"]
            triangles += count // 3
        triangle_counts.append(triangles)

    return {**fingerprint(path),
            "mesh_definitions": len(triangle_counts),
            "triangles_mesh_definitions": sum(triangle_counts),
            "triangles_all_mesh_nodes": sum(triangle_counts[n["mesh"]]
                                            for n in document.get("nodes", []) if "mesh" in n),
            "materials": len(document.get("materials", [])),
            "skin_joint_counts": [len(s["joints"]) for s in document.get("skins", [])],
            "animations": [a.get("name", "unnamed") for a in document.get("animations", [])],
            "images": images,
            "dependencies": sorted(dependencies)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    model_root = ROOT / "assets/yongchang/models"
    models, errors = {}, []
    for path in sorted(model_root.rglob("*")):
        if path.suffix not in (".gltf", ".glb"):
            continue
        relative = path.relative_to(ROOT).as_posix()
        try:
            models[relative] = inspect_model(path)
        except Exception as exc:
            errors.append({"path": relative, "error": str(exc)})

    inventory = {}
    for directory in ("assets/yongchang/models", "assets/yongchang/materials",
                      "art-source/yongchang", "tools/yongchang"):
        for path in sorted((ROOT / directory).rglob("*")):
            if (not path.is_file() or "__pycache__" in path.parts
                    or path.suffix in (".pyc", ".import", ".uid")
                    or (directory == "tools/yongchang" and path.suffix != ".py")):
                continue
            inventory[path.relative_to(ROOT).as_posix()] = fingerprint(path)

    report = {"schema": 1, "model_count": len(models), "errors": errors,
              "notes": ["Triangle totals describe mesh definitions/all mesh nodes in each file, not a frame's draw count.",
                        "Joint counts are exported skin entries, not counts of weighted or deform bones.",
                        "Encoded bytes are disk sizes, not GPU memory or download compression sizes.",
                        "Structural audit does not certify appearance, animation collisions, LOD or performance."],
              "models": models, "inventory": inventory}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n")
    print(f"Audited {len(models)} models, {len(inventory)} files; {len(errors)} errors")
    for error in errors:
        print(error)
    return bool(errors)


if __name__ == "__main__":
    raise SystemExit(main())
