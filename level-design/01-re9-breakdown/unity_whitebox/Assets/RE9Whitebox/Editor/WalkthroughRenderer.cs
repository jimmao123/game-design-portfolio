// RE9 care center whitebox - scripted walkthrough renderer (offscreen, batchmode friendly).
// Batch: Unity -batchmode -projectPath <proj> -executeMethod RE9Whitebox.WalkthroughRenderer.Batch
//        -wtRoute Tools/walkthrough_route.json -wtOut <dir> -wtFfmpeg <ffmpeg.exe> [-wtEvery N] [-wtW 1920 -wtH 1080]
// Route: list of stops (rooms / stairs). Between rooms on the same floor the camera path is found with A*
// over a physics-sampled walkable grid, string-pulled and corner-rounded. Writes:
//   <out>/scene_raw.mp4 (or preview jpgs), frames.json (per-frame pose/room/stop), map_1F.png/map_2F.png + map_meta.json
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Text;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using Debug = UnityEngine.Debug;

namespace RE9Whitebox
{
    [Serializable] public class WtStop
    {
        public string type = "go";      // go | stair
        public string room;             // "1F|Central Hall"
        public float[] offset;          // xz offset from room label pos
        public float[] at;              // absolute xz target (overrides room+offset)
        public float[] lookAt;          // xz (+optional y above floor) to face during pause
        public float pause;             // seconds to hold at the stop
        public float speed;             // m/s for the leg leading here (0 = default)
        public string caption, section, sub;
        public string stair, from;      // for type=stair: stair name + floor we start on
        public bool cut;                // jump-cut (fade) to this stop instead of walking (legacy; v2 route is one continuous take)
        public string[] unlock;         // door keys "1F|RoomA|RoomB" opened during this stop's pause (locked doors block pathing until then)
        public string[] lights;         // light groups switched on during this stop's pause
    }
    [Serializable] public class WtRoute { public float speed = 3.4f; public float introSec = 8f; public float descendSec = 5f; public WtStop[] stops; }

    [Serializable] public class WtFrame { public float t, x, y, z, yaw, pitch; public string floor, room; public int stop; public int pause; public int mode; public float fade; }
    [Serializable] public class WtFrames { public int fps, w, h; public WtFrame[] frames; public string[] stopRooms; }
    [Serializable] public class WtMapMeta { public float cx, cz, orthoSize, aspect; public int w, h; }

    public static class WalkthroughRenderer
    {
        const string RootName = "RE9_CareCenter_Whitebox";
        const float H = 4.5f, Eye = 1.6f, Cell = 0.2f;
        static WbLevel L;
        static string OutDir;
        static string Arg(string n, string d) { var a = Environment.GetCommandLineArgs(); int i = Array.IndexOf(a, n); return i >= 0 && i + 1 < a.Length ? a[i + 1] : d; }

        [MenuItem("Tools/RE9 Whitebox/Render Walkthrough (preview)")]
        static void MenuPreview() { Run("Tools/walkthrough_route.json", Path.GetFullPath("WalkthroughOut"), "", 15, 960, 540); }

        public static void Batch()
        {
            try
            {
                Run(Arg("-wtRoute", "Tools/walkthrough_route.json"), Arg("-wtOut", Path.GetFullPath("WalkthroughOut")), Arg("-wtFfmpeg", "ffmpeg"),
                    int.Parse(Arg("-wtEvery", "0")), int.Parse(Arg("-wtW", "1920")), int.Parse(Arg("-wtH", "1080")));
            }
            catch (Exception e) { Debug.LogError("[Walkthrough] FAILED: " + e); EditorApplication.Exit(1); }
        }

        public static void Probe()
        {
            var settings = new WhiteboxSettings();
            EditorSceneManager.OpenScene(settings.scenePath, OpenSceneMode.Single);
            L = JsonUtility.FromJson<WbLevel>(File.ReadAllText(settings.dataPath));
            var pl = GameObject.Find("WB_Player"); if (pl) pl.SetActive(false);
            Physics.SyncTransforms();
            foreach (var q in Arg("-wtProbe", "").Split(';'))
            {
                var t = q.Split(','); if (t.Length < 3) continue;
                float fy = FloorY(t[0]); var p = new Vector3(float.Parse(t[1]), fy, float.Parse(t[2]));
                var sb = new StringBuilder($"[Walkthrough] PROBE {q}: ");
                if (Physics.Raycast(p + Vector3.up, Vector3.down, out var hit, 1.6f)) sb.Append($"ray={hit.collider.name}({hit.collider.transform.parent?.name}) y={hit.point.y - fy:F2}; ");
                else sb.Append("ray=none; ");
                foreach (var c in Physics.OverlapCapsule(p + Vector3.up * 0.67f, p + Vector3.up * 1.8f, 0.22f))
                    sb.Append($"hit {c.name}<{c.transform.parent?.name}> ");
                Debug.Log(sb.ToString());
            }
        }

        // ---------------- grid / A* ----------------
        class Grid
        {
            public string floor; public float fy, x0, z0; public int nx, nz;
            public sbyte[] pen; // -1 blocked, else penalty
            public int[] comp;  // connected component id (-1 blocked)
            public bool In(int i, int j) => i >= 0 && j >= 0 && i < nx && j < nz;
            public Vector2 P(int i, int j) => new Vector2(x0 + (i + 0.5f) * Cell, z0 + (j + 0.5f) * Cell);
            public Vector2Int C(Vector2 p) => new Vector2Int(Mathf.FloorToInt((p.x - x0) / Cell), Mathf.FloorToInt((p.y - z0) / Cell));
            public int Pen(Vector2 p) { var c = C(p); return In(c.x, c.y) ? pen[c.x + c.y * nx] : -1; }
        }
        static readonly Dictionary<string, Grid> grids = new Dictionary<string, Grid>();
        static float FloorY(string f) => L.floors.First(x => x.id == f).level * H;

