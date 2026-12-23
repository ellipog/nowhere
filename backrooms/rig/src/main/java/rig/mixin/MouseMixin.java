package rig.mixin;

import net.minecraft.client.MouseHandler;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

/** Leaves the mouse alone with -Phidden. A window off the screen counts as focused, so the game would capture it in every world. */
@Mixin(MouseHandler.class)
abstract class MouseMixin {
    @Inject(method = "grabMouse", at = @At("HEAD"), cancellable = true)
    private void rig$grab(CallbackInfo ci) {
        if (Boolean.getBoolean("rig.hidden")) ci.cancel();
    }
}
