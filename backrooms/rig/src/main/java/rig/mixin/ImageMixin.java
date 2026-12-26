package rig.mixin;

import net.minecraft.client.Minecraft;
import net.minecraft.client.entity.ClientMannequin;
import net.minecraft.world.entity.decoration.Mannequin;
import net.minecraft.world.entity.player.PlayerSkin;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfoReturnable;
import rig.Suit;

/** The image of the one who plays, in a mirror or in water, has their skin on too. */
@Mixin(ClientMannequin.class)
abstract class ImageMixin {
    @Inject(method = "getSkin", at = @At("RETURN"), cancellable = true)
    private void rig$skin(CallbackInfoReturnable<PlayerSkin> ci) {
        var me = Minecraft.getInstance().player;
        if (me == null) return;
        var of = ((Mannequin) (Object) this).getProfile().partialProfile();
        if (me.getUUID().equals(of.id())) ci.setReturnValue(Suit.over(ci.getReturnValue()));
    }
}
