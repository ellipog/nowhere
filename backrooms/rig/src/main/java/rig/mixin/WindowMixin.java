package rig.mixin;

import com.mojang.blaze3d.platform.Window;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

/** Keeps the window off the screen with -Phidden. The game draws all the same. */
@Mixin(Window.class)
abstract class WindowMixin {
    @Inject(method = "show", at = @At("HEAD"), cancellable = true)
    private void rig$show(CallbackInfo ci) {
        if (Boolean.getBoolean("rig.hidden")) ci.cancel();
    }
}