        // ---------------- locked doors ----------------
        static readonly HashSet<string> opened = new HashSet<string>();
        static string DoorKey(string floor, string a, string b) { var r = new[] { a, b }.OrderBy(x => x, StringComparer.Ordinal).ToArray(); return floor + "|" + r[0] + "|" + r[1]; }
        static string DoorKey(WbDoor d) => DoorKey(d.floor, d.rooms[0], d.rooms.Length > 1 ? d.rooms[1] : "");
        static string NormKey(string k) { var p = k.Split('|'); return DoorKey(p[0], p[1], p.Length > 2 ? p[2] : ""); }
        static WbDoor FindDoor(string key) { var k = NormKey(key); var d = L.doors.FirstOrDefault(x => DoorKey(x) == k); if (d == null) throw new Exception("unknown door " + key); return d; }
        static bool IsLocked(WbDoor d) => !string.IsNullOrEmpty(d.lockCat) && d.lockCat != "none" && !opened.Contains(DoorKey(d));
        static HashSet<int> Blocked(Grid g)
        {
            var bl = new HashSet<int>();
            foreach (var d in L.doors.Where(x => x.floor == g.floor && IsLocked(x)))
            {
                Vector2 c = new Vector2(d.center[0], d.center[1]), u = new Vector2(d.dir[0], d.dir[1]).normalized, n = new Vector2(-u.y, u.x);
                float ha = d.width * 0.5f + 0.3f, hn = 0.5f;
                var cc = g.C(c); int R = Mathf.CeilToInt((ha + 1) / Cell);
                for (int j = cc.y - R; j <= cc.y + R; j++) for (int i = cc.x - R; i <= cc.x + R; i++)
                    {
                        if (!g.In(i, j)) continue; var q = g.P(i, j) - c;
                        if (Mathf.Abs(Vector2.Dot(q, u)) <= ha && Mathf.Abs(Vector2.Dot(q, n)) <= hn) bl.Add(i + j * g.nx);
                    }
            }
            return bl;
        }

        static bool Clear(Vector3 p, float r) => !Physics.CheckCapsule(p + Vector3.up * (0.45f + r), p + Vector3.up * 1.8f, r, ~0, QueryTriggerInteraction.Ignore);

        static Grid GetGrid(string floor)
        {
            if (grids.TryGetValue(floor, out var g)) return g;
            float fy = FloorY(floor);
            float minx = 1e9f, minz = 1e9f, maxx = -1e9f, maxz = -1e9f;
            foreach (var r in L.rooms.Where(r => r.floor == floor))
                for (int i = 0; i + 1 < r.outline.Length; i += 2) { minx = Mathf.Min(minx, r.outline[i]); maxx = Mathf.Max(maxx, r.outline[i]); minz = Mathf.Min(minz, r.outline[i + 1]); maxz = Mathf.Max(maxz, r.outline[i + 1]); }
            g = new Grid { floor = floor, fy = fy, x0 = minx - 1, z0 = minz - 1 };
            g.nx = Mathf.CeilToInt((maxx - minx + 2) / Cell); g.nz = Mathf.CeilToInt((maxz - minz + 2) / Cell);
            g.pen = new sbyte[g.nx * g.nz];
            int walk = 0;
            for (int j = 0; j < g.nz; j++)
                for (int i = 0; i < g.nx; i++)
                {
                    var p2 = g.P(i, j); sbyte v = -1;
                    if (Physics.Raycast(new Vector3(p2.x, fy + 1.0f, p2.y), Vector3.down, out var hit, 1.6f, ~0, QueryTriggerInteraction.Ignore)
                        && hit.collider.name == "Floor" && hit.point.y > fy - 0.35f && hit.point.y < fy + 0.45f)
                    {
                        var p = new Vector3(p2.x, fy, p2.y);
                        if (Clear(p, 0.22f)) { v = 0; if (!Clear(p, 0.6f)) v = 4; else if (!Clear(p, 1.0f)) v = 1; walk++; }
                    }
                    g.pen[i + j * g.nx] = v;
                }
            g.comp = new int[g.nx * g.nz]; for (int k = 0; k < g.comp.Length; k++) g.comp[k] = -1;
            int nc = 0; var q = new Queue<int>();
            for (int k0 = 0; k0 < g.comp.Length; k0++)
            {
                if (g.pen[k0] < 0 || g.comp[k0] >= 0) continue;
                g.comp[k0] = nc; q.Enqueue(k0);
                while (q.Count > 0)
                {
                    int k = q.Dequeue(), ci = k % g.nx, cj = k / g.nx;
                    foreach (var (di, dj) in new[] { (1, 0), (-1, 0), (0, 1), (0, -1) })
                    { int ni = ci + di, nj = cj + dj; if (!g.In(ni, nj)) continue; int nk = ni + nj * g.nx; if (g.pen[nk] >= 0 && g.comp[nk] < 0) { g.comp[nk] = nc; q.Enqueue(nk); } }
                }
                nc++;
            }
            Debug.Log($"[Walkthrough] grid {floor}: {g.nx}x{g.nz}, walkable {walk}, components {nc}");
            if (OutDir != null)
            {
                var gt = new Texture2D(g.nx, g.nz, TextureFormat.RGB24, false);
                for (int j = 0; j < g.nz; j++) for (int i = 0; i < g.nx; i++)
                    { int v = g.pen[i + j * g.nx]; gt.SetPixel(i, j, v < 0 ? Color.black : v == 0 ? Color.white : v == 1 ? new Color(.7f, .7f, .7f) : new Color(.4f, .4f, .6f)); }
                gt.Apply(); File.WriteAllBytes(Path.Combine(OutDir, $"grid_{floor}.png"), gt.EncodeToPNG());
            }
            grids[floor] = g; return g;
        }

