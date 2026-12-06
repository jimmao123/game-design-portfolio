// RE9 Requiem - Rhodes Hill Chronic Care Center whitebox generator.
// Menu: Tools > RE9 Whitebox > Generator...   (batch: -executeMethod RE9Whitebox.CareCenterWhiteboxGenerator.BatchGenerate)
// Builds floors, walls, door openings, lock-colored doors, stairs, markers, labels and a test player
// from Assets/RE9Whitebox/Data/care_center_whitebox.json (produced by tools/build.py).
using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.SceneManagement;

namespace RE9Whitebox
{
    [Serializable]
    public class WhiteboxSettings
    {
        public string dataPath = "Assets/RE9Whitebox/Data/care_center_whitebox.json";
        public float storeyHeight = 4.5f;      // floor-to-floor
        public float slabThickness = 0.3f;
        public float wallThickness = 0.2f;
        public float doorHeight = 2.2f;
        public float doubleDoorHeight = 2.6f;
        public float railingHeight = 1.0f;
        public float stepRise = 0.18f;
        public float gridSize = 1.0f;          // texture repeat in meters
        public bool colorFloorsByCategory = false;
        public bool showRoomLabels = true;
        public bool showDoorLockLabels = true;
        public bool lockedDoorsBlock = false;
        public bool moodLights = true;         // warm west wing / cold east wing / red waiting room
        public bool addPlayer = true;
        public bool thirdPerson = true;        // video uses a UE third-person mannequin
        public bool ceilings = true;
        public bool videoStyle = true;         // orange UE-style grid walls, dark grid floors (as in the video)
        public bool saveScene = true;
        public string scenePath = "Assets/RE9Whitebox/Scenes/CareCenter_Whitebox.unity";
    }

    public class CareCenterWhiteboxGenerator : EditorWindow
    {
        const string GenDir = "Assets/RE9Whitebox/Generated";
        const string RootName = "RE9_CareCenter_Whitebox";
        static WhiteboxSettings S = new WhiteboxSettings();
        static WhiteboxSettings S_cur = S;
        Vector2 scroll;

        [MenuItem("Tools/RE9 Whitebox/Generator...")]
        static void Open() { GetWindow<CareCenterWhiteboxGenerator>("RE9 Whitebox"); }

        [MenuItem("Tools/RE9 Whitebox/Quick Regenerate")]
        static void QuickRegenerate() { Generate(S, false); }

        [MenuItem("Tools/RE9 Whitebox/Capture Preview Images")]
        static void MenuCapture() { CapturePreviews(); }

        void OnEnable()
        {
            var j = EditorPrefs.GetString("RE9Whitebox.Settings", "");
            if (!string.IsNullOrEmpty(j)) { try { JsonUtility.FromJsonOverwrite(j, S); } catch { } }
        }

        void OnGUI()
        {
            scroll = EditorGUILayout.BeginScrollView(scroll);
            EditorGUILayout.LabelField("数据 / Data", EditorStyles.boldLabel);
            S.dataPath = EditorGUILayout.TextField("JSON", S.dataPath);
            EditorGUILayout.Space();
            EditorGUILayout.LabelField("尺度 / Dimensions (m)", EditorStyles.boldLabel);
            S.storeyHeight = EditorGUILayout.FloatField("层高 Storey height", S.storeyHeight);
            S.slabThickness = EditorGUILayout.FloatField("楼板厚 Slab", S.slabThickness);
            S.wallThickness = EditorGUILayout.FloatField("墙厚 Wall", S.wallThickness);
            S.doorHeight = EditorGUILayout.FloatField("门高 Door", S.doorHeight);
            S.doubleDoorHeight = EditorGUILayout.FloatField("双开门高 Double door", S.doubleDoorHeight);
            S.railingHeight = EditorGUILayout.FloatField("栏杆高 Railing", S.railingHeight);
            S.stepRise = EditorGUILayout.FloatField("踏步高 Step rise", S.stepRise);
            S.gridSize = EditorGUILayout.FloatField("网格尺寸 Grid", S.gridSize);
            EditorGUILayout.Space();
            EditorGUILayout.LabelField("显示 / Display", EditorStyles.boldLabel);
            S.colorFloorsByCategory = EditorGUILayout.Toggle("按房间类型着色地板", S.colorFloorsByCategory);
            S.showRoomLabels = EditorGUILayout.Toggle("房间名标注", S.showRoomLabels);
            S.showDoorLockLabels = EditorGUILayout.Toggle("门锁标注", S.showDoorLockLabels);
            S.lockedDoorsBlock = EditorGUILayout.Toggle("锁门有碰撞", S.lockedDoorsBlock);
            S.moodLights = EditorGUILayout.Toggle("氛围灯(西暖/东冷)", S.moodLights);
            S.addPlayer = EditorGUILayout.Toggle("生成测试角色", S.addPlayer);
            S.thirdPerson = EditorGUILayout.Toggle("第三人称(视频同款)", S.thirdPerson);
            S.ceilings = EditorGUILayout.Toggle("天花板", S.ceilings);
            S.videoStyle = EditorGUILayout.Toggle("视频配色(橙墙深灰地)", S.videoStyle);
            S.saveScene = EditorGUILayout.Toggle("保存场景", S.saveScene);
            S.scenePath = EditorGUILayout.TextField("场景路径", S.scenePath);
            EditorGUILayout.Space();
            if (GUILayout.Button("生成 / Regenerate", GUILayout.Height(32)))
            {
                EditorPrefs.SetString("RE9Whitebox.Settings", JsonUtility.ToJson(S));
                Generate(S, false);
            }
            if (GUILayout.Button("导出预览图 / Capture previews")) CapturePreviews();
            EditorGUILayout.EndScrollView();
        }

        // ---------------- batch entry ----------------
        public static void BatchGenerate()
        {
            try
            {
                var s = new WhiteboxSettings();
                Generate(s, true);
                CapturePreviews();
                Debug.Log("[RE9Whitebox] Batch generate OK");
            }
            catch (Exception e)
            {
                Debug.LogError("[RE9Whitebox] Batch generate FAILED: " + e);
                if (Application.isBatchMode) EditorApplication.Exit(1);
            }
        }

        // ---------------- materials ----------------
        static Dictionary<string, Material> mats;
        static Font labelFont;
        static Material textMat;

        static Shader LitShader()
        {
            var rp = GraphicsSettings.currentRenderPipeline;
            if (rp != null)
            {
                var n = rp.GetType().Name;
                if (n.Contains("Universal")) return Shader.Find("Universal Render Pipeline/Lit");
                if (n.Contains("HD")) return Shader.Find("HDRP/Lit");
            }
            return Shader.Find("Standard");
        }

        static Texture2D GridTexture()
        {
            string p = GenDir + "/WhiteboxGrid_v2.png";
            var t = AssetDatabase.LoadAssetAtPath<Texture2D>(p);
            if (t != null) return t;
            int N = 512; var tex = new Texture2D(N, N, TextureFormat.RGBA32, true);
            var px = new Color32[N * N];
            for (int y = 0; y < N; y++)
                for (int x = 0; x < N; x++)
                {
                    byte v = 205;
                    int mx = x % (N / 2), my = y % (N / 2);
                    bool major = mx < 3 || my < 3 || mx > N / 2 - 3 || my > N / 2 - 3;   // 0.5 m cells
                    bool minor = (x % (N / 8) < 1) || (y % (N / 8) < 1);                  // 12.5 cm sub-grid
                    if (minor) v = 222;
                    if (major) v = 255;
                    px[y * N + x] = new Color32(v, v, v, 255);
                }
            tex.SetPixels32(px); tex.Apply();
            File.WriteAllBytes(p, tex.EncodeToPNG());
            AssetDatabase.ImportAsset(p);
            var imp = (TextureImporter)AssetImporter.GetAtPath(p);
            imp.wrapMode = TextureWrapMode.Repeat; imp.anisoLevel = 8; imp.mipmapEnabled = true;
            imp.SaveAndReimport();
            return AssetDatabase.LoadAssetAtPath<Texture2D>(p);
        }

