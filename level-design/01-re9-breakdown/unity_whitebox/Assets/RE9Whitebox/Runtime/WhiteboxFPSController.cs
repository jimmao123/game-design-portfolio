// Test walker for the whitebox: WASD, mouse, Shift run, Ctrl crouch, Space jump, F flashlight, V first/third person
using UnityEngine;
#if ENABLE_INPUT_SYSTEM
using UnityEngine.InputSystem;
#endif

namespace RE9Whitebox
{
    [RequireComponent(typeof(CharacterController))]
    public class WhiteboxFPSController : MonoBehaviour
    {
        public float walkSpeed = 2.2f;     // RE-style slow walk
        public float runSpeed = 4.8f;
        public float crouchSpeed = 1.2f;
        public float mouseSensitivity = 0.12f;
        public float gravity = -18f;
        public float jumpHeight = 0.6f;
        public float standHeight = 1.7f;
        public float crouchHeight = 1.1f;
        public Camera cam;
        public Light flashlight;
        public bool thirdPerson = true;                  // V toggles
        public GameObject[] body;                        // hidden in first person
        public Vector3 tpsOffset = new Vector3(0.45f, 0f, -2.3f); // over-the-shoulder like the video
        public float tpsPivotHeight = 1.55f;

        CharacterController cc;
        float pitch, vy;
        bool crouched;

        void Awake()
        {
            cc = GetComponent<CharacterController>();
            if (cam == null) cam = GetComponentInChildren<Camera>();
            Cursor.lockState = CursorLockMode.Locked;
            Cursor.visible = false;
        }

        Vector2 ReadMove()
        {
#if ENABLE_INPUT_SYSTEM
            var k = Keyboard.current; if (k == null) return Vector2.zero;
            return new Vector2((k.dKey.isPressed ? 1 : 0) - (k.aKey.isPressed ? 1 : 0), (k.wKey.isPressed ? 1 : 0) - (k.sKey.isPressed ? 1 : 0));
#else
            return new Vector2(Input.GetAxisRaw("Horizontal"), Input.GetAxisRaw("Vertical"));
#endif
        }
        Vector2 ReadLook()
        {
#if ENABLE_INPUT_SYSTEM
            var m = Mouse.current; return m == null ? Vector2.zero : m.delta.ReadValue();
#else
            return new Vector2(Input.GetAxisRaw("Mouse X"), Input.GetAxisRaw("Mouse Y")) * 10f;
#endif
        }
        bool Run() {
#if ENABLE_INPUT_SYSTEM
            return Keyboard.current != null && Keyboard.current.leftShiftKey.isPressed;
#else
            return Input.GetKey(KeyCode.LeftShift);
#endif
        }
        bool CrouchHeld() {
#if ENABLE_INPUT_SYSTEM
            return Keyboard.current != null && Keyboard.current.leftCtrlKey.isPressed;
#else
            return Input.GetKey(KeyCode.LeftControl);
#endif
        }
        bool JumpDown() {
#if ENABLE_INPUT_SYSTEM
            return Keyboard.current != null && Keyboard.current.spaceKey.wasPressedThisFrame;
#else
            return Input.GetKeyDown(KeyCode.Space);
#endif
        }
        bool FlashDown() {
#if ENABLE_INPUT_SYSTEM
            return Keyboard.current != null && Keyboard.current.fKey.wasPressedThisFrame;
#else
            return Input.GetKeyDown(KeyCode.F);
#endif
        }
        bool ToggleViewDown() {
#if ENABLE_INPUT_SYSTEM
            return Keyboard.current != null && Keyboard.current.vKey.wasPressedThisFrame;
#else
            return Input.GetKeyDown(KeyCode.V);
#endif
        }
        bool EscDown() {
#if ENABLE_INPUT_SYSTEM
            return Keyboard.current != null && Keyboard.current.escapeKey.wasPressedThisFrame;
#else
            return Input.GetKeyDown(KeyCode.Escape);
#endif
        }

        void Update()
        {
            if (EscDown()) { Cursor.lockState = CursorLockMode.None; Cursor.visible = true; }
            var look = ReadLook() * mouseSensitivity;
            transform.Rotate(0, look.x, 0);
            pitch = Mathf.Clamp(pitch - look.y, -85f, 85f);
            if (ToggleViewDown()) thirdPerson = !thirdPerson;

            crouched = CrouchHeld();
            float h = crouched ? crouchHeight : standHeight;
            cc.height = Mathf.Lerp(cc.height, h, Time.deltaTime * 10f);
            cc.center = new Vector3(0, cc.height / 2f, 0);
            if (cam)
            {
                if (body != null) foreach (var b in body) if (b) b.SetActive(thirdPerson);
                var rot = Quaternion.Euler(pitch, 0, 0);
                if (!thirdPerson)
                {
                    cam.transform.localRotation = rot;
                    cam.transform.localPosition = new Vector3(0, cc.height - 0.1f, 0);
                }
                else
                {
                    var pivotLocal = new Vector3(0, Mathf.Min(tpsPivotHeight, cc.height - 0.15f), 0);
                    var pivotW = transform.TransformPoint(pivotLocal);
                    var want = transform.TransformPoint(pivotLocal + rot * tpsOffset);
                    var d = want - pivotW; float dist = d.magnitude;
                    if (Physics.SphereCast(pivotW, 0.2f, d / dist, out var hit, dist, ~0, QueryTriggerInteraction.Ignore) && hit.collider.transform != transform)
                        want = pivotW + d / dist * Mathf.Max(0.3f, hit.distance - 0.05f);
                    cam.transform.position = want;
                    cam.transform.rotation = transform.rotation * rot;
                }
            }

            var mv = ReadMove();
            float spd = crouched ? crouchSpeed : (Run() ? runSpeed : walkSpeed);
            Vector3 move = (transform.right * mv.x + transform.forward * mv.y);
            if (move.sqrMagnitude > 1) move.Normalize();
            if (cc.isGrounded && vy < 0) vy = -2f;
            if (cc.isGrounded && JumpDown()) vy = Mathf.Sqrt(jumpHeight * -2f * gravity);
            vy += gravity * Time.deltaTime;
            cc.Move((move * spd + Vector3.up * vy) * Time.deltaTime);

            if (flashlight && FlashDown()) flashlight.enabled = !flashlight.enabled;
        }
    }
}