        static Vector2Int Snap(Grid g, Vector2 p, int comp = -1)
        {
            var c = g.C(p);
            int maxR = comp >= 0 ? 15 : 80;
            for (int r = 0; r < maxR; r++)
            {
                Vector2Int best = new Vector2Int(-1, -1); float bd = 1e9f;
                for (int dj = -r; dj <= r; dj++) for (int di = -r; di <= r; di++)
                    {
                        if (Mathf.Max(Mathf.Abs(di), Mathf.Abs(dj)) != r) continue;
                        int i = c.x + di, j = c.y + dj; if (!g.In(i, j) || g.pen[i + j * g.nx] < 0) continue;
                        if (comp >= 0 && g.comp[i + j * g.nx] != comp) continue;
                        float d = di * di + dj * dj + g.pen[i + j * g.nx] * 2; if (d < bd) { bd = d; best = new Vector2Int(i, j); }
                    }
                if (best.x >= 0) return best;
            }
            throw new Exception($"no walkable cell near {p} on {g.floor}");
        }

        static List<Vector2> AStar(Grid g, Vector2 a, Vector2 b)
        {
            var s = Snap(g, a); var t = Snap(g, b);
            int cs = g.comp[s.x + s.y * g.nx], ct = g.comp[t.x + t.y * g.nx];
            if (cs != ct)
            {
                // endpoints in different islands (stair holes, narrow doors): pull the start onto the target's island, else vice versa
                try { s = Snap(g, a, ct); Debug.LogWarning($"[Walkthrough] re-snapped start {a} -> {g.P(s.x, s.y)}"); }
                catch
                {
                    try { t = Snap(g, b, cs); Debug.LogWarning($"[Walkthrough] re-snapped target {b} -> {g.P(t.x, t.y)}"); }
                    catch { throw new Exception($"NOT CONNECTED on {g.floor}: {a} -> {b} (use cut)"); }
                }
            }
            int N = g.nx * g.nz; var gs = new float[N]; var from = new int[N]; var closed = new bool[N];
            var blocked = Blocked(g);
            for (int k = 0; k < N; k++) { gs[k] = float.MaxValue; from[k] = -1; }
            int si = s.x + s.y * g.nx, ti = t.x + t.y * g.nx;
            var open = new SortedSet<(float, int)>(); gs[si] = 0; open.Add((0, si));
            float Hh(int k) { int i = k % g.nx, j = k / g.nx; float dx = Mathf.Abs(i - t.x), dz = Mathf.Abs(j - t.y); return Mathf.Max(dx, dz) + 0.414f * Mathf.Min(dx, dz); }
            int[] di = { 1, -1, 0, 0, 1, 1, -1, -1 }, dj = { 0, 0, 1, -1, 1, -1, 1, -1 };
            while (open.Count > 0)
            {
                var cur = open.Min; open.Remove(cur); int k = cur.Item2; if (closed[k]) continue; closed[k] = true;
                if (k == ti) break;
                int ci = k % g.nx, cj = k / g.nx;
                for (int d = 0; d < 8; d++)
                {
                    int ni = ci + di[d], nj = cj + dj[d]; if (!g.In(ni, nj)) continue; int nk = ni + nj * g.nx;
                    if (g.pen[nk] < 0 || closed[nk] || blocked.Contains(nk)) continue;
                    if (d >= 4 && (g.pen[ci + di[d] + cj * g.nx] < 0 || g.pen[ci + (cj + dj[d]) * g.nx] < 0)) continue;
                    float c = (d < 4 ? 1f : 1.414f) * (1 + g.pen[nk]);
                    float ng = gs[k] + c; if (ng < gs[nk]) { gs[nk] = ng; from[nk] = k; open.Add((ng + Hh(nk), nk)); }
                }
            }
            if (from[ti] < 0 && ti != si) throw new Exception($"A* failed on {g.floor} {a}->{b} (locked: {string.Join(", ", L.doors.Where(x => x.floor == g.floor && IsLocked(x)).Select(DoorKey))})");
            var cells = new List<int>(); for (int k = ti; k >= 0; k = from[k]) { cells.Add(k); if (k == si) break; }
            cells.Reverse();
            // string pull: LOS may not pass cells with higher penalty than the A* cells it replaces
            var pts = cells.Select(k => g.P(k % g.nx, k / g.nx)).ToList();
            var pens = cells.Select(k => (int)g.pen[k]).ToList();
            var outp = new List<Vector2> { a };
            int i0 = 0;
            while (i0 < pts.Count - 1)
            {
                int best = i0 + 1, maxPen = pens[i0 + 1];
                for (int j = i0 + 2; j < pts.Count; j++)
                {
                    maxPen = Mathf.Max(maxPen, pens[j]);
                    if (!Los(g, pts[i0], pts[j], maxPen, blocked)) break;   // greedy: stop at first failure keeps path tight to A*
                    best = j;
                }
                outp.Add(pts[best]); i0 = best;
            }
            // keep exact endpoints when they are walkable, else the snapped cells
            outp[0] = g.Pen(a) >= 0 ? a : g.P(s.x, s.y);
            outp[outp.Count - 1] = g.Pen(b) >= 0 ? b : g.P(t.x, t.y);
            return outp;
        }
        static bool Los(Grid g, Vector2 a, Vector2 b, int maxPen, HashSet<int> blocked)
        {
            float len = Vector2.Distance(a, b); int n = Mathf.CeilToInt(len / (Cell * 0.4f));
            for (int k = 0; k <= n; k++)
            {
                var q = Vector2.Lerp(a, b, k / (float)n); int p = g.Pen(q); if (p < 0 || p > maxPen) return false;
                var c = g.C(q); if (blocked.Contains(c.x + c.y * g.nx)) return false;
            }
            return true;
        }

