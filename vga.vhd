-- game entity that inputs buttons and outputs state for vga

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
library work;
use work.game_pkg.ALL;

entity game is
    generic(
        -- a button must hold steady this many clocks to count (25.2 MHz: 504000 = 20 ms)
        DEBOUNCE_CYCLES : integer := 504000;
        -- how long the shovel animation shows (25.2 MHz: 6300000 = 0.25 s)
        DIG_CYCLES : integer := 6300000;
        -- how often awake monsters next to the player attack (25200000 = 1 s)
        ATTACK_CYCLES : integer := 25200000;
        -- how long the player flashes red after a hit (6300000 = 0.25 s)
        HURT_CYCLES : integer := 6300000;
        -- shovel hits it takes to defeat a monster (1 to 3)
        MONSTER_HP : integer := 2
    );
    port(
        clk:   in    std_logic;
        btn:   in    std_logic_vector(9 downto 0); -- (on/off, menu, up, down, left, right, tnt, pickaxe, shovel, flag)
        -- the screen reads the map here: view_block/view_flag come out one
        -- clock after view_addr goes in
        view_addr  : in  integer range 0 to NUM_TILES-1;
        view_block : out block_type;
        view_flag  : out std_logic;
        view_count : out integer range 0 to 15;    -- bombs around that tile
        game_state_o  : out std_logic_vector(NUM_TILES-1 downto 0);
        player_x_o : out integer;
        player_y_o : out integer;
        player_dir_o : out direction_type;
        tnt_count_o: out integer range 0 to 10 := 0; -- inventory
        pickaxe_count_o: out integer range 0 to 10 := 0; -- inventory
        lives_count_o: out integer range 0 to 10 := 0; -- inventory
        shield_count_o: out integer range 0 to 10 := 0; -- inventory
        key_count_o: out integer range 0 to 10 := 0; --inventory
        gold_count_o: out integer range 0 to 10 := 0; --inventory
        onoff: out std_logic := '0';
        digging_o: out std_logic := '0'; -- '1' while the shovel animation should show
        dead_o: out std_logic := '0'; -- '1' after the player dies (game over)
        press_o: out std_logic_vector(9 downto 0); -- debug: '1' for one clock per registered press
        flags_left_o: out integer range 0 to 99; -- flags the player can still place
        level_o: out integer range 0 to NUM_LEVELS-1; -- the level being played (0 = level 1)
        won_o: out std_logic; -- '1' after finishing the last level
        hurt_o: out std_logic -- '1' for a moment after a monster hits the player
    );
end game;

