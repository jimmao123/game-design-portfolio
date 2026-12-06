using UnityEngine;

namespace RE9Whitebox
{
    /// <summary>Metadata attached to generated room objects (inspectable in the editor).</summary>
    public class WhiteboxRoomInfo : MonoBehaviour
    {
        public string floorId;
        public string nameEn;
        public string nameZh;
        public string category;
        public float areaM2;
    }

}
