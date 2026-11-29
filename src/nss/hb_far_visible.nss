// hb_far_visible: placeable OnHeartbeat that makes the placeable visible from far away
//
// The engine only sends an object to clients within its visible distance (45m by
// default). On its first heartbeat the placeable raises that to FAR_VISIBLE_DISTANCE,
// then replaces its own heartbeat so this script never runs again:
//   - with the script named in the placeable's local string FAR_VISIBLE_NEXT_HB_VAR
//     ("far_visible_heartbeat"), for a placeable that needs its own heartbeat
//     afterwards (the docks ship: lerp_ship, which sails it);
//   - with nothing when that variable is not set (the Great Tree on the docks).
//
// The area's fog clip (FogClipDist) is still a hard ceiling: the client never draws
// past it, so the area needs a fog clip of at least this distance.

const float FAR_VISIBLE_DISTANCE = 200.0;

// Local string on the placeable: heartbeat script to run once the distance is set
const string FAR_VISIBLE_NEXT_HB_VAR = "far_visible_heartbeat";

void main()
{
    SetObjectVisibleDistance(OBJECT_SELF, FAR_VISIBLE_DISTANCE);
    string sNext = GetLocalString(OBJECT_SELF, FAR_VISIBLE_NEXT_HB_VAR);
    SetEventScript(OBJECT_SELF, EVENT_SCRIPT_PLACEABLE_ON_HEARTBEAT, sNext);
}
