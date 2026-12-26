import json
import os
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory
from zipfile import ZipFile

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from build import OUTPUT, CACHE, ROOT, compile_headers, libraries, lwjgl

with ZipFile(OUTPUT) as jar:
    if jar.testzip() or json.loads(jar.read('fabric.mod.json'))['depends']['minecraft'] != '1.21.11':
        raise ValueError('Incorrect artifact')
    for path in jar.namelist():
        if path.endswith('.class') and not path.startswith('id/radiancemobile/'):
            raise ValueError('Unexpected class ' + path)
deps = [
    *libraries(), CACHE / 'joml.jar',
    lwjgl('lwjgl-egl', 'c8911dc6724538cc14e54c85ff3c6d9c2b7ea64eaa1abddd0fe91d7e7807aa03'),
    lwjgl('lwjgl', 'e663738c519a06f6d659882fa8e4e09af7f10e921929ee5cc54a7587f62ed4c9', True),
    lwjgl('lwjgl-opengl', 'd823a92c6a2810b5112da304dcc6abcd4cb102706f74f7e934a223cea2051250', True),
]
with TemporaryDirectory(dir=ROOT / 'build') as tmp:
    api = compile_headers(Path(tmp))
    cp = os.pathsep.join(map(str, [OUTPUT, api, *deps]))
    subprocess.run(['javac', '--release', '21', '-cp', cp, '-d', api, ROOT / 'tests/Scene.java'], check=True)
    os.environ.setdefault('EGL_PLATFORM', 'surfaceless')
    subprocess.run(['java', '-Xverify:all', '-cp', cp, 'id.radiancemobile.Scene', tmp], check=True)
