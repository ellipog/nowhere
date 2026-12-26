package rig;

import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.List;
import net.minecraft.client.Minecraft;
import net.minecraft.client.gui.components.AbstractButton;
import net.minecraft.client.gui.components.EditBox;
import net.minecraft.client.gui.components.MultiLineEditBox;
import net.minecraft.client.gui.components.events.ContainerEventHandler;
import net.minecraft.client.gui.components.events.GuiEventListener;

/** Uses what the player looks at, and types into what's on the screen. */
final class Hands {
    private static final ArrayDeque<String> KEYS = new ArrayDeque<>();
    private static int held;
    private static int until;
    private static net.minecraft.client.KeyMapping pressed;
    private static int presses;

    private Hands() {}

    /** Whether there's more to type. */
    static boolean busy() {
        return !KEYS.isEmpty();
    }

    /** Holds a key for some ticks. */
    static void hold(net.minecraft.client.KeyMapping key, int ticks) {
        key.setDown(true);
        pressed = key;
        presses = ticks;
    }

    static void tick(Minecraft mc) {
        if (presses > 0 && --presses == 0) pressed.setDown(false);
        if (held > 0 && --held == 0) mc.options.keyUse.setDown(false);
        if (KEYS.isEmpty() || --until > 0) return;
        // nobody types evenly
        until = 2 + (int) (Math.random() * 3);
        String key = KEYS.poll();
        for (GuiEventListener one : all(mc)) {
            if (one instanceof EditBox box) {
                box.setValue(box.getValue() + key);
                return;
            }
            if (one instanceof MultiLineEditBox box) {
                box.setValue(box.getValue() + key);
                return;
            }
        }
        System.out.println("[rig] there's nothing to type in");
        KEYS.clear();
    }

    static boolean run(Minecraft mc, String word, String rest) {
        switch (word) {
            case "use" -> {
                mc.options.keyUse.setDown(true);
                held = 2;
            }
            case "type" -> {
                for (char c : rest.toCharArray()) KEYS.add("" + c);
            }
            // the wheel, one notch down or up
            case "wheel" -> {
                var hands = mc.player.getInventory();
                hands.setSelectedSlot(Math.floorMod(hands.getSelectedSlot() + Integer.parseInt(rest), 9));
            }
            case "chat" -> mc.player.connection.sendChat(rest);
            case "button" -> {
                for (GuiEventListener one : all(mc)) {
                    if (one instanceof AbstractButton button && button.getMessage().getString().equalsIgnoreCase(rest)) {
                        button.onPress(null);
                        return true;
                    }
                }
                System.out.println("[rig] there's no button " + rest);
            }
            default -> {
                return false;
            }
        }
        return true;
    }

    private static List<GuiEventListener> all(Minecraft mc) {
        List<GuiEventListener> out = new ArrayList<>();
        if (mc.gui.screen() != null) add(mc.gui.screen(), out);
        return out;
    }

    private static void add(ContainerEventHandler in, List<GuiEventListener> out) {
        for (GuiEventListener one : in.children()) {
            out.add(one);
            if (one instanceof ContainerEventHandler more) add(more, out);
        }
    }
}
