#!/usr/bin/env python3
"""Acceptance against manually labelled GAME guides, never shot outcomes.
Input screenshots stay local and are not copied into the repository.
Usage: python scripts/validate_device_guides.py /path/to/screenshots [library.so]
Requires Pillow. Tests the shipped C++ engine on rotations and brightness changes.
"""
import ctypes,json,math,pathlib,sys,time
from PIL import Image,ImageEnhance
root=pathlib.Path(__file__).resolve().parents[1]
lib=ctypes.CDLL(str(pathlib.Path(sys.argv[2]).resolve() if len(sys.argv)>2 else root/'build/libseagull.so'))
lib.sg_analyze.argtypes=[ctypes.c_void_p,ctypes.c_int,ctypes.c_int,ctypes.c_int];lib.sg_analyze.restype=ctypes.c_void_p;lib.sg_free.argtypes=[ctypes.c_void_p]
cases=[('IMG_8734.jpeg',(1173,452),None),('IMG_8735.jpeg',(673,247),((687,224),(724,171))),('IMG_8737.jpeg',(662,228),((687,224),(751,218))),('IMG_8738.jpeg',(665,165),None)]
results=[]
for name,contact,stub in cases:
 original=Image.open(pathlib.Path(sys.argv[1])/name);ow,oh=original.size
 for rotation in [0,90,180,270]:
  for brightness in [1.,.9,1.1]:
   image=original.rotate(rotation,expand=True);x,y=contact
   if rotation==90:x,y=y,ow-1-x
   elif rotation==180:x,y=ow-1-x,oh-1-y
   elif rotation==270:x,y=oh-1-y,x
   sw,sh=image.size;image.thumbnail((640,640));expected=(x*image.width/sw,y*image.height/sh)
   image=ImageEnhance.Brightness(image).enhance(brightness)
   raw=image.convert('RGBA').tobytes('raw','BGRA');started=time.perf_counter()
   pointer=lib.sg_analyze(raw,image.width,image.height,image.width*4)
   try:state=json.loads(ctypes.string_at(pointer))
   finally:lib.sg_free(pointer)
   milliseconds=(time.perf_counter()-started)*1000
   observed=state.get('guideContact') or (state['prediction'][0]['b'] if state['prediction'] else [0,0])
   error=math.dist(observed,expected);angle_error=None
   if stub:
    lines=[line for line in state['prediction'] if line['role']==1]
    if lines:
     a,b=stub;truth=math.atan2(b[1]-a[1],b[0]-a[0])-math.radians(rotation)
     a,b=lines[0]['a'],lines[0]['b'];angle=math.atan2(b[1]-a[1],b[0]-a[0]);angle_error=abs(math.degrees(math.atan2(math.sin(angle-truth),math.cos(angle-truth))))
   expected_count=6 if name=='IMG_8738.jpeg' else 7
   good=state['valid'] and len(state['balls'])==expected_count and error<2 and (not stub or (angle_error is not None and angle_error<5))
   results.append(dict(image=name,rotation=rotation,brightness=brightness,contactErrorPixels=round(error,3),objectDirectionErrorDegrees=round(angle_error,3) if angle_error is not None else None,detectedBalls=len(state['balls']),expectedBalls=expected_count,passed=good,hostMilliseconds=round(milliseconds,2)))
report={'basis':'Manually labelled visible game guides in four supplied stills; development fixtures, not held-out gameplay or shot-outcome validation','analysisLongSide':640,'cases':len(results),'passed':sum(x['passed'] for x in results),'maxContactErrorPixels':max(x['contactErrorPixels'] for x in results),'maxObjectDirectionErrorDegrees':max((x['objectDirectionErrorDegrees'] or 0) for x in results),'results':results}
output=root/'artifacts'/('guide-baseline.json' if len(sys.argv)>2 else 'guide-acceptance.json');output.write_text(json.dumps(report,indent=2))
print(json.dumps({k:v for k,v in report.items() if k!='results'},indent=2))
for result in results:
 if not result['passed']: print('FAIL',result)
if len(sys.argv)<=2: assert report['passed']==report['cases']
