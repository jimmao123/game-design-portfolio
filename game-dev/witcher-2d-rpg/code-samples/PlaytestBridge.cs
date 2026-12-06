using System;
using System.Collections;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text;
using TMPro;
using UnityEngine;
using UnityEngine.InputSystem;
using UnityEngine.InputSystem.LowLevel;
using UnityEngine.SceneManagement;

namespace WhiteWolf.Chapter
{
    // 11-10 blind playtest bridge. Off unless the player starts with  -playtestBridge <folder>.
    // An outside tester (a person with a script, or an agent) drives the game like a keyboard/mouse player:
    // write commands to <folder>/cmd.txt, wait for <folder>/ready.txt to change, then read state.txt and the
    // screenshot it names. Between command batches the game is frozen (timeScale 0) so a slow tester never
    // loses a fight while thinking. state.txt carries only what is on screen: visible UI text, nothing internal.
    //   press E | press Escape 0.3 | hold W 1.5 | hold W+LeftShift 2 | wait 3 | click 640 360 | rclick x y | mouse x y | quit
    public sealed class PlaytestBridge : MonoBehaviour
    {
        string dir;
        int seq;
        bool busy;
        float runScale = 1;
        Keyboard keyboard;
        Mouse mouse;
        readonly HashSet<Key> held = new HashSet<Key>();
        Vector2 pointer;

        public static bool Active { get; private set; }

        [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.BeforeSceneLoad)]
        static void Boot()
        {
            string folder = Argument("-playtestBridge");
            if (string.IsNullOrEmpty(folder)) return;
            Active = true;
            WhiteWolf.Exploration.ExplorerInput.IgnoreFocusLoss = true;
            Application.runInBackground = true;
            var go = new GameObject("Playtest bridge");
            DontDestroyOnLoad(go);
            go.AddComponent<PlaytestBridge>().dir = Path.GetFullPath(folder);
        }

        public static string Argument(string name)
        {
            var args = Environment.GetCommandLineArgs();
            for (int i = 0; i < args.Length - 1; i++) if (string.Equals(args[i], name, StringComparison.OrdinalIgnoreCase)) return args[i + 1];
            return null;
        }

        void Start()
        {
            Directory.CreateDirectory(Path.Combine(dir, "shots"));
            InputSystem.settings.backgroundBehavior = InputSettings.BackgroundBehavior.IgnoreFocus;
            keyboard = Keyboard.current ?? InputSystem.AddDevice<Keyboard>();
            mouse = Mouse.current ?? InputSystem.AddDevice<Mouse>();
            pointer = new Vector2(Screen.width / 2f, Screen.height / 2f);
            Debug.Log("[PlaytestBridge] devices: " + string.Join(", ", InputSystem.devices) + " | keyboard " + keyboard + " | current " + Keyboard.current);
            foreach (var f in new[] { "cmd.txt", "ready.txt" }) { var p = Path.Combine(dir, f); if (File.Exists(p)) File.Delete(p); }
            StartCoroutine(Run(new List<string> { "wait 2" }));
        }

        void Update()
        {
            if (busy) return;
            if (Time.timeScale > 0) { runScale = Time.timeScale; Time.timeScale = 0; }
            string path = Path.Combine(dir, "cmd.txt");
            if (!File.Exists(path)) return;
            string text;
            try { text = File.ReadAllText(path); File.Delete(path); } catch (IOException) { return; }
            var lines = text.Split(new[] { '\n', ';' }, StringSplitOptions.RemoveEmptyEntries).Select(l => l.Trim()).Where(l => l.Length > 0 && !l.StartsWith("#")).ToList();
            StartCoroutine(Run(lines));
        }