        static Material Mat(string name, Color c, bool grid = true, bool emissive = false)
        {
            string p = GenDir + "/Materials/" + name + ".mat";
            var m = AssetDatabase.LoadAssetAtPath<Material>(p);
            var sh = LitShader();
            if (m == null) { m = new Material(sh); AssetDatabase.CreateAsset(m, p); }
            m.shader = sh;
            var tex = grid ? GridTexture() : null;
            if (m.HasProperty("_BaseMap")) m.SetTexture("_BaseMap", tex);
            if (m.HasProperty("_MainTex")) m.SetTexture("_MainTex", tex);
            if (m.HasProperty("_BaseColor")) m.SetColor("_BaseColor", c);
            if (m.HasProperty("_Color")) m.SetColor("_Color", c);
            if (m.HasProperty("_Glossiness")) m.SetFloat("_Glossiness", 0.15f);
            if (m.HasProperty("_Smoothness")) m.SetFloat("_Smoothness", 0.15f);
            if (emissive)
            {
                m.EnableKeyword("_EMISSION");
                if (m.HasProperty("_EmissionColor")) m.SetColor("_EmissionColor", c * 0.6f);
                m.globalIlluminationFlags = MaterialGlobalIlluminationFlags.None;
            }
            EditorUtility.SetDirty(m);
            return m;
        }

        static readonly Dictionary<string, Color> LockColors = new Dictionary<string, Color>
        {
            {"oneway", new Color(0.95f,0.95f,0.95f)}, {"quartz", new Color(1f,0.78f,0.1f)},
            {"keycard_west", new Color(0.15f,0.45f,1f)}, {"keycard_east", new Color(1f,0.5f,0.05f)},
            {"wrist1", new Color(0.1f,0.8f,0.95f)}, {"wrist2", new Color(0.4f,0.85f,0.2f)}, {"wrist3", new Color(0.65f,0.2f,0.85f)},
            {"jointplug", new Color(0.95f,0.2f,0.2f)}, {"key", new Color(0.9f,0.2f,0.55f)},
            {"elevator", new Color(0.5f,0.3f,0.9f)}, {"ladder", new Color(0.5f,0.3f,0.9f)},
        };
        static readonly Dictionary<string, Color> CatColors = new Dictionary<string, Color>
        {
            {"hub", new Color(0.95f,0.76f,0.26f)}, {"stairs", new Color(0.56f,0.72f,0.91f)}, {"corridor", new Color(0.62f,0.62f,0.62f)},
            {"save", new Color(0.56f,0.82f,0.56f)}, {"outdoor", new Color(0.55f,0.7f,0.55f)}, {"room", new Color(0.5f,0.5f,0.5f)},
        };

        static void SetupMaterials()
        {
            Directory.CreateDirectory(GenDir + "/Materials");
            AssetDatabase.Refresh();
            mats = new Dictionary<string, Material>();
            bool vs = S_cur.videoStyle;
            var orange = new Color(0.80f, 0.42f, 0.18f);
            mats["floor"] = Mat("WB_Floor", vs ? new Color(0.20f, 0.22f, 0.26f) : new Color(0.38f, 0.38f, 0.40f));
            mats["ceiling"] = Mat("WB_Ceiling", vs ? new Color(0.26f, 0.26f, 0.28f) : new Color(0.5f, 0.5f, 0.5f));
            mats["wall"] = Mat("WB_Wall", vs ? orange : new Color(0.72f, 0.72f, 0.72f));
            mats["wall_west"] = Mat("WB_Wall_West", vs ? orange : new Color(0.62f, 0.30f, 0.22f));   // warm Victorian west wing
            mats["wall_east"] = Mat("WB_Wall_East", vs ? new Color(0.76f, 0.45f, 0.24f) : new Color(0.70f, 0.74f, 0.78f));   // modern east wing
            mats["railing"] = Mat("WB_Railing", new Color(0.85f, 0.38f, 0.12f), false);
            mats["stairs"] = Mat("WB_Stairs", vs ? new Color(0.62f, 0.36f, 0.20f) : new Color(0.55f, 0.55f, 0.58f));
            mats["frame"] = Mat("WB_DoorFrame", new Color(0.18f, 0.18f, 0.19f), false);
            mats["mannequin"] = Mat("WB_Mannequin", new Color(0.85f, 0.45f, 0.12f), false);
            mats["outdoor"] = Mat("WB_Outdoor", new Color(0.45f, 0.55f, 0.45f));
            mats["marker"] = Mat("WB_Marker", new Color(0.5f, 0.3f, 0.9f), false, true);
            mats["save"] = Mat("WB_Save", new Color(0.2f, 0.9f, 0.3f), false, true);
            foreach (var kv in LockColors) mats["lock_" + kv.Key] = Mat("WB_Lock_" + kv.Key, kv.Value, false, true);
            foreach (var kv in CatColors) mats["cat_" + kv.Key] = Mat("WB_Floor_" + kv.Key, kv.Value);

            // label font: prefer a CJK system font copied into the project
            labelFont = null;
            Directory.CreateDirectory("Assets/RE9Whitebox/Fonts");
            var existing = Directory.GetFiles("Assets/RE9Whitebox/Fonts").Where(f => f.EndsWith(".ttf") || f.EndsWith(".otf") || f.EndsWith(".ttc")).ToArray();
            if (existing.Length == 0)
            {
                string winFonts = Environment.GetFolderPath(Environment.SpecialFolder.Fonts);
                foreach (var cand in new[] { "simhei.ttf", "Deng.ttf", "msyh.ttf", "simkai.ttf", "msyh.ttc", "simsun.ttc" })
                {
                    var src = Path.Combine(winFonts ?? "", cand);
                    if (File.Exists(src)) { File.Copy(src, "Assets/RE9Whitebox/Fonts/" + cand, true); AssetDatabase.Refresh(); existing = new[] { "Assets/RE9Whitebox/Fonts/" + cand }; break; }
                }
            }
            if (existing.Length > 0) labelFont = AssetDatabase.LoadAssetAtPath<Font>(existing[0].Replace('\\', '/'));
            if (labelFont == null) { try { labelFont = Resources.GetBuiltinResource<Font>("LegacyRuntime.ttf"); } catch { } }
            if (labelFont == null) { try { labelFont = Resources.GetBuiltinResource<Font>("Arial.ttf"); } catch { } }
            var tsh = Shader.Find("RE9Whitebox/Text3D");
            string tp = GenDir + "/Materials/WB_Text.mat";
            textMat = AssetDatabase.LoadAssetAtPath<Material>(tp);
            if (textMat == null) { textMat = new Material(tsh); AssetDatabase.CreateAsset(textMat, tp); }
            textMat.shader = tsh;
            if (labelFont != null) textMat.mainTexture = labelFont.material.mainTexture;
            EditorUtility.SetDirty(textMat);
        }

