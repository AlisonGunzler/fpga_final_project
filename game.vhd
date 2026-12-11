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
        DIG_CYCLES : integer := 6300000
    );
    port(
        clk:   in    std_logic;
        btn:   in    std_logic_vector(9 downto 0); -- (on/off, menu, up, down, left, right, tnt, pickaxe, shovel, flag)
        -- red:   out   std_logic_vector(2457599 downto 0); -- red values for each pixel in the frame (0-255)
        -- green: out   std_logic_vector(2457599 downto 0); -- green values for each pixel in the frame (0-255)
        -- blue:  out   std_logic_vector(2457599 downto 0); -- blue values for each pixel in the frame (0-255)
        block_types_o : out block_array;
        game_state_o  : out std_logic_vector(NUM_TILES-1 downto 0);
        flag_state_o  : out std_logic_vector(NUM_TILES-1 downto 0);
        player_x_o : out integer;
        player_y_o : out integer;
        player_dir_o : out direction_type;
        tnt_count_o: out integer range 0 to 10 := 0; -- inventory  -- TODO decide on max
        pickaxe_count_o: out integer range 0 to 10 := 0; -- inventory
        lives_count_o: out integer range 0 to 10 := 0; -- inventory
        shield_count_o: out integer range 0 to 10 := 0; -- inventory
        key_count_o: out integer range 0 to 10 := 0; --inventory
        gold_count_o: out integer range 0 to 10 := 0; --inventory
        onoff: out std_logic := '0';
        digging_o: out std_logic := '0'; -- '1' while the shovel animation should show
        dead_o: out std_logic := '0'; -- '1' after the player dies (game over)
        press_o: out std_logic_vector(9 downto 0); -- debug: '1' for one clock per registered press
        flags_left_o: out integer range 0 to 99 -- flags the player can still place
    );
end game;

