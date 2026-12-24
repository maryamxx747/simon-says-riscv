import java.nio.file.*;
import java.util.*;
import rars.*;
import rars.api.*;
import rars.riscv.hardware.*;

/* Member 4 score test. It plays the real main.s and reads the bitmap memory.
 * Run from the project folder:
 *   java -cp rars1_6.jar ScoreTest.java            four short games
 *   java -cp rars1_6.jar ScoreTest.java win        one game that completes all 256 rounds
 * Add "ripes" to replace check_sequence and lfsr_next by the optimized routines
 * from the ripes folder. Sleeps are skipped. GameTest.java is not changed.
 * To keep the win game short it uses draw_square_optimized.s and shows only the
 * newest square of each round. All 32,896 key presses are still made. */
class ScoreTest {
    static final int CTRL = 0xffff0000, SCREEN = 0x10040000;
    static final String[] FONT = {"####.##.##.####", ".#..#..#..#..#.", "###..#####..###", "###..####..####",
        "#.##.####..#..#", "####..###..####", "####..####.####", "###..#..#..#..#", "####.#####.####", "####.####..####"};
    static Memory memory;
    static int checks, screens;
    static void check(boolean ok, String message) {
        checks++;
        if (!ok) throw new AssertionError(message);
    }
    static int label(String name) { return Globals.symbolTable.getAddress(name); }
    static int reg(int n) { return RegisterFile.getValue(n); }
    static String source(String file) throws Exception { return Files.readString(Path.of(file)).replace("\r", ""); }
    static String routine(String file) throws Exception {
        String s = source(file);
        return s.substring(s.indexOf("# BEGIN ROUTINE"), s.indexOf("# END ROUTINE")) + "\n";
    }
    static int pixel(int x, int y) throws Exception { return memory.getWordNoNotify(SCREEN + 4 * (32 * y + x)); }

    /* All 1024 words: digits must match the font, every square must have one
     * legal colour, and everything else must be black. This proves that old
     * digit pixels are cleared and that score and squares do not overlap. */
    static void checkScreen(int score, String when) throws Exception {
        screens++;
        int[] dim = {0x400000, 0x4000, 0x40, 0x404000}, bright = {0xff0000, 0xff00, 0xff, 0xffff00};
        int[] digit = {score / 100, score / 10 % 10, score % 10};
        for (int y = 0; y < 32; y++) for (int x = 0; x < 32; x++) {
            int p = pixel(x, y), column = x < 3 ? -1 : x < 15 ? 0 : x >= 17 && x < 29 ? 1 : -1;
            int row = y < 12 ? 0 : y >= 20 ? 1 : -1;
            String where = when + ": pixel " + x + "," + y;
            if (y >= 14 && y <= 18 && x >= 11 && x <= 21 && (x - 11) % 4 < 3) {
                boolean on = FONT[digit[(x - 11) / 4]].charAt((y - 14) * 3 + (x - 11) % 4) == '#';
                check(p == (on ? 0xffffff : 0), where + " should show " + score);
            } else if (row >= 0 && column >= 0) {
                int id = row * 2 + column;
                check(p == pixel(column * 14 + 3, row * 20) && (p == dim[id] || p == bright[id]), where + " square colour");
            } else check(p == 0, where + " should be black");
        }
    }
    static Map<Integer, Runnable> actions;
    static void at(int address, Runnable action) { actions.merge(address, action, (a, b) -> () -> { a.run(); b.run(); }); }
    static void key(int ascii) {
        try { memory.setWord(CTRL + 4, ascii); memory.setWord(CTRL, 1); } catch (Exception e) { throw new RuntimeException(e); }
    }

