#!/usr/bin/env python3
"""Reproduce Muse's independent Godot 4.6.3/4.7.2 QA corpus.
By default import positive CSVs in sequence (no concurrent import race).
--batch-import reproduces ordinary simultaneous import and checks its exit status.
--negative-probes records engine behavior for deliberately invalid inputs, not a pass gate.
"""
import argparse, os, pathlib, shutil, subprocess, tempfile
ROOT = pathlib.Path(__file__).resolve().parent.parent
CORPUS = ROOT / 'fixtures' / 'independent'
TEMPLATE = ROOT / 'fixtures' / 'independent_engine'

def run(engine, args, env):
    p = subprocess.run([str(engine), *args], env=env, capture_output=True, text=True, timeout=180, errors='replace')
    return p.returncode, p.stdout + p.stderr

def setup(base):
    project = base / 'project'
    (project / 'corpus').mkdir(parents=True)
    env = os.environ.copy()
    for key, directory in [('HOME','home'), ('XDG_CACHE_HOME','cache'), ('XDG_CONFIG_HOME','config'), ('XDG_DATA_HOME','data')]:
        location = base / directory
        location.mkdir()
        env[key] = str(location)
    shutil.copy(TEMPLATE / 'project.godot', project)
    return project, env

def probe(engine, args):
    with tempfile.TemporaryDirectory(prefix='moonloc-engine-') as td:
        project, env = setup(pathlib.Path(td))
        rc, version = run(engine, ['--headless', '--version'], env)
        print('VERSION_EXIT', rc, version.strip(), flush=True)
        if rc: return False
        shutil.copy(TEMPLATE / 'run_acceptance.gd', project)
        positives = sorted(CORPUS.glob('valid_*.csv'))
        batches = [positives] if args.batch_import else [[p] for p in positives]
        import_ok = True
        for batch in batches:
            for csv in batch: shutil.copy(csv, project / 'corpus')
            rc, out = run(engine, ['--headless','--editor','--import','--path',str(project)], env)
            errors = [line for line in out.splitlines() if line.startswith('ERROR:') or line.startswith('SCRIPT ERROR:')]
            print('IMPORT', ','.join(p.name for p in batch), 'exit', rc, 'errors', errors[:3], flush=True)
            if rc != 0 or errors: import_ok = False
        rc, out = run(engine, ['--headless','--path',str(project),'-s','run_acceptance.gd'], env)
        print(out, end=''); print('ACCEPTANCE_EXIT', rc, flush=True)
        ok = import_ok and rc == 0 and 'SUMMARY checks=13 failures=0' in out
        print('POSITIVE_RESULT', 'PASS' if ok else 'FAIL', flush=True)
    if args.negative_probes:
        for csv in sorted(CORPUS.glob('invalid_*.csv')):
            with tempfile.TemporaryDirectory(prefix='moonloc-negative-') as td:
                project, env = setup(pathlib.Path(td))
                shutil.copy(csv, project / 'corpus')
                rc, out = run(engine,['--headless','--editor','--import','--path',str(project)],env)
                generated = sorted(p.name for p in (project/'corpus').glob('*.translation'))
                errors = [line for line in out.splitlines() if 'error' in line.lower()][:3]
                print('NEGATIVE_OBSERVATION', csv.name, 'import_exit', rc, 'generated', generated, 'errors', errors, flush=True)
    return ok

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('engines', nargs='+', type=pathlib.Path)
    parser.add_argument('--batch-import', action='store_true')
    parser.add_argument('--negative-probes', action='store_true')
    args = parser.parse_args()
    results = [probe(engine.resolve(strict=True), args) for engine in args.engines]
    return 0 if all(results) else 1

if __name__ == '__main__':
    raise SystemExit(main())
