#!/usr/bin/env python3
"""Optional Godot localization import stress probe; never edits a user project."""
import argparse, csv, hashlib, json, os, pathlib, subprocess, tempfile, time

VERIFY = """extends SceneTree
func _init():
    var checks = 0
    var failed = 0
    for i in range(40):
        for locale in ["en", "zh"]:
            var path = "res://translations/table_%02d.%s.translation" % [i, locale]
            var tr = load(path) if ResourceLoader.exists(path) else null
            for j in range(12):
                checks += 1
                var expected = ("%s_%02d_%d" % ["english" if locale == "en" else "中文", i, j])
                var key = "K_%02d_%d" % [i,j]
                if tr == null or tr.get_message(key) != expected:
                    failed += 1
    print("VERIFY checks=%d failures=%d" % [checks,failed])
    quit(1 if failed else 0)
"""

def run(engine, args, env, cwd):
    start=time.monotonic()
    try:
        p=subprocess.run([str(engine),*args],env=env,cwd=cwd,text=True,errors="replace",capture_output=True,timeout=120)
        return p.returncode,p.stdout,p.stderr,round(time.monotonic()-start,3)
    except subprocess.TimeoutExpired as e:
        def string(x):
            return x.decode(errors="replace") if isinstance(x,bytes) else x or ""
        return 124,string(e.stdout),string(e.stderr)+"\nTIMEOUT",round(time.monotonic()-start,3)

def probe(engine, mode, trial, output):
    with tempfile.TemporaryDirectory(prefix="moonloc-batch-") as tmp:
        base=pathlib.Path(tmp); project=base/"project"; table=project/"translations"; table.mkdir(parents=True)
        env=os.environ.copy()
        for key,folder in [("HOME","home"),("XDG_CACHE_HOME","cache"),("XDG_CONFIG_HOME","config"),("XDG_DATA_HOME","data")]:
            path=base/folder;path.mkdir();env[key]=str(path)
        cfg='config_version=5\n[application]\nconfig/name="MoonLocCheck synthetic batch check"\n'
        if mode == "single": cfg += "\n[editor]\nimport/use_multiple_threads=false\n"
        (project/"project.godot").write_text(cfg,encoding="utf8")
        (project/"verify.gd").write_text(VERIFY,encoding="utf8")
        for i in range(40):
            with (table/f"table_{i:02d}.csv").open("w",encoding="utf8",newline="") as out:
                writer=csv.writer(out)
                writer.writerow(["key","en","zh"])
                writer.writerows([[f"K_{i:02d}_{j}",f"english_{i:02d}_{j}",f"中文_{i:02d}_{j}"] for j in range(12)])
        importer=run(engine,["--headless","--editor","--import","--path",str(project)],env,base)
        runtime=run(engine,["--headless","--path",str(project),"-s","verify.gd"],env,base)
        prefix=output/f"{mode}-{trial}"
        for label,data in [("import",importer),("runtime",runtime)]:
            prefix.with_name(prefix.name+f"-{label}.log").write_text(data[1]+data[2],encoding="utf8")
        n=len(list(table.glob("*.translation")))
        errors=[line for line in (importer[1]+importer[2]+runtime[1]+runtime[2]).splitlines() if line.startswith(("ERROR:","SCRIPT ERROR:"))]
        result={"mode":mode,"trial":trial,"import_rc":importer[0],"runtime_rc":runtime[0],"translations":n,"readback":[line for line in runtime[1].splitlines() if line.startswith("VERIFY ")],"seconds":importer[3]+runtime[3],"error_count":len(errors)}
        result["pass"]=importer[0]==runtime[0]==0 and n==80 and result["readback"]==["VERIFY checks=960 failures=0"] and not errors
        print(json.dumps(result,ensure_ascii=False),flush=True)
        return result

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("engine",type=pathlib.Path)
    parser.add_argument("--mode",choices=["default","single","both"],default="both")
    parser.add_argument("--trials",type=int,choices=range(1,6),default=2)
    parser.add_argument("--output",type=pathlib.Path,required=True)
    args=parser.parse_args()
    engine=args.engine.resolve(strict=True)
    args.output.mkdir(parents=True,exist_ok=False)
    version=run(engine,["--headless","--version"],os.environ.copy(),args.output)
    if version[0]:return 2
    modes=["default","single"] if args.mode=="both" else [args.mode]
    rows=[probe(engine,m,i+1,args.output) for m in modes for i in range(args.trials)]
    info={"engine_version":version[1].strip(),"binary_sha256":hashlib.file_digest(engine.open("rb"),"sha256").hexdigest(),"runs":rows}
    (args.output/"results.json").write_text(json.dumps(info,ensure_ascii=False,indent=2),encoding="utf8")
    return 0 if all(row["pass"] for row in rows) else 1

if __name__=="__main__":raise SystemExit(main())
