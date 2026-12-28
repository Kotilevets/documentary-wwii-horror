import argparse,json,os,re,subprocess,tempfile
from pathlib import Path

def main():
 p=argparse.ArgumentParser(); p.add_argument('--godot',required=True); p.add_argument('--baseline',required=True); p.add_argument('--pairs',type=int,default=3); p.add_argument('--final',action='store_true'); a=p.parse_args()
 root=Path(__file__).resolve().parents[1]; scratch=root/'build'/'shutdown113-profiles'; scratch.mkdir(parents=True,exist_ok=True); script=root/'tools'/'probe_shutdown113.gd'; rows=[]
 paths={'112':Path(a.baseline)/'build'/'WWII-Witness-112-audit-local.pck','113':root/'build'/'WWII-Witness-113-audit-local.pck'}
 if a.final: paths={'113-final':root/'build'/'final113'/'WWII-Witness-113-final-audit-local.pck'}
 for mode in (('menu','window_notification') if a.final else ('forced','menu')):
  count=a.pairs*2 if a.final and mode=='menu' else a.pairs
  for i in range(count):
   order=['113-final'] if a.final else (['112','113'] if i%2==0 else ['113','112'])
   for version in order:
    user=tempfile.mkdtemp(prefix=f'{version}-{mode}-',dir=scratch); env=os.environ.copy(); env.update({k:user for k in ('APPDATA','LOCALAPPDATA','HOME','XDG_DATA_HOME','XDG_CONFIG_HOME','XDG_CACHE_HOME')})
    flags=['--quit-after','12'] if mode=='forced' else ['--script',str(script)]
    if mode=='window_notification': flags+=['--','--window-close-probe']
    if a.final: flags.insert(0,'--verbose')
    r=subprocess.run([a.godot,'--headless','--main-pack',str(paths[version]),*flags],cwd=paths[version].parent,env=env,capture_output=True,text=True,encoding='utf-8',errors='replace',timeout=90)
    t=r.stdout+'\n'+r.stderr; log=root/'build'/f'shutdown113-{version}-{mode}-{i+1}.log';log.write_text(t,encoding='utf-8')
    leaks=re.findall(r'ObjectDB instances.*leaked|Leaked instance.*',t,flags=re.I)
    rows.append({'version':version,'mode':mode,'run':i+1,'exit':r.returncode,'normal_quit_marker':'game: quit' in t,'objectdb_warning':bool(leaks),'errors':bool(re.search(r'^((?:SCRIPT )?ERROR:)',t,re.M)),'log':log.name})
    print(rows[-1],flush=True)
    (root/'build'/('audit113-shutdown-final-repro.json' if a.final else 'audit113-shutdown-repro.json')).write_text(json.dumps(rows,indent=2),encoding='utf-8')
if __name__=='__main__':main()
