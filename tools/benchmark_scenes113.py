import argparse,json,os,subprocess,tempfile
from pathlib import Path

def main():
 p=argparse.ArgumentParser(); p.add_argument('--godot',required=True); p.add_argument('--baseline',required=True); p.add_argument('--pairs',type=int,default=3); a=p.parse_args()
 root=Path(__file__).resolve().parents[1]; scratch=root/'build'/'bench113-profiles'; scratch.mkdir(parents=True,exist_ok=True); script=root/'tools'/'benchmark_scenes113.gd'; rows={'112':[],'113':[]}
 for i in range(a.pairs):
  order=[('112',Path(a.baseline)),('113',root)]
  if i%2:order.reverse()
  for label, checkout in order:
   user=tempfile.mkdtemp(prefix=f'{label}-',dir=scratch); env=os.environ.copy(); env.update({k:user for k in ('APPDATA','LOCALAPPDATA','HOME','XDG_DATA_HOME','XDG_CONFIG_HOME','XDG_CACHE_HOME')})
   args=[a.godot,'--resolution','1280x720','--max-fps','0','--disable-vsync','--path',str(checkout),'--script',str(script)]
   r=subprocess.run(args,env=env,cwd=checkout,capture_output=True,text=True,encoding='utf-8',errors='replace',timeout=120)
   output=root/'build'/f'bench113-{label}-{i+1}.log'; output.write_text(r.stdout+'\n'+r.stderr,encoding='utf-8')
   lines=[l for l in r.stdout.splitlines() if l.startswith('BENCH113 ')]
   if r.returncode or len(lines)!=1 or 'SCRIPT ERROR:' in r.stderr: raise RuntimeError(f'{label} run {i+1}: {r.returncode}; see {output}\n{r.stdout[-2000:]}\n{r.stderr[-2000:]}')
   data=json.loads(lines[0][len('BENCH113 '):]); rows[label].append(data); print('BENCH RUN',label,i+1,flush=True)
   (root/'build'/'audit113-benchmark-scenes.json').write_text(json.dumps(rows,indent=2),encoding='utf-8')
if __name__=='__main__':main()