        // ---------------- mesh building ----------------
        class MB
        {
            public List<Vector3> v = new List<Vector3>(); public List<Vector3> n = new List<Vector3>();
            public List<Vector2> uv = new List<Vector2>(); public List<int> t = new List<int>();
            public Vector3 worldOffset; public float grid = 1f;
            Vector2 UV(Vector3 p, Vector3 nrm)
            {
                var w = p + worldOffset; var a = new Vector3(Mathf.Abs(nrm.x), Mathf.Abs(nrm.y), Mathf.Abs(nrm.z));
                if (a.y >= a.x && a.y >= a.z) return new Vector2(w.x, w.z) / grid;
                if (a.x >= a.z) return new Vector2(w.z, w.y) / grid;
                return new Vector2(w.x, w.y) / grid;
            }
            public void Quad(Vector3 a, Vector3 b, Vector3 c, Vector3 d) // CCW seen from outside? we fix by normal
            {
                var nrm = Vector3.Cross(b - a, c - a).normalized;
                int i = v.Count;
                foreach (var p in new[] { a, b, c, d }) { v.Add(p); n.Add(nrm); uv.Add(UV(p, nrm)); }
                t.AddRange(new[] { i, i + 1, i + 2, i, i + 2, i + 3 });
            }
            public void Tri(Vector3 a, Vector3 b, Vector3 c, Vector3 want)
            {
                var nrm = Vector3.Cross(b - a, c - a);
                if (Vector3.Dot(nrm, want) < 0) { var tmp = b; b = c; c = tmp; }
                nrm = want.normalized;
                int i = v.Count;
                foreach (var p in new[] { a, b, c }) { v.Add(p); n.Add(nrm); uv.Add(UV(p, nrm)); }
                t.AddRange(new[] { i, i + 1, i + 2 });
            }
            // axis-free box: base segment a->b on XZ, thickness th, y0..y1
            public void Box(Vector2 a, Vector2 b, float th, float y0, float y1)
            {
                var d = (b - a); float L = d.magnitude; if (L < 1e-4f) return; d /= L;
                var nn = new Vector2(-d.y, d.x) * (th * 0.5f);
                Vector3 P(Vector2 q, float y) => new Vector3(q.x, y, q.y);
                var c0 = a - nn; var c1 = b - nn; var c2 = b + nn; var c3 = a + nn;
                Vector3 b0 = P(c0, y0), b1 = P(c1, y0), b2 = P(c2, y0), b3 = P(c3, y0);
                Vector3 t0 = P(c0, y1), t1 = P(c1, y1), t2 = P(c2, y1), t3 = P(c3, y1);
                Face(b0, b1, t1, t0); Face(b1, b2, t2, t1); Face(b2, b3, t3, t2); Face(b3, b0, t0, t3);
                Face(t0, t1, t2, t3); Face(b3, b2, b1, b0);
            }
            void Face(Vector3 a, Vector3 b, Vector3 c, Vector3 d)
            {
                // Unity is left-handed; winding a,b,c clockwise when seen from outside gives outward normal.
                var nrm = Vector3.Cross(b - a, c - a).normalized;
                int i = v.Count;
                foreach (var p in new[] { a, b, c, d }) { v.Add(p); uv.Add(Vector2.zero); n.Add(nrm); }
                for (int k = 0; k < 4; k++) uv[i + k] = UV(v[i + k], nrm);
                t.AddRange(new[] { i, i + 2, i + 1, i, i + 3, i + 2 });
                // fix normal to match the triangle winding actually emitted
                var real = Vector3.Cross(v[i + 2] - v[i], v[i + 1] - v[i]).normalized;
                for (int k = 0; k < 4; k++) n[i + k] = real;
            }
            public Mesh Build(string name)
            {
                var m = new Mesh { name = name };
                if (v.Count > 65000) m.indexFormat = IndexFormat.UInt32;
                m.SetVertices(v); m.SetNormals(n); m.SetUVs(0, uv); m.SetTriangles(t, 0);
                m.RecalculateBounds();
                try { m.RecalculateTangents(); } catch { }
                return m;
            }
        }

        static List<Mesh> generatedMeshes = new List<Mesh>();

        static GameObject MeshObject(string name, Transform parent, MB mb, Material mat, bool collider)
        {
            var go = new GameObject(name);
            go.transform.SetParent(parent, false);
            if (mb.v.Count == 0) return go;
            var mesh = mb.Build(name);
            generatedMeshes.Add(mesh);
            go.AddComponent<MeshFilter>().sharedMesh = mesh;
            go.AddComponent<MeshRenderer>().sharedMaterial = mat;
            if (collider) go.AddComponent<MeshCollider>().sharedMesh = mesh;
            GameObjectUtility.SetStaticEditorFlags(go, StaticEditorFlags.BatchingStatic | StaticEditorFlags.OccluderStatic | StaticEditorFlags.OccludeeStatic);
            return go;
        }

        static GameObject Label(string text, Transform parent, Vector3 localPos, Quaternion rot, float height, Color col)
        {
            var go = new GameObject("Label_" + text.Replace("\n", " "));
            go.transform.SetParent(parent, false);
            go.transform.localPosition = localPos; go.transform.localRotation = rot;
            var tm = go.AddComponent<TextMesh>();
            tm.text = text; tm.font = labelFont; tm.fontSize = 64; tm.characterSize = height / 6.4f;
            tm.anchor = TextAnchor.MiddleCenter; tm.alignment = TextAlignment.Center; tm.color = col;
            var mr = go.GetComponent<MeshRenderer>();
            mr.sharedMaterial = textMat; mr.shadowCastingMode = ShadowCastingMode.Off; mr.receiveShadows = false;
            return go;
        }

        static Vector2 V2(float[] a) => new Vector2(a[0], a[1]);

