package rig;

import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.List;
import java.util.Random;
import net.minecraft.client.Minecraft;
import net.minecraft.core.component.DataComponents;
import net.minecraft.world.entity.Display;
import net.minecraft.world.entity.player.Player;
import net.minecraft.world.level.ClipContext;
import net.minecraft.world.phys.HitResult;
import net.minecraft.world.phys.Vec3;

/**
 * Someone who makes up their own mind, with what `Act` and `Mouse` have for hands. They stroll along with a friend, look at things, and only
 * know of the Stitcher once it has been in their sight for a moment. Then they stare, back off and run. Nothing of it is the same twice.
 *
 * `human on NAME` starts it, with a friend's name or none. `about x z x z` are the places they'd like to go to, one after another, and
 * `away x z x z` is where they'd run. `nerve 0.3` is how soon they do, from 0 to 1, and `human off` ends it.
 */
final class Human {
    private enum Mood { STROLLS, NOTICES, STARES, BACKS, RUNS, HIDES }

    private static final Random RANDOM = new Random();
    private static final ArrayDeque<double[]> ABOUT = new ArrayDeque<>();
    private static final List<double[]> AWAY = new ArrayList<>();
    static boolean on;
    private static String friend = "";
    private static double nerve = 0.5;
    private static Mood mood;
    /** When it does something else, when it looks at something else, and since when it could see the thing. */
    private static double until, looksUntil, seen, lost;
    private static double pauseUntil, pauseNext, backNext, backUntil, keyUntil;
    /** Where it last knew it to be. */
    private static Vec3 threat;
    private static boolean atFriend;
    private static boolean watches, blind;
    private static Vec3 gaze, down;
    private static double gone, flinch, wall;
    /** How far to which side of the friend they like to walk. */
    private static double beside, behind;

    private Human() {}

    private static double some(double least, double most) {
        return least + (most - least) * RANDOM.nextDouble();
    }

    static boolean run(Minecraft mc, String word, String rest) {
        switch (word) {
            case "human" -> {
                String[] to = rest.split(" ");
                on = to[0].equals("on");
                friend = to.length > 1 ? to[1] : "";
                mood = Mood.STROLLS;
                threat = null;
                seen = lost = until = looksUntil = pauseUntil = backNext = backUntil = gone = flinch = 0;
                ABOUT.clear();
                AWAY.clear();
                pauseNext = now() + some(2, 6);
                beside = (RANDOM.nextBoolean() ? 1 : -1) * some(0.8, 1.7);
                behind = some(-0.4, 1.8);
            }
            case "about" -> fill(ABOUT, rest);
            case "away" -> {
                AWAY.clear();
                fill(AWAY, rest);
            }
            case "nerve" -> nerve = Double.parseDouble(rest);
            // stays and looks for as long as it has their friend
            case "watches" -> watches = rest.equals("on");
            // doesn't notice a thing
            case "blind" -> blind = rest.equals("on");
            // what they look at once they've been everywhere
            case "gaze" -> {
                String[] n = rest.split(" ");
                gaze = n.length < 3 ? null : new Vec3(Double.parseDouble(n[0]), Double.parseDouble(n[1]), Double.parseDouble(n[2]));
            }
            default -> {
                return false;
            }
        }
        return true;
    }

    private static void fill(java.util.Collection<double[]> to, String rest) {
        String[] n = rest.split(" ");
        for (int i = 0; i + 1 < n.length; i += 2) to.add(new double[] { Double.parseDouble(n[i]), Double.parseDouble(n[i + 1]) });
    }

    private static double now() {
        return System.nanoTime() / 1e9 % 10000.0;
    }

    /** Where the Stitcher's face is, if there's one. */
    private static Vec3 face(Minecraft mc) {
        for (var e : mc.level.entitiesForRendering()) {
            if (e instanceof Display.ItemDisplay d && d.itemRenderState() != null && d.renderState() != null
                && String.valueOf(d.itemRenderState().itemStack().get(DataComponents.ITEM_MODEL)).endsWith("stitcher_neck")) {
                var by = d.renderState().transformation().get(1).translation();
                return d.position().add(by.x(), by.y(), by.z());
            }
        }
        return null;
    }

    private static Player other(Minecraft mc) {
        for (Player p : mc.level.players()) if (p != mc.player && p.getName().getString().equals(friend)) return p;
        return null;
    }

    /** Whether they could see something: it's in the picture and nothing is in the way. */
    private static boolean sees(Minecraft mc, Vec3 at, double wide) {
        Vec3 eye = mc.player.getEyePosition(), to = at.subtract(eye);
        if (to.length() > 26 || to.normalize().dot(mc.player.getViewVector(1)) < Math.cos(Math.toRadians(wide))) return false;
        return mc.level.clip(new ClipContext(eye, at, ClipContext.Block.COLLIDER, ClipContext.Fluid.NONE, mc.player)).getType() == HitResult.Type.MISS;
    }

