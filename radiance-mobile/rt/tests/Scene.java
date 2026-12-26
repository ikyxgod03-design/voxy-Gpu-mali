// SPDX-License-Identifier: GPL-3.0-only
package id.radiancemobile;

import java.nio.ByteBuffer;
import java.nio.IntBuffer;
import java.nio.file.Files;
import java.nio.file.Path;
import org.joml.Matrix4f;
import org.lwjgl.PointerBuffer;
import org.lwjgl.egl.EGL;
import org.lwjgl.opengl.GL;
import org.lwjgl.system.MemoryStack;
import static org.lwjgl.egl.EGL14.*;
import static org.lwjgl.opengl.GL33C.*;

public final class Scene {
    static final int W = 384, H = 216;
    static final int STONE = VoxelGrid.pack(true, 0, 0x999999, "block.minecraft.stone");
    static final int IRON = VoxelGrid.pack(true, 0, 0xdddddd, "block.minecraft.iron_block");
    static final int TORCH = VoxelGrid.pack(false, 14, 0, "block.minecraft.torch");
    static final float TURN = (float)Math.PI / 2;
    static final Matrix4f PROJ = new Matrix4f().perspective(1.2f, W / (float)H, 0.05f, 128f);
    static final VoxelGrid grid = new VoxelGrid();
    static final TraceRenderer renderer = new TraceRenderer();
    static int fbo, color, depth;
    static int checks;
    static void require(boolean ok, String message) {
        if (!ok) throw new AssertionError(message);
        checks++;
    }

