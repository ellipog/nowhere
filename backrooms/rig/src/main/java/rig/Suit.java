package rig;

import java.util.Optional;
import net.minecraft.core.ClientAsset;
import net.minecraft.resources.Identifier;
import net.minecraft.world.entity.player.PlayerModelType;
import net.minecraft.world.entity.player.PlayerSkin;

/** What the one who plays looks like: on their own hand, and in mirrors and water. */
public final class Suit {
    private static final PlayerSkin.Patch COAT = patch("rig:entity/skin", PlayerModelType.SLIM);

    /** Whether they have a skin of their own on. */
    static boolean on;

    private Suit() {}

    private static PlayerSkin.Patch patch(String texture, PlayerModelType model) {
        return PlayerSkin.Patch.create(Optional.of(new ClientAsset.ResourceTexture(Identifier.parse(texture))), Optional.empty(), Optional.empty(), Optional.of(model));
    }

    public static PlayerSkin over(PlayerSkin skin) {
        return on ? skin.with(COAT) : skin;
    }
}