        // ---------------- main ----------------
        public static void Generate(WhiteboxSettings s, bool batch)
        {
            var ta = AssetDatabase.LoadAssetAtPath<TextAsset>(s.dataPath);
            string json = ta != null ? ta.text : File.ReadAllText(s.dataPath);
            var L = JsonUtility.FromJson<WbLevel>(json);
            if (L == null || L.rooms == null) throw new Exception("Cannot parse " + s.dataPath);

            Directory.CreateDirectory(GenDir); AssetDatabase.Refresh();
            S_cur = s;
            SetupMaterials();

            if (batch || EditorSceneManager.GetActiveScene().path != s.scenePath)
            {
                if (File.Exists(s.scenePath)) EditorSceneManager.OpenScene(s.scenePath, OpenSceneMode.Single);
                else EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
            }
            var old = GameObject.Find(RootName); if (old) UnityEngine.Object.DestroyImmediate(old);
            foreach (var n in new[] { "WB_Player", "WB_Sun", "Main Camera", "Directional Light" })
            { var o = GameObject.Find(n); if (o) UnityEngine.Object.DestroyImmediate(o); }
            generatedMeshes.Clear();

            var root = new GameObject(RootName).transform;
            float H = s.storeyHeight, slab = s.slabThickness, wt = s.wallThickness;
            float wallTop = H - slab;

            // world x of the hub to split wings
            var hub = L.rooms.FirstOrDefault(r => r.floor == "1F" && r.name == "Central Hall");
            float hubX = 0; if (hub != null) hubX = hub.labelPos[0];

            var floorRoots = new Dictionary<string, Transform>();
            foreach (var f in L.floors)
            {
                var fr = new GameObject("Floor_" + f.id).transform; fr.SetParent(root, false);
                fr.localPosition = new Vector3(0, f.level * H, 0);
                floorRoots[f.id] = fr;
                new GameObject("Rooms").transform.SetParent(fr, false);
                new GameObject("Doors").transform.SetParent(fr, false);
                new GameObject("Stairs").transform.SetParent(fr, false);
                new GameObject("Markers").transform.SetParent(fr, false);
                new GameObject("Lights").transform.SetParent(fr, false);
                new GameObject("Props").transform.SetParent(fr, false);
                new GameObject("GuideLights").transform.SetParent(fr, false);
                new GameObject("Actors").transform.SetParent(fr, false);
            }
            var roomGOs = new Dictionary<string, Transform>();
            var roomData = new Dictionary<string, WbRoom>();

            // ---- rooms & floors ----
            foreach (var r in L.rooms)
            {
                var fr = floorRoots[r.floor];
                var rgo = new GameObject($"{r.zh}  [{r.name}]");
                rgo.transform.SetParent(fr.Find("Rooms"), false);
                var info = rgo.AddComponent<WhiteboxRoomInfo>();
                info.floorId = r.floor; info.nameEn = r.name; info.nameZh = r.zh; info.category = r.cat; info.areaM2 = r.area;
                roomGOs[r.floor + "|" + r.name] = rgo.transform; roomData[r.floor + "|" + r.name] = r;

                var mb = new MB { worldOffset = fr.localPosition, grid = s.gridSize };
                float y = r.floorOffset;
                foreach (var m in r.meshes)
                {
                    int nv = m.verts.Length / 2;
                    var top = new Vector3[nv]; var bot = new Vector3[nv];
                    for (int i = 0; i < nv; i++) { top[i] = new Vector3(m.verts[2 * i], y, m.verts[2 * i + 1]); bot[i] = top[i] - Vector3.up * slab; }
                    for (int i = 0; i + 2 < m.tris.Length; i += 3)
                    {
                        mb.Tri(top[m.tris[i]], top[m.tris[i + 1]], top[m.tris[i + 2]], Vector3.up);
                        mb.Tri(bot[m.tris[i]], bot[m.tris[i + 1]], bot[m.tris[i + 2]], Vector3.down);
                    }
                    int start = 0;
                    foreach (var end in m.ringEnds)
                    {
                        for (int i = start; i < end; i++)
                        {
                            int j = (i + 1 < end) ? i + 1 : start;
                            // add both windings for the slab edge (cheap, avoids orientation bookkeeping)
                            mb.Quad(top[i], top[j], bot[j], bot[i]);
                            mb.Quad(bot[i], bot[j], top[j], top[i]);
                        }
                        start = end;
                    }
                }
                Material fm = r.cat == "outdoor" ? mats["outdoor"] : (s.colorFloorsByCategory ? mats["cat_" + r.cat] : mats["floor"]);
                MeshObject("Floor", rgo.transform, mb, fm, true);

                if (s.ceilings && r.ceilings != null && r.ceilings.Length > 0)
                {
                    var cb = new MB { worldOffset = fr.localPosition, grid = s.gridSize };
                    float cy = wallTop - 0.03f;
                    foreach (var m in r.ceilings)
                    {
                        int nv = m.verts.Length / 2; var cv = new Vector3[nv];
                        for (int i = 0; i < nv; i++) cv[i] = new Vector3(m.verts[2 * i], cy, m.verts[2 * i + 1]);
                        for (int i = 0; i + 2 < m.tris.Length; i += 3) cb.Tri(cv[m.tris[i]], cv[m.tris[i + 1]], cv[m.tris[i + 2]], Vector3.down);
                    }
                    var cgo = MeshObject("Ceiling", rgo.transform, cb, mats["ceiling"], false);
                    var cr = cgo.GetComponent<MeshRenderer>(); if (cr) cr.shadowCastingMode = ShadowCastingMode.TwoSided;
                }

                if (s.showRoomLabels)
                {
                    float h = Mathf.Clamp(Mathf.Sqrt(Mathf.Max(r.area, 1)) / 10f, 0.22f, 1.1f);
                    Label(r.area < 30 ? r.zh : r.zh + "\n" + r.name, rgo.transform, new Vector3(r.labelPos[0], y + 0.03f, r.labelPos[1]), Quaternion.Euler(90, 0, 0), h, new Color(1, 1, 1, 0.85f));
                }

                if (s.moodLights && r.cat != "outdoor")
                {
                    var lgo = new GameObject("Light_" + r.name); lgo.transform.SetParent(fr.Find("Lights"), false);
                    lgo.transform.localPosition = new Vector3(r.labelPos[0], y + wallTop - 0.4f, r.labelPos[1]);
                    var li = lgo.AddComponent<Light>(); li.type = LightType.Point;
                    li.range = Mathf.Clamp(Mathf.Sqrt(r.area) * 1.3f, 5f, 18f);
                    bool west = r.labelPos[0] < hubX - 8f, east = r.labelPos[0] > hubX + 8f;
                    li.color = r.name == "Waiting Room" ? new Color(1f, 0.15f, 0.12f)
                             : r.cat == "hub" ? new Color(1f, 0.95f, 0.85f)
                             : (r.floor == "1F" || r.floor == "2F") && west ? new Color(1f, 0.72f, 0.45f)
                             : east ? new Color(0.75f, 0.85f, 1f) : new Color(0.9f, 0.9f, 0.9f);
                    li.intensity = r.cat == "hub" ? 2.6f : (r.cat == "corridor" ? 0.6f : 1.0f);   // dim base mood; guide lights come from L.lights
                    li.shadows = LightShadows.None;
                    li.lightmapBakeType = LightmapBakeType.Realtime;
                }
            }

            // ---- walls (grouped per room) ----
            var endpointCount = new Dictionary<string, int>();
            string EK(string f, float[] p) => f + "|" + Mathf.RoundToInt(p[0] * 50) + "," + Mathf.RoundToInt(p[1] * 50);
            foreach (var w in L.walls) { foreach (var p in new[] { w.a, w.b }) { var k = EK(w.floor, p); endpointCount[k] = endpointCount.TryGetValue(k, out var c) ? c + 1 : 1; } }

            var wallBuilders = new Dictionary<string, (MB mb, Transform parent, Material mat)>();
            foreach (var w in L.walls)
            {
                var fr = floorRoots[w.floor];
                string owner = (w.rooms != null && w.rooms.Length > 0) ? w.rooms.OrderBy(x => x, StringComparer.Ordinal).First() : null;
                Transform parent = owner != null && roomGOs.TryGetValue(w.floor + "|" + owner, out var tr) ? tr : fr;
                Material mat = mats["wall"];
                if (w.kind == "railing") mat = mats["railing"];
                else if (w.kind == "outdoor") mat = mats["outdoor"];
                else if (w.floor == "1F" || w.floor == "2F")
                {
                    float mx = (w.a[0] + w.b[0]) * 0.5f;
                    if (owner != "Central Hall") mat = mx < hubX - 8f ? mats["wall_west"] : (mx > hubX + 8f ? mats["wall_east"] : mats["wall"]);
                }
                string key = parent.GetInstanceID() + "|" + mat.name;
                if (!wallBuilders.TryGetValue(key, out var wb))
                { wb = (new MB { worldOffset = fr.localPosition, grid = s.gridSize }, parent, mat); wallBuilders[key] = wb; }

                Vector2 a = V2(w.a), b = V2(w.b); var d = (b - a).normalized;
                if (w.kind == "railing")
                {
                    wb.mb.Box(a, b, 0.08f, 0f, s.railingHeight);
                    continue;
                }
                if (endpointCount[EK(w.floor, w.a)] >= 2) a -= d * wt * 0.5f;
                if (endpointCount[EK(w.floor, w.b)] >= 2) b += d * wt * 0.5f;
                float top = w.kind == "tall" ? 2 * H - slab : (w.kind == "outdoor" ? 1.2f * H : wallTop);
                wb.mb.Box(a, b, wt, -slab, top);
            }
            foreach (var kv in wallBuilders)
                MeshObject(kv.Value.mat.name.Contains("Railing") ? "Railing" : "Walls", kv.Value.parent, kv.Value.mb, kv.Value.mat, true);

            // ---- doors ----
            foreach (var d in L.doors)
            {
                var fr = floorRoots[d.floor];
                Vector2 c = V2(d.center), u = V2(d.dir).normalized; var nrm = new Vector2(-u.y, u.x);
                float hw = d.width * 0.5f;
                bool dbl = d.width >= 1.9f;
                float dh = dbl ? s.doubleDoorHeight : s.doorHeight;
                var dgo = new GameObject($"Door  {d.label}" + (string.IsNullOrEmpty(d.@lock) ? "" : $"  <{d.@lock}>"));
                dgo.transform.SetParent(fr.Find("Doors"), false);
                var di = dgo.AddComponent<WhiteboxDoorInfo>();
                di.floorId = d.floor; di.roomA = d.rooms[0]; di.roomB = d.rooms.Length > 1 ? d.rooms[1] : ""; di.lockText = d.@lock; di.lockCategory = d.lockCat; di.width = d.width;

                var mb = new MB { worldOffset = fr.localPosition, grid = s.gridSize };
                mb.Box(c - u * (hw + wt * 0.5f), c + u * (hw + wt * 0.5f), wt, dh, wallTop); // lintel
                MeshObject("Lintel", dgo.transform, mb, mats["wall"], true);
                var fb = new MB { worldOffset = fr.localPosition, grid = s.gridSize };
                float ft = wt + 0.06f, fw = 0.08f;
                fb.Box(c - u * (hw + fw), c - u * hw, ft, 0f, dh + fw);          // jamb
                fb.Box(c + u * hw, c + u * (hw + fw), ft, 0f, dh + fw);          // jamb
                fb.Box(c - u * hw, c + u * hw, ft, dh, dh + fw);                  // head
                MeshObject("Frame", dgo.transform, fb, mats["frame"], false);

                if (d.lockCat != "none" && mats.ContainsKey("lock_" + d.lockCat))
                {
                    var pb = new MB { worldOffset = fr.localPosition, grid = s.gridSize };
                    pb.Box(c - u * (hw - 0.04f), c + u * (hw - 0.04f), 0.06f, 0f, dh - 0.02f);
                    var panel = MeshObject("LockedPanel", dgo.transform, pb, mats["lock_" + d.lockCat], s.lockedDoorsBlock);
                    if (d.lockCat == "oneway")
                    {
                        // one-way door: half-height white panel so it reads differently
                        panel.transform.localScale = Vector3.one;
                    }
                    if (s.showDoorLockLabels)
                    {
                        var col = LockColors[d.lockCat];
                        foreach (var side in new[] { 1f, -1f })
                        {
                            var p = c + nrm * side * (wt * 0.5f + 0.02f);
                            var look = new Vector3(nrm.x * side, 0, nrm.y * side);
                            Label(d.@lock, dgo.transform, new Vector3(p.x, dh + 0.3f, p.y), Quaternion.LookRotation(-look, Vector3.up), 0.22f, col);
                        }
                    }
                }
            }

            // ---- stairs ----
            foreach (var st in L.stairs)
            {
                if (!floorRoots.ContainsKey(st.@from) || !floorRoots.ContainsKey(st.to)) continue;
                var fr = floorRoots[st.@from];
                int lvA = L.floors.First(f => f.id == st.@from).level, lvB = L.floors.First(f => f.id == st.to).level;
                float rise = (lvB - lvA) * H;
                var sgo = new GameObject($"Stair  {st.name}  {st.@from}->{st.to}  ({st.note})");
                sgo.transform.SetParent(fr.Find("Stairs"), false);
                var mb = new MB { worldOffset = fr.localPosition, grid = s.gridSize };
                Vector2 a = V2(st.start), b = V2(st.end); var dir = (b - a); float run = dir.magnitude; dir /= Mathf.Max(run, 1e-4f);
                var side = new Vector2(-dir.y, dir.x);
                if (!st.uturn)
                {
                    int n = Mathf.Max(1, Mathf.CeilToInt(rise / s.stepRise)); float dep = run / n;
                    for (int i = 0; i < n; i++)
                    {
                        Vector2 p0 = a + dir * (i * dep), p1 = a + dir * ((i + 1) * dep);
                        float top = (i + 1) * rise / n;
                        // a step is a box across the stair width: base segment along 'side'
                        Vector2 mid0 = (p0 + p1) * 0.5f;
                        mb.Box(mid0 - side * st.width * 0.5f, mid0 + side * st.width * 0.5f, dep, -slab, top);
                    }
                }
                else
                {
                    float half = rise * 0.5f; int n = Mathf.Max(1, Mathf.CeilToInt(half / s.stepRise)); float dep = run / n;
                    var off = side * (st.width * 0.5f + 0.05f);
                    for (int i = 0; i < n; i++)
                    {
                        Vector2 m1 = a - off + dir * ((i + 0.5f) * dep);
                        mb.Box(m1 - side * st.width * 0.5f, m1 + side * st.width * 0.5f, dep, -slab, (i + 1) * half / n);
                        Vector2 m2 = b + off - dir * ((i + 0.5f) * dep);
                        mb.Box(m2 - side * st.width * 0.5f, m2 + side * st.width * 0.5f, dep, -slab, half + (i + 1) * half / n);
                    }
                    Vector2 lc = b + dir * (st.width * 0.5f);
                    mb.Box(lc - side * (st.width + 0.05f), lc + side * (st.width + 0.05f), st.width, -slab, half);
                }
                MeshObject("Steps", sgo.transform, mb, mats["stairs"], true);
                if (!st.uturn)
                {
                    var rb = new MB { worldOffset = fr.localPosition, grid = s.gridSize };
                    foreach (var sd in new[] { -1f, 1f })
                    {
                        var o = side * sd * (st.width * 0.5f - 0.04f);
                        int seg = 12;
                        for (int i = 0; i < seg; i++)
                        {
                            Vector2 q0 = a + o + dir * (run * i / seg), q1 = a + o + dir * (run * (i + 1) / seg);
                            float y0 = rise * i / seg, y1 = rise * (i + 1) / seg;
                            rb.Box(q0, q1, 0.06f, (y0 + y1) * 0.5f + 0.85f, (y0 + y1) * 0.5f + 0.95f);   // handrail
                        }
                    }
                    MeshObject("Handrails", sgo.transform, rb, mats["railing"], false);
                }
            }

            // ---- markers ----
            foreach (var m in L.markers)
            {
                if (!floorRoots.ContainsKey(m.floor)) continue;
                var fr = floorRoots[m.floor];
                var p = new Vector3(m.pos[0], 0, m.pos[1]);
                var mgo = new GameObject($"Marker_{m.type}  {m.label}"); mgo.transform.SetParent(fr.Find("Markers"), false);
                var mb = new MB { worldOffset = fr.localPosition, grid = s.gridSize };
                Material mat = mats["marker"];
                switch (m.type)
                {
                    case "elevator": mb.Box(new Vector2(p.x - 1.1f, p.z), new Vector2(p.x + 1.1f, p.z), 2.2f, 0, 0.05f); break; // floor pad
                    case "ladder": mb.Box(new Vector2(p.x - 0.3f, p.z), new Vector2(p.x + 0.3f, p.z), 0.08f, 0, H); break;
                    case "column": mb.Box(new Vector2(p.x - 0.35f, p.z), new Vector2(p.x + 0.35f, p.z), 0.7f, -slab, 2 * H - slab); mat = mats["wall"]; break;
                    case "save": mb.Box(new Vector2(p.x - 0.4f, p.z), new Vector2(p.x + 0.4f, p.z), 0.6f, 0, 0.9f); mat = mats["save"]; break;
                    default: mb.Box(new Vector2(p.x - 0.25f, p.z), new Vector2(p.x + 0.25f, p.z), 0.5f, 0, 0.05f); break;
                }
                MeshObject("Shape", mgo.transform, mb, mat, m.type == "column");
                if (!string.IsNullOrEmpty(m.label)) Label(m.label, mgo.transform, p + Vector3.up * 2.4f, Quaternion.identity, 0.3f, Color.white);
            }

            BuildInteriors(L, floorRoots);

            // ---- environment ----
            var sun = new GameObject("WB_Sun"); var sl = sun.AddComponent<Light>(); sl.type = LightType.Directional;
            sl.intensity = 0.35f; sl.color = new Color(0.75f, 0.8f, 1f); sl.shadows = LightShadows.Soft;
            sun.transform.rotation = Quaternion.Euler(55, -30, 0);
            RenderSettings.ambientMode = AmbientMode.Trilight;
            RenderSettings.ambientSkyColor = new Color(0.30f, 0.30f, 0.34f);
            RenderSettings.ambientEquatorColor = new Color(0.21f, 0.21f, 0.23f);
            RenderSettings.ambientGroundColor = new Color(0.11f, 0.11f, 0.11f);

            if (s.addPlayer)
            {
                var spawn = L.markers.FirstOrDefault(m => m.type == "spawn");
                var pl = new GameObject("WB_Player");
                Vector3 sp = spawn != null ? floorRoots[spawn.floor].TransformPoint(new Vector3(spawn.pos[0], 0.1f, spawn.pos[1])) : Vector3.up;
                pl.transform.position = sp;
                var cc = pl.AddComponent<CharacterController>(); cc.height = 1.7f; cc.radius = 0.3f; cc.center = new Vector3(0, 0.85f, 0); cc.stepOffset = 0.35f; cc.slopeLimit = 50;
                var camgo = new GameObject("Camera"); camgo.transform.SetParent(pl.transform, false); camgo.transform.localPosition = new Vector3(0, 1.6f, 0);
                var cam = camgo.AddComponent<Camera>(); cam.nearClipPlane = 0.05f; cam.fieldOfView = 70; camgo.tag = "MainCamera";
                camgo.AddComponent<AudioListener>();
                var fl = new GameObject("Flashlight"); fl.transform.SetParent(camgo.transform, false);
                var fli = fl.AddComponent<Light>(); fli.type = LightType.Spot; fli.spotAngle = 55; fli.range = 18; fli.intensity = 2.5f; fli.shadows = LightShadows.Soft; fli.enabled = false;
                var ctl = pl.AddComponent<WhiteboxFPSController>(); ctl.cam = cam; ctl.flashlight = fli; ctl.thirdPerson = s.thirdPerson;
                // simple mannequin (orange like the UE mannequin in the video)
                var body = GameObject.CreatePrimitive(PrimitiveType.Capsule); body.name = "Mannequin";
                UnityEngine.Object.DestroyImmediate(body.GetComponent<Collider>());
                body.transform.SetParent(pl.transform, false); body.transform.localPosition = new Vector3(0, 0.85f, 0); body.transform.localScale = new Vector3(0.45f, 0.85f, 0.3f);
                body.GetComponent<MeshRenderer>().sharedMaterial = mats["mannequin"];
                var head = GameObject.CreatePrimitive(PrimitiveType.Sphere); head.name = "Head";
                UnityEngine.Object.DestroyImmediate(head.GetComponent<Collider>());
                head.transform.SetParent(pl.transform, false); head.transform.localPosition = new Vector3(0, 1.62f, 0); head.transform.localScale = Vector3.one * 0.24f;
                head.GetComponent<MeshRenderer>().sharedMaterial = mats["mannequin"];
                ctl.body = new[] { body, head };
            }

            // save meshes as an asset so the scene is self-contained
            string meshAsset = GenDir + "/WhiteboxMeshes.asset";
            AssetDatabase.DeleteAsset(meshAsset);
            if (generatedMeshes.Count > 0)
            {
                var holder = ScriptableObject.CreateInstance<WhiteboxMeshStore>();
                AssetDatabase.CreateAsset(holder, meshAsset);
                foreach (var m in generatedMeshes) AssetDatabase.AddObjectToAsset(m, holder);
            }
            AssetDatabase.SaveAssets();

            if (L.problems != null && L.problems.Length > 0)
                Debug.LogWarning("[RE9Whitebox] Data problems:\n" + string.Join("\n", L.problems));
            Debug.Log($"[RE9Whitebox] Built {L.rooms.Length} rooms, {L.walls.Length} wall pieces, {L.doors.Length} doors, {L.stairs.Length} stairs.");

            if (s.saveScene)
            {
                Directory.CreateDirectory(Path.GetDirectoryName(s.scenePath));
                EditorSceneManager.SaveScene(SceneManager.GetActiveScene(), s.scenePath);
            }
        }