    /* Play one game. It stops in round "failRound" at input "failIndex" with
     * "badKey" (0 = a wrong colour), or wins when failRound is 257. */
    static void play(int failRound, int failIndex, int badKey, boolean ripes, boolean fastDraw) throws Exception {
        String graphics = source("graphics.s"), logic = source("logic.s");
        if (fastDraw) graphics = graphics.substring(0, graphics.indexOf("# draw_square"))
            + source("draw_square_optimized.s") + "\n" + graphics.substring(graphics.indexOf("# draw_board"));
        if (ripes) logic = logic.substring(0, logic.indexOf("# lfsr_next")) + routine("ripes/lfsr_optimized.s")
            + logic.substring(logic.indexOf("# add_step"), logic.indexOf("# check_sequence"))
            + routine("ripes/check_sequence_optimized.s");
        String code = source("main.s").replace(".include \"graphics.s\"", graphics)
            .replace(".include \"logic.s\"", logic).replace(".include \"score.s\"", source("score.s"))
            + "\n.globl frame seed_game restart_wait new_round playback sequence length game_over victory\n";
        Globals.initialize();
        Options options = new Options();
        options.maxSteps = 400000000;
        Program p = new Program(options);
        p.assembleString(code);
        p.setup(new ArrayList<>(), "");
        memory = p.getMemory();
        actions = new HashMap<>();
        int[] games = {0}, wins = {0}, losses = {0}, rounds = {0};
        boolean[] done = {false};
        int finalScore = failRound - 1, sequence = label("sequence"), end = label("restart_wait");
        for (int pc = 0x400000; ; pc += 4) {            // skip every sleep, stop after the restart
            ProgramStatement s = memory.getStatementNoNotify(pc);
            if (s == null) break;
            if (s.getBinaryStatement() == 0x73) at(pc, () -> {
                if (reg(17) == 32) RegisterFile.updateRegister(10, 0);
                if (done[0]) RegisterFile.updateRegister(17, 10);
            });
        }
        at(label("seed_game"), () -> { games[0]++; RegisterFile.updateRegister(10, 0xace1); });
        at(label("game_over"), () -> losses[0]++);
        at(label("victory"), () -> wins[0]++);
        at(label("new_round"), () -> { try {
            int expected = games[0] == 2 ? 0 : rounds[0];
            check(reg(8) == expected && memory.getWordNoNotify(label("length")) == expected, "score register after round");
            checkScreen(expected, "after round " + expected);
            rounds[0]++;
            if (games[0] == 2) done[0] = true;
        } catch (Exception e) { throw new RuntimeException(e); } });
        if (failRound == 257) at(label("playback"), () -> RegisterFile.updateRegister(18, reg(9) - 1));
        at(label("frame"), () -> { try {
            if (done[0]) return;
            int round = reg(9), index = reg(18);
            check(reg(8) == round - 1, "score changed before the round was complete");
            if (round <= 8 || index == round / 2) checkScreen(round - 1, "during round " + round);
            boolean bad = round == failRound && index == failIndex;
            int square = memory.getWordNoNotify((sequence + index) & ~3) >>> 8 * (sequence + index & 3) & 255;
            check(square < 4, "sequence value");
            key(!bad ? '1' + square : badKey != 0 ? badKey : '1' + (square + 1) % 4);
        } catch (Exception e) { throw new RuntimeException(e); } });
        at(end, () -> { try {
            if (done[0]) return;
            check(reg(8) == finalScore, "final score register");
            checkScreen(finalScore, "end screen");
            key('r');
        } catch (Exception e) { throw new RuntimeException(e); } });
        memory.addObserver((o, e) -> {
            if (((AccessNotice) e).getAccessType() == AccessNotice.READ)
                try { memory.setWord(CTRL, 0); } catch (Exception x) { throw new RuntimeException(x); }
        }, CTRL + 4);
        // One observer for all instruction fetches. It looks up the current address.
        Runnable[] table = new Runnable[4096];
        actions.forEach((address, action) -> table[(address - 0x400000) / 4] = action);
        memory.addObserver((o, e) -> {
            Runnable action = table[(((MemoryAccessNotice) e).getAddress() - 0x400000) / 4];
            if (action != null) action.run();
        }, 0x400000, 0x403ffc);
        p.simulate();
        boolean win = failRound == 257;
        check(done[0] && games[0] == 2 && wins[0] == (win ? 1 : 0) && losses[0] == (win ? 0 : 1), "game did not finish as planned");
        System.out.printf("PASS %-34s final score %03d, restart 000%n", win ? "all 256 rounds won"
            : badKey != 0 ? "invalid key '" + (char) badKey + "' in round " + failRound
            : "wrong colour at input " + (failIndex + 1) + " of round " + failRound, finalScore);
    }
    public static void main(String[] args) throws Exception {
        List<String> a = Arrays.asList(args);
        boolean ripes = a.contains("ripes");
        long start = System.nanoTime();
        if (a.contains("win")) play(257, 0, 0, ripes, true);
        else {
            play(4, 2, 0, ripes, false);    // two correct inputs of round 4, then a wrong one
            play(1, 0, '0', ripes, false);  // invalid key just below '1'
            play(3, 1, '5', ripes, false);  // invalid key just above '4'
            play(12, 11, 0, ripes, false);  // two-digit score, wrong last input
        }
        System.out.printf("PASS ScoreTest%s: %d checks, %d full screens, %.1fs%n",
            ripes ? " with Ripes-optimized routines" : "", checks, screens, (System.nanoTime() - start) / 1e9);
    }
}
