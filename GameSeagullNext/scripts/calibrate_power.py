#!/usr/bin/env python3
"""Exploratory recording calibration. Never silently enables a runtime profile."""
import json,sys,pathlib
import numpy as np
from scipy.optimize import least_squares
r=json.loads(pathlib.Path(sys.argv[1]).read_text())
# Manually chosen straight intervals, excluding known contacts and rebounds.
windows=[(12.333,12.4),(12.6,12.97),(25.667,25.9),(44.767,44.933),(66.933,67.167),(124.167,124.233)]
segments=[]
for start,end in windows:
 rows=[x for x in r if start-.001<=x['t']<=end+.001 and x['cue'] is not None]
 t=np.array([x['t']-start for x in rows]);p=np.array([x['cue'] for x in rows]);segments.append((t,p))
def fit(k,segment):
 t,p=segment;z=-np.expm1(-k*t)/k if k else t
 a=np.column_stack([np.ones(len(t)),z]);coef=np.linalg.lstsq(a,p,rcond=None)[0];return coef,a@coef-p
train=[1,3,4]
res=least_squares(lambda q:np.concatenate([fit(q[0],segments[i])[1].ravel() for i in train]),[.8],bounds=([.01],[5]))
k=float(res.x[0]);report={'scope':'exploratory fits on manually selected intervals, not full-shot accuracy','dragPerSecond':k,'trainSegments':train,'segments':[]}
for i,((start,end),segment) in enumerate(zip(windows,segments)):
 c,e=fit(k,segment);report['segments'].append(dict(start=start,end=end,samples=len(segment[0]),initialSpeed=float(np.linalg.norm(c[1])),rmse=float(np.sqrt(np.mean(np.sum(e*e,axis=1)))),fitRole='training' if i in train else 'fixed-drag check; initial velocity still fitted'))
pathlib.Path(sys.argv[2]).write_text(json.dumps(report,indent=2));print(json.dumps(report,indent=2))
