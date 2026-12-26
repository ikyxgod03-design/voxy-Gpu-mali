// SPDX-License-Identifier: GPL-3.0-only
package id.radiancemobile;

import java.io.IOException;
import java.lang.ref.WeakReference;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardOpenOption;
import java.util.Locale;
import java.util.Properties;
import net.minecraft.*;
import org.joml.Matrix4f;

/** Fabric production names for 1.21.11. All client world access is on the render thread. */
public final class MobileLighting {
    private static final System.Logger LOG = System.getLogger("RadianceMobileRT");
    private static final VoxelGrid GRID = new VoxelGrid();
    private static final class_2338.class_2339 CURSOR = new class_2338.class_2339();
    private static WeakReference<class_638> previous = new WeakReference<>(null);
    private static long nextUpdate;
    private static boolean disabled;
    private static TraceRenderer renderer;
    private static int width;
    private MobileLighting() {}

    static int profile(Path config) {
        var settings = new Properties();
        try {
            if (Files.notExists(config)) {
                Files.createDirectories(config.getParent());
                Files.writeString(config, "# low / balanced / off. Restart the game after editing.\nprofile=low\n",
                        StandardOpenOption.CREATE_NEW);
            }
            try (var input = Files.newBufferedReader(config)) {
                settings.load(input);
            }
        } catch (IOException | IllegalArgumentException | SecurityException ex) {
            LOG.log(System.Logger.Level.WARNING, "[RadianceRT] Defaulting to low", ex);
        }
        return switch (settings.getProperty("profile", "").strip().toLowerCase(Locale.ROOT)) {
            case "off" -> 0;
            case "balanced" -> 320;
            default -> 192;
        };
    }

    private static int sample(class_1922 world, int x, int y, int z) {
        CURSOR.method_10103(x, y, z);
        class_2680 block = world.method_8320(CURSOR);
        boolean solid = block.method_26216();
        int light = block.method_26213();
        if (!solid && light == 0) return 0;
        int tint = block.method_26205(world, CURSOR).field_16011;
        String key = block.method_26204().method_63499();
        return VoxelGrid.pack(solid, light, tint, key);
    }

    // Vanilla day angle. Keep positions relative to the grid to avoid far-world jitter.
    static float sunAngle(long time) {
        double phase = Math.floorMod(time - 6000L, 24000L) / 24000.0;
        return (float)((phase * 2.0 + .5 - .5 * Math.cos(Math.PI * phase)) * Math.PI * 2.0 / 3.0);
    }

    public static void render(class_4184 camera, Matrix4f view, Matrix4f projection) {
        if (disabled) return;
        try {
            class_310 client = class_310.method_1551();
            class_638 world = client.field_1687;
            if (world == null) return;
            var target = client.method_1522();
            if (target.field_1481 < 1 || target.field_1482 < 1) return;
            if (!(target.method_30277() instanceof class_10868 color)
                    || !(target.method_30278() instanceof class_10868 depth)) {
                disabled = true;
                LOG.log(System.Logger.Level.WARNING, "[RadianceRT] OpenGL color and depth textures required");
                return;
            }
            boolean first = renderer == null;
            if (first) {
                width = profile(client.field_1697.toPath().resolve("config/radiance-rt.properties"));
                if (width == 0) { disabled = true; return; }
                renderer = new TraceRenderer();
            }
            var pos = camera.method_71156();
            int x = (int)Math.floor(pos.field_1352), y = (int)Math.floor(pos.field_1351);
            int z = (int)Math.floor(pos.field_1350);
            long now = System.nanoTime();
            if (previous.get() != world || now - nextUpdate >= 0 ||
                    Math.abs(x - GRID.x0 - VoxelGrid.W / 2) > 1 ||
                    Math.abs(y - GRID.y0 - VoxelGrid.H / 2) > 1 ||
                    Math.abs(z - GRID.z0 - VoxelGrid.D / 2) > 1) {
                GRID.scan(x, y, z, (i, j, k) -> sample(world, i, j, k));
                previous = new WeakReference<>(world);
                nextUpdate = now + (width == 192 ? 180_000_000L : 100_000_000L);
            }
            float angle = sunAngle(world.method_8532());
            float daylight = world.method_27983() == class_1937.field_25179
                    ? Math.max(0f, Math.min(1f, (float)Math.cos(angle) * 5f)) * (1f - world.method_8430(1f))
                    : 0f;
            renderer.draw(GRID, color.method_68427(), depth.method_68427(), target.field_1481, target.field_1482,
                    width, view, projection, (float)(pos.field_1352 - GRID.x0), (float)(pos.field_1351 - GRID.y0),
                    (float)(pos.field_1350 - GRID.z0), angle, daylight);
            if (first) LOG.log(System.Logger.Level.INFO, "[RadianceRT] Voxel rays active, width " + width);
        } catch (RuntimeException | LinkageError ex) {
            disabled = true;
            LOG.log(System.Logger.Level.ERROR, "[RadianceRT] Disabled until restart", ex);
        }
    }
}