    /** How far one sees that way. */
    private static double open(Minecraft mc, double yaw) {
        Vec3 eye = mc.player.getEyePosition();
        double a = Math.toRadians(yaw);
        Vec3 to = eye.add(-Math.sin(a) * 14, 0, Math.cos(a) * 14);
        return mc.level.clip(new ClipContext(eye, to, ClipContext.Block.COLLIDER, ClipContext.Fluid.NONE, mc.player)).getLocation().distanceTo(eye);
    }

    /** Some way about like this one, but nobody looks at a wall right before them when there's a room to look at. */
    private static double worth(Minecraft mc, double yaw, double wide) {
        double best = yaw, most = -1e9;
        for (int i = 0; i < 16; i++) {
            // all around if need be, but rather not
            double off = i < 8 ? RANDOM.nextGaussian() * wide : some(-180, 180), way = yaw + off;
            double much = 1.6 * Math.min(open(mc, way), 7) + some(0, 3) - Math.abs(off) * 0.022;
            if (much > most) {
                most = much;
                best = way;
            }
        }
        return best;
    }

    private static final int REACH = 26;

    /** Whether somebody fits in a block of the floor. */
    private static boolean free(Minecraft mc, int x, int y, int z) {
        for (int up = 0; up < 2; up++) {
            var at = new net.minecraft.core.BlockPos(x, y + up, z);
            if (!mc.level.getBlockState(at).getCollisionShape(mc.level, at).isEmpty()) return false;
        }
        return true;
    }

