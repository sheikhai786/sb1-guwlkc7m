#!/usr/bin/env python3
"""Private-video diagnostic. No video/images are uploaded. Fits are provisional,
not a calibrated runtime profile. Coordinates are original recording pixels.
Usage: python scripts/analyze_recording.py VIDEO OUTPUT_DIRECTORY
Requires ffmpeg, numpy, scipy. Resamples to explicit 30 Hz.
"""
import sys,subprocess,json,pathlib,ctypes,collections
import numpy as np
from scipy import ndimage as ndi
video,out=sys.argv[1:];out=pathlib.Path(out);out.mkdir(parents=True,exist_ok=True)
meta=json.loads(subprocess.check_output(['ffprobe','-v','quiet','-select_streams','v:0','-show_entries','stream=width,height','-of','json',video]))['streams'][0]
w,h=meta['width'],meta['height'];fps=30
proc=subprocess.Popen(['ffmpeg','-v','error','-i',video,'-vf','fps=30','-f','rawvideo','-pix_fmt','rgb24','-'],stdout=subprocess.PIPE)
rows=[];i=0
# This recording-specific region is manually verified against the video; it is
# deliberately NOT a replacement for general app table detection.
x0,x1,y0,y1=104,407,291,891
while True:
 raw=proc.stdout.read(w*h*3)
 if not raw:break
 if len(raw)!=w*h*3:raise RuntimeError('Truncated frame')
 im=np.frombuffer(raw,np.uint8).reshape(h,w,3)
 region=im[y0:y1,x0:x1].astype(np.int16)
 mask=(region.min(2)>180)&(region.max(2)-region.min(2)<45)
 dist=ndi.distance_transform_edt(mask)
 peaks=(dist==ndi.maximum_filter(dist,15))&(dist>=5.0)
 yy,xx=np.where(peaks);cand=sorted([(float(dist[y,x]),float(x+x0),float(y+y0)) for y,x in zip(yy,xx)],reverse=True)
 # Report ambiguity rather than assigning a stripe when two disks qualify.
 cue=None
 if cand and (len(cand)==1 or cand[0][0]-cand[1][0]>.65):cue=cand[0][1:]
 power=im[350:810,8:45].astype(np.int16)
 blue=(power[:,:,2]>power[:,:,0]+20)&(power[:,:,1]>power[:,:,0]+20)&(power[:,:,2]>130)
 ys=np.where(blue.sum(1)>=8)[0]
 rows.append({'t':i/fps,'cue':cue,'whiteDiskRadius':cand[0][0] if cand else 0,'blueTop':int(ys.min()+350) if len(ys) else None,'blueBottom':int(ys.max()+350) if len(ys) else None})
 i+=1
proc.wait();assert proc.returncode==0
(out/'tracks.json').write_text(json.dumps(rows))
print(json.dumps({'frames':len(rows),'seconds':len(rows)/fps,'cueFrames':sum(r['cue'] is not None for r in rows),'powerVisibleFrames':sum(r['blueTop'] is not None for r in rows)}))