architecture arch of game is
    -- component flood_fill is
    --     port(
    --         clk : in  std_logic;
    --         start : in  std_logic;
    --         block_types : in  block_array;
    --         revealed_in : in  std_logic_vector(NUM_TILES - 1 downto 0); -- game state
    --         revealed_out : out std_logic_vector(NUM_TILES - 1 downto 0); -- new game state
    --         done : out std_logic -- '1' when finished
    --     );
    -- end component;
    
    signal block_types : block_array := (others => Empty); -- what type of block is at each location, default to empty
    signal game_state  : std_logic_vector(NUM_TILES-1 downto 0) := (others => '0');
    -- signal new_game_state : std_logic_vector(NUM_TILES-1 downto 0);
    signal flag_state  : std_logic_vector(NUM_TILES-1 downto 0) := (others => '0');
    signal player_x: integer range 0 to MAP_W-1 := 0; -- x location of player (42 total)
    signal player_y: integer range 0 to MAP_H-1 := 0; -- y location of player (16 total)
    signal player_dir: direction_type := Right; -- direction of player facing
    signal tnt_count: integer range 0 to 10 := 0; -- inventory  -- TODO decide on max
    signal pickaxe_count: integer range 0 to 10 := 0; -- inventory
    signal lives_count: integer range 0 to 10 := 0; -- inventory
    signal shield_count: integer range 0 to 10 := 0; -- inventory
    signal key_count: integer range 0 to 10 := 0; --inventory
    signal gold_count: integer range 0 to 10 := 0; --inventory
    signal tnt_sel: std_logic := '0'; -- if selected by button
    signal pickaxe_sel: std_logic := '0'; -- if selected by button
    signal shovel: std_logic := '0'; -- if selected by button
    signal step: std_logic := '0'; -- if selected by button
    signal mine: std_logic := '0'; -- if we are currently mining
    signal mine_delay: std_logic := '0'; -- for one clock cycle delay for mine
    signal next_loc: integer range 0 to NUM_TILES-1 := 0; -- location of location to act on 
    signal dead : std_logic := '0';

    -- flags: you get one per mine in the level. Placing one counts down,
    -- taking one off (or TNT blowing up a flagged tile) gives it back.
    function count_mines return integer is
        variable n : integer := 0;
    begin
        for t in 0 to NUM_TILES-1 loop
            if level_map(level)(t) = Bomb then n := n + 1; end if;
        end loop;
        return n;
    end function;
    constant MINES : integer := count_mines;
    signal flags_left : integer range 0 to 99 := MINES;
    -- signal start : std_logic := '0';
    -- signal flood_done : std_logic := '0';
    -- signal flood_done_d : std_logic := '0';

    -- level loading: '1' at power-up and when the on/off button is pressed
    signal need_load  : std_logic := '1';
    signal load_flood : std_logic := '0'; -- run the flood fill from the start tile once loaded

    -- buttons: synchronized, debounced, and turned into one-clock "press" pulses
    type count_array is array(0 to 9) of integer range 0 to DEBOUNCE_CYCLES;
    signal btn_sync1, btn_sync2 : std_logic_vector(9 downto 0) := (others => '0');
    signal btn_stable : std_logic_vector(9 downto 0) := (others => '0');
    signal btn_count  : count_array := (others => 0);
    signal press      : std_logic_vector(9 downto 0) := (others => '0');

    -- shovel animation: counts down from DIG_CYCLES after each shovel press
    signal dig_timer  : integer range 0 to DIG_CYCLES := 0;

    -- created a function as this is used 4 times. Checks whether the block at a location can be moved into by the player. Returns true if the block is moveable, false otherwise.
    impure function can_move(location : integer) return boolean is
    begin
        -- a flagged tile is off limits (take the flag off first)
        if flag_state(location) = '1' then
            return false;
        end if;

        if block_types(location) = Empty and game_state(location) = '1' then
            return true;
        end if;

        if block_types(location) = Lives then return true; end if;
        if block_types(location) = Shield then return true; end if;
        if block_types(location) = Key then return true; end if;
        if block_types(location) = Pickaxe then return true; end if;
        if block_types(location) = TNT then return true; end if;
        if block_types(location) = Gold then return true; end if;

        if block_types(location) = Monster and game_state(location) = '1' then
            return true;
        end if;

        if block_types(location) = Door and game_state(location) = '1' then
            return true;
        end if;

        if block_types(location) = Tunnel and game_state(location) = '1' then
            return true;
        end if;

        if block_types(location) = Boulder and game_state(location) = '1' then
            return true;
        end if;

        return false;
    end function;

--  function step_block

--  function debounce(input : std_logic) return std_logic is -- TODO this is wrong
--      variable count: integer range 0 to 1000000 := 0;
--      variable output: std_logic := '0';
--  begin
--      if input = '1' then
--          count := count + 1;
--          if count > 100000 then
--              output := '1';
--          end if;
--      else
--          count := 0;
--          output := '0';
--      end if;
--      return output;
--  end function;
    
