package rig;

import java.util.ArrayDeque;
import java.util.Random;
import net.minecraft.client.Minecraft;
import net.minecraft.world.phys.Vec3;

/** Plays someone who isn't sure of the place: where they look, how they go, and how it shakes. With `hand mouse` it doesn't, and they play the game. */
public final class Act {
    private static final ArrayDeque<double[]> PATH = new ArrayDeque<>();
    private static final Random RANDOM = new Random(11);
    private static boolean on;
    private static boolean mouse;
    private static boolean figure;
    /** The head, and how fast it's turning. */
    private static double yaw, pitch, turning, tilting;
    /** Where it looks: a way, a place, or neither, which is where it's going. */
    private static double[] eyes, spot;
    private static double restYaw, restPitch;
    private static double quick = 1;
    private static double fear = 0.2, scared = 0.2;
    private static double breath, steps;
    private static double glanceYaw, glancePitch, glanceNext, glanceEnd;
    private static boolean sprint;
    private static boolean trace;
    private static double stuck, lastX, lastZ;
    /** How the head was left, to notice when the server turned it. */
    private static double left;

    private Act() {}

    public static boolean on() {
        return on;
    }

    public static boolean going() {
        return on && !PATH.isEmpty();
    }

    public static void start(Minecraft mc) {
        on = true;
        yaw = restYaw = left = mc.player.getYRot();
        pitch = restPitch = mc.player.getXRot();
        turning = tilting = 0;
        glanceNext = 1e9;
        Mouse.start(mc, System.nanoTime() / 1e9 % 10000.0);
    }

    // ---- for Human, who makes up their own mind

    static void fear(double much) {
        scared = much;
    }

    static void look(Vec3 at, double fast) {
        figure = false;
        eyes = null;
        spot = at == null ? null : new double[] { at.x, at.y, at.z };
        quick = fast;
    }

    static void turn(double toYaw, double toPitch, double fast) {
        figure = false;
        spot = null;
        eyes = new double[] { toYaw, toPitch };
        quick = fast;
    }

    static void go(boolean fast, java.util.List<double[]> way) {
        PATH.clear();
        PATH.addAll(way);
        sprint = fast;
        stuck = 0;
    }

    static void stop() {
        PATH.clear();
    }

    /** Follows a line of the script, and says whether it knew it. */
    public static boolean run(Minecraft mc, String word, String rest) {
        double[] n = new double[0];
        try {
            if (!rest.isEmpty()) n = java.util.Arrays.stream(rest.split(" ")).mapToDouble(Double::parseDouble).toArray();
        } catch (NumberFormatException e) {
            // a word, not numbers
        }
        switch (word) {
            case "act" -> start(mc);
            case "hand" -> mouse = rest.equals("mouse");
            case "fear" -> scared = n[0];
            case "jump" -> Hands.hold(mc.options.keyJump, 3);
            // whoever stands there in a yellow suit
            case "seek" -> {
                figure = true;
                quick = n.length > 0 ? n[0] : 1;
            }
            // says where it is and looks in every picture
            case "trace" -> trace = rest.equals("on");
            case "go", "run" -> {
                PATH.clear();
                lastX = mc.player.getX();
                lastZ = mc.player.getZ();
                for (int i = 0; i + 1 < n.length; i += 2) PATH.add(new double[] { n[i], n[i + 1] });
                sprint = word.equals("run");
                stuck = 0;
            }
            case "halt" -> {
                PATH.clear();
                for (var key : new net.minecraft.client.KeyMapping[] { mc.options.keyUp, mc.options.keyDown, mc.options.keyLeft, mc.options.keyRight, mc.options.keySprint }) key.setDown(false);
            }
            // a way to look, and how quick to turn there
            case "eyes" -> {
                figure = false;
                spot = null;
                eyes = n.length >= 2 ? new double[] { n[0], n[1] } : null;
                quick = n.length > 2 ? n[2] : 1;
            }
            // so far to the right of where it looks now
            case "look" -> {
                figure = false;
                spot = null;
                eyes = new double[] { (mouse ? Mouse.yaw() : yaw) + n[0], n[1] };
                quick = n.length > 2 ? n[2] : 1;
            }
            // so far ahead, and to the right
            case "ahead" -> {
                double a = Math.toRadians(mouse ? Mouse.yaw() : yaw), b = n.length > 1 ? n[1] : 0;
                PATH.clear();
                PATH.add(new double[] { mc.player.getX() - Math.sin(a) * n[0] - Math.cos(a) * b, mc.player.getZ() + Math.cos(a) * n[0] - Math.sin(a) * b });
                sprint = false;
                stuck = 0;
            }
            // a place to look at
            case "stare" -> {
                figure = false;
                eyes = null;
                spot = new double[] { n[0], n[1], n[2] };
                quick = n.length > 3 ? n[3] : 1;
            }
            case "glance" -> glanceNext = rest.equals("off") ? 1e9 : 0;
            case "jolt" -> {
                turning += n[0];
                tilting += n[1];
            }
            case "crouch" -> mc.options.keyShift.setDown(rest.equals("on"));
            default -> {
                return false;
            }
        }
        return true;
    }

