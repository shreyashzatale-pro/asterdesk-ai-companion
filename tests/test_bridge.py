"""Run with ordinary Python 3. Does not require Apple Intelligence or Ollama."""
import base64, hashlib, json, os, pathlib, socket, ssl, subprocess, sys, tempfile, time, urllib.request, urllib.error, uuid
bridge=pathlib.Path(__file__).resolve().parent.parent/"bridge/continuity.py"
with tempfile.TemporaryDirectory() as temp:
    with socket.socket() as sock:
        sock.bind(("127.0.0.1",0));port=sock.getsockname()[1]
    env=dict(os.environ,ASTER_CONTINUITY_HOME=temp)
    proc=subprocess.Popen([sys.executable,str(bridge),"--host","127.0.0.1","--port",str(port)],env=env,stdout=subprocess.PIPE,text=True)
    try:
        code=None
        for _ in range(6):
            line=proc.stdout.readline().strip()
            if line.startswith("ASTER1."):code=line
            if code:break
        assert code
        s=code[7:];pair=json.loads(base64.urlsafe_b64decode(s+"="*(-len(s)%4)))
        cert=pathlib.Path(temp)/"server.crt"
        assert hashlib.sha256(ssl.PEM_cert_to_DER_cert(cert.read_text())).hexdigest()==pair["pin"]
        context=ssl.create_default_context(cafile=str(cert));context.check_hostname=False
        opener=urllib.request.build_opener(urllib.request.ProxyHandler({}),urllib.request.HTTPSHandler(context=context))
        def post(path,data,auth=True):
            req=urllib.request.Request(f"https://127.0.0.1:{port}/v1/{path}",json.dumps(data).encode(),headers={"Authorization":"Bearer "+(pair["token"] if auth else "not-valid"),"Content-Type":"application/json"})
            try:
                with opener.open(req,timeout=4) as r:return r.status,json.load(r)
            except urllib.error.HTTPError as e:return e.code,json.load(e)
        for _ in range(20):
            try:stat,res=post("sync",{"generation":"","events":[]});break
            except OSError:time.sleep(.1)
        assert stat==200
        g=res["generation"];assert not res["events"]
        assert post("sync",{},False)[0]==401
        # User's phone memory should be saved and readable from the Mac's shared folder.
        ident=str(uuid.uuid4())
        status,res=post("chat",{"text":"remember: my favourite colour is violet","generation":g,"id":ident,"character":"Nova"})
        assert status==200 and "saved" in res["answer"]["reply"].lower()
        assert (pathlib.Path(temp)/"Events"/(ident+".json")).is_file()
        # Retry same message with same ID: must not duplicate.
        previous=len(list((pathlib.Path(temp)/"Events").glob("*.json")))
        assert post("chat",{"text":"remember: my favourite colour is violet","generation":g,"id":ident})[0]==200
        assert len(list((pathlib.Path(temp)/"Events").glob("*.json")))==previous
        # Simulate native Mac journal event; the phone fetches it at next sync.
        macid=str(uuid.uuid4())
        mac={"id":macid,"role":"user","text":"I study Java","created":int(time.time()*1000),"device":"mac","generation":g}
        (pathlib.Path(temp)/"Events"/(macid+".json")).write_text(json.dumps(mac))
        phoneid=str(uuid.uuid4());phone={"id":phoneid,"role":"user","text":"Offline note from phone","created":int(time.time()*1000),"device":"phone","generation":g}
        stat,r=post("sync",{"generation":g,"events":[phone]})
        assert stat==200 and macid in [e["id"] for e in r["events"]] and phoneid in r["accepted"]
        assert (pathlib.Path(temp)/"Events"/(phoneid+".json")).is_file()
        # No clear without an explicit confirmation.
        assert post("clear",{})[0]==400
        stat,r=post("clear",{"confirm":"DELETE SHARED HISTORY"})
        assert stat==200 and r["generation"]!=g and not r["events"]
        # Old offline queue cannot silently restore cleared history.
        stat,r=post("sync",{"generation":g,"events":[phone]})
        assert stat==200 and not r["events"] and not r["accepted"]
        print("PASS: pinned TLS certificate, authentication, phone→Mac event, Mac→phone event, offline sync, idempotent retry, explicit clear, stale-generation rejection.")
    finally:
        proc.terminate();proc.wait(timeout=5)