begin

    -- i think we can't have this outside of process, moving to game_state definition
    --game_state(player_y * 42 + player_x) <= '1'; -- set block at player location to interacted with
    -- TODO more presetting, create arrays for levels, button debouncing

    -- flood_fill_inst : flood_fill port map (clk=>clk, start=>start, block_types=>block_types,
    --                                        revealed_in=>game_state, revealed_out=>new_game_state,
    --                                        done=>flood_done
    --                                       );
        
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
            if press(8) = '1' then
                dig_timer <= DIG_CYCLES;
            elsif dig_timer > 0 then
                dig_timer <= dig_timer - 1;
            end if;
        end if;
    end process;
    digging_o <= '1' when dig_timer > 0 else '0';
    dead_o <= dead;
    press_o <= press;
    flags_left_o <= flags_left;

    process(clk)
        variable ft : integer range 0 to NUM_TILES-1;     -- the tile the flag button acts on
        variable ft_ok : boolean;                         -- it's on the map
        variable flags_back : integer range 0 to 9;       -- flags TNT blew up
    begin
        if rising_edge(clk) then
            -- copy the flood fill result once, on the clock its done goes high
            -- flood_done_d <= flood_done;
            -- if flood_done = '1' and flood_done_d = '0' then
            --     game_state <= new_game_state;
            -- end if;
            -- block_types(player_y * 42 + player_x) <= Player; -- we shouldnt have this bc it erases the contents of the array
            if press(0) = '1' then -- on/off button: turn on and start the level fresh
                onoff <= '1';
                need_load <= '1';
            elsif dead = '1' then
                null; -- game over: every button except on/off (restart) is ignored
            elsif press(1) = '1' then -- menu button
                onoff <= '0';
            elsif press(2) = '1' then -- up button
                player_dir <= Up; 
                if player_y > 0 then
                    if can_move((player_y-1) * MAP_W + player_x) then
                        player_y <= player_y - 1;
                        game_state((player_y-1) * MAP_W + player_x) <= '1'; -- update block at new location
                        step <= '1'; -- set step to be used in the next clock cycle
                        next_loc <= (player_y-1) * MAP_W + player_x;
                    end if;
                end if;
            elsif press(3) = '1' then -- down button  
                player_dir <= Down; 
                if player_y < MAP_H-1 then
                    if can_move((player_y+1) * MAP_W + player_x) then
                        player_y <= player_y + 1;
                        game_state((player_y+1) * MAP_W + player_x) <= '1'; -- update block at new location
                        step <= '1'; -- set step to be used in the next clock cycle
                        next_loc <= (player_y+1) * MAP_W + player_x;
                    end if;
                end if;
            elsif press(4) = '1' then -- left button
                player_dir <= Left; 
                if player_x > 0 then
                    if can_move(player_y * MAP_W + (player_x-1)) then
                        player_x <= player_x - 1;
                        game_state(player_y * MAP_W + (player_x-1)) <= '1'; -- update block at new location
                        step <= '1'; -- set step to be used in the next clock cycle
                        next_loc <= player_y * MAP_W + (player_x-1);
                    end if;
                end if;
            elsif press(5) = '1' then -- right button 
                player_dir <= Right; 
                if player_x < MAP_W-1 then
                    if can_move(player_y * MAP_W + (player_x+1)) then
                        player_x <= player_x + 1;
                        game_state(player_y * MAP_W + (player_x+1)) <= '1'; -- update block at new location
                        step <= '1'; -- set step to be used in the next clock cycle
                        next_loc <= player_y * MAP_W + (player_x+1);
                    end if;
                end if;
            elsif press(6) = '1' then -- tnt button
                --tnt_count <= tnt_count - 1; -- TODO fix case where ct = 0
                tnt_sel <= '1'; -- set tnt to be used in the next clock cycle
                next_loc <= player_y * MAP_W + player_x; -- location of block to act on
            elsif press(7) = '1' then -- pickaxe button
                -- the tile in front, only if it's on the map (off the edge: do nothing)
                case player_dir is
                    when Up =>
                        if player_y > 0 then
                            pickaxe_sel <= '1';
                            next_loc <= (player_y-1) * MAP_W + player_x;
                        end if;
                    when Right =>
                        if player_x < MAP_W-1 then
                            pickaxe_sel <= '1';
                            next_loc <= player_y * MAP_W + (player_x+1);
                        end if;
                    when Down =>
                        if player_y < MAP_H-1 then
                            pickaxe_sel <= '1';
                            next_loc <= (player_y+1) * MAP_W + player_x;
                        end if;
                    when Left =>
                        if player_x > 0 then
                            pickaxe_sel <= '1';
                            next_loc <= player_y * MAP_W + (player_x-1);
                        end if;
                end case;
            elsif press(8) = '1' then -- shovel button    
                --shovel_count <= shovel_count - 1;
                -- the tile in front, only if it's on the map (off the edge: do nothing)
                case player_dir is
                    when Up =>
                        if player_y > 0 then
                            shovel <= '1';
                            next_loc <= (player_y-1) * MAP_W + player_x;
                        end if;
                    when Right =>
                        if player_x < MAP_W-1 then
                            shovel <= '1';
                            next_loc <= player_y * MAP_W + (player_x+1);
                        end if;
                    when Down =>
                        if player_y < MAP_H-1 then
                            shovel <= '1';
                            next_loc <= (player_y+1) * MAP_W + player_x;
                        end if;
                    when Left =>
                        if player_x > 0 then
                            shovel <= '1';
                            next_loc <= player_y * MAP_W + (player_x-1);
                        end if;
                end case;
            elsif press(9) = '1' then -- flag button: put a flag on the undug tile in front, or take it off
                ft_ok := false;
                ft := 0;
                case player_dir is      -- the tile in front, if it's on the map
                    when Up =>
                        if player_y > 0 then ft_ok := true; ft := (player_y-1) * MAP_W + player_x; end if;
                    when Right =>
                        if player_x < MAP_W-1 then ft_ok := true; ft := player_y * MAP_W + (player_x+1); end if;
                    when Down =>
                        if player_y < MAP_H-1 then ft_ok := true; ft := (player_y+1) * MAP_W + player_x; end if;
                    when Left =>
                        if player_x > 0 then ft_ok := true; ft := player_y * MAP_W + (player_x-1); end if;
                end case;
                if ft_ok and game_state(ft) = '0' then
                    if flag_state(ft) = '1' then
                        flag_state(ft) <= '0';           -- take the flag back
                        flags_left <= flags_left + 1;
                    elsif flags_left > 0 then
                        flag_state(ft) <= '1';           -- place a flag
                        flags_left <= flags_left - 1;
                    end if;                              -- no flags left: nothing happens
                end if;
            end if;

            if step = '1' then
                case block_types(next_loc) is
                    when Gold =>
                        -- logic for collecting gold
                        gold_count <= gold_count + 1;
                        block_types(next_loc) <= Empty; -- picked up
                    when Pickaxe =>
                        -- logic for collecting pickaxe
                        pickaxe_count <= pickaxe_count + 1;
                        block_types(next_loc) <= Empty;
                    when TNT =>
                        tnt_count <= tnt_count + 1;
                        block_types(next_loc) <= Empty;
                        -- logic for collecting tnt
                    when Lives =>
                        lives_count <= lives_count + 1;
                        block_types(next_loc) <= Empty;
                        -- logic for collecting lives
                    when Shield =>
                        shield_count <= shield_count + 1;
                        block_types(next_loc) <= Empty;
                        -- logic for collecting shield
                    when Key =>
                        key_count <= key_count + 1;
                        block_types(next_loc) <= Empty;
                        -- logic for collecting key
                    when Monster =>
                        if (lives_count > 0) then -- a spare life saves you
                            lives_count <= lives_count - 1;
                        else
                            dead <= '1';
                        end if;
                    when Door =>
                        -- logic for opening door
                        onoff <= '1'; -- for now just turn off
                    when Tunnel =>
                        -- logic for entering tunnel
                    when Empty =>
                        -- logic for empty block (do nothing)
                    when others =>
                end case;
                step <= '0';
            elsif tnt_sel = '1' then
                if tnt_count > 0 then
                    -- TNT explosion logic
                    flags_back := 0;
                    for i in 0 to 2 loop -- loop over 3x3 square around player
                        for j in 0 to 2 loop
                            -- skip the tiles that are off the map
                            if player_y + i - 1 >= 0 and player_y + i - 1 < MAP_H and
                               player_x + j - 1 >= 0 and player_x + j - 1 < MAP_W then
                                if (block_types((player_y + i - 1)*MAP_W + player_x + j - 1) = Monster
                                    or block_types((player_y + i - 1)*MAP_W + player_x + j - 1) = Bomb) then
                                        block_types((player_y + i - 1)*MAP_W + player_x + j - 1) <= Empty; -- turn bombs and monsters into empty
                                end if;
                                game_state((player_y + i - 1)*MAP_W + player_x + j - 1) <= '1'; -- interact w/ surrounding blocks
                                if flag_state((player_y + i - 1)*MAP_W + player_x + j - 1) = '1' then
                                    flag_state((player_y + i - 1)*MAP_W + player_x + j - 1) <= '0'; -- the flag is blown up:
                                    flags_back := flags_back + 1;                                    -- give it back
                                end if;
                            end if;
                        end loop;
                    end loop;
                    flags_left <= flags_left + flags_back;
                    tnt_count <= tnt_count - 1; -- lose 1 tnt
                end if;
                tnt_sel <= '0';
            elsif pickaxe_sel = '1' then
                if pickaxe_count > 0 then -- if player has enough pickaxes
                    -- pickaxe logic
                    if (game_state(next_loc) = '0' and flag_state(next_loc) = '0' and block_types(next_loc) = Boulder) then -- if next loc is unvisited, not flagged, and a boulder
                        game_state(next_loc) <= '1'; -- pickaxe that boulder
                        pickaxe_count <= pickaxe_count - 1; -- lose a pickaxe
                    end if;
                end if;
                pickaxe_sel <= '0'; --unselect pickaxe
            elsif shovel = '1' then
                -- a flagged tile is protected: take the flag off first to dig it
                if (game_state(next_loc) = '0' and flag_state(next_loc) = '0' and (block_types(next_loc) = Bomb or block_types(next_loc) = Empty)) then -- if next loc is unvisited, not flagged, and either a bomb or empty
                    game_state(next_loc) <= '1'; -- uncover
                end if;

                if (game_state(next_loc) = '0' and flag_state(next_loc) = '0' and block_types(next_loc) = Bomb) then
                    if (lives_count > 0) then -- a spare life saves you
                        lives_count <= lives_count - 1;
                    else
                        dead <= '1';
                    end if;
                end if;
                shovel <= '0'; --unselect
            end if;

            mine <= tnt_sel or pickaxe_sel or shovel or load_flood; -- don't need mine delay now, it's automatically delayed bc clocked process
            
            -- start <= mine;   -- one-clock pulse

            -- load the level: map, start position, nothing dug or flagged, empty
            -- inventory; then reveal the start tile and flood fill from it
            load_flood <= '0';
            if need_load = '1' then
                block_types <= level_map(level);
                player_x <= level_start_x(level);
                player_y <= level_start_y(level);
                player_dir <= Right;
                game_state <= (others => '0');
                game_state(level_start_y(level) * MAP_W + level_start_x(level)) <= '1';
                flag_state <= (others => '0');
                flags_left <= MINES;
                tnt_count <= 0; pickaxe_count <= 0; lives_count <= 0;
                shield_count <= 0; key_count <= 0; gold_count <= 0;
                step <= '0'; tnt_sel <= '0'; pickaxe_sel <= '0'; shovel <= '0';
                dead <= '0';
                need_load <= '0';
                load_flood <= '1';
            end if;
        end if;
    end process;

    block_types_o   <= block_types;
        game_state_o    <= game_state;
        flag_state_o    <= flag_state;
        player_x_o      <= player_x;
        player_y_o      <= player_y;
        player_dir_o    <= player_dir;
        tnt_count_o     <= tnt_count;
        pickaxe_count_o <= pickaxe_count;
        lives_count_o   <= lives_count;
        shield_count_o  <= shield_count;
        key_count_o     <= key_count;
    gold_count_o    <= gold_count;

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

    

