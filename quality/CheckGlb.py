"""从打包的二进制曲线回读骨架，检查采样、朝向和动作连续性。"""
import json
import math
from pathlib import Path
import struct
import sys


def unpack(path):
    raw = memoryview(path.read_bytes())
    magic, version, size, n, kind = struct.unpack_from("<4sIII4s", raw)
    assert magic == b"glTF" and version == 2 and size == len(raw) and kind == b"JSON"
    root = json.loads(bytes(raw[20:20+n]))
    length, kind = struct.unpack_from("<I4s", raw, 20+n)
    chunk = raw[28+n:]
    assert kind == b"BIN\0" and length == len(chunk) == root["buffers"][0]["byteLength"]
    for a in root["bufferViews"]:
        assert a["buffer"] == 0 and a["byteOffset"] % 4 == 0
        assert 0 <= a["byteOffset"] < a["byteOffset"] + a["byteLength"] <= length
    return root, chunk


def read_values(root, chunk, k):
    # 仅解析本导出器使用的连续浮点采样，不依赖查看器的坐标系。
    spec = root["accessors"][k]
    view = root["bufferViews"][spec["bufferView"]]
    assert spec["componentType"] == 5126
    dim = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[spec["type"]]
    assert view["byteLength"] == 4 * dim * spec["count"]
    offset = view["byteOffset"]
    return list(struct.iter_unpack(f"<{dim}f", chunk[offset:offset+view["byteLength"]]))


def dot(a, b):
    return sum(x*y for x, y in zip(a, b))


def up(rotation):
    # 左手背甲法线沿局部正 X，四元数旋转后的 Y 分量就是与正上方夹角的余弦。
    x, y, z, w = rotation
    return 2*(x*y+z*w)


def local_offset(origin, orientation, target):
    # 右掌的世界旋转转置后，将左拳原点变换到随动的接收掌局部坐标。
    x,y,z,w = orientation
    axes = [(1-2*y*y-2*z*z, 2*(x*y+w*z), 2*(x*z-w*y)),
            (2*(x*y-w*z), 1-2*x*x-2*z*z, 2*(y*z+w*x)),
            (2*(x*z+w*y), 2*(y*z-w*x), 1-2*x*x-2*y*y)]
    delta = [t-o for t,o in zip(target,origin)]
    return [dot(axis,delta) for axis in axes]


def inspect(path, log_prefix):
    root, chunk = unpack(path)
    nodes = root["nodes"]
    extras = root["extras"]
    assert extras["fps"] == 24 and extras["contactFrame"] == 744
    assert len(nodes) == len(root["meshes"]) == 61
    by_name={n['name']:n['extras']['joint'] for n in nodes}
    assert by_name['左肩固定套筒']==74 and by_name['左肩伸缩轴']==75
    assert sorted(root["scenes"][0]["nodes"]) == list(range(len(nodes)))
    assert len({n["extras"]["joint"] for n in nodes}) == len(nodes)
    assert len(root["textures"])==7 and len(root["images"])==7
    assert all(type(t["sampler"]) is int and t["sampler"] in (0,1) for t in root["textures"])
    assert set(t["source"] for t in root["textures"])==set(range(7))
    for item in root["images"]:
        view=root["bufferViews"][item["bufferView"]]
        base=view["byteOffset"]
        assert chunk[base:base+8]==b"\x89PNG\r\n\x1a\n"
        width,height=struct.unpack_from(">II",chunk,base+16)
        assert width==1024 and height in (1024,512,256)
    for mesh in root["meshes"]:
        for primitive in mesh["primitives"]:
            attributes=primitive["attributes"]
            material=root["materials"][primitive["material"]]
            if "baseColorTexture" in material["pbrMetallicRoughness"]:
                assert "TEXCOORD_0" in attributes
            if "normalTexture" in material:
                assert "TANGENT" in attributes
            assert len({root["accessors"][ref]["count"] for ref in attributes.values()})==1
    palm, = [i for i, n in enumerate(nodes) if n["name"] == "左掌"]
    receiver, = [i for i,n in enumerate(nodes) if n["name"]=="右掌"]
    assert up(nodes[palm]["rotation"]) > .992
    triangles = sum(root["accessors"][p["indices"]]["count"]//3
                    for mesh in root["meshes"] for p in mesh["primitives"])
    assert triangles > 1000000 and len(root["animations"]) == 2
    print(log_prefix, "运动部件", len(nodes), "三角面", triangles, "材质分组", len(root["materials"]))
    for clip, start, end in zip(root["animations"], (707, 0), (847, 1344)):
        expected = {(i, p) for i in range(len(nodes)) for p in ("translation", "rotation")}
        times, = {s["input"] for s in clip["samplers"]}
        ticks = read_values(root, chunk, times)
        assert len(ticks) == 4*(end-start)+1
        assert max(abs(t[0]-i/96) for i, t in enumerate(ticks)) < .000003
        cosine = 1
        hands = {}
        for c in clip["channels"]:
            node = c["target"]["node"]
            name = c["target"]["path"]
            expected.remove((node, name))
            sampler = clip["samplers"][c["sampler"]]
            assert sampler["interpolation"] == "LINEAR"
            values = read_values(root, chunk, sampler["output"])
            assert len(values) == len(ticks)
            if node in (palm,receiver):
                hands[node,name]=values[4*(744-start):4*(807-start)+1]
            pose = values[4*(extras["defaultFrame"]-start)]
            default = nodes[node][name]
            if name == "translation":
                assert math.dist(default, pose) < .002
                assert max(map(math.dist, values[1:], values)) < 2.
            else:
                assert abs(dot(default, pose)) > .99999
                assert max(abs(dot(v, v)-1) for v in values) < .000001
                assert min(map(dot, values[1:], values)) > .92
                if node == palm:
                    cosine = min(up(q) for q in values[4*(744-start):4*(807-start)+1])
                    assert cosine > .992
        assert not expected
        position=[local_offset(*q) for q in zip(hands[receiver,"translation"],
                                              hands[receiver,"rotation"],
                                              hands[palm,"translation"])]
        drift=max(math.dist(p,position[0]) for p in position)
        assert len(position)==253 and drift<.001
        print(log_prefix, clip["name"], "采样点", len(ticks), "握持漂移 %.3f 毫米" % (1000*drift),
              "左拳背甲最大偏角 %.2f 度" % math.degrees(math.acos(cosine)))


if __name__ == "__main__":
    target = Path(sys.argv[1])
    prefix = f"[checkGlb 动作文件校验][file={target.name}]"
    inspect(target, prefix)
