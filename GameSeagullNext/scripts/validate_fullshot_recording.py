#!/usr/bin/env python3
"""Release gate: compare a fixed pre-release frame to a settled cue endpoint.
Private detector replay input from replay_recording.py; no source video published.
A failed result MUST NOT be described as calibrated full-shot accuracy.
"""
import json,math,pathlib,sys
rows=json.loads(pathlib.Path(sys.argv[1]).read_text())
def at(t):return min(rows,key=lambda r:abs(r['t']-t))['state']
a,b=at(99.5),at(104)
cue=next((i for i,x in enumerate(a['balls']) if x['kind']==1),-1)
path=next((p for p in a.get('fullShotPaths',[]) if p['ball']==cue),None)
actual=[x for x in b['balls'] if x['kind']==1]
report={'criterion':'cue endpoint within two detected radii on selected held-out shot','passed':False,'scope':'single selected-shot release check, not general accuracy','aimTime':99.5,'settledTime':104}
if path and len(actual)==1:
 end=path['points'][-1];observed=actual[0]['p'];error=math.dist(end,observed);limit=2*actual[0]['r']
 report.update(predicted=end,observed=observed,errorPixels=error,limitPixels=limit,passed=error<=limit)
else:report['reason']='Missing complete simulation or unambiguous settled cue'
pathlib.Path(sys.argv[2]).write_text(json.dumps(report,indent=2));print(json.dumps(report,indent=2))
sys.exit(0 if report['passed'] else 1)