        IEnumerator Run(List<string> lines)
        {
            busy = true;
            Time.timeScale = runScale <= 0 ? 1 : runScale;
            var log = new StringBuilder();
            int frames0 = Time.frameCount; float clock0 = Time.realtimeSinceStartup;
            foreach (var line in lines)
            {
                var parts = line.Split(new[] { ' ', '\t' }, StringSplitOptions.RemoveEmptyEntries);
                string verb = parts[0].ToLowerInvariant();
                IEnumerator step = null;
                string error = null;
                try { step = Step(verb, parts, out error); } catch (Exception e) { error = e.Message; }
                if (error != null) { log.AppendLine("ERROR in '" + line + "': " + error); continue; }
                if (step != null) while (step.MoveNext()) yield return step.Current;
                log.AppendLine("ok: " + line);
            }
            Release();
            float span = Time.realtimeSinceStartup - clock0;
            if (span > .5f) log.AppendLine("fps: " + ((Time.frameCount - frames0) / span).ToString("0") + " over " + span.ToString("0.0") + " s");
            // Let the result settle before showing it.
            float t = 0; while (t < .35f) { t += Time.unscaledDeltaTime; yield return null; }
            yield return new WaitForEndOfFrame();
            seq++;
            string shot = Path.Combine(dir, "shots", seq.ToString("0000") + ".png");
            var tex = ScreenCapture.CaptureScreenshotAsTexture();
            File.WriteAllBytes(shot, tex.EncodeToPNG());
            Destroy(tex);
            runScale = Time.timeScale > 0 ? Time.timeScale : runScale;
            Time.timeScale = 0;
            File.WriteAllText(Path.Combine(dir, "state.txt"), Describe(seq, shot, log.ToString()), new UTF8Encoding(false));
            File.WriteAllText(Path.Combine(dir, "ready.txt"), seq.ToString());
            busy = false;
        }

        IEnumerator Step(string verb, string[] p, out string error)
        {
            error = null;
            switch (verb)
            {
                case "press":
                {
                    var keys = Keys(p.Length > 1 ? p[1] : "", out error); if (error != null) return null;
                    return Hold(keys, p.Length > 2 ? Seconds(p[2]) : .12f);
                }
                case "hold":
                {
                    var keys = Keys(p.Length > 1 ? p[1] : "", out error); if (error != null) return null;
                    return Hold(keys, p.Length > 2 ? Seconds(p[2]) : 1f);
                }
                case "wait": return Wait(p.Length > 1 ? Seconds(p[1]) : 1f);
                case "click":
                case "rclick":
                    if (p.Length < 3) { error = "click needs x y"; return null; }
                    return Click(new Vector2(float.Parse(p[1]), Screen.height - float.Parse(p[2])), verb == "rclick");
                case "mouse":
                    if (p.Length < 3) { error = "mouse needs x y"; return null; }
                    pointer = new Vector2(float.Parse(p[1]), Screen.height - float.Parse(p[2])); PushMouse(false, false); return Wait(.05f);
                case "quit": Application.Quit(); return null;
                default: error = "unknown command (press, hold, wait, click, rclick, mouse, quit)"; return null;
            }
        }

        static float Seconds(string s) => Mathf.Clamp(float.Parse(s, System.Globalization.CultureInfo.InvariantCulture), 0, 30);

        static readonly Dictionary<string, Key> Alias = new Dictionary<string, Key>(StringComparer.OrdinalIgnoreCase)
        {
            { "Shift", Key.LeftShift }, { "Ctrl", Key.LeftCtrl }, { "Alt", Key.LeftAlt }, { "Esc", Key.Escape }, { "Return", Key.Enter },
            { "Up", Key.UpArrow }, { "Down", Key.DownArrow }, { "Left", Key.LeftArrow }, { "Right", Key.RightArrow },
        };

        static List<Key> Keys(string spec, out string error)
        {
            error = null; var keys = new List<Key>();
            foreach (var name in spec.Split('+'))
            {
                if (Alias.TryGetValue(name, out var k)) { keys.Add(k); continue; }
                if (name.Length == 1 && char.IsDigit(name[0])) { keys.Add((Key)Enum.Parse(typeof(Key), "Digit" + name)); continue; }
                if (Enum.TryParse(name, true, out k) && k != Key.None) { keys.Add(k); continue; }
                error = "unknown key '" + name + "' (use W A S D E F Q R Space Escape Enter Tab LeftShift Digit1 F5 UpArrow ...)"; return null;
            }
            return keys;
        }

