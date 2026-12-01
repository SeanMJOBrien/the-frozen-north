// lerp_ship: sails the docks ship past the docks every SHIP_SAIL_PERIOD seconds
//
// Run once as the ship's heartbeat (hb_far_visible hands over to it). It clears its own
// heartbeat and drives the voyage with a DelayCommand loop instead.
//
// Each voyage snaps the ship back to its start offset, then lerps it to its end offset.
// The snap and the lerp must reach clients as separate updates: setting both in the
// same script run leaves the stored transform unchanged from the previous voyage, so
// the server sends clients nothing and the ship only sails once per area visit.

// Seconds between the start of one voyage and the next
const float SHIP_SAIL_PERIOD = 300.0;

// Seconds between snapping back to the start and starting the lerp
const float SHIP_SNAP_DELAY = 1.0;

// Offsets (added to the ship's position) for the start and end of the voyage
const float SHIP_START_X_OFFSET = -30.0;
const float SHIP_START_Y_OFFSET = 100.0;
const float SHIP_END_Y_OFFSET = -500.0;

void SailShip(object oShip, float fEndY)
{
    if (!GetIsObjectValid(oShip))
        return;

    SetObjectVisualTransform(oShip, OBJECT_VISUAL_TRANSFORM_TRANSLATE_Y, fEndY,
        OBJECT_VISUAL_TRANSFORM_LERP_SMOOTHSTEP, SHIP_SAIL_PERIOD - SHIP_SNAP_DELAY);
}

void StartVoyage(object oShip)
{
    if (!GetIsObjectValid(oShip))
        return;

    vector vPosition = GetPosition(oShip);
    SetObjectVisualTransform(oShip, OBJECT_VISUAL_TRANSFORM_TRANSLATE_Y, vPosition.y + SHIP_START_Y_OFFSET);
    DelayCommand(SHIP_SNAP_DELAY, SailShip(oShip, vPosition.y + SHIP_END_Y_OFFSET));

    DelayCommand(SHIP_SAIL_PERIOD, StartVoyage(oShip));
}

void main()
{
    SetEventScript(OBJECT_SELF, EVENT_SCRIPT_PLACEABLE_ON_HEARTBEAT, "");

    vector vPosition = GetPosition(OBJECT_SELF);
    SetObjectVisualTransform(OBJECT_SELF, OBJECT_VISUAL_TRANSFORM_TRANSLATE_X, vPosition.x + SHIP_START_X_OFFSET);

    StartVoyage(OBJECT_SELF);
}