    private static double hash(long i, int salt) {
        long h = (i * 0x9E3779B97F4A7C15L) ^ (salt * 0xBF58476D1CE4E5B9L);
        h = (h ^ (h >>> 30)) * 0x94D049BB133111EBL;
        h ^= h >>> 31;
        return (h >>> 11) / (double) (1L << 53) * 2 - 1;
    }

    /** Wanders between -1 and 1, about once a second. */
    private static double noise(double t, int salt) {
        long i = (long) Math.floor(t);
        double f = t - i, s = f * f * f * (f * (6 * f - 15) + 10);
        return hash(i, salt) * (1 - s) + hash(i + 1, salt) * s;
    }

    private static double wrap(double a) {
        return a - 360 * Math.round(a / 360);
    }

    private static double way(double dx, double dz) {
        return Math.toDegrees(Math.atan2(-dx, dz));
    }

    public static void frame(Minecraft mc, double t, double dt) {
        double turned = wrap(mc.player.getYRot() - left);
        if (Math.abs(turned) > 0.5) {
            yaw += turned;
            restYaw += turned;
            if (eyes != null) eyes[0] += turned;
            Mouse.turned(turned);
        }
        Vec3 eye = mc.player.getEyePosition();
        double x = mc.player.getX(), z = mc.player.getZ();
        if (Math.hypot(x - lastX, z - lastZ) > 3 && !PATH.isEmpty()) {
            // taken somewhere else on the way: the rest of it goes on from there
            double a = Math.toRadians(turned), cos = Math.cos(a), sin = Math.sin(a);
            for (double[] p : PATH) {
                double dx = p[0] - lastX, dz = p[1] - lastZ;
                p[0] = x + dx * cos - dz * sin;
                p[1] = z + dx * sin + dz * cos;
            }
            spot = null;
        }
        double v = Math.min(8, Math.hypot(mc.player.getDeltaMovement().x, mc.player.getDeltaMovement().z) * 20);
        fear += (scared - fear) * Math.min(1, dt * (scared > fear ? 5 : 0.35));

        while (!PATH.isEmpty() && Math.hypot(PATH.peek()[0] - x, PATH.peek()[1] - z) < (PATH.size() > 1 ? 0.6 : 0.35)) PATH.poll();
        if (!PATH.isEmpty()) {
            stuck = Math.hypot(x - lastX, z - lastZ) > 0.002 ? 0 : stuck + dt;
            if (stuck > 2.5) {
                System.out.println("[rig] stuck at " + x + " " + z + " on the way to " + PATH.peek()[0] + " " + PATH.peek()[1]);
                PATH.clear();
            }
        }
        lastX = x;
        lastZ = z;

        if (figure && mc.level != null) for (var e : mc.level.entitiesForRendering()) {
            if (e instanceof net.minecraft.world.entity.Display.ItemDisplay d && d.itemRenderState() != null && String.valueOf(d.itemRenderState().itemStack().get(net.minecraft.core.component.DataComponents.ITEM_MODEL)).endsWith("figure_head")) {
                if (spot == null) System.out.println("[rig] frame " + Film.asked() + ": sees it at " + e.getX() + " " + e.getZ());
                spot = new double[] { e.getX(), e.getY() + 1.5, e.getZ() };
            }
        }

        if (Human.on && mc.level != null) Human.think(mc, t);

        // where the eyes want to be
        double toYaw, toPitch;
        if (spot != null) {
            double dx = spot[0] - eye.x, dy = spot[1] - eye.y, dz = spot[2] - eye.z;
            toYaw = way(dx, dz);
            toPitch = -Math.toDegrees(Math.atan2(dy, Math.hypot(dx, dz)));
        } else if (eyes != null) {
            toYaw = eyes[0];
            toPitch = eyes[1];
        } else if (!PATH.isEmpty()) {
            double reach = 3.0;
            double[] at = { x, z };
            for (double[] p : PATH) {
                double d = Math.hypot(p[0] - at[0], p[1] - at[1]);
                if (d >= reach) {
                    at = new double[] { at[0] + (p[0] - at[0]) * reach / d, at[1] + (p[1] - at[1]) * reach / d };
                    break;
                }
                reach -= d;
                at = p;
            }
            toYaw = Math.hypot(at[0] - x, at[1] - z) > 0.4 ? way(at[0] - x, at[1] - z) : restYaw;
            toPitch = 6 - 5 * fear;
        } else {
            toYaw = restYaw;
            toPitch = restPitch;
        }
        restYaw = toYaw;
        restPitch = toPitch;
        if (glanceNext < 1e8 && spot == null) {
            if (t > glanceNext) {
                glanceYaw = (RANDOM.nextBoolean() ? 1 : -1) * (12 + 26 * RANDOM.nextDouble()) * (0.6 + 0.6 * fear);
                glancePitch = RANDOM.nextDouble() * 9 - 6;
                glanceEnd = t + 0.3 + 0.6 * RANDOM.nextDouble();
                glanceNext = glanceEnd + (0.7 + 2.0 * RANDOM.nextDouble()) * (1.4 - fear);
            }
            if (t < glanceEnd) {
                toYaw += glanceYaw;
                toPitch += glancePitch;
            }
        }

        if (mouse) {
            Mouse.move(mc, t, toYaw, toPitch, spot != null ? 0.8 : eyes != null ? 2.0 : 3.2, quick);
            boolean goes = !PATH.isEmpty();
            Mouse.walk(t, goes, goes ? wrap(way(PATH.peek()[0] - x, PATH.peek()[1] - z) - Mouse.yaw()) : 0, sprint);
            left = Mouse.yaw();
            if (trace) System.out.printf(java.util.Locale.ROOT, "[rig] hand %.3f %.2f %.2f %.2f %.2f %s%n", t, Mouse.yaw(), mc.player.getXRot(), x, z, (mc.options.keyUp.isDown() ? "W" : "") + (mc.options.keyLeft.isDown() ? "A" : "") + (mc.options.keyDown.isDown() ? "S" : "") + (mc.options.keyRight.isDown() ? "D" : "") + ".");
            return;
        }

        // a wrist on a mouse goes a little past where it's going, and comes back
        double w = quick * (6.5 + 4.5 * fear);
        for (int i = 0; i < 4; i++) {
            double h = dt / 4;
            turning += (w * w * wrap(toYaw - yaw) - 2 * 0.74 * w * turning) * h;
            tilting += (w * w * (toPitch - pitch) - 2 * 0.78 * w * tilting) * h;
            turning = Math.max(-900, Math.min(900, turning));
            yaw += turning * h;
            pitch += tilting * h;
        }

        // the keys that go that way with the head turned like this
        boolean go = !PATH.isEmpty();
        double off = go ? wrap(way(PATH.peek()[0] - x, PATH.peek()[1] - z) - yaw) : 0;
        mc.options.keyUp.setDown(go && Math.abs(off) < 67.5);
        mc.options.keyDown.setDown(go && Math.abs(off) > 112.5);
        mc.options.keyRight.setDown(go && off > 22.5 && off < 157.5);
        mc.options.keyLeft.setDown(go && off < -22.5 && off > -157.5);
        mc.options.keySprint.setDown(go && sprint);

        // and all that shakes: the arm, the breath, the steps
        breath += dt * (0.27 + 0.4 * fear);
        steps += dt * v / (v > 5 ? 1.55 : 1.05);
        double arm = 0.7 + 1.5 * fear, step = v * (v > 5 ? 0.24 : 0.09), tremble = 0.03 + 0.2 * fear * fear;
        double outYaw = yaw + arm * noise(t * 0.8, 1) + 0.4 * arm * noise(t * 2.7, 2) + tremble * noise(t * 13, 3) + 0.7 * step * Math.sin(Math.PI * steps);
        double outPitch = pitch + 0.8 * arm * noise(t * 0.7, 4) + 0.35 * arm * noise(t * 3.1, 5) + tremble * noise(t * 12, 6)
            + (0.25 + 0.9 * fear) * Math.sin(2 * Math.PI * breath) + step * (Math.abs(Math.sin(Math.PI * steps)) - 0.6);
        left = outYaw;
        mc.player.setYRot((float) outYaw);
        mc.player.setXRot((float) Math.max(-89, Math.min(89, outPitch)));
        if (trace && mc.level != null) for (var e : mc.level.entitiesForRendering())
            if (e instanceof net.minecraft.world.entity.LivingEntity l && l != mc.player && l.distanceTo(mc.player) < 120)
                System.out.printf(java.util.Locale.ROOT, "[rig] figure %d at %.2f %.2f %.2f yaw %.1f head %.1f body %.1f%n", l.getId(), l.getX(), l.getY(), l.getZ(), l.getYRot(), l.yHeadRot, l.yBodyRot);
        if (trace) System.out.printf(java.util.Locale.ROOT, "[rig] at %.3f %.3f %.3f looks %.2f %.2f, wants %.1f %.1f%n", eye.x, eye.y, eye.z, outYaw, outPitch, toYaw, toPitch);
    }
}
