import java.nio.file.*;
import java.util.*;
import rars.*;
import rars.api.*;
import rars.riscv.hardware.*;


// Run from the project directory with Java 17 and RARS 1.6 on the classpath.
class GameTest {
    static String source(String file) throws Exception {
        return Files.readString(Path.of(file)).replace("\r", "");
    }
    static int label(String name) {
        int address = Globals.symbolTable.getAddress(name);
        if (address < 0) throw new IllegalArgumentException(name);
        return address;
    }
    static void check(boolean ok, String message) {
        if (!ok) throw new AssertionError(message);
    }
    static final int CTRL = 0xffff0000;
    static Memory memory;
    static int frame, seed, restart, next, playback, sequence, end;
    static int games, ticks, flashes, keys, sleeps, previousLoad = -1, hazards, transfers;
    static int[] counts = new int[128];
    static boolean done, fast, invalid;
    static long bitmapHash;
    static int reg(int n) { return RegisterFile.getValue(n); }
    static void key(int ascii) throws Exception {
        memory.setWord(CTRL + 4, ascii);
        memory.setWord(CTRL, 1);
    }
    // Decode the three displayed digits independently of the game's score register.
    static void checkScore(int score) throws Exception {
        int[] glyphs = {0x7b6f, 0x2492, 0x73e7, 0x73cf, 0x5bc9, 0x79cf, 0x79ef, 0x7249, 0x7bef, 0x7bcf};
        for (int left = 19; left >= 11; left -= 4) {
            int bits = 0;
            for (int y = 14; y <= 18; y++) {
                for (int x = left; x < left + 3; x++) {
                    int pixel = memory.getWordNoNotify(0x10040000 + 4 * (32 * y + x));
                    check(pixel == 0 || pixel == 0xffffff, "score pixel colour");
                    bits = (bits << 1) | (pixel & 1);
                }
            }
            check(bits == glyphs[score % 10], "displayed digit at x=" + left);
            score /= 10;
        }
    }
    static void fetch(int pc) throws Exception {
        int code = memory.getStatementNoNotify(pc).getBinaryStatement();
        // Exit at the next console call after verifying restart.
        if (done && code == 115) RegisterFile.updateRegister(17, 10);
        if (done) return;
        int op = code & 127, rs1 = code >>> 15 & 31, rs2 = code >>> 20 & 31;
        counts[op]++;
        // Count immediate consumers of a loaded register in this RV32IM program.
        if (previousLoad > 0 && (rs1 == previousLoad && op != 55 && op != 23 && op != 111 ||
                rs2 == previousLoad && (op == 99 || op == 35 || op == 51))) hazards++;
        previousLoad = op == 3 ? code >>> 7 & 31 : -1;
        if (op == 111 || op == 103) transfers++;
        if (op == 99) {
            int a = reg(rs1), b = reg(rs2);
            if (switch (code >>> 12 & 7) {
                case 0 -> a == b;
                case 1 -> a != b;
                case 4 -> a < b;
                case 5 -> a >= b;
                case 6 -> Integer.compareUnsigned(a,b) < 0;
                default -> Integer.compareUnsigned(a,b) >= 0;
            }) transfers++;
        }
        if (code == 115 && reg(17) == 32) {
            // Compare the entire visible board at every sleep boundary.
            for (int i=0; i<1024; i++)
                bitmapHash = bitmapHash * 31 + memory.getWordNoNotify(0x10040000 + i*4);
            sleeps += reg(10);
            if (fast) RegisterFile.updateRegister(10, 0);
        }
        if (pc == seed) {
            games++;
            RegisterFile.updateRegister(10, 0xace1);
        }
        if (pc == next) checkScore(reg(8));
        if (pc == next && games == 2) {
            check(reg(8) == 0 && memory.getWord(label("length")) == 0, "reset");
            done = true;
        }
        if (pc == playback) {
            flashes++;
            key('x'); // should be discarded before input starts
        }
        if (pc == frame && ++ticks == 14) {
            ticks = 0;
            int round = reg(9), index = reg(18);
            check(reg(8) == round - 1 && reg(19) == 0, "score or fade");
            int expected = memory.getByte(sequence + index);
            boolean last = round == 7 && index == 6;
            key(last && invalid ? '0' : '1' + (last ? (expected + 1) % 4 : expected));
            keys++;
        }
        if (pc == end) check(reg(8) == 6 && keys == 28 && flashes == 28, "game over");
        if (pc == restart) {
            checkScore(6);
            key('r');
        }
    }
    public static void main(String[] args) throws Exception {
        invalid = Arrays.asList(args).contains("invalid");
        fast = Arrays.asList(args).contains("fast");
        String graphics = source("graphics.s");
        if (Arrays.asList(args).contains("optimized"))
            graphics = graphics.substring(0, graphics.indexOf("# draw_square")) +
                source("draw_square_optimized.s") + "\n" + graphics.substring(graphics.indexOf("# draw_board"));
        String assembly = source("main.s").replace(".include \"graphics.s\"", graphics)
            .replace(".include \"logic.s\"", source("logic.s")).replace(".include \"score.s\"", source("score.s"));
        Globals.initialize();
        Options options = new Options();
        options.maxSteps = 2000000;
        Program p = new Program(options);
        p.assembleString(assembly + "\n.globl frame seed_game restart_wait new_round playback sequence length game_over\n");
        p.setup(new ArrayList<>(), "");
        memory = p.getMemory();
        frame = label("frame"); seed = label("seed_game"); restart = label("restart_wait");
        next = label("new_round"); playback = label("playback"); sequence = label("sequence"); end = label("game_over");
        memory.addObserver((o,event) -> {
            try {
                int addr = ((MemoryAccessNotice)event).getAddress();
                fetch(addr);
            } catch (Exception e) { throw new RuntimeException(e); }
        }, 0x400000, 0x410000);
        memory.addObserver((o,event) -> {
            if (((MemoryAccessNotice)event).getAccessType() == AccessNotice.READ)
                try { memory.setWord(CTRL, 0); } catch (Exception e) { throw new RuntimeException(e); }
        }, CTRL + 4);
        long start = System.nanoTime();
        p.simulate();
        System.out.println("Bitmap hash " + bitmapHash);
        check(done && games == 2 && keys == 28, "incomplete run");
        check(bitmapHash == 2935796410842678611L, "unexpected bitmap trace");
        System.out.printf("PASS %.2fs sleep=%d total=%d hazards=%d transfers=%d%n",
            (System.nanoTime()-start)/1e9, sleeps, Arrays.stream(counts).sum(), hazards, transfers);
        for (int i=0; i<128; i++) if (counts[i]!=0) System.out.printf("%02x %d%n", i, counts[i]);
    }
}