        static List<Vector2> RoundCorners(List<Vector2> p)
        {
            if (p.Count < 3) return p;
            var o = new List<Vector2> { p[0] };
            for (int i = 1; i < p.Count - 1; i++)
            {
                Vector2 a = p[i - 1], v = p[i], b = p[i + 1];
                float la = Vector2.Distance(a, v), lb = Vector2.Distance(v, b);
                float d = Mathf.Min(1.1f, 0.45f * la, 0.45f * lb);
                if (d < 0.05f) { o.Add(v); continue; }
                Vector2 p0 = v + (a - v).normalized * d, p2 = v + (b - v).normalized * d;
                for (int k = 0; k <= 8; k++) { float t = k / 8f; o.Add((1 - t) * (1 - t) * p0 + 2 * (1 - t) * t * v + t * t * p2); }
            }
            o.Add(p[p.Count - 1]); return o;
        }

        // ---------------- route -> 3D polyline ----------------
        class PathPt { public Vector3 p; public string floor; public int stop; public bool cut; }

        static Vector2 RoomPos(string key, float[] off)
        {
            var parts = key.Split('|');
            var r = L.rooms.FirstOrDefault(x => x.floor == parts[0] && x.name == parts[1]);
            if (r == null) throw new Exception("unknown room " + key);
            var p = new Vector2(r.labelPos[0], r.labelPos[1]);
            if (off != null) p += new Vector2(off[0], off[1]);
            return p;
        }

        static List<PathPt> BuildPath(WtRoute route, out List<(int idx, WtStop stop)> stopIdx)
        {
            var pts = new List<PathPt>(); stopIdx = new List<(int, WtStop)>();
            string floor = null; Vector2 cur = Vector2.zero;
            opened.Clear();
            for (int si = 0; si < route.stops.Length; si++)
            {
                if (si > 0 && route.stops[si - 1].unlock != null) foreach (var k in route.stops[si - 1].unlock) opened.Add(DoorKey(FindDoor(k)));
                var st = route.stops[si];
                if (st.type == "stair")
                {
                    var s = L.stairs.FirstOrDefault(x => x.name == st.stair && (x.@from == floor || x.to == floor));
                    if (s == null) throw new Exception($"stair {st.stair} not found from {floor}");
                    bool up = s.@from == floor; string other = up ? s.to : s.@from;
                    Vector2 a = new Vector2(s.start[0], s.start[1]), b = new Vector2(s.end[0], s.end[1]); var dir = (b - a).normalized;
                    Vector2 enter = up ? a - dir * 1.4f : b + dir * 1.4f, exit = up ? b + dir * 1.6f : a - dir * 1.6f;
                    Vector2 s0 = up ? a : b, s1 = up ? b : a;
                    // walk to stair foot/head on this floor
                    try { AppendFloorLeg(pts, floor, cur, enter, si); }
                    catch (Exception e) { throw new Exception($"stop {si} (stair {st.stair} foot): {e.Message}"); }
                    float y0 = FloorY(floor) + Eye, y1 = FloorY(other) + Eye;
                    pts.Add(new PathPt { p = new Vector3(s0.x, y0, s0.y), floor = floor, stop = si });
                    int n = 24;
                    for (int k = 1; k <= n; k++) { var q = Vector2.Lerp(s0, s1, k / (float)n); pts.Add(new PathPt { p = new Vector3(q.x, Mathf.Lerp(y0, y1, k / (float)n), q.y), floor = k < n / 2 ? floor : other, stop = si }); }
                    pts.Add(new PathPt { p = new Vector3(exit.x, y1, exit.y), floor = other, stop = si });
                    floor = other; cur = exit;
                    stopIdx.Add((pts.Count - 1, st));
                    continue;
                }
                var key = st.room; var f = key.Split('|')[0];
                Vector2 target = st.at != null ? new Vector2(st.at[0], st.at[1]) : RoomPos(key, st.offset);
                if (floor == null) { floor = f; cur = target; pts.Add(new PathPt { p = new Vector3(cur.x, FloorY(f) + Eye, cur.y), floor = f, stop = si }); stopIdx.Add((0, st)); continue; }
                if (st.cut)
                {
                    pts.Add(new PathPt { p = new Vector3(target.x, FloorY(f) + Eye, target.y), floor = f, stop = si, cut = true });
                    floor = f; cur = target; stopIdx.Add((pts.Count - 1, st)); continue;
                }
                if (f != floor) throw new Exception($"stop {si} {key} is on another floor than {floor}; add a stair stop");
                try { AppendFloorLeg(pts, floor, cur, target, si); }
                catch (Exception e) { throw new Exception($"stop {si} ({key}): {e.Message}"); }
                cur = target; stopIdx.Add((pts.Count - 1, st));
            }
            return pts;
        }

        static void AppendFloorLeg(List<PathPt> pts, string floor, Vector2 a, Vector2 b, int si)
        {
            if (Vector2.Distance(a, b) < 0.2f) return;
            var g = GetGrid(floor);
            var poly = RoundCorners(AStar(g, a, b));
            float y = FloorY(floor) + Eye;
            for (int i = 1; i < poly.Count; i++) pts.Add(new PathPt { p = new Vector3(poly[i].x, y, poly[i].y), floor = floor, stop = si });
        }

