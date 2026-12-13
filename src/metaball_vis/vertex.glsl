// vertex.glsl (#version 430 core)
#version 430 core

layout (location = 0) in vec4 aPos;
layout (location = 1) in vec4 aNormal;
layout (location = 2) in vec4 aColor;

out vec3 FragPos;
out vec3 Normal;
out vec3 TrackColor;

uniform mat4 projection;
uniform mat4 view;

void main() {
    FragPos = aPos.xyz;
    Normal = normalize(aNormal.xyz);
    TrackColor = aColor.rgb;
    gl_Position = projection * view * vec4(aPos.xyz, 1.0);
}
