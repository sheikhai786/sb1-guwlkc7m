#!/usr/bin/env python3
"""Build a complete iOS AppIcon catalog using macOS sips; no extra packages."""
import json,pathlib,subprocess
root=pathlib.Path(__file__).resolve().parents[1]
catalog=root/'ios/App/Assets.xcassets'
icons=catalog/'AppIcon.appiconset';icons.mkdir(parents=True,exist_ok=True)
(catalog/'Contents.json').write_text(json.dumps({'info':{'author':'xcode','version':1}}))
entries=[]
for idiom,sizes in [('iphone',[(20,[2,3]),(29,[2,3]),(40,[2,3]),(60,[2,3])]),('ipad',[(20,[1,2]),(29,[1,2]),(40,[1,2]),(76,[1,2]),(83.5,[2])]),('ios-marketing',[(1024,[1])])]:
 for size,scales in sizes:
  for scale in scales:
   pixels=int(size*scale);filename=f'icon-{pixels}.png'
   if not (icons/filename).exists():
    subprocess.run(['sips','-s','format','png','-z',str(pixels),str(pixels),str(root/'assets/AppIcon-source.jpg'),'--out',str(icons/filename)],check=True,stdout=subprocess.DEVNULL)
   entries.append({'idiom':idiom,'size':f'{size}x{size}','scale':f'{scale}x','filename':filename})
(icons/'Contents.json').write_text(json.dumps({'images':entries,'info':{'author':'xcode','version':1}},indent=2))
print('Generated AppIcon catalog from bundled original artwork')
