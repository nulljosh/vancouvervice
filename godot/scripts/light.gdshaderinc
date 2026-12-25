// How the city's own shaders sit in the light. The two renderers don't agree. The browser's (Compatibility) gives the
// same sun and sky less than half the strength they have in the apps' (Mobile), and it puts the sky's light and the
// sun's through the tone curve one at a time and adds them up after, which crushes dark colours twice. So there toned()
// lifts the darks, and BOUNCE, the light a street gets back off its own ground and walls as a share of its colour, does
// most of the work in the shade. Both were fitted to pixels of the same views in both renderers (streetshots.gd): if
// the tone mapping or ambient light in main.gd changes, fit them again. The browser also skips every sRGB conversion
// Godot promises (source_color defaults, vertex colours), so our shaders take plain vec3 sRGB and convert with lin().
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
const float BOUNCE = 1.0;
const float DUSK = -0.15;   // how much of the bounce night takes away; below zero here, or the tone curve turns night streets pure black
vec3 toned(vec3 c) { return 0.64 * pow(max(c, vec3(0.0)), vec3(0.6)); }
#else
const float BOUNCE = 0.12;
const float DUSK = 0.96;
vec3 toned(vec3 c) { return c * 0.92; }
#endif
global uniform float night;  // main._daylight: 0 day .. 1 night
global uniform float wet;    // main._daylight: 0 dry .. 1 pouring
vec3 lin(vec3 srgb) { return pow(srgb, vec3(2.2)); }
vec3 bounced(vec3 albedo, float up) { return albedo * mix(vec3(1.0, 0.95, 0.88), vec3(0.80, 0.89, 1.0), up) * BOUNCE * (1.0 - DUSK * night) * (1.0 - 0.35 * wet); }
