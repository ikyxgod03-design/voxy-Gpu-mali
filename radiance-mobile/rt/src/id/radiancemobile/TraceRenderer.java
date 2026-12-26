// SPDX-License-Identifier: GPL-3.0-only
package id.radiancemobile;

import java.io.IOException;
import java.io.InputStream;
import java.io.UncheckedIOException;
import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import org.joml.Matrix4f;
import static org.lwjgl.opengl.GL33C.*;

/** Render-thread singleton. The two framebuffers never own the client's textures. */
final class TraceRenderer implements AutoCloseable {
    private int trace, resolve, vao, volume, lighting, outputFbo, lightFbo, nearest, linear;
    private int texWidth, texHeight, revision = -1;
    private final Matrix4f inverse = new Matrix4f();
    private final float[] matrix = new float[16];
    private final State state = new State();

    private static int shader(int type, String file) {
        int id = glCreateShader(type);
        try (InputStream stream = TraceRenderer.class.getResourceAsStream("/assets/radiance_mobile/rt/" + file)) {
            if (stream == null) throw new IOException("Missing shader " + file);
            glShaderSource(id, new String(stream.readAllBytes(), StandardCharsets.UTF_8));
            glCompileShader(id);
            if (glGetShaderi(id, GL_COMPILE_STATUS) == GL_FALSE)
                throw new IllegalStateException(file + " " + glGetShaderInfoLog(id));
            return id;
        } catch (IOException ex) {
            glDeleteShader(id);
            throw new UncheckedIOException(ex);
        } catch (RuntimeException ex) {
            glDeleteShader(id);
            throw ex;
        }
    }

    private static int program(String file) {
        int id = glCreateProgram(), v = 0, f = 0;
        try {
            v = shader(GL_VERTEX_SHADER, "quad.vert");
            f = shader(GL_FRAGMENT_SHADER, file);
            glAttachShader(id, v);
            glAttachShader(id, f);
            glLinkProgram(id);
            if (glGetProgrami(id, GL_LINK_STATUS) == GL_FALSE)
                throw new IllegalStateException(file + " " + glGetProgramInfoLog(id));
            return id;
        } catch (RuntimeException ex) {
            glDeleteProgram(id);
            throw ex;
        } finally {
            if (v != 0) glDeleteShader(v);
            if (f != 0) glDeleteShader(f);
        }
    }

