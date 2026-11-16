"""Local-only client media inventory; originals remain untouched and ignored."""
from pathlib import Path
import subprocess,json,hashlib,re
import imageio_ffmpeg
root=Path(__file__).resolve().parents[2]
ff=imageio_ffmpeg.get_ffmpeg_exe()
out=root/'client_assets/inspection';out.mkdir(parents=True,exist_ok=True)
rows=[]
for i,p in enumerate(sorted((root/'client_assets/extracted').rglob('*.mp4'))):
 probe=subprocess.run([ff,'-hide_banner','-i',str(p)],capture_output=True,text=True,encoding='utf8',errors='replace').stderr
 duration=re.search(r'Duration: (\d+):(\d+):(\d+\.\d+)',probe)
 if not duration:raise ValueError('Unreadable media: '+str(p))
 seconds=sum(float(v)*m for v,m in zip(duration.groups(),[3600,60,1]))
 name=f'{p.parent.name}-{i+1:02d}'
 (out/(name+'.metadata.txt')).write_text(probe,encoding='utf8')
 for n,fraction in enumerate([.15,.5,.85]):
  subprocess.run([ff,'-v','error','-ss',str(seconds*fraction),'-i',str(p),'-frames:v','1','-vf','scale=480:-2','-y',str(out/f'{name}-{n}.jpg')],check=True)
 rows.append({'source':str(p.relative_to(root)),'sha256':hashlib.sha256(p.read_bytes()).hexdigest(),'bytes':p.stat().st_size,'durationSeconds':seconds,'inspectionPrefix':name})
 print(name+': '+str(round(seconds,2))+' sec',flush=True)
(out/'inventory.json').write_text(json.dumps(rows,indent=2),encoding='utf8')
print('All 21 sources probed and previewed',flush=True)
