import os,subprocess,sys,time,re,pathlib
P=pathlib.Path
exe,label,mode=sys.argv[1:]
d=P("results").resolve()
d.mkdir(exist_ok=True)
trace=d/(label+".csv")
trace.unlink(missing_ok=True)
env=dict(os.environ,TRACE=str(trace),TEST_CASE=mode)
with (d/(label+".log")).open("w") as log:
    p=subprocess.Popen([exe,"--rendering-method","gl_compatibility"],stdout=log,stderr=subprocess.STDOUT,env=env)
    try:
        start=time.monotonic()
        while p.poll() is None:
            time.sleep(.3)
            if time.monotonic()-start>65: raise RuntimeError("startup or runtime timeout")
            if trace.exists() and trace.stat().st_size and time.time()-trace.stat().st_mtime>23:
                if "start "+mode not in trace.read_text(): raise RuntimeError("not armed")
                if sys.platform=="darwin":
                    subprocess.run(["/usr/bin/sample",str(p.pid),"3","-file",str(d/(label+".stack"))],timeout=20)
                print(label,"STALL",trace.read_text()[-120:],flush=True)
                sys.exit(42)
    finally:
        if p.poll() is None:
            p.kill()
            p.wait()
s=trace.read_text() if trace.exists() else ""
joins=re.findall(r"join \[(\d), ([1-9]\d*)\]",s)
if "frame " not in s or p.returncode or sorted(x for x,y in joins)!=list("01234567") or not re.search(r"done [1-9]",s) or "start "+mode not in s:
    raise RuntimeError((label,p.returncode,s[-300:]))
print(label,s.splitlines()[-1])
