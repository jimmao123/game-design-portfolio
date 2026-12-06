// RE9 Rhodes Hill Care Center whitebox - data model (matches care_center_whitebox.json)
using System;
using System.Collections.Generic;
using UnityEngine;

namespace RE9Whitebox
{
    [Serializable] public class WbFloor { public string id; public int level; }
    [Serializable] public class WbMesh { public float[] verts; public int[] tris; public int[] ringEnds; }
    [Serializable] public class WbRoom
    {
        public string floor, name, zh, cat;
        public float[] labelPos; public float[] outline; public float area;
        public float floorOffset; // optional per-room floor height offset (m)
        public WbMesh[] meshes;
        public WbMesh[] ceilings;
    }
    [Serializable] public class WbWall { public string floor; public float[] a, b; public string kind; public string[] rooms; }
    [Serializable] public class WbDoor
    {
        public string floor; public string[] rooms; public string @lock, lockCat; public float width;
        public float[] center, dir; public string key, label;
    }
    [Serializable] public class WbStair
    {
        public string @from, to, name; public float[] start, end; public float width; public bool uturn; public string note;
    }
    [Serializable] public class WbMarker { public string type, floor, label, toFloor; public float[] pos; }
    [Serializable] public class WbProp { public string floor, room, type, mat; public float[] pos, size; public float yaw, y; public bool collide; }
    [Serializable] public class WbLight { public string floor, room, type, group, label; public float[] pos, color; public float intensity, range; }
    [Serializable] public class WbActor { public string floor, room, type, label, pose; public float[] pos, patrol; public float yaw, y, speed, scale = 1f; }
    [Serializable] public class WbLevel
    {
        public int version;
        public WbFloor[] floors; public WbRoom[] rooms; public WbWall[] walls; public WbDoor[] doors;
        public WbStair[] stairs; public WbMarker[] markers; public string[] problems;
        public WbProp[] props; public WbLight[] lights; public WbActor[] actors;
    }
}
