"""Run the same source UI benchmark in two isolated temporary profiles."""
from pathlib import Path
import argparse,contextlib,json,os,statistics,subprocess,tempfile

def main():
 p=argparse.ArgumentParser(); p.add_argument('--godot',required=True); p.add_argument('--baseline',required=True); p.add_argument('--graphical',action='store_true'); a=p.parse_args()
 root=Path(__file__).resolve().parents[1]; script=root/'tools/benchmark_ui112.gd'; data={"111":[],"112":[]}
 for run in range(3):
  order=[('111',Path(a.baseline)),('112',root)]
  if run%2: order.reverse()
  for label, checkout in order:
   # Windows GPU shader writers may finish after the console process exits.
   # Keep graphical scratch profiles in this candidate's ignored build folder.
   scratch=root/'build'/'benchmark-graphical-profiles'
   if a.graphical: scratch.mkdir(parents=True,exist_ok=True)
   profile=contextlib.nullcontext(tempfile.mkdtemp(prefix='pair-',dir=scratch)) if a.graphical else tempfile.TemporaryDirectory(prefix='witness-ui-bench-')
   with profile as user:
    env=os.environ.copy(); env.update({k:user for k in ('APPDATA','LOCALAPPDATA','HOME','XDG_DATA_HOME','XDG_CONFIG_HOME','XDG_CACHE_HOME')})
    flags=['--resolution','960x540','--max-fps','0','--disable-vsync'] if a.graphical else ['--headless','--max-fps','60']
    r=subprocess.run([a.godot,*flags,'--path',str(checkout),'--script',str(script)],env=env,cwd=checkout,capture_output=True,text=True,encoding='utf-8',errors='replace',timeout=120)
    lines=[x for x in r.stdout.splitlines() if x.startswith('BENCH112 ')]
    if r.returncode or len(lines)!=1 or 'SCRIPT ERROR:' in r.stderr: raise RuntimeError(f'{label} run {run}: {r.returncode}\n{r.stdout[-3000:]}\n{r.stderr[-3000:]}')
    data[label].append(json.loads(lines[0][len('BENCH112 '):]))
    print('BENCH RUN',label,run+1,flush=True)
 print(json.dumps(data,indent=2))
 if not a.graphical:
  for label,runs in data.items():
   rows=[sample for run in runs for sample in run['samples']]
   print('MEDIAN',label,{k:round(statistics.median([row[k] for row in rows]),3) for k in ('menu_ready_ms','menu_nodes','menu_memory_bytes','archive_open_ms','music_open_ms')})
if __name__=='__main__':main()
