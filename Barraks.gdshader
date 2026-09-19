shader_type canvas_item;

void fragment() {
    vec4 tex = texture(TEXTURE, UV);

    // Положение дверного проёма в текстуре стены
    float opening_left = 0.42;
    float opening_right = 0.58;
    float opening_top = 0.28;
    float opening_bottom = 0.99;

    if (UV.x > opening_left && UV.x < opening_right &&
        UV.y > opening_top && UV.y < opening_bottom) {
        tex.a = 0.0;
    }

    COLOR = tex;
}
