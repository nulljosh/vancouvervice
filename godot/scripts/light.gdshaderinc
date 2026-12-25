// How the city's own shaders sit in the light. The two renderers don't agree: with the same sun and sky, the browser's
// (Compatibility) burns out anything paler than asphalt and leaves the shade nearly black, the apps' (Mobile) does neither.
// LIT scales a surface's colour, BOUNCE is the light a street gets back off its own ground and walls, as a share of
// that colour. If the tone mapping or ambient light in main.gd changes, these two lines are the ones to set again.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
const float LIT = 0.60;
const float BOUNCE = 0.75;
#else
const float LIT = 0.92;
const float BOUNCE = 0.12;
#endif
global uniform float night;  // main._daylight: 0 day .. 1 night
global uniform float wet;    // main._daylight: 0 dry .. 1 pouring
vec3 bounced(vec3 albedo, float up) { return albedo * mix(vec3(1.0, 0.95, 0.88), vec3(0.80, 0.89, 1.0), up) * BOUNCE * (1.0 - 0.96 * night) * (1.0 - 0.35 * wet); }
