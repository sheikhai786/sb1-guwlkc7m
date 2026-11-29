#!/usr/bin/env python3
"""Regression for supplied screenshots containing a PiP overlapping a pocket.
Screenshots stay local. These are visibility tests, NOT shot-accuracy tests.
Usage: python scripts/validate_device_guides.py /path/to/screenshots [library.so]
Requires Pillow. Uses the same whole-frame detector as the shipped extension.
"""
import ctypes,json,pathlib,sys,time
from PIL import Image,ImageEnhance
root=pathlib.Path(__file__).resolve().parents[1]
lib=ctypes.CDLL(str(pathlib.Path(sys.argv[2]).resolve() if len(sys.argv)>2 else root/'build/libseagull.so'))
lib.sg_analyze.argtypes=[ctypes.c_void_p,ctypes.c_int,ctypes.c_int,ctypes.c_int];lib.sg_analyze.restype=ctypes.c_void_p;lib.sg_free.argtypes=[ctypes.c_void_p]
names=['IMG_8734.jpeg','IMG_8735.jpeg','IMG_8737.jpeg','IMG_8738.jpeg','IMG_8745.jpeg','IMG_8746.jpeg','IMG_8763.jpeg']
results=[]
for name in names:
 original=Image.open(pathlib.Path(sys.argv[1])/name)
 for rotation in [0,90,180,270]:
  for brightness in [1.,.9,1.1]:
   image=original.rotate(rotation,expand=True);image.thumbnail((640,640))
   image=ImageEnhance.Brightness(image).enhance(brightness)
   raw=image.convert('RGBA').tobytes('raw','BGRA');started=time.perf_counter()
   pointer=lib.sg_analyze(raw,image.width,image.height,image.width*4)
   try:state=json.loads(ctypes.string_at(pointer))
   finally:lib.sg_free(pointer)
   milliseconds=(time.perf_counter()-started)*1000
   good=not state['valid'] and not state['prediction'] and not state['shots'] and ('Viewer covers' in state['reason'] or 'obstructed' in state['reason'])
   results.append(dict(image=name,rotation=rotation,brightness=brightness,passed=good,reason=state['reason'],accepted=state['valid'],hostMilliseconds=round(milliseconds,2)))
report={'basis':'Seven private supplied stills (including red cloth) with PiP covering a pocket, each rotated four ways and varied at three brightness levels. Expect suppression, not inferred hidden geometry. Development fixtures; not independent shots or device runtime validation.','analysisLongSide':640,'cases':len(results),'passed':sum(x['passed'] for x in results),'acceptedObstructedFrames':sum(x['accepted'] for x in results),'results':results}
output=root/'artifacts'/('occlusion-baseline.json' if len(sys.argv)>2 else 'occlusion-acceptance.json');output.write_text(json.dumps(report,indent=2))
print(json.dumps({k:v for k,v in report.items() if k!='results'},indent=2))
for result in results:
 if not result['passed']: print('FAIL',result)
if len(sys.argv)<=2: assert report['passed']==report['cases']
