# -*- coding: utf-8 -*-
# O navegador junta app.js e o script da pagina no mesmo escopo global.
# Um const/let repetido nos dois vira SyntaxError e derruba a pagina inteira.
# Em vez de adivinhar por regex, junta os dois e deixa o Node acusar.
import io, re, glob, subprocess, sys, os
d = sys.argv[1]
app = io.open("app.js", encoding="utf-8").read()
ruim = 0
for f in sorted(glob.glob("*.html")):
    s = io.open(f, encoding="utf-8").read()
    if '/app.js' not in s:
        continue
    blocos = re.findall(r'<script>(.*?)</script>', s, re.S)
    junto = os.path.join(d, "junto.js")
    io.open(junto, "w", encoding="utf-8").write(app + "\n;\n" + "\n;\n".join(blocos))
    r = subprocess.run(["node", "--check", junto], capture_output=True, text=True)
    if r.returncode:
        linha = [x for x in r.stderr.splitlines() if 'SyntaxError' in x]
        print("QUEBRA %s: %s" % (f, linha[0].strip() if linha else r.stderr.strip()[:120]))
        ruim += 1
    else:
        print("ok     %s" % f)
sys.exit(1 if ruim else 0)
