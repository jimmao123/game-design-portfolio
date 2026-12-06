using UnityEngine;

namespace RE9Whitebox
{
    /// <summary>Enemy / NPC placeholder. Patrol is evaluated deterministically from time (see Sample) so offline renders are repeatable.</summary>
    public class WhiteboxActor : MonoBehaviour
    {
        public string actorType, label;
        public Vector3[] patrol;   // world points (ping-pong along the polyline)
        public float speed;
        public Transform labelTf;

        public void Sample(float t)
        {
            if (patrol == null || patrol.Length < 2 || speed <= 0) return;
            float total = 0; for (int i = 1; i < patrol.Length; i++) total += Vector3.Distance(patrol[i - 1], patrol[i]);
            if (total < 1e-3f) return;
            float s = Mathf.PingPong(t * speed, total); int k = 1;
            while (k < patrol.Length - 1 && s > Vector3.Distance(patrol[k - 1], patrol[k])) { s -= Vector3.Distance(patrol[k - 1], patrol[k]); k++; }
            float seg = Vector3.Distance(patrol[k - 1], patrol[k]);
            var p = Vector3.Lerp(patrol[k - 1], patrol[k], seg > 0 ? Mathf.Clamp01(s / seg) : 0);
            var prev = transform.position; transform.position = p;
            var d = p - prev; d.y = 0; if (d.sqrMagnitude > 1e-6f) transform.rotation = Quaternion.LookRotation(d);
        }
    }
}
