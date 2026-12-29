package rig;

import com.mojang.blaze3d.platform.NativeImage;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.util.ArrayDeque;
import java.util.Comparator;
import java.util.List;
import java.util.stream.Stream;
import net.minecraft.core.BlockPos;
import net.minecraft.core.Direction;
import net.minecraft.client.Minecraft;
import net.minecraft.client.Screenshot;
import net.minecraft.client.TextureFilteringMethod;
import net.minecraft.client.gui.screens.ConnectScreen;
import net.minecraft.client.gui.screens.TitleScreen;
import net.minecraft.client.multiplayer.ServerData;
import net.minecraft.client.multiplayer.resolver.ServerAddress;
import net.minecraft.network.chat.Component;

/** Runs the scripts dropped in `in/`, a line at a time, so the client can be driven from a shell. */
public final class Rig {
    private static final Path DIR = Path.of(System.getProperty("rig.dir", ".")).toAbsolutePath();
    private static final Path IN = DIR.resolve("in");
    /** The project, which the places to save to are in. */
    static final Path HOME = DIR.getParent();
    private static final ArrayDeque<String> LINES = new ArrayDeque<>();
    private static Path running;
    private static int waiting;
    private static boolean busy;
    private static boolean chunks;
    private static int quiet;
    /** Whether the script waits for `Act` to get where it's going. */
    private static boolean arriving;
    /** How often it looked for the world. */
    private static int tries;

    private Rig() {}

    public static void tick(Minecraft mc) {
        mc.options.pauseOnLostFocus = false;
        Hands.tick(mc);
        if (busy || Hands.busy() || Film.walking() || (arriving && Act.going())) return;
        arriving = false;
        if (waiting > 0) {
            waiting--;
            return;
        }
        if (chunks) {
            quiet = mc.level != null && mc.levelRenderer.hasRenderedAllSections() ? quiet + 1 : 0;
            if (quiet < 15) return;
            chunks = false;
        }
        try {
            if (LINES.isEmpty()) next();
            // Several lines a tick, until one has something to wait for
            while (!LINES.isEmpty() && waiting == 0 && !busy && !chunks && !Hands.busy() && !Film.walking() && !arriving) run(mc, LINES.poll().strip());
        } catch (Exception e) {
            System.out.println("[rig] " + e);
            LINES.clear();
        }
    }

    private static void next() throws Exception {
        if (running != null) {
            Path was = running;
            running = null;
            // whoever put it there may have given up on it
            if (Files.exists(was)) Files.move(was, was.resolveSibling(was.getFileName() + ".done"), StandardCopyOption.REPLACE_EXISTING);
        }
        if (!Files.isDirectory(IN)) return;
        try (Stream<Path> files = Files.list(IN)) {
            running = files.filter(p -> p.toString().endsWith(".txt")).min(Comparator.naturalOrder()).orElse(null);
        }
        if (running != null) LINES.addAll(List.copyOf(Files.readAllLines(running)));
    }

    private static void run(Minecraft mc, String line) {
        if (line.isEmpty() || line.startsWith("#")) return;
        int space = line.indexOf(' ');
        String word = space < 0 ? line : line.substring(0, space);
        String rest = space < 0 ? "" : line.substring(space + 1);
        if (Act.run(mc, word, rest) || Hands.run(mc, word, rest) || Human.run(mc, word, rest)) return;
        switch (word) {
            case "arrive" -> arriving = true;
            case "say" -> System.out.println("[rig] frame " + Film.asked() + ": " + rest);
            case "wait" -> waiting = Integer.parseInt(rest);
            case "world" -> {
                if (mc.player == null && ++tries < 200) {
                    LINES.addFirst(line);
                    waiting = 5;
                } else {
                    if (mc.player == null) System.out.println("[rig] there's no world");
                    tries = 0;
                }
            }
            case "chunks" -> {
                chunks = true;
                quiet = 0;
            }
            case "reload" -> {
                busy = true;
                mc.reloadResourcePacks().whenComplete((v, e) -> mc.execute(() -> {
                    if (e != null) System.out.println("[rig] reload: " + e);
                    busy = false;
                    waiting = 40;
                }));
            }
            case "packs" -> {
                mc.getResourcePackRepository().reload();
                mc.getResourcePackRepository().setSelected(List.of(rest.split(" ")));
                LINES.addFirst("reload");
            }
            case "hud" -> {
                if (mc.gui.hud.isHidden() == rest.equals("on")) mc.gui.hud.toggle();
            }
            case "fov" -> mc.options.fov().set(Integer.parseInt(rest));
            case "distance" -> mc.options.renderDistance().set(Integer.parseInt(rest));
            case "transparency" -> mc.options.improvedTransparency().set(rest.equals("on"));
            case "fog" -> mc.options.improvedFog().set(rest.equals("on"));
            case "filter" -> mc.options.textureFiltering().set(TextureFilteringMethod.valueOf(rest));
            case "close" -> mc.gui.setScreen(null);
            case "slot" -> mc.player.getInventory().setSelectedSlot(Integer.parseInt(rest));
            case "walk" -> mc.options.keyUp.setDown(rest.equals("on"));
            case "fps" -> System.out.println("[rig] fps " + mc.getFps());
            case "film" -> Film.start(mc, HOME.resolve(rest).toString());
            case "cut" -> Film.stop();
            case "rate" -> Film.rate = Integer.parseInt(rest);
            // the skin at rig:textures/entity/skin.png, in one of the client's own packs
            case "skin" -> Suit.on = rest.equals("on");
            case "path" -> Film.path(rest);
            case "turn" -> {
                String[] to = rest.split(" ");
                Film.turn(mc, Float.parseFloat(to[0]), Float.parseFloat(to[1]), Double.parseDouble(to[2]));
            }
            case "join" -> {
                boolean no = rest.endsWith(" without");
                String at = rest.split(" ")[0];
                ServerData to = new ServerData(at, at, ServerData.Type.OTHER);
                to.setResourcePackStatus(no ? ServerData.ServerPackStatus.DISABLED : ServerData.ServerPackStatus.ENABLED);
                if (mc.level != null) mc.disconnectFromWorld(Component.empty());
                ConnectScreen.startConnecting(new TitleScreen(), mc, ServerAddress.parseString(at), to, false, null);
            }
            case "dig" -> {
                String[] at = rest.split(" ");
                mc.gameMode.startDestroyBlock(new BlockPos(Integer.parseInt(at[0]), Integer.parseInt(at[1]), Integer.parseInt(at[2])), Direction.UP);
            }
            // whose eyes it sees with, and what could keep it from moving
            case "state" -> System.out.println("[rig] eyes " + mc.getCameraEntity() + " self " + mc.player + " same " + (mc.getCameraEntity() == mc.player)
                + " health " + mc.player.getHealth() + " mode " + mc.gameMode.getPlayerMode() + " screen " + mc.gui.screen() + " riding " + mc.player.getVehicle());
            case "quit" -> mc.stop();
            case "shot" -> {
                busy = true;
                Screenshot.takeScreenshot(mc.gameRenderer.mainRenderTarget(), (NativeImage image) -> {
                    try (image) {
                        image.writeToFile(HOME.resolve(rest));
                    } catch (Exception e) {
                        System.out.println("[rig] shot: " + e);
                    }
                    busy = false;
                });
            }
            default -> mc.player.connection.sendCommand(line);
        }
    }
}
