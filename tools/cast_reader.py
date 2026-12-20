"""Minimal reader for .cast models and animations (the format ZoneTool writes)."""
import struct

_SIZE = {b"b": ("B", 1), b"h": ("H", 1), b"i": ("I", 1), b"l": ("Q", 1), b"f": ("f", 1), b"d": ("d", 1),
         b"2v": ("f", 2), b"3v": ("f", 3), b"4v": ("f", 4)}


class Node:
    def __init__(self, kind, key):
        self.kind, self.key, self.props, self.children = kind, key, {}, []

    def of(self, kind):
        return [c for c in self.children if c.kind == kind]

    def get(self, name, default=None):
        v = self.props.get(name)
        return default if not v else v

    def one(self, name, default=None):
        v = self.props.get(name)
        return default if not v else v[0]


def _node(data, at):
    kind, size, key, props, children = struct.unpack_from("<4sIQII", data, at)
    node, at = Node(kind.decode("latin1"), key), at + 24
    for _ in range(props):
        code, name_len, count = struct.unpack_from("<2sHI", data, at)
        at += 8
        name = data[at:at + name_len].decode("latin1")
        at += name_len
        code = code.strip(b"\0 ")
        if code == b"s":
            end = data.index(b"\0", at)
            node.props[name] = [data[at:end].decode("latin1")]
            at = end + 1
            continue
        fmt, width = _SIZE[code]
        flat = struct.unpack_from("<%d%s" % (count * width, fmt), data, at)
        at += struct.calcsize("<" + fmt) * count * width
        node.props[name] = list(flat) if width == 1 else [flat[i:i + width] for i in range(0, len(flat), width)]
    for _ in range(children):
        child, at = _node(data, at)
        node.children.append(child)
    return node, at


def load(path):
    data = open(path, "rb").read()
    assert data[:4] == b"cast", path
    roots, at = [], 16
    for _ in range(struct.unpack_from("<I", data, 8)[0]):
        root, at = _node(data, at)
        roots.append(root)
    return roots