    private static int sampler(int filter) {
        int id = glGenSamplers();
        glSamplerParameteri(id, GL_TEXTURE_MIN_FILTER, filter);
        glSamplerParameteri(id, GL_TEXTURE_MAG_FILTER, filter);
        glSamplerParameteri(id, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
        glSamplerParameteri(id, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
        return id;
    }

    private static void attach(int fbo, int color) {
        glBindFramebuffer(GL_DRAW_FRAMEBUFFER, fbo);
        glFramebufferTexture2D(GL_DRAW_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, color, 0);
        if (glCheckFramebufferStatus(GL_DRAW_FRAMEBUFFER) != GL_FRAMEBUFFER_COMPLETE)
            throw new IllegalStateException("Incomplete RT framebuffer");
    }

    private int uEye, uSun, uLights, uCount, uPV;
    private void init() {
        trace = program("trace.frag");
        resolve = program("resolve.frag");
        glUseProgram(trace);
        glUniform1i(glGetUniformLocation(trace, "voxels"), 0);
        glUniform1i(glGetUniformLocation(trace, "worldDepth"), 1);
        uEye = glGetUniformLocation(trace, "eye");
        uSun = glGetUniformLocation(trace, "sun");
        uLights = glGetUniformLocation(trace, "lamps[0]");
        uCount = glGetUniformLocation(trace, "maxLights");
        uPV = glGetUniformLocation(trace, "invPV");
        glUseProgram(resolve);
        glUniform1i(glGetUniformLocation(resolve, "lightBuffer"), 0);
        glUniform1i(glGetUniformLocation(resolve, "worldDepth"), 1);
        vao = glGenVertexArrays();
        lightFbo = glGenFramebuffers();
        outputFbo = glGenFramebuffers();
        nearest = sampler(GL_NEAREST);
        linear = sampler(GL_LINEAR);
        lighting = glGenTextures();
        volume = glGenTextures();
        glBindTexture(GL_TEXTURE_2D, volume);
        glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA8, VoxelGrid.W, VoxelGrid.H * VoxelGrid.D,
                0, GL_RGBA, GL_UNSIGNED_BYTE, 0L);
    }

    void draw(VoxelGrid grid, int color, int depth, int width, int height, int quality,
            Matrix4f view, Matrix4f projection, float x, float y, float z, float angle, float day) {
        if (width <= 0 || height <= 0 || color == 0 || depth == 0) return;
        int w = Math.min(width, quality);
        int h = Math.max(1, Math.min(quality, Math.round((float)w * height / width)));
        inverse.set(projection).mul(view).invert().get(matrix);
        if (!inverse.isFinite()) return;
        state.save();
        try {
            state.prepare();
            if (vao == 0) init();
            glBindVertexArray(vao);
            glBindTexture(GL_TEXTURE_2D, volume);
            if (revision != grid.revision) {
                glTexSubImage2D(GL_TEXTURE_2D, 0, 0, 0, VoxelGrid.W, VoxelGrid.H * VoxelGrid.D,
                        GL_RGBA, GL_UNSIGNED_BYTE, grid.data);
                revision = grid.revision;
            }
            if (w != texWidth || h != texHeight) {
                glBindTexture(GL_TEXTURE_2D, lighting);
                glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA8, w, h, 0, GL_RGBA, GL_UNSIGNED_BYTE, 0L);
                attach(lightFbo, lighting);
                texWidth = w;
                texHeight = h;
                glBindTexture(GL_TEXTURE_2D, volume);
            }
            glActiveTexture(GL_TEXTURE1);
            glBindTexture(GL_TEXTURE_2D, depth);
            glBindSampler(1, nearest);
            glActiveTexture(GL_TEXTURE0);
            glBindSampler(0, nearest);
            glBindFramebuffer(GL_DRAW_FRAMEBUFFER, lightFbo);
            glViewport(0, 0, w, h);
            glUseProgram(trace);
            glUniform3f(uEye, x, y, z);
            glUniform4f(uSun, -(float)Math.sin(angle), (float)Math.cos(angle), 0, day);
            glUniform4fv(uLights, grid.lights);
            glUniform1i(uCount, quality >= 320 ? 2 : 1);
            glUniformMatrix4fv(uPV, false, matrix);
            glDrawArrays(GL_TRIANGLES, 0, 3);

            // A separate color-only FBO allows sampling depth without a feedback loop.
            attach(outputFbo, color);
            glBindTexture(GL_TEXTURE_2D, lighting);
            glBindSampler(0, linear);
            glUseProgram(resolve);
            glViewport(0, 0, width, height);
            glEnable(GL_BLEND);
            glBlendEquation(GL_FUNC_ADD);
            glBlendFuncSeparate(GL_ONE, GL_ONE_MINUS_SRC_ALPHA, GL_ZERO, GL_ONE);
            glDrawArrays(GL_TRIANGLES, 0, 3);
            glFramebufferTexture2D(GL_DRAW_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, 0, 0);
        } finally {
            state.restore();
        }
    }

    public void close() {
        glDeleteProgram(trace);
        glDeleteProgram(resolve);
        glDeleteVertexArrays(vao);
        glDeleteFramebuffers(lightFbo);
        glDeleteFramebuffers(outputFbo);
        glDeleteSamplers(nearest);
        glDeleteSamplers(linear);
        glDeleteTextures(volume);
        glDeleteTextures(lighting);
        vao = trace = resolve = lightFbo = outputFbo = nearest = linear = volume = lighting = 0;
        texWidth = texHeight = 0;
        revision = -1;
    }

