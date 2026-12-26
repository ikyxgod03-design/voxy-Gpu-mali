"""Build the Fabric production JAR with JDK 21. Run from the source root."""
from hashlib import sha256
import os
from pathlib import Path
import re
import subprocess
from tempfile import TemporaryDirectory
import zipfile

ROOT = Path(__file__).resolve().parent
CACHE = ROOT / "build" / "cache"
OUTPUT = ROOT / "build" / "Radiance-Mobile-RT-0.2.0-alpha.1-fabric-1.21.11.jar"
MAVEN = "https://repo.maven.apache.org/maven2/"


def fetch(name, url, digest):
    path = CACHE / name
    if not path.exists():
        path.parent.mkdir(parents=True, exist_ok=True)
        subprocess.run(["curl", "-fsSL", url, "-o", path.with_suffix(".part")], check=True)
        if sha256(path.with_suffix(".part").read_bytes()).hexdigest() != digest:
            raise ValueError("Invalid download: " + name)
        path.with_suffix(".part").replace(path)
    if sha256(path.read_bytes()).hexdigest() != digest:
        raise ValueError("Invalid cache entry: " + name)
    return path


def verify_mappings(tiny):
    lines = [s.split('\t') for s in tiny.read_text().splitlines()]
    classes = {r[1]: r[2] for r in lines if r[0] == "CLASS"}
    def remap(match):
        name = match[1]
        return "L" + classes.get(name, name) + ";"
    actual = {(classes.get(owner, owner), name, re.sub(r"L([^;]+);", remap, desc))
              for kind, owner, desc, _, name in (r for r in lines if len(r) == 5)
              if kind in ("FIELD", "METHOD")}
    target = ("method_22710(Lnet/minecraft/class_9922;Lnet/minecraft/class_9779;Z"
              "Lnet/minecraft/class_4184;Lorg/joml/Matrix4f;Lorg/joml/Matrix4f;"
              "Lorg/joml/Matrix4f;Lcom/mojang/blaze3d/buffers/GpuBufferSlice;Lorg/joml/Vector4f;Z)V")
    expectations = [
        (761, "method_22710", target[len("method_22710"):]),
        (310, "field_1697", "Ljava/io/File;"),
        (310, "method_1551", "()Lnet/minecraft/class_310;"),
        (310, "method_1522", "()Lnet/minecraft/class_276;"),
        (310, "field_1687", "Lnet/minecraft/class_638;"),
        (276, "field_1481", "I"),
        (276, "field_1482", "I"),
        (276, "method_30277", "()Lcom/mojang/blaze3d/textures/GpuTexture;"),
        (276, "method_30278", "()Lcom/mojang/blaze3d/textures/GpuTexture;"),
        (10868, "method_68427", "()I"),
        ("11200$class_11297", "method_71156", "()Lnet/minecraft/class_243;"),
        (243, "field_1352", "D"),
        (243, "field_1351", "D"),
        (243, "field_1350", "D"),
        (1937, "method_8532", "()J"),
        (1937, "method_8430", "(F)F"),
        (1937, "method_27983", "()Lnet/minecraft/class_5321;"),
        (1937, "field_25179", "Lnet/minecraft/class_5321;"),
        (1922, "method_8320", "(Lnet/minecraft/class_2338;)Lnet/minecraft/class_2680;"),
        ("2338$class_2339", "method_10103", "(III)Lnet/minecraft/class_2338$class_2339;"),
        ("4970$class_4971", "method_26216", "()Z"),
        ("4970$class_4971", "method_26213", "()I"),
        ("4970$class_4971", "method_26204", "()Lnet/minecraft/class_2248;"),
        ("4970$class_4971", "method_26205", "(Lnet/minecraft/class_1922;Lnet/minecraft/class_2338;)Lnet/minecraft/class_3620;"),
        (3620, "field_16011", "I"),
        (4970, "method_63499", "()Ljava/lang/String;"),
    ]
    for owner, name, desc in expectations:
        if ("net/minecraft/class_" + str(owner), name, desc) not in actual:
            raise ValueError("Unsupported MC mapping: " + name + desc)
    print(f"Verified {len(expectations)} member descriptors, including WorldRenderer.render, against Fabric 1.21.11.")
    return target


