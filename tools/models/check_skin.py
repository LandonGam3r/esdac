"""Reports parts of the aircraft you could look through from outside. Exit code 1 if more than LIMIT of the picture is open."""
import json, struct, subprocess, sys, tempfile, os
import numpy as np
H = os.path.dirname(os.path.abspath(__file__)); R = H + '/../../game/models/'; name = sys.argv[1] if len(sys.argv) > 1 else 'p51'; TWO = {'dark', 'rib', 'mesh', 'exhaust', 'gearpaint', 'hub', 'bay', 'blade'}
b = open(R + f'raw/{name}.bin', 'rb').read(); hl = struct.unpack('<I', b[:4])[0]; head = json.loads(b[4:4 + hl]); base = 4 + hl; out = []; keys = []; vn = []
for h in head:
    if h['mat'] in ('glass', 'disc') or h['part'].startswith(('gear', 'leg', 'lk', 'wheel', 'blades')): continue
    v = np.frombuffer(b, '<f4', h['verts'] * 12, base + h['at']).reshape(-1, 12); ix = np.frombuffer(b, '<i4', h['indices'], base + h['at'] + h['verts'] * 48).reshape(-1, 3); k = h['part'] + '/' + h['mat']; keys.append(k)
    p = v[ix][:, :, :3]; g = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]); d = (g * v[ix][:, :, 3:6].mean(1)).sum(1); vn.append((k, len(ix), int((d > 0).sum())))
    r = np.zeros(len(ix), [('v', '<f4', 9), ('p', '<i4')]); r['v'] = p.reshape(-1, 9); r['p'] = len(keys) - 1 + (256 if h['mat'] in TWO else 0); out.append(r)
exe = tempfile.gettempdir() + '/check_skin'; subprocess.check_call(['gcc', '-O3', '-march=native', H + '/check_skin.c', '-lm', '-o', exe]); f = tempfile.NamedTemporaryFile(delete=False); f.write(np.concatenate(out).tobytes()); f.close()
o = subprocess.run([exe, f.name] + (['top'] if name == 'buildings' else []), capture_output=True, text=True); os.unlink(f.name); bad = 0; tot = 0; hist = {}
for l in o.stdout.splitlines():
    if l[0] == '@': hist[l] = hist.get(l, 0) + 1; continue
    q = l.split(); bad += int(q[1]); tot += int(q[2])
    if int(q[1]) > 60: print(f"{keys[int(q[0])]:22s} open {int(q[1]):7d} of {int(q[2]):7d}  near x {q[3]} y {q[4]} z {q[5]}")
for k, n, w in vn:
    if 0.02 * n < w: print('winding against normals', k, w, 'of', n)
for l, c in sorted(hist.items(), key=lambda a: -a[1])[:14]: print(c, keys[int(l.split()[1])], *l.split()[2:])
share = bad / tot * 100; print(f'see-through share {share:.3f}%'); sys.exit(share > 0.35)
