// Port of Neovide's cursor animation (src/renderer/cursor_renderer/mod.rs).
// Every corner springs from its old spot to its new one; corners facing the
// direction of travel settle faster, so the cursor stretches into a trail.
//
// Ghostty shaders keep no state, so each move starts from the previous cell,
// not from wherever the last animation was mid-flight like Neovide does.

const float ANIMATION_LENGTH = 0.150;      // neovide_cursor_animation_length
const float SHORT_ANIMATION_LENGTH = 0.04; // neovide_cursor_short_animation_length
const float TRAIL_SIZE = 1.0;              // neovide_cursor_trail_size

// Ghostty hands cursor colors in sRGB, blending happens in linear space
vec3 sRGBToLinear(vec3 c) {
    return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    fragColor = texture(iChannel0, fragCoord / iResolution.xy);

    vec4 cur = iCurrentCursor;
    vec4 prev = iPreviousCursor;
    if (iCursorVisible == 0 || prev.z <= 0.0) return;

    // cursor rects are top-left corner + size, with y pointing up
    vec2 curCenter = cur.xy + vec2(0.5, -0.5) * cur.zw;
    vec2 prevCenter = prev.xy + vec2(0.5, -0.5) * prev.zw;
    // Neovide counts short jumps in cells; a bar is narrower than a cell, so guess one from its height
    float cellWidth = iCurrentCursorStyle == CURSORSTYLE_BAR ? cur.w * 0.5 : cur.z;

    const vec2 REL[4] = vec2[4](vec2(-0.5, 0.5), vec2(0.5, 0.5), vec2(0.5, -0.5), vec2(-0.5, -0.5));
    vec2 from[4];
    vec2 to[4];
    float align[4];
    float lo = 1e9;
    float hi = -1e9;
    for (int i = 0; i < 4; i++) {
        from[i] = prevCenter + REL[i] * prev.zw;
        to[i] = curCenter + REL[i] * cur.zw;
        vec2 d = to[i] - from[i];
        // 2.0 stands in for Neovide's NaN when a corner has no travel direction
        align[i] = dot(d, d) > 0.0 ? dot(normalize(d), normalize(REL[i])) : 2.0;
        if (align[i] <= 1.0) {
            lo = min(lo, align[i]);
            hi = max(hi, align[i]);
        }
    }

    float elapsed = iTime - iTimeCursorChange;
    vec2 p[4];
    bool animating = false;
    for (int i = 0; i < 4; i++) {
        vec2 d = to[i] - from[i];
        // NaN alignment or zero range falls back to 1.0 (leading), as in Neovide
        float t = (align[i] <= 1.0 && hi > lo) ? clamp((align[i] - lo) / (hi - lo), 0.0, 1.0) : 1.0;
        float len = (abs(d.x) <= 2.001 * cellWidth && abs(d.y) < 0.5)
            ? min(ANIMATION_LENGTH, SHORT_ANIMATION_LENGTH)
            : mix(ANIMATION_LENGTH, ANIMATION_LENGTH * clamp(1.0 - TRAIL_SIZE, 0.0, 1.0), t);
        // closed form of Neovide's critically damped spring released at rest
        float k = 0.0;
        if (len > 0.0) {
            float omega = 4.0 / len;
            k = (1.0 + omega * elapsed) * exp(-omega * elapsed);
        }
        vec2 offset = d * k;
        p[i] = to[i] - offset;
        // Neovide stops a spring once it is within 0.01px
        animating = animating || any(greaterThanEqual(abs(offset), vec2(0.01)));
    }
    if (!animating) return;

    // keep the real cursor cell on top so its glyph stays readable
    if (fragCoord.x >= cur.x && fragCoord.x <= cur.x + cur.z && fragCoord.y <= cur.y && fragCoord.y >= cur.y - cur.w) return;

    // signed distance to the corner quad (iq's sdPolygon), works for concave shapes too
    float dist = dot(fragCoord - p[0], fragCoord - p[0]);
    float s = 1.0;
    for (int i = 0, j = 3; i < 4; j = i, i++) {
        vec2 e = p[j] - p[i];
        vec2 w = fragCoord - p[i];
        vec2 b = w - e * clamp(dot(w, e) / max(dot(e, e), 1e-6), 0.0, 1.0);
        dist = min(dist, dot(b, b));
        bvec3 c = bvec3(fragCoord.y >= p[i].y, fragCoord.y < p[j].y, e.x * w.y > e.y * w.x);
        if (all(c) || all(not(c))) s = -s;
    }
    float coverage = clamp(0.5 - s * sqrt(dist), 0.0, 1.0);

    vec4 color = vec4(sRGBToLinear(iCurrentCursorColor.rgb), iCurrentCursorColor.a);
    fragColor.rgb = mix(fragColor.rgb, color.rgb, coverage * color.a);
}