    /**
     * A way over the floor that one can walk: to a place, or with none to wherever is best to be from `from`. It only turns where it has to, and
     * a little off the middle, as nobody walks from block to block.
     */
    private static List<double[]> route(Minecraft mc, Vec3 me, double[] to, Vec3 from) {
        int wide = 2 * REACH + 1, x0 = (int) Math.floor(me.x) - REACH, z0 = (int) Math.floor(me.z) - REACH, y = (int) Math.floor(me.y + 0.01);
        int[] back = new int[wide * wide], far = new int[wide * wide];
        java.util.Arrays.fill(far, -1);
        ArrayDeque<Integer> next = new ArrayDeque<>();
        int start = REACH * wide + REACH, goal = start;
        far[start] = 0;
        next.add(start);
        double best = -1e9;
        while (!next.isEmpty()) {
            int c = next.poll(), cx = c % wide, cz = c / wide;
            double wx = x0 + cx + 0.5, wz = z0 + cz + 0.5, much;
            if (to != null) {
                much = -Math.hypot(wx - to[0], wz - to[1]);
            } else {
                Vec3 at = new Vec3(wx, me.y + 1.6, wz);
                double off = Math.hypot(wx - from.x, wz - from.z);
                much = far[c] < 7 || far[c] > 22 ? -1e6 : off * 0.6 - far[c] * 0.25 + some(0, 2)
                    + (off > 6 && mc.level.clip(new ClipContext(at, from, ClipContext.Block.COLLIDER, ClipContext.Fluid.NONE, mc.player)).getType() != HitResult.Type.MISS ? 6 : 0);
            }
            if (much > best) {
                best = much;
                goal = c;
            }
            for (int[] by : new int[][] { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) {
                int nx = cx + by[0], nz = cz + by[1], n = nz * wide + nx;
                if (nx < 0 || nz < 0 || nx >= wide || nz >= wide || far[n] >= 0 || !free(mc, x0 + nx, y, z0 + nz)) continue;
                // not right past it
                if (from != null && Math.hypot(x0 + nx + 0.5 - from.x, z0 + nz + 0.5 - from.z) < 2.6) continue;
                far[n] = far[c] + 1;
                back[n] = c;
                next.add(n);
            }
        }
        ArrayDeque<double[]> all = new ArrayDeque<>();
        for (int c = goal; c != start; c = back[c]) all.addFirst(new double[] { x0 + c % wide + 0.5, z0 + c / wide + 0.5 });
        List<double[]> out = new ArrayList<>();
        double[] last = { me.x, me.z }, before = null;
        for (double[] p : all) {
            if (before != null && !straight(mc, y, last, p)) {
                out.add(before);
                last = before;
            }
            before = p;
        }
        if (before != null) out.add(before);
        for (int i = 0; i < out.size(); i++) out.set(i, new double[] { out.get(i)[0] + some(-0.16, 0.16), out.get(i)[1] + some(-0.16, 0.16) });
        return out;
    }

    /** Whether one can walk straight from a place to another, as wide as people are. */
    private static boolean straight(Minecraft mc, int y, double[] a, double[] b) {
        double long_ = Math.hypot(b[0] - a[0], b[1] - a[1]);
        for (double d = 0; d <= long_; d += 0.25) {
            double x = a[0] + (b[0] - a[0]) * d / long_, z = a[1] + (b[1] - a[1]) * d / long_;
            for (int i = -1; i <= 1; i += 2) for (int k = -1; k <= 1; k += 2) if (!free(mc, (int) Math.floor(x + 0.42 * i), y, (int) Math.floor(z + 0.42 * k))) return false;
        }
        return true;
    }

    /** What they do in this moment. */
    static void think(Minecraft mc, double t) {
        Vec3 me = mc.player.position();
        Vec3 face = face(mc);
        Player with = other(mc);
        boolean visible = face != null && sees(mc, face, 44);
        if (visible) {
            // what's far off or at the edge of the picture takes longer to make out
            double off = face.subtract(mc.player.getEyePosition()).length();
            if (seen == 0) seen = t + some(0.12, 0.3) + off * some(0.01, 0.035);
            lost = t;
        } else if (t - lost > 0.4) {
            seen = 0;
        }
        boolean knows = visible && seen > 0 && t > seen && !blind;
        if (knows) threat = face;
        double near = threat == null ? 99 : threat.distanceTo(me);
        if (keyUntil > 0 && t > keyUntil) {
            mc.options.keyShift.setDown(false);
            keyUntil = 0;
        }

        switch (mood) {
            case STROLLS -> {
                Act.fear(0.12);
                if (knows) {
                    mood = Mood.NOTICES;
                    // the head's there before they know what it is
                    until = t + some(0.35, 0.9) * (1.4 - nerve);
                    Act.look(threat, 1.15);
                    return;
                }
                stroll(mc, t, me, with);
            }
            case NOTICES -> {
                Act.stop();
                Act.fear(0.45);
                Act.look(threat, 1.3);
                if (t > until) {
                    mood = Mood.STARES;
                    until = t + some(0.5, 1.8) * (1.5 - nerve);
                }
            }
            case STARES -> {
                if (watches) {
                    watch(mc, t, me, with);
                    return;
                }
                Act.fear(0.75);
                if (with != null && near > 4 && RANDOM.nextDouble() < 0.004) looksUntil = t + some(0.3, 0.6);
                // did you see that too
                Act.look(t < looksUntil && with != null ? with.getEyePosition() : threat, 1.5);
                if (t > until || near < 3.2) {
                    mood = near < 3.2 || RANDOM.nextDouble() < nerve ? Mood.RUNS : Mood.BACKS;
                    until = t + some(0.8, 2.2);
                    begin(mc, t, me);
                }
            }
            case BACKS -> {
                Act.fear(0.85);
                Act.look(threat, 1.2);
                if (t > until || near < 4 || (knows && near < 5.5 && RANDOM.nextDouble() < 0.02)) {
                    mood = Mood.RUNS;
                    begin(mc, t, me);
                }
            }
            case RUNS -> {
                Act.fear(1);
                if (t > backNext && t > backUntil) {
                    backUntil = t + some(0.28, 0.6);
                    backNext = backUntil + some(0.9, 2.6);
                }
                // a look over the shoulder, which makes them run less straight
                Act.look(t < backUntil && threat != null ? threat : null, 1.7);
                if (!Act.going()) {
                    mood = Mood.HIDES;
                    until = t + some(1.0, 2.0);
                }
            }
            case HIDES -> {
                Act.fear(0.9);
                if (knows && near < 9) {
                    mood = Mood.RUNS;
                    begin(mc, t, me);
                } else if (t > looksUntil) {
                    looksUntil = t + some(0.35, 1.5);
                    Vec3 from = threat == null ? me.add(mc.player.getViewVector(1)) : threat;
                    double way = Math.toDegrees(Math.atan2(-(from.x - me.x), from.z - me.z));
                    Act.turn(worth(mc, way, 40), some(-9, 9), 1.5);
                }
            }
        }
    }

    /** Too scared to do anything while it has their friend. They only run once that's over and it has looked at them for a moment. */
    private static void watch(Minecraft mc, double t, Vec3 me, Player with) {
        Act.fear(gone == 0 ? 0.8 : 1);
        boolean away = with == null || with.distanceTo(mc.player) > 30;
        if (gone == 0 && away) gone = t + some(1.0, 1.5);
        if (t > flinch) {
            // half a step back, without looking where
            flinch = t + some(1.3, 2.8);
            Vec3 to = AWAY.isEmpty() ? me.add(me.subtract(threat)) : new Vec3(AWAY.get(0)[0], me.y, AWAY.get(0)[1]);
            Vec3 off = to.subtract(me).multiply(1, 0, 1).normalize().scale(some(0.4, 0.8));
            Act.go(false, List.of(new double[] { me.x + off.x, me.z + off.z }));
        }
        // eyes that can't stay on it all the time
        if (t > looksUntil + 1.4 && RANDOM.nextDouble() < 0.012) {
            looksUntil = t + some(0.18, 0.4);
            down = new Vec3(some(-1.6, 1.6), some(-1.8, -0.6), some(-1.6, 1.6));
        }
        Act.look(t < looksUntil && down != null ? threat.add(down) : threat, 1.6);
        if (gone != 0 && t > gone) {
            mood = Mood.RUNS;
            begin(mc, t, me);
        }
    }

    private static void stroll(Minecraft mc, double t, Vec3 me, Player with) {
        if (t > pauseNext) {
            pauseUntil = t + some(0.5, 2.4);
            pauseNext = pauseUntil + some(3, 9);
            Act.stop();
            if (with != null && with.distanceTo(mc.player) < 4 && RANDOM.nextDouble() < 0.22) {
                // hey
                mc.options.keyShift.setDown(true);
                keyUntil = t + some(0.12, 0.25);
            }
        }
        if (with != null && with.distanceTo(mc.player) < 1.7) {
            // too close, so they step around
            Vec3 off = me.subtract(with.position()).multiply(1, 0, 1).normalize();
            Act.go(false, List.of(new double[] { me.x + off.x * 1.3 - off.z * some(-0.9, 0.9), me.z + off.z * 1.3 + off.x * some(-0.9, 0.9) }));
        } else if (t > pauseUntil && !Act.going()) {
            boolean leads = with == null || !ABOUT.isEmpty();
            if (leads && !ABOUT.isEmpty()) {
                double[] to = ABOUT.poll();
                Act.go(false, route(mc, me, new double[] { to[0] + some(-0.5, 0.5), to[1] + some(-0.5, 0.5) }, null));
            } else if (with != null && with.distanceTo(mc.player) > some(2.4, 4.0)) {
                double a = Math.toRadians(with.getYRot());
                double x = with.getX() + Math.sin(a) * behind - Math.cos(a) * beside, z = with.getZ() - Math.cos(a) * behind - Math.sin(a) * beside;
                Act.go(with.distanceTo(mc.player) > 8, route(mc, me, new double[] { x, z }, null));
            }
        }
        if (open(mc, mc.player.getYRot()) > 1.8) {
            wall = t;
        } else if (t > wall + 0.6) {
            // nothing to see there
            wall = t + 0.8;
            atFriend = false;
            Act.turn(worth(mc, mc.player.getYRot(), 60), some(-10, 8), 1.0);
            looksUntil = t + some(0.9, 1.8);
            return;
        }
        if (t < looksUntil) {
            if (atFriend && with != null) Act.look(with.getEyePosition().subtract(0, 0.15, 0), 0.9);
            return;
        }
        double what = RANDOM.nextDouble();
        if (gaze != null && ABOUT.isEmpty() && !Act.going() && what < 0.8) {
            // something about that is odd
            atFriend = false;
            Act.look(gaze.add(some(-0.5, 0.5), some(-0.35, 0.35), some(-0.5, 0.5)), 0.8);
            looksUntil = t + some(0.7, 1.9);
            return;
        }
        atFriend = with != null && what < 0.24 && with.distanceTo(mc.player) < 12;
        if (atFriend) {
            looksUntil = t + some(0.5, 1.7);
        } else if (what < 0.62 && Act.going()) {
            // where they're going
            Act.look(null, 0.8);
            looksUntil = t + some(0.8, 2.8);
        } else {
            Act.turn(worth(mc, mc.player.getYRot() + (RANDOM.nextBoolean() ? 1 : -1) * some(14, 75), 18), some(-22, 16), some(0.7, 1.0));
            looksUntil = t + some(0.5, 2.1);
        }
    }

    /** Off, along the places to run to that don't lead past it, or just away from it. */
    private static void begin(Minecraft mc, double t, Vec3 me) {
        backNext = t + some(0.7, 1.6);
        if (mood == Mood.BACKS) {
            Vec3 off = me.subtract(threat).multiply(1, 0, 1).normalize().scale(2.5);
            Act.go(false, route(mc, me, new double[] { me.x + off.x + some(-0.6, 0.6), me.z + off.z + some(-0.6, 0.6) }, null));
        } else if (watches && AWAY.size() > 1) {
            // they came this way, so they know it
            List<double[]> way = new ArrayList<>(route(mc, me, AWAY.remove(0), null));
            way.addAll(AWAY);
            AWAY.clear();
            Act.go(true, way);
        } else {
            Act.go(true, AWAY.isEmpty() ? route(mc, me, null, threat) : route(mc, me, AWAY.remove(0), threat));
        }
    }
}
