using UnityEngine;

namespace RE9Whitebox
{
    /// <summary>Metadata attached to generated door objects.</summary>
    public class WhiteboxDoorInfo : MonoBehaviour
    {
        public string floorId;
        public string roomA, roomB;
        public string lockText;
        public string lockCategory;
        public float width;
    }
}
