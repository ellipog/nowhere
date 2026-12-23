package rig.mixin;

import net.minecraft.client.Minecraft;
import rig.Film;
import rig.Rig;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

@Mixin(Minecraft.class)
abstract class TickMixin {
    @Inject(method = "tick", at = @At("TAIL"))
    private void rig$tick(CallbackInfo ci) {
        Rig.tick((Minecraft) (Object) this);
    }

    @Inject(method = "renderFrame", at = @At("TAIL"))
    private void rig$frame(CallbackInfo ci) {
        Film.frame((Minecraft) (Object) this);
    }
}
