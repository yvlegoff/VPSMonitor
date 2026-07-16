import Foundation

/// The self-contained Python snapshot script piped to the VPS over SSH each poll.
/// Nothing is installed server-side — this runs once, prints one JSON line
/// matching AgentSnapshotDTO, and exits. Requires only python3 (present on
/// virtually every VPS) and read access to /proc, systemctl, docker.
enum RemoteSnapshotScript {
    static let python = #"""
import json,os,shutil,subprocess,time
def cpu():
    def s():
        p=open('/proc/stat').readline().split()[1:]
        v=list(map(int,p)); idle=v[3]+(v[4] if len(v)>4 else 0); return idle,sum(v)
    i1,t1=s(); time.sleep(0.2); i2,t2=s()
    dt=t2-t1; di=i2-i1
    return round((1-di/dt)*100,1) if dt>0 else 0.0
def memswap():
    d={}
    for l in open('/proc/meminfo'):
        k,_,r=l.partition(':'); d[k.strip()]=int(r.split()[0])
    mt=d.get('MemTotal',0); ma=d.get('MemAvailable',d.get('MemFree',0))
    st=d.get('SwapTotal',0); sf=d.get('SwapFree',0)
    ram=round((1-ma/mt)*100,1) if mt else 0.0
    sw=round((1-sf/st)*100,1) if st else 0.0
    return ram,sw
def disk():
    t,u,_=shutil.disk_usage(os.environ.get('AGENT_DISK','/'))
    return round(u/t*100,1) if t else 0.0
def load():
    o,f,ft=open('/proc/loadavg').readline().split()[:3]
    return {'one':float(o),'five':float(f),'fifteen':float(ft)}
def up():
    return float(open('/proc/uptime').readline().split()[0])
def svc(names):
    o=[]
    for n in names:
        try:
            r=subprocess.run(['systemctl','is-active',n],capture_output=True,text=True,timeout=3)
            run=r.stdout.strip()=='active'
        except Exception:
            run=False
        o.append({'name':n,'running':run,'detail':None})
    return o
def cont():
    if not shutil.which('docker'): return []
    try:
        r=subprocess.run(['docker','ps','-a','--format','{{json .}}'],capture_output=True,text=True,timeout=5)
        out=[]
        for line in r.stdout.strip().splitlines():
            if not line: continue
            d=json.loads(line); st=(d.get('State') or '').lower()
            if not st:
                stat=(d.get('Status') or '').lower(); st='running' if stat.startswith('up') else 'exited'
            out.append({'name':d.get('Names',''),'image':d.get('Image',''),'state':st,'cpuPercent':None,'ramMB':None})
        return out
    except Exception:
        return []
ram,sw=memswap()
names=[s.strip() for s in os.environ.get('AGENT_SERVICES','nginx,docker').split(',') if s.strip()]
print(json.dumps({'cpuPercent':cpu(),'ramUsedPercent':ram,'diskUsedPercent':disk(),'swapUsedPercent':sw,'load':load(),'uptimeSeconds':up(),'services':svc(names),'containers':cont(),'jobs':[]}))
"""#
}
