// SPDX-License-Identifier: GPL-3.0-only
package id.radiancemobile;

import java.nio.ByteBuffer;
import java.util.Arrays;

/** A compact volume centered on the camera. Alpha packs flags and light level. */
final class VoxelGrid {
    static final int W = 20, H = 16, D = 20;
    static final int SOLID = 16, MIRROR = 32;
    static final int MAX_LIGHTS = 4;
    final ByteBuffer data = ByteBuffer.allocateDirect(W * H * D * 4);
    final float[] lights = new float[MAX_LIGHTS * 4];
    private final float[] scores = new float[MAX_LIGHTS];
    int x0, y0, z0;
    int revision;

    @FunctionalInterface
    interface Source {
        int material(int x, int y, int z);
    }

    void scan(int x, int y, int z, Source world) {
        x0 = x - W / 2;
        y0 = y - H / 2;
        z0 = z - D / 2;
        data.clear();
        Arrays.fill(lights, 0);
        Arrays.fill(scores, 0);
        for (int k = 0; k < D; k++) {
            for (int j = 0; j < H; j++) {
                for (int i = 0; i < W; i++) {
                    int packed = world.material(x0 + i, y0 + j, z0 + k);
                    int flags = packed >>> 24;
                    data.put((byte)(packed >>> 16)).put((byte)(packed >>> 8))
                        .put((byte)packed).put((byte)flags);
                    if ((flags & 15) > 0) selectLight(i, j, k, flags & 15);
                }
            }
        }
        data.flip();
        revision++;
    }

    private void selectLight(int x, int y, int z, int light) {
        int dx = x - W / 2, dy = y - H / 2, dz = z - D / 2;
        float score = light * light / (4f + dx * dx + dy * dy + dz * dz);
        int slot = 0;
        for (int i = 1; i < MAX_LIGHTS; i++) if (scores[i] < scores[slot]) slot = i;
        if (score <= scores[slot]) return;
        scores[slot] = score;
        lights[4 * slot] = x + .5f;
        lights[4 * slot + 1] = y + .5f;
        lights[4 * slot + 2] = z + .5f;
        lights[4 * slot + 3] = light / 15f;
    }

    static boolean polished(String key) {
        return switch (key) {
            case "block.minecraft.iron_block", "block.minecraft.gold_block",
                 "block.minecraft.copper_block", "block.minecraft.diamond_block",
                 "block.minecraft.emerald_block", "block.minecraft.polished_blackstone",
                 "block.minecraft.obsidian", "block.minecraft.packed_ice",
                 "block.minecraft.blue_ice", "block.minecraft.netherite_block" -> true;
            default -> false;
        };
    }

    static int pack(boolean solid, int light, int rgb, String key) {
        if (!solid && light == 0) return 0;
        int flags = (solid ? SOLID : 0) | (light & 15);
        if (solid && polished(key)) flags |= MIRROR;
        if (light > 0) {
            if (key.contains("soul_")) rgb = 0x58eaff;
            else if (key.contains("redstone_torch")) rgb = 0xff3020;
            else if (key.contains("sea_lantern")) rgb = 0x96ffef;
            else if (key.contains("end_rod")) rgb = 0xf5e9ff;
            else rgb = 0xffaa49;
        }
        return (flags << 24) | (rgb & 0xffffff);
    }
}
