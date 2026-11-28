#!/usr/bin/env python3
"""Essai : le serveur MCP passe seul à la version remplacée sur disque, dans le même processus, sans perdre de demande ;
un remplaçant incomplet, altéré ou signé par une autre équipe est ignoré. Aucune prise n'est faite.
Usage : tests/mcp_reload.py (compile deux versions dans un dossier temporaire)."""
import json, os, shutil, subprocess, sys, tempfile, glob, time
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
tmp = tempfile.mkdtemp(prefix="mtapes-reload-")
def build(out, version):
    src = os.path.join(tmp, "src" + version); shutil.copytree(os.path.join(root, "Sources"), src)
    p = os.path.join(src, "MTapesEngine/MCPCore.swift"); s = open(p).read()
    import re; s, n = re.subn(r'("name": "mtapes", "version": )"[^"]+"', rf'\1"{version}"', s); assert n == 1; open(p, "w").write(s)
    subprocess.run(["swiftc", "-Onone", "-swift-version", "5", "-target", "arm64-apple-macos15", "-o", out] + glob.glob(src + "/MTapesEngine/*.swift") + glob.glob(src + "/mtapes/*.swift"), check=True, stderr=subprocess.DEVNULL)
a, b, exe = (os.path.join(tmp, n) for n in ("a", "b", "mtapes-cli"))
build(a, "1.0.0-essai"); build(b, "2.0.0-essai"); shutil.copy(a, exe)
def replace(src):                                   # remplacement atomique, comme une mise à jour
    shutil.copy(src, exe + ".new"); os.replace(exe + ".new", exe)
ok = True
def check(c, what):
    global ok; ok &= bool(c); print(("✓ " if c else "✗ ") + what)
p = subprocess.Popen([exe, "mcp", "--dev"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1)
nid, notes = 0, []
def send(method, params=None, notify=False):
    global nid
    m = {"jsonrpc": "2.0", "method": method, "params": params or {}}
    if not notify: nid += 1; m["id"] = nid
    p.stdin.write(json.dumps(m) + "\n"); p.stdin.flush(); return nid
def recv(i):
    while True:
        line = p.stdout.readline()
        if not line: raise SystemExit("le serveur s'est arrêté")
        r = json.loads(line)
        if r.get("id") == i: return r
        notes.append(r.get("method"))
def version(): return recv(send("initialize", {"clientInfo": {"name": "essai"}}))["result"]["serverInfo"]["version"]
check(version() == "1.0.0-essai", "version de départ")
send("notifications/initialized", notify=True)
open(exe + ".new", "wb").write(open(b, "rb").read()[:200000]); os.chmod(exe + ".new", 0o755); os.replace(exe + ".new", exe)
check(version() == "1.0.0-essai", "copie incomplète ignorée")
d = bytearray(open(b, "rb").read()); d[len(d) // 3] ^= 0xFF; open(exe + ".new", "wb").write(d); os.chmod(exe + ".new", 0o755); os.replace(exe + ".new", exe)
check(version() == "1.0.0-essai", "fichier altéré ignoré")
os.remove(exe); check(version() == "1.0.0-essai", "fichier absent (mise à jour en cours) : continue")
replace(b)
ids = [send("ping") for _ in range(50)]              # rafale au moment du passage : aucune demande perdue
check(all("result" in recv(i) for i in ids), "50 demandes en rafale, toutes répondues")
check(version() == "2.0.0-essai", "passage à la nouvelle version, sans redémarrage")
check("notifications/tools/list_changed" in notes, "l'IA est invitée à relire les outils")
check(p.poll() is None, "même processus (%d)" % p.pid)
replace(a); check(version() == "1.0.0-essai", "deuxième passage")
signed = os.path.expanduser("~/Applications/Applications Personnelles/mTAPES.app/Contents/MacOS/mtapes-cli")   # signé Developer ID, donc par une autre équipe que l'essai
if os.path.exists(signed):
    replace(signed); check(subprocess.run(["codesign", "--verify", exe], stderr=subprocess.DEVNULL).returncode == 0, "(le remplaçant est bien valide)")
    check(version() == "1.0.0-essai", "autre équipe de signature refusée")
p.stdin.close(); check(p.wait(5) == 0, "fin propre à la fermeture")
shutil.rmtree(tmp)
sys.exit(0 if ok else 1)