        // ---------------- interiors: props / guide lights / actors ----------------
        static readonly Dictionary<string, Color> PropColors = new Dictionary<string, Color>
        {
            {"wood", new Color(0.42f,0.27f,0.16f)}, {"steel", new Color(0.52f,0.55f,0.60f)}, {"fabric", new Color(0.45f,0.16f,0.16f)},
            {"cabinet", new Color(0.38f,0.29f,0.21f)}, {"shelf", new Color(0.33f,0.26f,0.19f)}, {"bed", new Color(0.74f,0.74f,0.77f)},
            {"desk", new Color(0.40f,0.29f,0.19f)}, {"stall", new Color(0.58f,0.60f,0.63f)}, {"itembox", new Color(0.62f,0.42f,0.15f)},
            {"map", new Color(0.90f,0.85f,0.60f)},
        };
        static readonly Dictionary<string, Color> PropGlow = new Dictionary<string, Color>
        {
            {"reward", new Color(1f,0.80f,0.20f)}, {"quartz", new Color(1f,0.75f,0.10f)}, {"herb", new Color(0.25f,0.9f,0.25f)},
            {"switch", new Color(1f,0.9f,0.2f)}, {"hazard", new Color(0.95f,0.2f,0.1f)}, {"save", new Color(0.2f,0.9f,0.3f)},
        };
        static readonly Dictionary<string, Color> ActorColors = new Dictionary<string, Color>
        {
            {"zombie", new Color(0.32f,0.50f,0.28f)}, {"chef", new Color(0.88f,0.88f,0.82f)}, {"diva", new Color(0.62f,0.08f,0.14f)},
            {"chunk", new Color(0.42f,0.24f,0.18f)}, {"ivstand", new Color(0.70f,0.76f,0.82f)}, {"emily", new Color(0.88f,0.62f,0.72f)},
            {"corpse", new Color(0.34f,0.29f,0.27f)},
        };
        static readonly Dictionary<string, string> ActorZh = new Dictionary<string, string>
        {
            {"zombie","丧尸"}, {"chef","厨师"}, {"diva","歌姬"}, {"chunk","大块头"}, {"ivstand","输液架怪"}, {"emily","艾米丽"}, {"corpse","尸体"},
        };
        static Dictionary<string, Material> fixtureMats = new Dictionary<string, Material>();
        static Material PropMat(string key)
        {
            if (mats.TryGetValue("prop_" + key, out var m)) return m;
            if (key == "wall") return mats["wall"];
            if (PropGlow.TryGetValue(key, out var g)) m = Mat("WB_Prop_" + key, g, false, true);
            else m = Mat("WB_Prop_" + key, PropColors.TryGetValue(key, out var c) ? c : new Color(0.45f, 0.45f, 0.47f), false);
            mats["prop_" + key] = m; return m;
        }
        static Material FixtureMat(Color c, bool on)
        {
            string k = on ? $"WB_Fixture_{Mathf.RoundToInt(c.r * 8)}{Mathf.RoundToInt(c.g * 8)}{Mathf.RoundToInt(c.b * 8)}" : "WB_Fixture_Off";
            if (fixtureMats.TryGetValue(k, out var m) && m) return m;
            m = on ? Mat(k, c * 1.6f, false, true) : Mat(k, new Color(0.25f, 0.25f, 0.25f), false);
            if (on && m.HasProperty("_EmissionColor")) m.SetColor("_EmissionColor", c * 2.2f);
            fixtureMats[k] = m; return m;
        }
        static GameObject Prim(PrimitiveType t, string name, Transform parent, Vector3 lp, Vector3 scale, Material mat, bool keepCollider)
        {
            var go = GameObject.CreatePrimitive(t); go.name = name;
            go.transform.SetParent(parent, false); go.transform.localPosition = lp; go.transform.localScale = scale;
            go.GetComponent<MeshRenderer>().sharedMaterial = mat;
            if (!keepCollider) UnityEngine.Object.DestroyImmediate(go.GetComponent<Collider>());
            return go;
        }