        IEnumerator Hold(List<Key> keys, float seconds)
        {
            foreach (var k in keys) held.Add(k);
            PushKeys();
            yield return null; yield return null;
            float t = 0; while (t < seconds) { t += Time.unscaledDeltaTime; yield return null; }
            foreach (var k in keys) held.Remove(k);
            PushKeys();
            yield return null; yield return null;
        }

        IEnumerator Wait(float seconds) { float t = 0; while (t < seconds) { t += Time.unscaledDeltaTime; yield return null; } }

        IEnumerator Click(Vector2 at, bool right)
        {
            pointer = at; PushMouse(false, false); yield return null; yield return null;
            PushMouse(!right, right); yield return null; yield return null; yield return null;
            PushMouse(false, false); yield return null; yield return null;
        }

        // 11-15: the keyboard picked at Start could be a stand-in added before Windows reported the real one; the game reads
        // Keyboard.current, so every key went to a device nobody listened to (a whole retest saw no key work). Use the current one.
        void PushKeys() { if (Keyboard.current != null) keyboard = Keyboard.current; InputSystem.QueueStateEvent(keyboard, new KeyboardState(held.ToArray())); }

        void PushMouse(bool left, bool right)
        {
            var s = new MouseState { position = pointer };
            if (left) s = s.WithButton(MouseButton.Left);
            if (right) s = s.WithButton(MouseButton.Right);
            if (Mouse.current != null) mouse = Mouse.current;
            InputSystem.QueueStateEvent(mouse, s);
        }

        void Release() { held.Clear(); PushKeys(); PushMouse(false, false); }

        // What a player could read on screen right now, top to bottom.
        string Describe(int n, string shot, string log)
        {
            var b = new StringBuilder();
            b.AppendLine("step " + n + "  screenshot: " + shot + "  (" + Screen.width + "x" + Screen.height + ")");
            b.Append(log);
            b.AppendLine("--- visible text (top to bottom) ---");
            var cam = Camera.main;
            var seen = new List<(float y, float x, string t)>();
            foreach (var t in FindObjectsByType<TMP_Text>(FindObjectsInactive.Exclude, FindObjectsSortMode.None))
            {
                if (!t.isActiveAndEnabled || string.IsNullOrWhiteSpace(t.text) || t.color.a < .05f) continue;
                Vector3 screen;
                if (t is TextMeshProUGUI ui)
                {
                    if (ui.canvasRenderer.GetInheritedAlpha() < .05f || ui.canvasRenderer.cull) continue;
                    var canvas = ui.canvas; if (!canvas || !canvas.enabled) continue;
                    var corners = new Vector3[4]; ui.rectTransform.GetWorldCorners(corners);
                    var c = (corners[0] + corners[2]) / 2;
                    screen = canvas.renderMode == RenderMode.ScreenSpaceOverlay ? c : RectTransformUtility.WorldToScreenPoint(canvas.worldCamera ? canvas.worldCamera : cam, c);
                }
                else
                {
                    var r = t.GetComponent<Renderer>(); if (!r || !r.isVisible || !cam) continue;
                    screen = cam.WorldToScreenPoint(t.transform.position);
                }
                if (screen.x < -5 || screen.y < -5 || screen.x > Screen.width + 5 || screen.y > Screen.height + 5) continue;
                string text = System.Text.RegularExpressions.Regex.Replace(t.GetParsedText(), @"\s+", " ").Trim();
                if (text.Length > 0) seen.Add((Screen.height - screen.y, screen.x, text));
            }
            foreach (var s in seen.OrderBy(s => Mathf.Round(s.y / 8)).ThenBy(s => s.x))
                b.AppendLine("[" + Mathf.RoundToInt(s.x) + "," + Mathf.RoundToInt(s.y) + "] " + s.t);
            return b.ToString();
        }
    }
}