        // ---------------- main ----------------
        static void Run(string routePath, string outDir, string ffmpeg, int every, int W, int Hh)
        {
            var settings = new WhiteboxSettings();
            EditorSceneManager.OpenScene(settings.scenePath, OpenSceneMode.Single);
            L = JsonUtility.FromJson<WbLevel>(File.ReadAllText(settings.dataPath));
            var route = JsonUtility.FromJson<WtRoute>(File.ReadAllText(routePath, Encoding.UTF8));
            Directory.CreateDirectory(outDir); OutDir = outDir;
            grids.Clear();
            var root = GameObject.Find(RootName); if (!root) throw new Exception("scene has no whitebox root");
            var player = GameObject.Find("WB_Player"); if (player) player.SetActive(false);
            Physics.SyncTransforms();

            var path = BuildPath(route, out var stops);
            opened.Clear();
            // scene hooks: door panels (by key), actors, switchable light groups
            var panels = new Dictionary<string, (Transform panel, WbDoor d, Transform fr)>();
            foreach (var di in root.GetComponentsInChildren<WhiteboxDoorInfo>(true))
            {
                var pt = di.transform.Find("LockedPanel"); if (!pt) continue;
                panels[DoorKey(di.floorId, di.roomA, di.roomB)] = (pt, null, di.transform.parent.parent);
            }
            foreach (var d in L.doors) { var k = DoorKey(d); if (panels.TryGetValue(k, out var e)) panels[k] = (e.panel, d, e.fr); }
            var actors = root.GetComponentsInChildren<WhiteboxActor>(true).ToList();
            var groups = root.GetComponentsInChildren<WhiteboxLightGroup>(true).ToList();
            foreach (var lg in groups) lg.Set(false);
            Debug.Log($"[Walkthrough] path points {path.Count}, stops {stops.Count}");

            // cumulative arc length
            int P = path.Count; var S = new float[P];
            for (int i = 1; i < P; i++) S[i] = S[i - 1] + Vector3.Distance(path[i].p, path[i - 1].p);
            Debug.Log($"[Walkthrough] total length {S[P - 1]:F0} m");

            Vector3 PosAt(float s, out int seg)
            {
                int lo = 0, hi = P - 1;
                while (hi - lo > 1) { int m = (lo + hi) / 2; if (S[m] <= s) lo = m; else hi = m; }
                seg = lo; float t = S[hi] - S[lo] > 1e-5f ? (s - S[lo]) / (S[hi] - S[lo]) : 0;
                return Vector3.Lerp(path[lo].p, path[hi].p, Mathf.Clamp01(t));
            }

            // ---- timeline ----
            const int fps = 30; float dt = 1f / fps;
            var frames = new List<WtFrame>();
            var cam = new GameObject("WT_Cam").AddComponent<Camera>();
            cam.clearFlags = CameraClearFlags.SolidColor; cam.backgroundColor = new Color(0.07f, 0.07f, 0.08f);
            cam.nearClipPlane = 0.05f; cam.farClipPlane = 400; cam.fieldOfView = 68; cam.allowMSAA = true;

            var ceilings = root.GetComponentsInChildren<Transform>(true).Where(t => t.name == "Ceiling").Select(t => t.gameObject).ToList();
            var floorRoots = root.transform.Cast<Transform>().Where(t => t.name.StartsWith("Floor_")).ToList();
            void ShowFloors(Func<string, bool> vis) { foreach (var f in floorRoots) f.gameObject.SetActive(vis(f.name.Substring(6))); }

            // map renders (1F/2F, same mapping)
            {
                foreach (var c in ceilings) c.SetActive(false);
                var rs = floorRoots.Where(f => f.name == "Floor_1F" || f.name == "Floor_2F").SelectMany(f => f.GetComponentsInChildren<MeshRenderer>()).ToList();
                var b = rs[0].bounds; foreach (var r in rs) b.Encapsulate(r.bounds);
                var meta = new WtMapMeta { cx = b.center.x, cz = b.center.z, w = 2400, h = 1350, aspect = 2400f / 1350f };
                meta.orthoSize = Mathf.Max(b.extents.z, b.extents.x / meta.aspect) * 1.04f;
                cam.orthographic = true; cam.orthographicSize = meta.orthoSize; cam.transform.rotation = Quaternion.Euler(90, 0, 0);
                foreach (var fl in new[] { "1F", "2F" })
                {
                    ShowFloors(n => n == fl);
                    cam.transform.position = new Vector3(meta.cx, FloorY(fl) + 40, meta.cz); cam.nearClipPlane = 0.1f; cam.farClipPlane = 80;
                    File.WriteAllBytes(Path.Combine(outDir, $"map_{fl}.png"), Grab(cam, meta.w, meta.h).EncodeToPNG());
                }
                File.WriteAllText(Path.Combine(outDir, "map_meta.json"), JsonUtility.ToJson(meta, true));
                cam.orthographic = false; cam.nearClipPlane = 0.05f; cam.farClipPlane = 400;
            }

            Process ff = null; Stream ffIn = null;
            if (every <= 0)
            {
                var psi = new ProcessStartInfo(ffmpeg,
                    $"-y -loglevel error -f rawvideo -pix_fmt rgb24 -s {W}x{Hh} -r {fps} -i - -vf vflip -c:v libx264 -preset fast -crf 14 -pix_fmt yuv420p \"{Path.Combine(outDir, "scene_raw.mp4")}\"")
                { UseShellExecute = false, RedirectStandardInput = true, CreateNoWindow = true };
                ff = Process.Start(psi); ffIn = ff.StandardInput.BaseStream;
            }
            else { Directory.CreateDirectory(Path.Combine(outDir, "preview")); foreach (var f in Directory.GetFiles(Path.Combine(outDir, "preview"))) File.Delete(f); }

            var rt = new RenderTexture(W, Hh, 24) { antiAliasing = every > 0 ? 1 : 8 };
            var tex = new Texture2D(W, Hh, TextureFormat.RGB24, false);
            int frameNo = 0;
            float actorT = 0;
            void Emit(WtFrame fr)
            {
                frames.Add(fr);
                actorT = fr.t;
                var cp0 = cam.transform.position;
                foreach (var a in actors)
                {
                    a.Sample(actorT);
                    if (a.labelTf) { var lv = a.labelTf.position - cp0; a.labelTf.rotation = Quaternion.LookRotation(lv); float ls = Mathf.Clamp(lv.magnitude / 5f, 0.3f, 1.3f); a.labelTf.localScale = new Vector3(ls, ls, ls) / Mathf.Max(a.transform.lossyScale.x, 1e-3f) * a.transform.lossyScale.x; }
                    // never render a placeholder the camera is standing inside
                    var dd = a.transform.position - cp0; dd.y = 0;
                    bool vis = dd.sqrMagnitude > 0.8f * 0.8f || Mathf.Abs(a.transform.position.y + 1f - cp0.y) > 2.5f;
                    foreach (var r in a.GetComponentsInChildren<Renderer>()) r.enabled = vis;
                }
                if (every > 0 && frameNo % every != 0) { frameNo++; return; }
                cam.targetTexture = rt; cam.Render(); RenderTexture.active = rt;
                tex.ReadPixels(new Rect(0, 0, W, Hh), 0, 0); RenderTexture.active = null; GL.Flush(); cam.targetTexture = null;
                if (ffIn != null) { var raw = tex.GetRawTextureData(); ffIn.Write(raw, 0, raw.Length); }
                else File.WriteAllBytes(Path.Combine(outDir, "preview", $"f{frameNo:D5}.jpg"), tex.EncodeToJPG(85));
                frameNo++;
                if (frameNo % 600 == 0) Debug.Log($"[Walkthrough] frame {frameNo}");
            }

            float introEnd = 0;
            // ---- intro orbit (ceilings off, 1F+2F) ----
            {
                ShowFloors(n => n == "1F" || n == "2F");
                foreach (var c in ceilings) c.SetActive(false);
                var rs = floorRoots.Where(f => f.gameObject.activeSelf).SelectMany(f => f.GetComponentsInChildren<MeshRenderer>()).ToList();
                var b = rs[0].bounds; foreach (var r in rs) b.Encapsulate(r.bounds);
                int n = Mathf.RoundToInt(route.introSec * fps);
                for (int i = 0; i < n; i++)
                {
                    float u = i / (float)(n - 1), e = u * u * (3 - 2 * u);
                    float ang = Mathf.Lerp(-150f, -95f, e) * Mathf.Deg2Rad;
                    float rad = Mathf.Lerp(105f, 80f, e), hgt = Mathf.Lerp(80f, 58f, e);
                    cam.transform.position = b.center + new Vector3(Mathf.Cos(ang) * rad, hgt, Mathf.Sin(ang) * rad);
                    cam.transform.LookAt(b.center + Vector3.down * 3);
                    cam.fieldOfView = 42;
                    Emit(new WtFrame { t = i * dt, x = cam.transform.position.x, y = cam.transform.position.y, z = cam.transform.position.z, mode = 1, stop = -1, floor = "", room = "" });
                }
                // continuous descent from the aerial orbit into the first stop (no cut)
                Vector3 p0 = cam.transform.position; var q0 = cam.transform.rotation;
                Vector3 p3 = path[0].p;
                var nb = PosAt(Mathf.Min(3f, S[P - 1]), out _); var fd0 = nb - p3; fd0.y = 0;
                var st0 = route.stops[0];
                if (st0.lookAt != null) fd0 = new Vector3(st0.lookAt[0] - p3.x, 0, st0.lookAt[1] - p3.z);
                var q3 = Quaternion.Euler(-2f, Mathf.Atan2(fd0.x, fd0.z) * Mathf.Rad2Deg, 0);
                Vector3 p1 = new Vector3(p3.x, p0.y * 0.75f + p3.y * 0.25f, p3.z) - fd0.normalized * 14f;
                Vector3 p2 = p3 + Vector3.up * 7.5f - fd0.normalized * 2.0f;
                int nd = Mathf.RoundToInt(route.descendSec * fps); bool ceilOn = false;
                for (int i = 1; i <= nd; i++)
                {
                    float u = i / (float)nd, e = u * u * (3 - 2 * u);
                    Vector3 bp = Mathf.Pow(1 - e, 3) * p0 + 3 * Mathf.Pow(1 - e, 2) * e * p1 + 3 * (1 - e) * e * e * p2 + e * e * e * p3;
                    float rotE = Mathf.SmoothStep(0, 1, Mathf.InverseLerp(0.15f, 1f, u));
                    cam.transform.SetPositionAndRotation(bp, Quaternion.Slerp(q0, q3, rotE));
                    cam.fieldOfView = Mathf.Lerp(42, 68, e);
                    if (!ceilOn && bp.y < FloorY("2F") + 4.0f) { foreach (var c in ceilings) c.SetActive(true); ceilOn = true; }
                    if (bp.y < FloorY("2F") + 8f) ShowFloors(n2 => n2 == "1F" || n2 == "2F");
                    Emit(new WtFrame { t = (n + i) * dt, x = bp.x, y = bp.y, z = bp.z, mode = 1, stop = -1, floor = "", room = "" });
                }
                foreach (var c in ceilings) c.SetActive(true);
                cam.fieldOfView = 68;
                introEnd = (n + nd) * dt;
            }
            // hide B1 (below) and 3F (attic) during the walk to save draw + avoid stray geometry
            ShowFloors(n => n == "1F" || n == "2F");

            // ---- walk ----
            var pauses = new Dictionary<int, WtStop>(); // path index -> stop
            foreach (var (idx, st) in stops) if (st.pause > 0 || st.lookAt != null || st.unlock != null || st.lights != null) pauses[idx] = st;
            var pauseS = pauses.Keys.Select(k => (s: S[k], k)).OrderBy(x => x.s).ToList();
            float s0 = 0, v = 0, yaw = 0, pitch = -2f, tt = introEnd; int nextPause = 0;
            if (pauseS.Count > 0 && pauseS[0].s < 0.01f) nextPause = 0;
            { var e3 = cam.transform.rotation.eulerAngles; yaw = e3.y; pitch = Mathf.DeltaAngle(0, e3.x); }
            int lastRoomStop = 0; string room = "", rfloor = "1F";
            const float acc = 2.2f;
            var doneP = new HashSet<int>();
            while (true)
            {
                // pause handling
                if (nextPause < pauseS.Count && s0 >= pauseS[nextPause].s - 0.02f && !doneP.Contains(pauseS[nextPause].k))
                {
                    var st = pauses[pauseS[nextPause].k]; doneP.Add(pauseS[nextPause].k);
                    float dur = Mathf.Max(st.pause, (st.unlock != null || st.lights != null) ? 2.6f : 0.8f); int n = Mathf.RoundToInt(dur * fps); float yaw0 = yaw;
                    var pos = PosAt(s0, out int seg0);
                    // door to open during this pause: swing the panel away from the camera around its hinge
                    var swing = new List<(Transform pivot, float ang)>();
                    if (st.unlock != null) foreach (var k in st.unlock)
                        {
                            var d = FindDoor(k); var key = DoorKey(d);
                            if (!panels.TryGetValue(key, out var pe) || pe.panel == null) { Debug.LogWarning("[Walkthrough] no panel for " + k); continue; }
                            Vector2 c = new Vector2(d.center[0], d.center[1]), u = new Vector2(d.dir[0], d.dir[1]).normalized;
                            var hingeL = c - u * (d.width * 0.5f - 0.04f);
                            var pv = new GameObject("Pivot").transform; pv.SetParent(pe.panel.parent, false);
                            pv.position = pe.fr.TransformPoint(new Vector3(hingeL.x, 0, hingeL.y));
                            pe.panel.SetParent(pv, true);
                            var away = new Vector2(c.x - pos.x, c.y - pos.z);
                            float best = 90; float bd = -1e9f;
                            foreach (var ang in new[] { 92f, -92f })
                            { var r3 = Quaternion.Euler(0, ang, 0) * new Vector3(u.x, 0, u.y); float sc = Vector2.Dot(new Vector2(r3.x, r3.z), away); if (sc > bd) { bd = sc; best = ang; } }
                            swing.Add((pv, best));
                        }
                    if (st.lookAt == null && st.unlock != null && st.unlock.Length > 0)
                    { var d = FindDoor(st.unlock[0]); st.lookAt = new[] { d.center[0], d.center[1], 1.3f }; }
                    var lgOn = st.lights != null ? groups.Where(g2 => st.lights.Contains(g2.group)).ToList() : new List<WhiteboxLightGroup>();
                    if (st.lookAt == null)
                    {
                        // face the most open direction (smoothed raycast depth), biased slightly toward the arrival heading
                        var depth = new float[36];
                        for (int k = 0; k < 36; k++)
                        {
                            var dir = Quaternion.Euler(0, k * 10f, 0) * Vector3.forward;
                            depth[k] = Physics.Raycast(pos, dir, out var h2, 40f, ~0, QueryTriggerInteraction.Ignore) ? h2.distance : 40f;
                        }
                        float bestScore = -1;
                        for (int k = 0; k < 36; k++)
                        {
                            float sm = 0; for (int o = -2; o <= 2; o++) sm += depth[(k + o + 36) % 36];
                            float score = sm * (1.15f - 0.3f * Mathf.Abs(Mathf.DeltaAngle(k * 10f, yaw)) / 180f);
                            if (score > bestScore) { bestScore = score; yaw0 = k * 10f; }
                        }
                    }
                    for (int i = 0; i < n; i++)
                    {
                        float u = i / (float)n; float ty, tp = -2f;
                        if (st.lookAt != null)
                        {
                            var d = new Vector3(st.lookAt[0] - pos.x, (st.lookAt.Length > 2 ? st.lookAt[2] + FloorY(path[seg0].floor) : pos.y) - pos.y, st.lookAt[1] - pos.z);
                            ty = Mathf.Atan2(d.x, d.z) * Mathf.Rad2Deg; tp = -Mathf.Atan2(d.y, new Vector2(d.x, d.z).magnitude) * Mathf.Rad2Deg;
                        }
                        else ty = yaw0 + 25f * Mathf.Sin(u * Mathf.PI * 2f);
                        yaw = Mathf.LerpAngle(yaw, ty, 1 - Mathf.Exp(-dt / 0.45f)); pitch = Mathf.Lerp(pitch, tp, 1 - Mathf.Exp(-dt / 0.45f));
                        cam.transform.SetPositionAndRotation(pos, Quaternion.Euler(pitch, yaw, 0));
                        float tIn = i / (float)fps;
                        foreach (var (pv, ang) in swing)
                        { float e2 = Mathf.SmoothStep(0, 1, Mathf.InverseLerp(0.7f, 1.9f, tIn)); pv.localRotation = Quaternion.Euler(0, ang * e2, 0); }
                        if (lgOn.Count > 0)
                        {   // switch flicks at 0.6 s, tubes stutter before staying on
                            float lt = tIn - 0.6f; bool on = lt >= 0 && !(lt > 0.12f && lt < 0.25f) && !(lt > 0.4f && lt < 0.47f);
                            foreach (var g2 in lgOn) g2.Set(on);
                        }
                        UpdateRoom(pos, ref room, ref rfloor, path[seg0].floor);
                        Emit(new WtFrame { t = tt, x = pos.x, y = pos.y, z = pos.z, yaw = yaw, pitch = pitch, floor = path[seg0].floor, room = room, stop = path[seg0].stop, pause = 1 });
                        tt += dt;
                    }
                    foreach (var (pv, ang) in swing) pv.localRotation = Quaternion.Euler(0, ang, 0);
                    foreach (var g2 in lgOn) g2.Set(true);
                    nextPause++; continue;
                }
                if (s0 >= S[P - 1] - 0.01f) break;
                {
                    PosAt(s0, out int sc);
                    int nxt = sc + 1;
                    if (nxt < P && path[nxt].cut && s0 >= S[sc])
                    {
                        // fade out where we are, jump to the cut point, fade in facing along the next leg
                        var cp = cam.transform.position; int fn = 14;
                        for (int i = 1; i <= fn; i++)
                        { Emit(new WtFrame { t = tt, x = cp.x, y = cp.y, z = cp.z, yaw = yaw, pitch = pitch, floor = path[sc].floor, room = room, stop = path[nxt].stop, fade = i / (float)fn }); tt += dt; }
                        s0 = S[nxt]; v = 0.6f;
                        var np = path[nxt].p; var la = PosAt(Mathf.Min(s0 + 2.4f, S[P - 1]), out _); var fd = la - np; fd.y = 0;
                        if (fd.sqrMagnitude > 1e-4f) yaw = Mathf.Atan2(fd.x, fd.z) * Mathf.Rad2Deg;
                        cam.transform.SetPositionAndRotation(np, Quaternion.Euler(pitch, yaw, 0));
                        UpdateRoom(np, ref room, ref rfloor, path[nxt].floor);
                        for (int i = fn - 1; i >= 0; i--)
                        { Emit(new WtFrame { t = tt, x = np.x, y = np.y, z = np.z, yaw = yaw, pitch = pitch, floor = path[nxt].floor, room = room, stop = path[nxt].stop, fade = i / (float)fn }); tt += dt; }
                        // a pause registered exactly at the cut point is handled next iteration
                        continue;
                    }
                }
                // speed control
                var p = PosAt(s0, out int seg);
                int stopI = path[Mathf.Min(seg + 1, P - 1)].stop;
                float vt = route.stops[stopI].speed > 0 ? route.stops[stopI].speed : route.speed;
                if (path[seg].p.y != path[Mathf.Min(seg + 1, P - 1)].p.y) vt = Mathf.Min(vt, 2.4f);   // stairs
                float distToStop = (nextPause < pauseS.Count ? pauseS[nextPause].s : S[P - 1]) - s0;
                vt = Mathf.Min(vt, Mathf.Sqrt(2 * acc * Mathf.Max(distToStop, 0)) + 0.25f);
                // slow down a bit in sharp turns
                var ahead = PosAt(Mathf.Min(s0 + 2.4f, S[P - 1]), out _);
                var ahead2 = PosAt(Mathf.Min(s0 + 1.0f, S[P - 1]), out _);
                Vector3 fwd = ahead - p; fwd.y = 0;
                float ty2 = fwd.sqrMagnitude > 1e-4f ? Mathf.Atan2(fwd.x, fwd.z) * Mathf.Rad2Deg : yaw;
                float turn = Mathf.Abs(Mathf.DeltaAngle(yaw, ty2));
                vt *= Mathf.Lerp(1f, 0.55f, Mathf.InverseLerp(25f, 90f, turn));
                v = v < vt ? Mathf.Min(vt, v + acc * dt) : Mathf.Max(vt, v - acc * 1.6f * dt);
                s0 = Mathf.Min(S[P - 1], s0 + v * dt);
                p = PosAt(s0, out seg);
                ahead = PosAt(Mathf.Min(s0 + 2.4f, S[P - 1]), out _); fwd = ahead - p; float dy = ahead2.y - p.y; fwd.y = 0;
                if (fwd.sqrMagnitude > 1e-4f) ty2 = Mathf.Atan2(fwd.x, fwd.z) * Mathf.Rad2Deg;
                yaw = Mathf.LerpAngle(yaw, ty2, 1 - Mathf.Exp(-dt / 0.32f));
                float tpitch = -2f - Mathf.Atan2(dy, 1.0f) * Mathf.Rad2Deg * 0.6f;
                pitch = Mathf.Lerp(pitch, tpitch, 1 - Mathf.Exp(-dt / 0.4f));
                // gentle head bob
                var bob = new Vector3(0, Mathf.Sin(tt * 2 * Mathf.PI * 1.7f) * 0.025f * Mathf.Clamp01(v / 3f), 0);
                cam.transform.SetPositionAndRotation(p + bob, Quaternion.Euler(pitch, yaw, 0));
                UpdateRoom(p, ref room, ref rfloor, path[seg].floor);
                Emit(new WtFrame { t = tt, x = p.x, y = p.y, z = p.z, yaw = yaw, pitch = pitch, floor = path[seg].floor, room = room, stop = path[Mathf.Min(seg + 1, P - 1)].stop, pause = 0 });
                tt += dt;
                lastRoomStop = stopI;
            }

            if (ffIn != null) { ffIn.Flush(); ffIn.Close(); ff.WaitForExit(); if (ff.ExitCode != 0) throw new Exception("ffmpeg exit " + ff.ExitCode); }
            var fj = new WtFrames { fps = fps, w = W, h = Hh, frames = frames.ToArray(), stopRooms = route.stops.Select(s => s.room ?? s.stair).ToArray() };
            File.WriteAllText(Path.Combine(outDir, "frames.json"), JsonUtility.ToJson(fj));
            File.WriteAllText(Path.Combine(outDir, "path.json"), JsonUtility.ToJson(new WtFrames { frames = path.Select(q => new WtFrame { x = q.p.x, y = q.p.y, z = q.p.z, floor = q.floor, stop = q.stop }).ToArray() }));
            UnityEngine.Object.DestroyImmediate(cam.gameObject); rt.Release();
            ShowFloors(n => true); if (player) player.SetActive(true);
            Debug.Log($"[Walkthrough] DONE {frames.Count} frames ({frames.Count / (float)fps:F1}s) -> {outDir}");
        }

        static void UpdateRoom(Vector3 p, ref string room, ref string rfloor, string floor)
        {
            if (Physics.Raycast(p + Vector3.up * 0.2f, Vector3.down, out var hit, 2.4f, ~0, QueryTriggerInteraction.Ignore))
            {
                var info = hit.collider.GetComponentInParent<WhiteboxRoomInfo>();
                if (info) { room = info.floorId + "|" + info.nameEn; rfloor = info.floorId; }
            }
        }

        static Texture2D Grab(Camera cam, int w, int h)
        {
            var rt = new RenderTexture(w, h, 24) { antiAliasing = 4 }; cam.targetTexture = rt; cam.Render();
            RenderTexture.active = rt; var tex = new Texture2D(w, h, TextureFormat.RGB24, false);
            tex.ReadPixels(new Rect(0, 0, w, h), 0, 0); tex.Apply(); RenderTexture.active = null; cam.targetTexture = null; rt.Release();
            return tex;
        }
    }
}