        static void BuildInteriors(WbLevel L, Dictionary<string, Transform> floorRoots)
        {
            fixtureMats.Clear();
            int np = 0, nl = 0, na = 0;
            if (L.props != null) foreach (var p in L.props)
            {
                if (!floorRoots.TryGetValue(p.floor, out var fr)) continue;
                var go = new GameObject($"Prop_{p.type}  [{p.room}]"); go.transform.SetParent(fr.Find("Props"), false);
                go.transform.localPosition = new Vector3(p.pos[0], p.y, p.pos[1]);
                go.transform.localRotation = Quaternion.Euler(0, p.yaw, 0);
                var mat = PropMat(string.IsNullOrEmpty(p.mat) ? "default" : p.mat);
                float w = p.size[0], d = p.size[1], h = p.size[2];
                if (p.type == "chandelier" || p.type == "valve" || p.type == "roulette" || p.type == "plaque" && false)
                    Prim(PrimitiveType.Cylinder, "Shape", go.transform, new Vector3(0, h * 0.5f, 0), new Vector3(w, h * 0.5f, d), mat, false);
                else
                    Prim(PrimitiveType.Cube, "Shape", go.transform, new Vector3(0, h * 0.5f, 0), new Vector3(w, h, d), mat, false);
                if (p.collide)
                {
                    var bc = go.AddComponent<BoxCollider>(); bc.center = new Vector3(0, h * 0.5f, 0); bc.size = new Vector3(w, h, d);
                }
                GameObjectUtility.SetStaticEditorFlags(go, StaticEditorFlags.BatchingStatic);
                np++;
            }
            if (L.lights != null) foreach (var l in L.lights)
            {
                if (!floorRoots.TryGetValue(l.floor, out var fr)) continue;
                var go = new GameObject($"GuideLight_{l.type}  [{l.room}]" + (string.IsNullOrEmpty(l.label) ? "" : "  " + l.label));
                go.transform.SetParent(fr.Find("GuideLights"), false);
                go.transform.localPosition = new Vector3(l.pos[0], l.pos[1], l.pos[2]);
                var c = new Color(l.color[0], l.color[1], l.color[2]);
                var li = go.AddComponent<Light>();
                li.type = l.type == "spot" ? LightType.Spot : LightType.Point;
                if (li.type == LightType.Spot) { go.transform.localRotation = Quaternion.Euler(90, 0, 0); li.spotAngle = 70; }
                li.color = c; li.intensity = l.intensity; li.range = l.range;
                li.shadows = (l.type == "chandelier" || l.type == "spot" || l.type == "sconce") ? LightShadows.Soft : LightShadows.None;
                li.lightmapBakeType = LightmapBakeType.Realtime;
                Vector3 fs = l.type == "chandelier" ? new Vector3(1.2f, 0.35f, 1.2f) : l.type == "sconce" ? new Vector3(0.22f, 0.3f, 0.22f)
                           : l.type == "ceiling" ? new Vector3(1.2f, 0.06f, 0.3f) : l.type == "desklamp" ? new Vector3(0.18f, 0.12f, 0.18f)
                           : l.type == "indicator" ? new Vector3(0.12f, 0.12f, 0.12f) : new Vector3(0.3f, 0.2f, 0.3f);
                bool grp = !string.IsNullOrEmpty(l.group);
                var fx = Prim(l.type == "chandelier" ? PrimitiveType.Cylinder : PrimitiveType.Cube, "Fixture", go.transform,
                              new Vector3(0, l.type == "ceiling" ? 0 : 0.12f, 0), fs, FixtureMat(c, !grp), false);
                var fr2 = fx.GetComponent<MeshRenderer>(); fr2.shadowCastingMode = ShadowCastingMode.Off;
                if (grp)
                {
                    var lg = go.AddComponent<WhiteboxLightGroup>(); lg.group = l.group; lg.fixture = fr2;
                    lg.onMat = FixtureMat(c, true); lg.offMat = FixtureMat(c, false);
                    li.enabled = false;
                }
                nl++;
            }
            if (L.actors != null) foreach (var a in L.actors)
            {
                if (!floorRoots.TryGetValue(a.floor, out var fr)) continue;
                var go = new GameObject($"Actor_{a.type}  [{a.room}]" + (string.IsNullOrEmpty(a.label) ? "" : "  " + a.label));
                go.transform.SetParent(fr.Find("Actors"), false);
                go.transform.localPosition = new Vector3(a.pos[0], a.y, a.pos[1]);
                go.transform.localRotation = Quaternion.Euler(0, a.yaw, 0);
                var col = ActorColors.TryGetValue(a.type, out var cc) ? cc : new Color(0.5f, 0.5f, 0.5f);
                var mat = mats.TryGetValue("actor_" + a.type, out var am) ? am : (mats["actor_" + a.type] = Mat("WB_Actor_" + a.type, col, false));
                var body = new GameObject("Body"); body.transform.SetParent(go.transform, false);
                body.transform.localScale = Vector3.one * (a.scale > 0 ? a.scale : 1f);
                float headY;
                if (a.type == "ivstand")
                {
                    Prim(PrimitiveType.Cylinder, "Pole", body.transform, new Vector3(0, 1.0f, 0), new Vector3(0.08f, 1.0f, 0.08f), mat, false);
                    Prim(PrimitiveType.Cylinder, "Base", body.transform, new Vector3(0, 0.05f, 0), new Vector3(0.6f, 0.05f, 0.6f), mat, false);
                    Prim(PrimitiveType.Cube, "Bag", body.transform, new Vector3(0, 1.85f, 0.12f), new Vector3(0.25f, 0.35f, 0.08f), mats["lock_jointplug"], false);
                    headY = 2.3f;
                }
                else if (a.pose == "lying")
                {
                    Prim(PrimitiveType.Capsule, "Torso", body.transform, new Vector3(0, 0.2f, 0), new Vector3(0.45f, 0.85f, 0.3f), mat, false).transform.localRotation = Quaternion.Euler(90, 0, 0);
                    Prim(PrimitiveType.Sphere, "Head", body.transform, new Vector3(0, 0.2f, 0.95f), Vector3.one * 0.24f, mat, false);
                    headY = 0.9f;
                }
                else if (a.pose == "crawl")
                {
                    Prim(PrimitiveType.Capsule, "Torso", body.transform, new Vector3(0, 0.35f, 0), new Vector3(0.45f, 0.6f, 0.35f), mat, false).transform.localRotation = Quaternion.Euler(75, 0, 0);
                    Prim(PrimitiveType.Sphere, "Head", body.transform, new Vector3(0, 0.45f, 0.65f), Vector3.one * 0.25f, mat, false);
                    headY = 1.0f;
                }
                else
                {
                    Prim(PrimitiveType.Capsule, "Torso", body.transform, new Vector3(0, 0.85f, 0), new Vector3(0.48f, 0.85f, 0.32f), mat, false);
                    Prim(PrimitiveType.Sphere, "Head", body.transform, new Vector3(0, 1.62f, 0.04f), Vector3.one * 0.26f, mat, false);
                    if (a.type == "zombie" || a.type == "chunk" || a.type == "chef")
                    {   // arms reaching forward: reads as hostile from a distance
                        foreach (var sx in new[] { -0.22f, 0.22f })
                            Prim(PrimitiveType.Cube, "Arm", body.transform, new Vector3(sx, 1.3f, 0.3f), new Vector3(0.1f, 0.1f, 0.6f), mat, false);
                    }
                    headY = 2.05f;
                }
                headY *= (a.scale > 0 ? a.scale : 1f);
                bool patrol = a.patrol != null && a.patrol.Length >= 4 && a.speed > 0;
                if (!patrol)
                {
                    var bc = go.AddComponent<CapsuleCollider>();
                    if (a.pose == "lying" || a.pose == "crawl") { bc.direction = 2; bc.height = 1.8f; bc.radius = 0.3f; bc.center = new Vector3(0, 0.3f, 0.3f); }
                    else { bc.height = 1.8f * (a.scale > 0 ? a.scale : 1f); bc.radius = 0.3f * (a.scale > 0 ? a.scale : 1f); bc.center = new Vector3(0, bc.height * 0.5f, 0); }
                }
                var act = go.AddComponent<WhiteboxActor>(); act.actorType = a.type; act.label = a.label; act.speed = a.speed;
                if (patrol)
                {
                    var pts = new List<Vector3>();
                    for (int i = 0; i + 1 < a.patrol.Length; i += 2) pts.Add(fr.TransformPoint(new Vector3(a.patrol[i], a.y, a.patrol[i + 1])));
                    act.patrol = pts.ToArray();
                }
                string txt = string.IsNullOrEmpty(a.label) ? (ActorZh.TryGetValue(a.type, out var z) ? z : a.type) : a.label;
                var lb = Label(txt, go.transform, new Vector3(0, headY, 0), Quaternion.identity, 0.24f, a.type == "emily" ? new Color(1f, 0.8f, 0.9f) : new Color(1f, 0.45f, 0.4f));
                act.labelTf = lb.transform;
                na++;
            }
            Debug.Log($"[RE9Whitebox] Interiors: {np} props, {nl} guide lights, {na} actors.");
        }

