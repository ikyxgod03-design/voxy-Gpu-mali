// SPDX-License-Identifier: GPL-3.0-only
package id.radiancemobile.mixin;

import com.mojang.blaze3d.buffers.GpuBufferSlice;
import id.radiancemobile.MobileLighting;
import net.minecraft.class_4184;
import net.minecraft.class_761;
import net.minecraft.class_9779;
import net.minecraft.class_9922;
import org.joml.Matrix4f;
import org.joml.Vector4f;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

// Intermediary names for Fabric production. Render after world geometry, before
// the first-person hand and GUI. Trace before the depth buffer is cleared.
@Mixin(value = class_761.class, remap = false)
abstract class WorldPass {
    @Inject(method = "method_22710(Lnet/minecraft/class_9922;Lnet/minecraft/class_9779;Z"
            + "Lnet/minecraft/class_4184;Lorg/joml/Matrix4f;Lorg/joml/Matrix4f;"
            + "Lorg/joml/Matrix4f;Lcom/mojang/blaze3d/buffers/GpuBufferSlice;Lorg/joml/Vector4f;Z)V",
            at = @At("RETURN"), remap = false)
    private void radianceMobile$draw(class_9922 allocator, class_9779 ticks, boolean outline,
            class_4184 camera, Matrix4f view, Matrix4f projection, Matrix4f culling,
            GpuBufferSlice fog, Vector4f fogColor, boolean sky, CallbackInfo ci) {
        MobileLighting.render(camera, view, projection);
    }
}