architecture arch of game is
    component flood_fill is
        port(
            clk : in  std_logic;
            start : in  std_logic;
            revealed_in : in  std_logic_vector(NUM_TILES - 1 downto 0); -- game state
            open_in : in  std_logic_vector(NUM_TILES - 1 downto 0); -- may be opened: empty and not flagged
            zero_in : in  std_logic_vector(NUM_TILES - 1 downto 0); -- empty, no bombs around
            revealed_out : out std_logic_vector(NUM_TILES - 1 downto 0); -- new game state
            done : out std_logic -- '1' when finished
        );
    end component;

    component map_ram is
        port(
            clk    : in  std_logic;
            a_addr : in  integer range 0 to NUM_TILES - 1;
            a_we   : in  std_logic;
            a_din  : in  std_logic_vector(10 downto 0);
            a_dout : out std_logic_vector(10 downto 0);
            b_addr : in  integer range 0 to NUM_TILES - 1;
            b_dout : out std_logic_vector(10 downto 0)
        );
    end component;

    component level_rom is
        port(
            clk  : in  std_logic;
            addr : in  integer range 0 to NUM_LEVELS * NUM_TILES - 1;
            data : out std_logic_vector(7 downto 0)
        );
    end component;

    signal game_state  : std_logic_vector(NUM_TILES-1 downto 0) := (others => '0');
    signal new_game_state : std_logic_vector(NUM_TILES-1 downto 0);
    signal player_x: integer range 0 to MAP_W-1 := 0; -- x location of player (42 total)
    signal player_y: integer range 0 to MAP_H-1 := 0; -- y location of player (16 total)
    signal player_dir: direction_type := Right; -- direction of player facing
    signal tnt_count: integer range 0 to 10 := 0; -- inventory
    signal pickaxe_count: integer range 0 to 10 := 0; -- inventory
    signal lives_count: integer range 0 to 10 := 0; -- inventory
    signal shield_count: integer range 0 to 10 := 0; -- inventory
    signal key_count: integer range 0 to 10 := 0; --inventory
    signal gold_count: integer range 0 to 10 := 0; --inventory
    signal onoff_s : std_logic := '0'; -- the game is on (the onoff output)
    signal mine: std_logic := '0'; -- start the flood fill next clock
    signal dead : std_logic := '0';
    signal start : std_logic := '0';
    signal flood_done : std_logic := '0';
    signal flood_done_d : std_logic := '0';

    -- flags: you get one per mine in the level. Placing one counts down,
    -- taking one off (or TNT blowing up a flagged tile) gives it back.
    type mines_t is array(0 to NUM_LEVELS-1) of integer range 0 to 99;
    function count_mines return mines_t is
        variable n : mines_t := (others => 0);
    begin
        for l in 0 to NUM_LEVELS-1 loop
            for t in 0 to NUM_TILES-1 loop
                if level_map(l)(t) = Bomb then n(l) := n(l) + 1; end if;
            end loop;
        end loop;
        return n;
    end function;
    constant MINES : mines_t := count_mines;   -- mines in each level
    signal flags_left : integer range 0 to 99 := MINES(0);

    -- levels
    signal cur_level : integer range 0 to NUM_LEVELS-1 := 0;  -- 0 = level 1
    signal won       : std_logic := '0';
    signal keep_inv  : std_logic := '0';   -- loading the next level: keep the inventory
    signal rom_data  : std_logic_vector(7 downto 0);
    signal rom_addr  : integer range 0 to NUM_LEVELS * NUM_TILES - 1;
    -- for the flood fill, which needs every tile at once:
    --   open_tiles: empty and not flagged (the flood fill may open it)
    --   zero_tiles: empty with no bombs around (it spreads from there)
    -- Filled in while the level loads (shifted in, one tile per clock, so
    -- that costs no extra logic); a flag clears / restores its open bit.
    signal open_tiles : std_logic_vector(NUM_TILES-1 downto 0) := (others => '0');
    signal zero_tiles : std_logic_vector(NUM_TILES-1 downto 0) := (others => '0');

    -- Every action works on ONE target tile: a button press picks the tile
    -- (the one moved into, dug, flagged, or each tile of the TNT blast) and the
    -- action happens once its contents have come out of the map RAM.
    type action_type is (A_NONE, A_MOVE, A_PICKAXE, A_SHOVEL, A_FLAG, A_TNT, A_SCAN);
    signal action : action_type := A_NONE;
    signal tgt_x : integer range 0 to MAP_W-1 := 0;
    signal tgt_y : integer range 0 to MAP_H-1 := 0;
    signal tgt   : integer range 0 to NUM_TILES-1;
    signal tnt_k : integer range 0 to 9 := 0;     -- which tile of the 3x3 blast is next
    signal tnt_valid : std_logic := '0';          -- tgt holds a blast tile to act on
    signal flags_back : integer range 0 to 9 := 0; -- flags the TNT blast has given back so far
    signal rd_wait : integer range 0 to 2 := 0;   -- clocks until the RAM data is ready

    -- monsters: once every ATTACK_CYCLES the 4 tiles around the player are
    -- checked (A_SCAN) for awake monsters; if there is one, the player is hit
    signal atk_timer  : integer range 0 to ATTACK_CYCLES := 0;
    signal atk_due    : std_logic := '0';   -- time for the monsters to attack
    signal scan_k     : integer range 0 to 4 := 0;   -- which neighbor is next
    signal scan_valid : std_logic := '0';   -- tgt holds a neighbor to check
    signal adj        : std_logic := '0';   -- an awake monster is next to the player
    signal hurt_timer : integer range 0 to HURT_CYCLES := 0;
    -- button presses waiting to be handled (a press that comes while the game
    -- is busy with an action is kept until it's free)
    signal pend : std_logic_vector(9 downto 0) := (others => '0');

    -- map RAM, port A (the game's side)
    signal ram_rd_addr : integer range 0 to NUM_TILES-1 := 0;  -- tile to read
    signal ram_wr_addr : integer range 0 to NUM_TILES-1 := 0;  -- tile to write
    signal ram_we   : std_logic := '0';
    signal ram_din  : std_logic_vector(10 downto 0) := (others => '0');
    signal ram_addr : integer range 0 to NUM_TILES-1;
    signal ram_dout : std_logic_vector(10 downto 0);
    signal view_dout : std_logic_vector(10 downto 0);

    -- level loading: '1' at power-up, when the on/off button is pressed, and
    -- when the player leaves a level. Loading copies the level from the level
    -- ROM into the map RAM, one tile per clock.
    signal need_load : std_logic := '1';
    signal loading   : std_logic := '0';
    signal load_i    : integer range 0 to NUM_TILES := 0;

    -- buttons: synchronized, debounced, and turned into one-clock "press" pulses
    type count_array is array(0 to 9) of integer range 0 to DEBOUNCE_CYCLES;
    signal btn_sync1, btn_sync2 : std_logic_vector(9 downto 0) := (others => '0');
    signal btn_stable : std_logic_vector(9 downto 0) := (others => '0');
    signal btn_count  : count_array := (others => 0);
    signal press      : std_logic_vector(9 downto 0) := (others => '0');

    -- shovel animation: counts down from DIG_CYCLES after each shovel press
    signal dig_timer  : integer range 0 to DIG_CYCLES := 0;

    -- can the player move into a tile holding blk? (dug = '1' if it's been
    -- dug, flag = '1' if it has a flag: flagged tiles are off limits,
    -- have_key: a door needs a key)
    function can_move(blk : block_type; dug : std_logic; flag : std_logic; have_key : boolean) return boolean is
    begin
        if flag = '1' then
            return false;
        end if;
        case blk is
            when Lives | Shield | Key | Pickaxe | TNT | Gold | Tunnel =>
                return true;
            when Door =>
                return have_key;
            when Empty | Boulder =>
                return dug = '1';
            when Monster =>
                return false;   -- defeat it first
            when others =>
                return false;
        end case;
    end function;

begin

    -- the flood fill opens up the empty area around a dug tile; it runs after
    -- the shovel, the pickaxe and TNT (not at the start: the player digs first)
    flood_fill_inst : flood_fill port map (clk=>clk, start=>start,
                                           revealed_in=>game_state,
                                           open_in=>open_tiles, zero_in=>zero_tiles,
                                           revealed_out=>new_game_state,
                                           done=>flood_done
                                          );

    -- the map, in block RAM. Port A: a write goes to ram_wr_addr, otherwise
    -- the game reads ram_rd_addr. Port B: the screen.
    ram_addr <= ram_wr_addr when ram_we = '1' else ram_rd_addr;
    map_inst : map_ram port map (clk=>clk, a_addr=>ram_addr, a_we=>ram_we, a_din=>ram_din,
                                 a_dout=>ram_dout, b_addr=>view_addr, b_dout=>view_dout);
    view_block <= code_block(view_dout(3 downto 0));
    view_count <= to_integer(unsigned(view_dout(7 downto 4)));
    view_flag  <= view_dout(8);

    -- the levels, in block RAM: while loading, read tile load_i of this level
    rom_addr <= cur_level * NUM_TILES + load_i when load_i < NUM_TILES else cur_level * NUM_TILES;
    levels_inst : level_rom port map (clk=>clk, addr=>rom_addr, data=>rom_data);

    -- debounce: a button only changes state after it has read the same value for
    -- DEBOUNCE_CYCLES clocks in a row; press(i) is '1' for one clock when button i
    -- goes from released to pressed, so holding a button acts only once
    debounce : process(clk)
    begin
        if rising_edge(clk) then
            btn_sync1 <= btn;          -- two flip-flops: buttons aren't synced to clk
            btn_sync2 <= btn_sync1;
            press <= (others => '0');
            for i in 0 to 9 loop
                if btn_sync2(i) = btn_stable(i) then
                    btn_count(i) <= 0;
                elsif btn_count(i) = DEBOUNCE_CYCLES - 1 then
                    btn_count(i) <= 0;
                    btn_stable(i) <= btn_sync2(i);
                    if btn_sync2(i) = '1' then
                        press(i) <= '1';
                    end if;
                else
                    btn_count(i) <= btn_count(i) + 1;
                end if;
            end loop;
        end if;
    end process;

    -- shovel animation: show the shoveling miner for DIG_CYCLES clocks after
    -- each press of the shovel button (pressing again restarts it)
    dig_anim : process(clk)
    begin
        if rising_edge(clk) then
            if press(8) = '1' and dead = '0' then
                dig_timer <= DIG_CYCLES;
            elsif dig_timer > 0 then
                dig_timer <= dig_timer - 1;
            end if;
        end if;
    end process;

    tgt <= tgt_y * MAP_W + tgt_x;

    process(clk)
        variable blk : block_type;   -- what's at the target tile (from the map RAM)
        variable flg : std_logic;    -- is the target tile flagged
        variable dug : std_logic;    -- has the target tile been dug
        variable nx  : integer range -1 to MAP_W;
        variable ny  : integer range -1 to MAP_H;
        variable hp  : integer range 0 to 3;     -- the target monster's health
        variable p   : std_logic_vector(9 downto 0);  -- presses to handle
        variable awake_here : boolean;            -- the scanned tile has an awake monster

        -- choose tile (x, y) as the target and start reading it from the RAM
        procedure aim(x : integer; y : integer) is
        begin
            tgt_x <= x;
            tgt_y <= y;
            ram_rd_addr <= y * MAP_W + x;
            rd_wait <= 2;
        end procedure;
        -- write the target tile in the RAM: what's there, and its flag
        procedure write_tgt(b : block_type; f : std_logic) is
        begin
            ram_we <= '1';
            ram_wr_addr <= tgt;
            ram_din <= ram_dout(10 downto 9) & f & ram_dout(7 downto 4) & block_code(b);  -- the bomb count stays
        end procedure;
        -- set the health of the monster on the target tile
        procedure write_hp(new_hp : integer) is
        begin
            ram_we <= '1';
            ram_wr_addr <= tgt;
            ram_din <= std_logic_vector(to_unsigned(new_hp, 2)) & ram_dout(8 downto 0);
        end procedure;
        -- a monster hits the player: a shield blocks it, then lives, then game over
        procedure get_hit is
        begin
            if shield_count > 0 then
                shield_count <= shield_count - 1;
            elsif lives_count > 0 then
                lives_count <= lives_count - 1;
            else
                dead <= '1';
            end if;
            hurt_timer <= HURT_CYCLES;
        end procedure;
    begin
        if rising_edge(clk) then
            -- copy the flood fill result once, on the clock its done goes high
            flood_done_d <= flood_done;
            if flood_done = '1' and flood_done_d = '0' then
                game_state <= new_game_state;
            end if;

            mine <= '0';
            ram_we <= '0';
            blk := code_block(ram_dout(3 downto 0));  -- the target tile, from the RAM
            flg := ram_dout(8);
            hp  := to_integer(unsigned(ram_dout(10 downto 9)));
            p := pend or press;       -- new presses, plus any still waiting
            pend <= p;                -- (cleared below once they're handled)

            if hurt_timer > 0 then
                hurt_timer <= hurt_timer - 1;
            end if;
            -- the monsters' clock: time to attack once every ATTACK_CYCLES
            if onoff_s = '1' and loading = '0' and dead = '0' and won = '0' then
                if atk_timer >= ATTACK_CYCLES - 1 then
                    atk_timer <= 0;
                    atk_due <= '1';
                else
                    atk_timer <= atk_timer + 1;
                end if;
            end if;
            dug := game_state(tgt);

            if loading = '1' then
                -- copy the level from the level ROM into the map RAM, one tile
                -- per clock (no flags). The ROM answers a clock late, so tile
                -- load_i-1 is written while tile load_i is being read.
                if load_i > 0 then
                    ram_we <= '1';
                    ram_wr_addr <= load_i - 1;
                    ram_din <= "000" & rom_data;   -- no flag, no monster health yet
                    -- and the flood fill's masks, shifted in from the top
                    if rom_data(3 downto 0) = block_code(Empty) then
                        open_tiles <= '1' & open_tiles(NUM_TILES-1 downto 1);
                        if rom_data(7 downto 4) = "0000" then
                            zero_tiles <= '1' & zero_tiles(NUM_TILES-1 downto 1);
                        else
                            zero_tiles <= '0' & zero_tiles(NUM_TILES-1 downto 1);
                        end if;
                    else
                        open_tiles <= '0' & open_tiles(NUM_TILES-1 downto 1);
                        zero_tiles <= '0' & zero_tiles(NUM_TILES-1 downto 1);
                    end if;
                end if;
                if load_i = NUM_TILES then
                    loading <= '0';
                else
                    load_i <= load_i + 1;
                end if;

            elsif action /= A_NONE and rd_wait /= 0 then
                rd_wait <= rd_wait - 1;   -- waiting for the RAM

            else
            case action is
                when A_NONE =>
                    -- a button press picks the target tile
                    nx := player_x;
                    ny := player_y;
                    case player_dir is      -- the tile in front of the player
                        when Up    => ny := player_y - 1;
                        when Down  => ny := player_y + 1;
                        when Left  => nx := player_x - 1;
                        when Right => nx := player_x + 1;
                    end case;

                    pend <= (others => '0');   -- the presses are handled (or ignored) now

                    if p(0) = '1' then -- on/off button: turn on and start again from level 1
                        onoff_s <= '1';
                        need_load <= '1';
                        cur_level <= 0;
                        keep_inv <= '0';
                    elsif dead = '1' or won = '1' then
                        null; -- game over / won: every button except on/off (restart) is ignored
                    elsif p(1) = '1' then -- menu button
                        onoff_s <= '0';
                    elsif p(2) = '1' or p(3) = '1' or p(4) = '1' or p(5) = '1' then
                        -- move: face that way, and try to step into the next tile
                        nx := player_x;
                        ny := player_y;
                        if p(2) = '1' then player_dir <= Up;    ny := player_y - 1;
                        elsif p(3) = '1' then player_dir <= Down;  ny := player_y + 1;
                        elsif p(4) = '1' then player_dir <= Left;  nx := player_x - 1;
                        else                      player_dir <= Right; nx := player_x + 1;
                        end if;
                        if nx >= 0 and nx < MAP_W and ny >= 0 and ny < MAP_H then
                            aim(nx, ny);
                            action <= A_MOVE;
                        end if;
                    elsif p(6) = '1' then -- tnt button
                        if tnt_count > 0 then
                            tnt_k <= 0;
                            tnt_valid <= '0';
                            flags_back <= 0;
                            rd_wait <= 0;
                            action <= A_TNT;
                        end if;
                    elsif p(7) = '1' or p(8) = '1' or p(9) = '1' then
                        -- pickaxe / shovel / flag: the tile in front, if it's on the map
                        if nx >= 0 and nx < MAP_W and ny >= 0 and ny < MAP_H then
                            aim(nx, ny);
                            if p(7) = '1' then action <= A_PICKAXE;
                            elsif p(8) = '1' then action <= A_SHOVEL;
                            else action <= A_FLAG;
                            end if;
                        end if;
                    elsif atk_due = '1' then
                        -- the monsters' turn: check the 4 tiles around the player
                        atk_due <= '0';
                        scan_k <= 0;
                        scan_valid <= '0';
                        adj <= '0';
                        rd_wait <= 0;
                        action <= A_SCAN;
                    end if;

                when A_MOVE =>
                    if can_move(blk, dug, flg, key_count > 0) then
                        player_x <= tgt_x;
                        player_y <= tgt_y;
                        game_state(tgt) <= '1'; -- update block at new location
                        case blk is
                            when Gold =>
                                if gold_count < 10 then gold_count <= gold_count + 1; end if;
                                write_tgt(Empty, flg); -- picked up
                            when Pickaxe =>
                                if pickaxe_count < 10 then pickaxe_count <= pickaxe_count + 1; end if;
                                write_tgt(Empty, flg);
                            when TNT =>
                                if tnt_count < 10 then tnt_count <= tnt_count + 1; end if;
                                write_tgt(Empty, flg);
                            when Lives =>
                                if lives_count < 10 then lives_count <= lives_count + 1; end if;
                                write_tgt(Empty, flg);
                            when Shield =>
                                if shield_count < 10 then shield_count <= shield_count + 1; end if;
                                write_tgt(Empty, flg);
                            when Key =>
                                if key_count < 10 then key_count <= key_count + 1; end if;
                                write_tgt(Empty, flg);
                            when Door | Tunnel =>
                                -- the way out: a door uses up a key
                                if blk = Door then
                                    key_count <= key_count - 1;
                                end if;
                                if cur_level = NUM_LEVELS-1 then
                                    won <= '1';                 -- that was the last level
                                else
                                    cur_level <= cur_level + 1; -- on to the next level,
                                    need_load <= '1';           -- with the inventory
                                    keep_inv <= '1';
                                end if;
                            when others =>
                                null;
                        end case;
                    end if;
                    action <= A_NONE;

                when A_PICKAXE =>
                    if pickaxe_count > 0 and dug = '0' and flg = '0' and blk = Boulder then
                        game_state(tgt) <= '1'; -- pickaxe that boulder
                        pickaxe_count <= pickaxe_count - 1; -- lose a pickaxe
                        mine <= '1';
                    end if;
                    action <= A_NONE;

                when A_SHOVEL =>
                    -- a flagged tile is protected: take the flag off first to dig it
                    if dug = '0' and flg = '0' and (blk = Bomb or blk = Empty) then
                        game_state(tgt) <= '1'; -- uncover
                        mine <= '1';            -- and flood fill from it
                    end if;
                    if dug = '0' and flg = '0' and blk = Bomb then
                        if lives_count > 0 then -- a spare life saves you
                            lives_count <= lives_count - 1;
                        else
                            dead <= '1';
                        end if;
                    end if;
                    -- a monster: dig it up (it wakes up), or hit it
                    if flg = '0' and blk = Monster then
                        if dug = '0' then
                            game_state(tgt) <= '1';     -- uncovered: now it's awake
                            write_hp(MONSTER_HP);
                        elsif hp > 1 then
                            write_hp(hp - 1);           -- hit
                        else
                            -- defeated: its tile turns to floor
                            ram_we <= '1';
                            ram_wr_addr <= tgt;
                            ram_din <= "000" & ram_dout(7 downto 4) & block_code(Empty);
                        end if;
                    end if;
                    action <= A_NONE;

                when A_FLAG =>
                    -- put a flag on the undug tile in front, or take it off
                    if dug = '0' then
                        if flg = '1' then
                            write_tgt(blk, '0');           -- take the flag back
                            if blk = Empty then
                                open_tiles(tgt) <= '1';    -- the flood fill may open it again
                            end if;
                            flags_left <= flags_left + 1;
                        elsif flags_left > 0 then
                            write_tgt(blk, '1');           -- place a flag
                            open_tiles(tgt) <= '0';        -- the flood fill leaves it closed
                            flags_left <= flags_left - 1;
                        end if;                            -- no flags left: nothing happens
                    end if;
                    action <= A_NONE;

                when A_TNT =>
                    -- one tile of the 3x3 around the player at a time: act on the
                    -- tile read last, then aim at the next one
                    if tnt_valid = '1' then
                        if blk = Monster or blk = Bomb then
                            write_tgt(Empty, '0'); -- turn bombs and monsters into empty
                        elsif flg = '1' then
                            write_tgt(blk, '0');   -- the flag is blown up
                        end if;
                        if flg = '1' then
                            flags_back <= flags_back + 1; -- give it back (the tile is dug now,
                                                          -- so the flood fill doesn't matter)
                        end if;
                        game_state(tgt) <= '1'; -- interact w/ surrounding blocks
                    end if;
                    if tnt_k = 9 then
                        if tnt_valid = '1' and flg = '1' then
                            flags_left <= flags_left + flags_back + 1;
                        else
                            flags_left <= flags_left + flags_back;
                        end if;
                        tnt_count <= tnt_count - 1; -- lose 1 tnt
                        tnt_valid <= '0';
                        mine <= '1';
                        action <= A_NONE;
                    else
                        nx := player_x + (tnt_k mod 3) - 1;
                        ny := player_y + (tnt_k / 3) - 1;
                        if nx >= 0 and nx < MAP_W and ny >= 0 and ny < MAP_H then
                            aim(nx, ny);
                            tnt_valid <= '1';
                        else
                            tnt_valid <= '0'; -- off the map: skip
                        end if;
                        tnt_k <= tnt_k + 1;
                    end if;
                when A_SCAN =>
                    -- the 4 tiles around the player, one at a time (up, down,
                    -- left, right): check the tile read last, then aim at the next
                    awake_here := scan_valid = '1' and blk = Monster and dug = '1';
                    if awake_here then
                        adj <= '1';
                    end if;
                    if scan_k = 4 then
                        if adj = '1' or awake_here then
                            get_hit;               -- a monster attacks
                        end if;
                        scan_valid <= '0';
                        action <= A_NONE;
                    else
                        nx := player_x;
                        ny := player_y;
                        case scan_k is
                            when 0 => ny := player_y - 1;
                            when 1 => ny := player_y + 1;
                            when 2 => nx := player_x - 1;
                            when others => nx := player_x + 1;
                        end case;
                        if nx >= 0 and nx < MAP_W and ny >= 0 and ny < MAP_H then
                            aim(nx, ny);
                            scan_valid <= '1';
                        else
                            scan_valid <= '0'; -- off the map: skip
                        end if;
                        scan_k <= scan_k + 1;
                    end if;
            end case;
            end if;

            start <= mine;   -- one-clock pulse: start the flood fill

            -- start loading the level: start position, only the start tile dug,
            -- no flags, empty inventory; the map is copied in over the next
            -- 672 clocks. No flood fill: the player starts by digging.
            if need_load = '1' then
                player_x <= level_start_x(cur_level);
                player_y <= level_start_y(cur_level);
                player_dir <= Right;
                game_state <= (others => '0');
                game_state(level_start_y(cur_level) * MAP_W + level_start_x(cur_level)) <= '1';
                if keep_inv = '0' then   -- a fresh start (not just the next level)
                    tnt_count <= 0; pickaxe_count <= 0; lives_count <= 0;
                    shield_count <= 0; key_count <= 0; gold_count <= 0;
                end if;
                keep_inv <= '0';
                flags_left <= MINES(cur_level);
                action <= A_NONE;
                dead <= '0';
                won <= '0';
                atk_timer <= 0;
                atk_due <= '0';
                hurt_timer <= 0;
                pend <= (others => '0');
                need_load <= '0';
                loading <= '1';
                load_i <= 0;
                mine <= '0';
            end if;
        end if;
    end process;

    game_state_o    <= game_state;
    player_x_o      <= player_x;
    player_y_o      <= player_y;
    player_dir_o    <= player_dir;
    tnt_count_o     <= tnt_count;
    pickaxe_count_o <= pickaxe_count;
    lives_count_o   <= lives_count;
    shield_count_o  <= shield_count;
    key_count_o     <= key_count;
    gold_count_o    <= gold_count;
    digging_o       <= '1' when dig_timer > 0 else '0';
    dead_o          <= dead;
    press_o         <= press;
    flags_left_o    <= flags_left;
    level_o         <= cur_level;
    won_o           <= won;
    hurt_o          <= '1' when hurt_timer > 0 else '0';
    onoff           <= onoff_s;

    --process(clk)
    --begin
    --  if rising_edge(clk) then
    --      if step = '1' then
    --          case block_types(next_loc) is
    --              when Gold =>
    --                  -- logic for collecting gold
    --                  gold_count <= gold_count + 1;
    --              when Pickaxe =>
    --                  -- logic for collecting pickaxe
    --                  pickaxe_count <= pickaxe_count + 1;
    --              when TNT =>
    --                  tnt_count <= tnt_count + 1;
    --                  -- logic for collecting tnt
    --              when Lives =>
    --                  lives_count <= lives_count + 1;
    --                  -- logic for collecting lives
    --              when Shield =>
    --                  shield_count <= shield_count + 1;
    --                  -- logic for collecting shield
    --              when Key =>
    --                  key_count <= key_count + 1;
    --                  -- logic for collecting key
    --              when Monster =>
    --                  -- logic for encountering monster
    --              when Door =>
    --                  -- logic for opening door
    --              when Tunnel =>
    --                  -- logic for entering tunnel
    --              when Empty =>
    --                  -- logic for empty block (do nothing)
    --              when others =>
    --          end case;
    --      end if;
    --  end if;
    --end process;

    --process(clk)
    --begin
    --  if rising_edge(clk) then
    --      if tnt = '1' then
    --          if tnt_count > 0 then
    --              -- TNT explosion logic
    --              for i in 0 to 2 loop -- loop over 3x3 square around player
    --                  for j in 0 to 2 loop
    --                      if (block_types((player_y + i - 1)*MAP_W + player_x + j - 1) = Monster
    --                          or block_types((player_y + i - 1)*MAP_W + player_x + j - 1) = Bomb) then
    --                              block_types((player_y + i - 1)*MAP_W + player_x + j - 1) <= Empty; -- turn bombs and monsters into empty
    --                      end if;
    --                      game_state((player_y + i - 1)*MAP_W + player_x + j - 1) <= '1'; -- interact w/ surrounding blocks
    --                  end loop;
    --              end loop;
    --              tnt_count <= tnt_count - 1; -- lose 1 tnt
    --          end if;
    --          tnt <= '0';
    --      end if;
    --  end if;
    --end process;

    --process(clk) -- if pickaxe is selected
    --begin
    --  if rising_edge(clk) then
    --      if pickaxe = '1' then -- if pickaxe is selected
    --          if pickaxe_count > 0 then -- if player has enough pickaxes
    --              -- pickaxe logic
    --              if (game_state(next_loc) = '0' and block_types(next_loc) = Boulder) then -- if next loc is unvisited and a boulder
    --                  game_state(next_loc) <= '1'; -- pickaxe that boulder
    --                  pickaxe_count <= pickaxe_count - 1; -- lose a pickaxe
    --              end if;
    --          end if;
    --          pickaxe <= '0'; --unselect pickaxe
    --      end if;
    --  end if;
    --end process;

    --process(clk) -- if shovel is selected
    --begin
    --  if rising_edge(clk) then
    --      if shovel = '1' then -- if shovel is selected
    --          if (game_state(next_loc) = '0' and (block_types(next_loc) = Bomb or block_types(next_loc) = Empty)) then -- if next loc is unvisited and either a bomb or empty
    --              game_state(next_loc) <= '1'; -- uncover
    --          end if;
    --          shovel <= '0'; --unselect
    --      end if;
    --  end if;
    --end process;

    --process(clk)
    --begin
    --  if rising_edge(clk) then
    --      mine_delay <= shovel or tnt or pickaxe; -- TODO delay this??? done
    --      mine <= mine_delay;
    --  end if;
    --end process;

    --process(clk)
    --begin 
    --  if rising_edge(clk) then
    --      if mine = '1' then
    --          -- logic for mining a block
    --          -- specifically, make sure flood fill runs here.
    --      end if;
    --  end if;
    --end process;


    -- disregard this bc its more efficient to do in vga.vhd
    -- -- generating a frame of red, green, and blue values for each pixel in the frame based on the game state and player position
    -- process(clk)
    --  variable screen_idx_start : integer := START_CORNER;
    --  variable screen_idx_end : integer := START_CORNER;
    --  variable sprite_idx_start : integer := 0;
    --  variable sprite_idx_end : integer := 0;
    --  variable tile_x : integer := 0;
    --  variable tile_y : integer := 0;

    -- begin
    --     if rising_edge(clk) then
    --         -- set entire board to dark gray
    --         for i in 0 to NUM_PIXELS-1 loop -- gray background
    --             red(i*8+7 downto i*8) <= "01010101";
    --          green(i*8+7 downto i*8) <= "01010101";
    --          blue(i*8+7 downto i*8) <= "01010101";
    --         end loop;
    --         -- logic for generating frame
    --         for i in 0 to NUM_TILES-1 loop
    --             -- logic for setting red(i), green(i), blue(i) based on block_types(i) and game_state(i)
    --          tile_x := i mod 42;
    --          tile_y := i / 42;

    --          for j in 0 to SPRITE_SIZE-1 loop -- for each row in the sprite
    --              -- TODO. reminder sprite array is 15*15*8-1 downto 0 and screen is 640*480*8-1 downto 0 
    --              screen_idx_start := START_CORNER + (tile_x*SPRITE_SIZE + (tile_y*SPRITE_SIZE + j)*640)*8;
    --              screen_idx_end   := screen_idx_start + SPRITE_SIZE*8 - 1;

    --              sprite_idx_start := j*SPRITE_SIZE*8;
    --              sprite_idx_end   := sprite_idx_start + SPRITE_SIZE*8 - 1;

    --                 case(block_types(i)) is
    --                     when Bomb =>
    --                         red(screen_idx_end downto screen_idx_start) <= BOMB_SPRITE_RED(sprite_idx_end downto sprite_idx_start);
    --                      green(screen_idx_end downto screen_idx_start) <= BOMB_SPRITE_GREEN(sprite_idx_end downto sprite_idx_start);
    --                      blue(screen_idx_end downto screen_idx_start) <= BOMB_SPRITE_BLUE(sprite_idx_end downto sprite_idx_start);
    --                     when Empty =>
    --                         -- set red, green, blue for empty
    --                     when Gold =>
    --                         -- set red, green, blue for gold
    --                     when Pickaxe =>
    --                         -- set red, green, blue for pickaxe
    --                     when TNT =>
    --                         -- set red, green, blue for tnt
    --                     when Monster =>
    --                         -- set red, green, blue for monster
    --                     when Door =>
    --                         -- set red, green, blue for door
    --                     when Tunnel =>
    --                         -- set red, green, blue for tunnel
    --                     when Unbreakable =>
    --                         -- set red, green, blue for unbreakable
    --                     when Boulder =>
    --                         -- set red, green, blue for boulder
    --                     when Lives =>
    --                         -- set red, green, blue for lives
    --                     when Shield =>
    --                         -- set red, green, blue for shield
    --                     when Key =>
    --                         -- set red, green, blue for key
    --                 end case;
    --          end loop;
    --         end loop;
    --     end if;
    -- end process;

end architecture;

    