        // ---------------- previews ----------------
        public static void CapturePreviews()
        {
            var root = GameObject.Find(RootName); if (!root) { Debug.LogWarning("Generate first"); return; }
            string dir = Path.GetFullPath(Path.Combine(Application.dataPath, "../WhiteboxCaptures"));
            Directory.CreateDirectory(dir);
            var camGO = new GameObject("WB_CaptureCam"); var cam = camGO.AddComponent<Camera>();
            cam.clearFlags = CameraClearFlags.SolidColor; cam.backgroundColor = new Color(0.12f, 0.12f, 0.14f);
            var floors = root.transform.Cast<Transform>().Where(t => t.name.StartsWith("Floor_")).ToList();
            var player = GameObject.Find("WB_Player"); bool pAct = player && player.activeSelf; if (player) player.SetActive(false);
            var lightsOn = new Dictionary<Light, bool>();

            Bounds All(Transform t) { var rs = t.GetComponentsInChildren<MeshRenderer>(); var b = rs[0].bounds; foreach (var r in rs) b.Encapsulate(r.bounds); return b; }

            void Shot(string name, int w, int h)
            {
                var rt = new RenderTexture(w, h, 24); cam.targetTexture = rt; cam.Render();
                RenderTexture.active = rt; var tex = new Texture2D(w, h, TextureFormat.RGB24, false);
                tex.ReadPixels(new Rect(0, 0, w, h), 0, 0); tex.Apply(); RenderTexture.active = null; cam.targetTexture = null;
                File.WriteAllBytes(Path.Combine(dir, name + ".png"), tex.EncodeToPNG());
                UnityEngine.Object.DestroyImmediate(tex); rt.Release(); UnityEngine.Object.DestroyImmediate(rt);
            }

            // top-down per floor (hide floors above)
            foreach (var f in floors)
            {
                foreach (var g in floors) g.gameObject.SetActive(g == f);
                foreach (var cgo in root.GetComponentsInChildren<Transform>(true).Where(t => t.name == "Ceiling")) cgo.gameObject.SetActive(false);
                var b = All(f);
                cam.orthographic = true; cam.orthographicSize = Mathf.Max(b.extents.z, b.extents.x * 9f / 16f) * 1.05f;
                cam.transform.position = new Vector3(b.center.x, f.position.y + 60, b.center.z); cam.transform.rotation = Quaternion.Euler(90, 0, 0);
                cam.nearClipPlane = 0.1f; cam.farClipPlane = 200;
                Shot("top_" + f.name, 2400, 1350);
            }
            foreach (var g in floors) g.gameObject.SetActive(true);
            // isometric overview (ceilings hidden so the layout reads)
            {
                var b = All(root.transform);
                cam.orthographic = false; cam.fieldOfView = 40; cam.farClipPlane = 1000;
                cam.transform.position = b.center + new Vector3(-70, 110, -120); cam.transform.LookAt(b.center);
                Shot("overview_iso", 2400, 1350);
            }
            foreach (var cgo in root.GetComponentsInChildren<Transform>(true).Where(t => t.name == "Ceiling")) cgo.gameObject.SetActive(true);
            // eye-level views
            void Eye(string name, string floor, string roomEn, Vector3 offset, float yaw)
            {
                var info = root.GetComponentsInChildren<WhiteboxRoomInfo>().FirstOrDefault(r => r.floorId == floor && r.nameEn == roomEn);
                if (!info) return;
                var lab = info.GetComponentsInChildren<TextMesh>().FirstOrDefault();
                Vector3 c = lab ? lab.transform.position : info.transform.position;
                cam.orthographic = false; cam.fieldOfView = 75; cam.nearClipPlane = 0.05f;
                cam.transform.position = new Vector3(c.x, info.transform.position.y + 1.6f, c.z) + offset;
                cam.transform.rotation = Quaternion.Euler(5, yaw, 0);
                Shot(name, 1920, 1080);
            }
            Eye("eye_1F_central_hall_north", "1F", "Central Hall", new Vector3(0, 0, -8), 0);
            Eye("eye_1F_central_hall_south", "1F", "Central Hall", new Vector3(0, 0, 4), 180);
            Eye("eye_2F_gallery", "2F", "Central Hall", new Vector3(0, 0, 0), 0);
            Eye("eye_1F_west_corridor", "1F", "West Corridor", Vector3.zero, 90);
            Eye("eye_1F_dining", "1F", "Dining Room", Vector3.zero, 0);
            Eye("eye_1F_waiting_room", "1F", "Waiting Room", Vector3.zero, 90);
            Eye("eye_2F_nurses_corridor", "2F", "Nurses' Corridor", Vector3.zero, 90);

            UnityEngine.Object.DestroyImmediate(camGO);
            if (player) player.SetActive(pAct);
            Debug.Log("[RE9Whitebox] Previews written to " + dir);
        }
    }
}
