#!/usr/bin/env python3
"""Fit manually selected straight cue-motion intervals; provisional diagnostics.
Not a power calibration. Excludes visible impacts; uses tracked-frame positions.
"""
import json,sys,pathlib,numpy as np
rows=json.loads(pathlib.Path(sys.argv[1]).read_text());fits=[]
for start,end in [(12.60,12.97),(66.90,67.17),(124.73,125.03),(125.13,125.53)]:
 data=[r for r in rows if start<=r['t']<=end and r['cue'] is not None]
 t=np.array([r['t']-start for r in data]);p=np.array([r['cue'] for r in data]);dt=t.max()-t.min()
 coeff=np.polynomial.polynomial.polyfit(t,p,2);pred=np.polynomial.polynomial.polyval(t,coeff).T
 v=coeff[1];a=2*coeff[2];speed=np.linalg.norm(v);deceleration=-float(np.dot(v,a)/speed)
 fits.append(dict(start=start,end=end,samples=len(t),initialSpeedPixelsPerSecond=float(speed),decelerationPixelsPerSecondSquared=deceleration,positionRMSEPixels=float(np.sqrt(np.mean(np.sum((p-pred)**2,axis=1))))))
report={'status':'exploratory only; no runtime coefficients approved','units':'original 512x1106 recording pixels, seconds','fit':'quadratic position over manually selected short straight intervals','limitations':['quantized tracks','not held-out accuracy validation','no fitted power-to-speed map','no spin measurement','different collision histories'],'intervals':fits}
pathlib.Path(sys.argv[2]).write_text(json.dumps(report,indent=2));print(json.dumps(report,indent=2))
