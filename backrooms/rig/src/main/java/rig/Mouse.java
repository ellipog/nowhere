package rig;

import java.util.ArrayList;
import java.util.List;
import java.util.Random;
import net.minecraft.client.KeyMapping;
import net.minecraft.client.Minecraft;

/**
 * A hand on a mouse and one on the keys. The mouse goes in strokes: a fast one that ends a bit short or a bit far, then smaller ones that make
 * up for it. It's lifted on the way around, moves in whole counts, and lies still in between.
 */
final class Mouse {
    /** Degrees a count of the mouse turns, at the game's usual sensitivity. */
    private static final double COUNT = 0.15;
    /** The furthest one stroke goes before the mouse is at the edge of its pad. */
    private static final double PAD = 105;

    private record Stroke(double start, double time, double yaw, double pitch, double bend) {
        /** How much of it is done: soon fast, and slow at its end. */
        double done(double t) {
            double u = Math.pow(Math.max(0, Math.min(1, (t - start) / time)), 0.82);
            return u * u * u * (u * (6 * u - 15) + 10);
        }
    }

    private static final class Key {
        final KeyMapping key;
        boolean wanted;
        double due;

        Key(KeyMapping key) {
            this.key = key;
        }

        /** A finger takes a moment, and never only brushes a key. */
        void want(boolean down, double t) {
            if (down != wanted) {
                wanted = down;
                due = Math.max(due, t + 0.02 + 0.05 * RANDOM.nextDouble());
            }
            if (t >= due && key.isDown() != wanted) {
                key.setDown(wanted);
                due = t + 0.08 + 0.05 * RANDOM.nextDouble();
            }
        }
    }

    private static final Random RANDOM = new Random();
    private static final List<Stroke> STROKES = new ArrayList<>();
    private static List<Key> keys;
    /** Where the hand has brought it, and where the counts have. */
    private static double handYaw, handPitch, yaw, pitch;
    private static double wasYaw, wasPitch, next;
    private static double offYaw, offPitch, nudge;
    private static boolean right, left;

    private Mouse() {}

    static void start(Minecraft mc, double t) {
        handYaw = yaw = wasYaw = mc.player.getYRot();
        handPitch = pitch = wasPitch = mc.player.getXRot();
        STROKES.clear();
        next = t;
        nudge = t + 2;
        offYaw = offPitch = 0;
        var o = mc.options;
        keys = List.of(new Key(o.keyUp), new Key(o.keyDown), new Key(o.keyLeft), new Key(o.keyRight), new Key(o.keySprint));
    }

    /** The server turned them. */
    static void turned(double by) {
        handYaw += by;
        yaw += by;
        wasYaw += by;
    }

    private static double some(double least, double most) {
        return least + (most - least) * RANDOM.nextDouble();
    }

    private static double wrap(double a) {
        return a - 360 * Math.round(a / 360);
    }

    /** Has it go where someone wants to look. `near` is how close is close enough, in degrees, and `quick` how much of a hurry they're in. */
    static void move(Minecraft mc, double t, double toYaw, double toPitch, double near, double quick) {
        if (Math.abs(wrap(toYaw - wasYaw)) + Math.abs(toPitch - wasPitch) > 7) {
            // something new to look at, which takes a moment to notice
            next = Math.max(next, t + some(0.13, 0.27) / Math.sqrt(quick));
            offYaw = offPitch = 0;
        }
        wasYaw = toYaw;
        wasPitch = toPitch;
        if (near > 1.5 && t > nudge) {
            // nobody holds it dead on for long
            offYaw = RANDOM.nextGaussian() * near * 0.9;
            offPitch = RANDOM.nextGaussian() * near * 0.45;
            nudge = t + some(0.9, 3.4);
        }
        double aimYaw = toYaw + (near > 1.5 ? offYaw : 0), aimPitch = toPitch + (near > 1.5 ? offPitch : 0);

        // where it is once all that's begun is done
        double endYaw = handYaw, endPitch = handPitch;
        for (Stroke s : STROKES) {
            endYaw += s.yaw;
            endPitch += s.pitch;
        }
        double dy = wrap(aimYaw - endYaw), dp = aimPitch - endPitch, far = Math.hypot(dy, dp);
        if (t >= next && far > near) {
            boolean lifts = far > PAD * 1.1;
            double part = lifts ? some(0.72, 1) * PAD / far : far > 9 ? some(0.88, 1.05) : some(0.85, 1.08);
            double time = (0.10 + 0.052 * Math.log(1 + far * part / 0.9) / Math.log(2)) * some(0.9, 1.25) / quick;
            // a wrist turns about its joint, so a long stroke bends, and up and down is less sure than across
            double bend = far * part * some(-0.015, 0.05);
            STROKES.add(new Stroke(t, time, dy * part, dp * part * some(0.9, 1.08), bend));
            next = t + time * some(0.8, 1.0) + (lifts ? some(0.07, 0.13) : some(0.04, 0.16));
        }

        double restYaw = 0, restPitch = 0;
        for (Stroke s : STROKES) {
            double done = s.done(t);
            restYaw += s.yaw * done;
            restPitch += s.pitch * done + s.bend * Math.sin(Math.PI * done);
        }
        double wantYaw = handYaw + restYaw, wantPitch = handPitch + restPitch;
        for (var i = STROKES.iterator(); i.hasNext();) {
            Stroke s = i.next();
            if (t >= s.start + s.time) {
                handYaw += s.yaw;
                handPitch += s.pitch;
                i.remove();
            }
        }
        yaw += COUNT * Math.round((wantYaw - yaw) / COUNT);
        pitch = Math.max(-90, Math.min(90, pitch + COUNT * Math.round((wantPitch - pitch) / COUNT)));
        mc.player.setYRot((float) yaw);
        mc.player.setXRot((float) pitch);
    }

    static double yaw() {
        return yaw;
    }

    /** The keys that go some way from where the head is turned, in degrees to the right. */
    static void walk(double t, boolean go, double off, boolean sprint) {
        // ahead is enough for most of it, as the mouse steers
        right = go && (right ? off > 14 : off > 27) && off < 160;
        left = go && (left ? off < -14 : off < -27) && off > -160;
        keys.get(0).want(go && Math.abs(off) < 65, t);
        keys.get(1).want(go && Math.abs(off) > 115, t);
        keys.get(2).want(left, t);
        keys.get(3).want(right, t);
        keys.get(4).want(go && sprint, t);
    }
}