def compile_headers(folder):
    # API declarations for compilation without distributing game code. They
    # cannot render, are not test doubles for the game, and never go in the JAR.
    declarations = {
        310: """class class_310 {
            public java.io.File field_1697;
            public static native class_310 method_1551();
            public native class_276 method_1522();
            public class_638 field_1687;
        }""",
        276: """class class_276 {
            public int field_1481, field_1482;
            public native com.mojang.blaze3d.textures.GpuTexture method_30277();
            public native com.mojang.blaze3d.textures.GpuTexture method_30278();
        }""",
        10868: """class class_10868 extends com.mojang.blaze3d.textures.GpuTexture {
            public native int method_68427();
        }""",
        243: "class class_243 { public double field_1352, field_1351, field_1350; }",
        4184: "class class_4184 { public native class_243 method_71156(); }",
        638: "abstract class class_638 extends class_1937 {}",
        1937: """abstract class class_1937 implements class_1922 {
            public static class_5321 field_25179;
            public native long method_8532();
            public native float method_8430(float partial);
            public native class_5321 method_27983();
        }""",
        5321: "class class_5321 {}",
        1922: "interface class_1922 { class_2680 method_8320(class_2338 p); }",
        2338: """class class_2338 {
            public static class class_2339 extends class_2338 {
                public native class_2339 method_10103(int x,int y,int z);
            }
        }""",
        2680: """class class_2680 {
            public native boolean method_26216();
            public native int method_26213();
            public native class_2248 method_26204();
            public native class_3620 method_26205(class_1922 v, class_2338 p);
        }""",
        3620: "class class_3620 { public int field_16011; }",
        2248: "class class_2248 { public native String method_63499(); }",
        9922: "interface class_9922 {}",
        9779: "interface class_9779 {}",
        761: "class class_761 {}",
    }
    (folder / "GpuTexture.java").write_text(
        "package com.mojang.blaze3d.textures; public class GpuTexture {}")
    for key, decl in declarations.items():
        (folder / f"class_{key}.java").write_text("package net.minecraft; public " + decl)
    (folder / "GpuBufferSlice.java").write_text(
        "package com.mojang.blaze3d.buffers; public class GpuBufferSlice {}")
    subprocess.run(["javac", "--release", "21", "-d", folder, *folder.glob("*.java")], check=True)
    return folder


def lwjgl(module, digest, native=False):
    filename = module + "-3.3.3" + ("-natives-linux" if native else "") + ".jar"
    return fetch(filename, MAVEN + "org/lwjgl/" + module + "/3.3.3/" + filename, digest)


def libraries():
    return [lwjgl("lwjgl", "dc9c7b2d48e8396d68895f8902ffa01e46253de44dfe927533ff09457ebfeec4"),
            lwjgl("lwjgl-opengl", "5062da750e5f7ec89e27e8b67b7d40fa8c4b16890159e35f828116ce6c8eca1e")]


def files(folder):
    return {p.relative_to(folder).as_posix(): p.read_bytes() for p in folder.rglob("*") if p.is_file()}


def main():
    mixin = fetch("mixin.jar", MAVEN + "net/fabricmc/sponge-mixin/0.17.0+mixin.0.8.7/sponge-mixin-0.17.0+mixin.0.8.7.jar",
                  "e7889fcd185e4199052dcbcf0fe2128581cbf8630aea7feb37429667b1ba49a9")
    joml = fetch("joml.jar", MAVEN + "org/joml/joml/1.10.8/joml-1.10.8.jar",
                 "bf19510145178df82cd3bd37edd514c13f411531ec5545299fd3abcbc98fe7c2")
    tiny = fetch("1.21.11.tiny", "https://raw.githubusercontent.com/FabricMC/intermediary/916868752f6935dda70c4490404641a701335d81/mappings/1.21.11.tiny",
                 "d54cd7b17e0d43634fe5657e535d40a040a3f3b0c4eae2c4c174e29f66244b3c")
    target = verify_mappings(tiny)
    with TemporaryDirectory(dir=ROOT / "build") as tmp:
        work = Path(tmp)
        out = work / "classes"
        client = os.environ.get("MC_INTERMEDIARY_JAR")
        api = Path(client).resolve(strict=True) if client else compile_headers(work)
        print("Compilation classpath:", "intermediary client" if client else "mapping-checked headers only")
        classpath = os.pathsep.join(map(str, (api, mixin, joml, *libraries())))
        subprocess.run(["javac", "--release", "21", "-proc:none", "-cp", classpath, "-d", out,
                        *sorted((ROOT / "src").rglob("*.java"))], check=True)
        payload = files(out)
    if target.encode() not in payload["id/radiancemobile/mixin/WorldPass.class"]:
        raise ValueError("Injected method descriptor differs from Fabric mapping")
    payload.update(files(ROOT / "resources"))
    for folder in ("src", "resources", "tests"):
        for path, data in files(ROOT / folder).items():
            if "__pycache__" not in path:
                payload["META-INF/source/" + folder + "/" + path] = data
    for name in ("build.py", "README.md"):
        payload["META-INF/source/" + name] = (ROOT / name).read_bytes()
    with zipfile.ZipFile(OUTPUT, "w") as jar:
        for path, data in sorted(payload.items()):
            jar.writestr(zipfile.ZipInfo(path), data, compress_type=zipfile.ZIP_DEFLATED)
    print(OUTPUT, sha256(OUTPUT.read_bytes()).hexdigest())


if __name__ == "__main__":
    main()
