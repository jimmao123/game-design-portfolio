using UnityEngine;

namespace RE9Whitebox
{
    /// <summary>Light that belongs to a switchable group (e.g. a corridor that starts dark).</summary>
    public class WhiteboxLightGroup : MonoBehaviour
    {
        public string group; public Renderer fixture; public Material onMat, offMat;
        public void Set(bool on)
        {
            var l = GetComponent<Light>(); if (l) l.enabled = on;
            if (fixture) fixture.sharedMaterial = on ? onMat : offMat;
        }
    }
}
