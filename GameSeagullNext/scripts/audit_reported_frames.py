#!/usr/bin/env python3
"""Local-only replay. User screenshots are never included in the repository.
Usage: python scripts/audit_reported_frames.py /path/to/private/screenshots
This reports detector output, not trajectory accuracy or device validation.
"""
import ctypes, json, pathlib, sys
from PIL import Image
root=pathlib.Path(__file__).resolve().parents[1]
lib=ctypes.CDLL(str(root/'build/libseagull.so'))
lib.sg_analyze.argtypes=[ctypes.c_void_p,ctypes.c_int,ctypes.c_int,ctypes.c_int]
lib.sg_analyze.restype=ctypes.c_void_p
lib.sg_free.argtypes=[ctypes.c_void_p]
results=[]
for name in ['IMG_8896.jpeg','IMG_8897(1).jpeg','IMG_8981.jpeg','IMG_8893.jpeg','IMG_8891.jpeg','IMG_8980.jpeg']:
    im=Image.open(pathlib.Path(sys.argv[1])/name);im.thumbnail((640,640))
    raw=im.convert('RGBA').tobytes('raw','BGRA')
    pointer=lib.sg_analyze(raw,im.width,im.height,im.width*4)
    try: state=json.loads(ctypes.string_at(pointer))
    finally: lib.sg_free(pointer)
    results.append({'fixture':name,'state':state})
print(json.dumps({'scope':'Diagnostic replay, not passing acceptance or accuracy evidence','results':results},indent=2))
