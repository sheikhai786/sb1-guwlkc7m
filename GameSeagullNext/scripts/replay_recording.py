#!/usr/bin/env python3
"""Replay private footage through the shipped detector at 2 Hz, 640px long side."""
import ctypes,json,pathlib,subprocess,sys,collections
root=pathlib.Path(__file__).resolve().parents[1]
lib=ctypes.CDLL(str(root/'build/libseagull.so'));lib.sg_analyze.argtypes=[ctypes.c_void_p,ctypes.c_int,ctypes.c_int,ctypes.c_int];lib.sg_analyze.restype=ctypes.c_void_p;lib.sg_free.argtypes=[ctypes.c_void_p]
# Preserve dimensions explicitly; this fixture is portrait 512x1106.
w,h=296,640
p=subprocess.Popen(['ffmpeg','-v','error','-i',sys.argv[1],'-vf',f'fps=2,scale={w}:{h}','-pix_fmt','bgra','-f','rawvideo','-'],stdout=subprocess.PIPE)
rows=[]
while True:
 raw=p.stdout.read(w*h*4)
 if not raw:break
 assert len(raw)==w*h*4
 pointer=lib.sg_analyze(raw,w,h,w*4)
 try:s=json.loads(ctypes.string_at(pointer))
 finally:lib.sg_free(pointer)
 rows.append({'t':len(rows)/2,'state':s})
p.wait();assert p.returncode==0
pathlib.Path(sys.argv[2]).write_text(json.dumps(rows))
print(json.dumps({'sampledFrames':len(rows),'reasons':dict(collections.Counter(r['state']['reason'] for r in rows)),'guideFrames':sum(r['state']['guideConfidence']>=.62 for r in rows)}))
