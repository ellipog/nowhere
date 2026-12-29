package rig;

import com.mojang.blaze3d.systems.RenderSystem;
import com.mojang.renderpearl.api.buffers.GpuBuffer;
import java.net.InetSocketAddress;
import java.nio.ByteBuffer;
import java.nio.channels.ServerSocketChannel;
import java.nio.channels.WritableByteChannel;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayDeque;
import java.util.List;
import java.util.concurrent.LinkedBlockingQueue;
import net.minecraft.client.Minecraft;

/** Films the client to a video, and turns the head smoothly while it does. */
public final class Film {
    /** Pictures a second. */
    static int rate = 30;
    private static final LinkedBlockingQueue<Object> FRAMES = new LinkedBlockingQueue<>();
    private static final Object END = new Object();
    /** One picture, and how often it's shown: more than once where the game was late. */
    private record Picture(ByteBuffer pixels, int wide, int high, int times) {}
    /** What's free to be filled again. */
    private static final java.util.concurrent.ConcurrentLinkedQueue<ByteBuffer> FREE = new java.util.concurrent.ConcurrentLinkedQueue<>();
    private static final ArrayDeque<GpuBuffer> BUFFERS = new ArrayDeque<>();
    private static int twice;
    private static boolean on;
    private static long next;
    private static int asked;

    private static double yaw, pitch, yaw0, pitch0, yaw1, pitch1, speed;
    private static long from, last, since;
    private static double seconds;
    private static final ArrayDeque<double[]> PATH = new ArrayDeque<>();

    private Film() {}

    public static void start(Minecraft mc, String out) {
        on = true;
        asked = 0;
        twice = 0;
        next = System.nanoTime();
        last = next;
        yaw = mc.player.getYRot();
        pitch = mc.player.getXRot();
        try {
            System.out.println("[rig] film starts, sound at " + Files.size(Rig.HOME.resolve("build/game.wav")));
        } catch (Exception e) {
            System.out.println("[rig] film: " + e);
        }
        Thread.ofPlatform().name("film").start(() -> write(out));
    }

    public static int asked() {
        return asked;
    }

    public static void stop() {
        on = false;
        FRAMES.add(END);
        try {
            System.out.println("[rig] film ends, " + asked + " frames, " + twice + " of them again, sound at " + Files.size(Rig.HOME.resolve("build/game.wav")));
        } catch (Exception e) {
            System.out.println("[rig] film: " + e);
        }
    }

    /** Turns to where it's told over some seconds, slow at both ends. */
    public static void turn(Minecraft mc, float yaw, float pitch, double time) {
        yaw0 = Film.yaw;
        pitch0 = Film.pitch;
        yaw1 = yaw;
        pitch1 = pitch;
        from = System.nanoTime();
        seconds = time;
    }

    /** Walks through these places, looking where it's going. */
    public static void path(String places) {
        String[] at = places.split(" ");
        for (int i = 0; i + 1 < at.length; i += 2) {
            PATH.add(new double[] { Double.parseDouble(at[i]), Double.parseDouble(at[i + 1]) });
        }
        speed = 0;
        since = System.nanoTime();
    }

    public static boolean walking() {
        return !PATH.isEmpty();
    }

    /** Where it's going, some way along the path from here. */
    private static double[] ahead(double x, double z, double reach) {
        double[] at = { x, z };
        for (double[] p : PATH) {
            double d = Math.hypot(p[0] - at[0], p[1] - at[1]);
            if (d >= reach) return new double[] { at[0] + (p[0] - at[0]) * reach / d, at[1] + (p[1] - at[1]) * reach / d };
            reach -= d;
            at = p;
        }
        return at;
    }

    private static double wobble(double t, double a, double b, double c) {
        return Math.sin(t * a) * 0.5 + Math.sin(t * b + 1.7) * 0.3 + Math.sin(t * c + 4.1) * 0.2;
    }

    public static void frame(Minecraft mc) {
        // whoever acts also does so while only somebody else films
        if (mc.player == null || !on && !(Act.on() && Human.on)) {
            return;
        }
        long now = System.nanoTime();
        double dt = Math.min(0.05, (now - last) / 1e9);
        last = now;
        if (Act.on()) {
            Act.frame(mc, now / 1e9 % 10000.0, dt);
        } else {
            look(mc, now, dt);
        }
        if (!on || now < next) return;
        long each = 1_000_000_000L / rate;
        int times = 1 + (int) ((now - next) / each);
        next += each * times;
        asked += times;
        twice += times - 1;
        while (FRAMES.size() > 120) {
            // the game waits rather than running out of memory
            try {
                Thread.sleep(2);
            } catch (InterruptedException e) {
                break;
            }
        }
        take(mc, times);
    }

