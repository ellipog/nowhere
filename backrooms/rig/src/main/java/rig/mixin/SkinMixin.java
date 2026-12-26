package rig.mixin;

import net.minecraft.client.player.AbstractClientPlayer;
import net.minecraft.world.entity.player.PlayerSkin;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfoReturnable;
import rig.Suit;

@Mixin(AbstractClientPlayer.class)
abstract class SkinMixin {
    @Inject(method = "getSkin", at = @At("RETURN"), cancellable = true)
    private void rig$skin(CallbackInfoReturnable<PlayerSkin> ci) {
        ci.setReturnValue(Suit.over(ci.getReturnValue()));
    }
}