    static int texture(int format, int external, int type) {
        int id = glGenTextures();
        glBindTexture(GL_TEXTURE_2D, id);
        glTexImage2D(GL_TEXTURE_2D, 0, format, W, H, 0, external, type, 0L);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_NEAREST);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_NEAREST);
        return id;
    }

    static void init() {
        long display = eglGetDisplay(EGL_DEFAULT_DISPLAY);
        require(display != EGL_NO_DISPLAY, "No EGL display");
        require(eglInitialize(display, new int[1], new int[1]), "eglInitialize");
        EGL.createDisplayCapabilities(display);
        require(eglBindAPI(EGL_OPENGL_API), "eglBindAPI");
        try (MemoryStack mem = MemoryStack.stackPush()) {
            PointerBuffer configs = mem.mallocPointer(1);
            int[] count = {0};
            require(eglChooseConfig(display, new int[]{EGL_SURFACE_TYPE, EGL_PBUFFER_BIT,
                    EGL_RENDERABLE_TYPE, EGL_OPENGL_BIT, EGL_NONE}, configs, count) && count[0] != 0, "EGL config");
            long ctx = eglCreateContext(display, configs.get(0), EGL_NO_CONTEXT, (IntBuffer)null);
            require(ctx != EGL_NO_CONTEXT, "EGL context");
            require(eglMakeCurrent(display, EGL_NO_SURFACE, EGL_NO_SURFACE, ctx), "make current");
        }
        GL.createCapabilities();
        System.out.println("GPU test renderer: " + glGetString(GL_RENDERER) + ", " + glGetString(GL_VERSION));
        fbo = glGenFramebuffers();
        glBindFramebuffer(GL_FRAMEBUFFER, fbo);
        color = texture(GL_RGBA8, GL_RGBA, GL_UNSIGNED_BYTE);
        depth = texture(GL_DEPTH_COMPONENT24, GL_DEPTH_COMPONENT, GL_UNSIGNED_INT);
        glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, color, 0);
        glFramebufferTexture2D(GL_FRAMEBUFFER, GL_DEPTH_ATTACHMENT, GL_TEXTURE_2D, depth, 0);
        require(glCheckFramebufferStatus(GL_FRAMEBUFFER) == GL_FRAMEBUFFER_COMPLETE, "test fbo");
    }

    // Center ray starts at (.5,.5,.5). The wall is at z=-3, or x=4 when rotated.
    static int[] render(String name, VoxelGrid.Source scene, float yaw, float day, int mode, float distance) {
        grid.scan(0, 0, 0, scene);
        glClearColor(0.4f, 0.4f, 0.4f, 1f);
        glClearDepth(distance == 0 ? 1.0 : (PROJ.m32() / distance - PROJ.m22() + 1.0) * 0.5);
        glClear(GL_COLOR_BUFFER_BIT | GL_DEPTH_BUFFER_BIT);
        glEnable(GL_DEPTH_TEST);
        glEnable(GL_CULL_FACE);
        glDisable(GL_BLEND);
        glActiveTexture(GL_TEXTURE3);
        glViewport(2, 4, W - 4, H - 8);
        glPixelStorei(GL_UNPACK_ROW_LENGTH, 11);
        glColorMask(true, false, false, true);
        renderer.draw(grid, color, depth, W, H, mode, new Matrix4f().rotationY(yaw), PROJ,
                10.5f, 8.5f, 10.5f, TURN * .5f, day);
        require(glGetError() == GL_NO_ERROR, "OpenGL error " + name);
        require(glGetInteger(GL_DRAW_FRAMEBUFFER_BINDING) == fbo && glIsEnabled(GL_DEPTH_TEST)
                && glIsEnabled(GL_CULL_FACE) && !glIsEnabled(GL_BLEND)
                && glGetInteger(GL_ACTIVE_TEXTURE) == GL_TEXTURE3
                && glGetInteger(GL_UNPACK_ROW_LENGTH) == 11, "leaked GL state");
        int[] vp = new int[4];
        glGetIntegerv(GL_VIEWPORT, vp);
        ByteBuffer mask = ByteBuffer.allocateDirect(4);
        glGetBooleanv(GL_COLOR_WRITEMASK, mask);
        require(vp[0] == 2 && vp[1] == 4 && vp[2] == W-4 && vp[3] == H-8 && mask.get(0) == 1
                && mask.get(1) == 0 && mask.get(2) == 0 && mask.get(3) == 1, "viewport/color state");
        glColorMask(true, true, true, true);
        glPixelStorei(GL_UNPACK_ROW_LENGTH, 0);
        ByteBuffer pix = ByteBuffer.allocateDirect(4);
        glReadPixels(W/2, H/2, 1, 1, GL_RGBA, GL_UNSIGNED_BYTE, pix);
        require((pix.get(3) & 255) == 255, "alpha changed");
        int[] rgb = {pix.get(0)&255, pix.get(1)&255, pix.get(2)&255};
        System.out.println(name + " " + java.util.Arrays.toString(rgb));
        return rgb;
    }

    public static void main(String[] args) throws Exception {
        Path config = Path.of(args[0], "config/radiance-rt.properties");
        require(MobileLighting.profile(config) == 192, "low default");
        Files.writeString(config, "profile=balanced\n");
        require(MobileLighting.profile(config) == 320, "balanced");
        Files.writeString(config, "profile=off\n");
        require(MobileLighting.profile(config) == 0, "off");
        require(Math.cos(MobileLighting.sunAngle(6000)) > .99 &&
                Math.cos(MobileLighting.sunAngle(18000)) < -.99, "day/night");
        init();
        for (int mode : new int[]{192, 320}) {
            System.out.println("Testing RT width " + mode);
            int[] sun = render("lit", (x,y,z) -> x==4 ? STONE : 0, TURN, 1, mode, 3.5f);
            int[] shadow = render("shade", (x,y,z) -> x==4 || (x==2 && y==2 && z==0) ? STONE : 0,
                    TURN, 1, mode, 3.5f);
            require(sun[0] > 108 && shadow[0] < 78, "sun ray did not see blocker");
            int[] lamp = render("torch", (x,y,z) -> z==-4 ? STONE : x==4 && y==0 && z==0 ? TORCH : 0,
                    0, 0, mode, 3.5f);
            int[] occluded = render("blocked torch", (x,y,z) -> z==-4 || (x==2 && y==0 && z==-2) ? STONE :
                    x==4 && y==0 && z==0 ? TORCH : 0, 0, 0, mode, 3.5f);
            require(lamp[0] > lamp[2] && lamp[0] > occluded[0] + 3, "local shadow ray");
            int[] red = render("red behind camera", (x,y,z) -> z==-4 ? IRON : z==2 ? 0x10ff0000 : 0,
                    0, 0, mode, 3.5f);
            int[] blue = render("blue behind camera", (x,y,z) -> z==-4 ? IRON : z==2 ? 0x100000ff : 0,
                    0, 0, mode, 3.5f);
            require(red[0] > red[2] + 20 && blue[2] > blue[0] + 20, "reflected ray");
            int[] entity = render("foreground", (x,y,z) -> z==-4 ? IRON : 0, 0, 1, mode, 1f);
            int[] sky = render("sky", (x,y,z) -> z==-4 ? IRON : 0, 0, 1, mode, 0f);
            require(java.util.Arrays.equals(entity, new int[]{102,102,102}) &&
                    java.util.Arrays.equals(entity, sky), "unmatched depth changed");
        }
        renderer.close();
        require(glGetError() == GL_NO_ERROR, "cleanup");
        System.out.println(checks + " checks passed");
    }
}