    /** Copies what's on the screen, all at once: the game's own screenshots go through it a pixel at a time, which takes longer than a picture has. */
    private static void take(Minecraft mc, int times) {
        var from = mc.gameRenderer.mainRenderTarget().getColorTexture();
        int wide = mc.gameRenderer.mainRenderTarget().width, high = mc.gameRenderer.mainRenderTarget().height, size = wide * high * 4;
        GpuBuffer had = BUFFERS.poll();
        if (had != null && had.size() != size) {
            had.close();
            had = null;
        }
        GpuBuffer to = had != null ? had : RenderSystem.getDevice().createBuffer(() -> "film", GpuBuffer.USAGE_COPY_DST | GpuBuffer.USAGE_MAP_READ, size);
        RenderSystem.getDevice().createCommandEncoder().copyTextureToBuffer(from, to, 0, 0);
        RenderSystem.queueFencedTask(() -> {
            ByteBuffer out = FREE.poll();
            if (out == null || out.capacity() != size) out = ByteBuffer.allocateDirect(size);
            out.clear();
            try (var view = to.map(true, false)) {
                out.put(view.data().duplicate().limit(size));
            }
            out.flip();
            BUFFERS.add(to);
            FRAMES.add(new Picture(out, wide, high, times));
        });
    }

    /** Where it's told to turn, or along its path. */
    private static void look(Minecraft mc, long now, double dt) {
        if (seconds <= 0 && PATH.isEmpty()) {
            // whoever else turns them may
            yaw = mc.player.getYRot();
            pitch = mc.player.getXRot();
            return;
        }
        if (seconds > 0) {
            double t = Math.min(1.0, (now - from) / 1e9 / seconds);
            double s = t * t * t * (t * (6.0 * t - 15.0) + 10.0);
            if (PATH.isEmpty()) yaw = yaw0 + (yaw1 - yaw0) * s;
            pitch = pitch0 + (pitch1 - pitch0) * s;
            if (t >= 1.0) seconds = 0;
        }
        if (!PATH.isEmpty()) {
            double x = mc.player.getX(), z = mc.player.getZ();
            double[] p = PATH.peek();
            if (Math.hypot(p[0] - x, p[1] - z) < (PATH.size() > 1 ? 1.1 : 0.9)) {
                PATH.poll();
                since = now;
            }
            if (now - since > 6_000_000_000L) {
                System.out.println("[rig] stuck at " + x + " " + z + " on the way to " + p[0] + " " + p[1]);
                PATH.clear();
            }
            if (!PATH.isEmpty()) {
                double[] to = ahead(x, z, 1.9);
                double off = Math.toDegrees(Math.atan2(-(to[0] - x), to[1] - z)) - yaw;
                off -= 360.0 * Math.round(off / 360.0);
                // like a spring that doesn't swing past
                speed += (off * 30.0 - speed * 11.0) * dt;
                yaw += speed * dt;
            }
            mc.options.keyUp.setDown(!PATH.isEmpty());
        }
        mc.player.setYRot((float) (yaw));
        mc.player.setXRot((float) (pitch));
    }

    private static void write(String out) {
        Process p = null;
        try {
            WritableByteChannel to = null;
            while (true) {
                Object f = FRAMES.take();
                if (f == END) break;
                Picture image = (Picture) f;
                if (p == null) {
                    // a pipe is too slow for this many pictures, and the encoder turns them into its own colours by itself
                    var door = ServerSocketChannel.open().bind(new InetSocketAddress("127.0.0.1", 0));
                    int port = ((InetSocketAddress) door.getLocalAddress()).getPort();
                    p = new ProcessBuilder(List.of("ffmpeg", "-nostdin", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb0",
                        "-s", image.wide + "x" + image.high, "-r", "" + rate, "-i", "tcp://127.0.0.1:" + port, "-vf", "vflip",
                        "-c:v", "h264_nvenc", "-preset", "p4", "-rc", "constqp", "-qp", "15", out))
                        .inheritIO().start();
                    to = door.accept();
                    door.close();
                }
                for (int i = 0; i < image.times; i++) {
                    image.pixels.rewind();
                    while (image.pixels.hasRemaining()) to.write(image.pixels);
                }
                FREE.add(image.pixels);
            }
            if (to != null) to.close();
            if (p != null) System.out.println("[rig] film done, " + p.waitFor());
        } catch (Exception e) {
            System.out.println("[rig] film: " + e);
        }
    }
}