    // Raw LWJGL calls bypass Minecraft's cached GL state. Restore each modified binding.
    private static final class State {
        private static final int[] CAPS = { GL_BLEND, GL_CULL_FACE, GL_DEPTH_TEST,
                GL_SCISSOR_TEST, GL_STENCIL_TEST, GL_FRAMEBUFFER_SRGB };
        private static final int[] UNPACK = {GL_UNPACK_ALIGNMENT, GL_UNPACK_ROW_LENGTH,
                GL_UNPACK_SKIP_PIXELS, GL_UNPACK_SKIP_ROWS};
        private final boolean[] enabled = new boolean[CAPS.length];
        private final int[] unpack = new int[UNPACK.length], viewport = new int[4];
        private final int[] textures = new int[2], samplers = new int[2];
        private final ByteBuffer masks = ByteBuffer.allocateDirect(4);
        private int fbo, program, vao, active, pbo, srcRGB, dstRGB, srcA, dstA, eqRGB, eqA;

        void save() {
            fbo = glGetInteger(GL_DRAW_FRAMEBUFFER_BINDING);
            program = glGetInteger(GL_CURRENT_PROGRAM);
            vao = glGetInteger(GL_VERTEX_ARRAY_BINDING);
            active = glGetInteger(GL_ACTIVE_TEXTURE);
            pbo = glGetInteger(GL_PIXEL_UNPACK_BUFFER_BINDING);
            glGetIntegerv(GL_VIEWPORT, viewport);
            glGetBooleanv(GL_COLOR_WRITEMASK, masks);
            srcRGB = glGetInteger(GL_BLEND_SRC_RGB);
            dstRGB = glGetInteger(GL_BLEND_DST_RGB);
            srcA = glGetInteger(GL_BLEND_SRC_ALPHA);
            dstA = glGetInteger(GL_BLEND_DST_ALPHA);
            eqRGB = glGetInteger(GL_BLEND_EQUATION_RGB);
            eqA = glGetInteger(GL_BLEND_EQUATION_ALPHA);
            for (int i = 0; i < CAPS.length; i++) enabled[i] = glIsEnabled(CAPS[i]);
            for (int i = 0; i < UNPACK.length; i++) unpack[i] = glGetInteger(UNPACK[i]);
            for (int i = 0; i < 2; i++) {
                glActiveTexture(GL_TEXTURE0 + i);
                textures[i] = glGetInteger(GL_TEXTURE_BINDING_2D);
                samplers[i] = glGetInteger(GL_SAMPLER_BINDING);
            }
            glActiveTexture(active);
        }

        void prepare() {
            for (int cap : CAPS) glDisable(cap);
            glColorMask(true, true, true, true);
            glBindBuffer(GL_PIXEL_UNPACK_BUFFER, 0);
            for (int p : UNPACK) glPixelStorei(p, p == GL_UNPACK_ALIGNMENT ? 1 : 0);
            glActiveTexture(GL_TEXTURE0);
        }

        void restore() {
            glBindFramebuffer(GL_DRAW_FRAMEBUFFER, fbo);
            glUseProgram(program);
            glBindVertexArray(vao);
            glViewport(viewport[0], viewport[1], viewport[2], viewport[3]);
            glBlendFuncSeparate(srcRGB, dstRGB, srcA, dstA);
            glBlendEquationSeparate(eqRGB, eqA);
            glColorMask(masks.get(0) != 0, masks.get(1) != 0, masks.get(2) != 0, masks.get(3) != 0);
            for (int i = 0; i < CAPS.length; i++) {
                if (enabled[i]) glEnable(CAPS[i]); else glDisable(CAPS[i]);
            }
            glBindBuffer(GL_PIXEL_UNPACK_BUFFER, pbo);
            for (int i = 0; i < UNPACK.length; i++) glPixelStorei(UNPACK[i], unpack[i]);
            for (int i = 0; i < 2; i++) {
                glActiveTexture(GL_TEXTURE0 + i);
                glBindTexture(GL_TEXTURE_2D, textures[i]);
                glBindSampler(i, samplers[i]);
            }
            glActiveTexture(active);
        }
    }
}
