library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;
library UNISIM;
use UNISIM.vcomponents.all;
library work;
use work.game_pkg.ALL;
use work.sprite_pkg.ALL;

entity vga is
	port(
		clk:   in    std_logic;
		btn:   in    std_logic_vector(9 downto 0);
		tx:    out   std_logic;
		red:   out   std_logic_vector(1 downto 0);
		green: out   std_logic_vector(1 downto 0);
		blue:  out   std_logic_vector(1 downto 0);
		hsync: out   std_logic;
		vsync: out   std_logic;
		-- debug: the two green LEDs show the raw up/down button inputs
		led:   out   std_logic_vector(1 downto 0)
	);
end vga;

architecture arch of vga is
    signal clkfb : std_logic;
    signal clkfx : std_logic;
    signal hcount : unsigned(9 downto 0) := (others => '0');
    signal vcount : unsigned(9 downto 0) := (others => '0');
    signal blank : std_logic;
    signal frame : std_logic;

    -- start screen (shown while the game is off). Sizes are powers of two so
    -- finding the letter / pixel needs no dividers, only bit shifts.
    signal frame_count : unsigned(5 downto 0) := (others => '0');  -- counts frames
    constant TITLE_TEXT : string(1 to 11) := "MINESWEEPER";
    constant TITLE_X    : integer := 150;  -- 4x letters, one every 32 pixels
    constant TITLE_Y    : integer := 100;
    constant SUB_TEXT   : string(1 to 9)  := "ADVENTURE";
    constant SUB_X      : integer := 251;  -- 2x letters, one every 16 pixels
    constant SUB_Y      : integer := 145;
    constant PICS_X     : integer := 226;  -- bomb, miner, gold at 4x, one every 64 pixels
    constant PICS_Y     : integer := 200;
    constant PRESS_TEXT : string(1 to 11) := "PRESS START";
    constant PRESS_X    : integer := 235;
    constant PRESS_Y    : integer := 320;

    -- is pixel (fx, fy) of the 5x7 letter c lit?
    function font_on(c : character; fx, fy : integer) return boolean is
        variable a : alphanum_t;
    begin
        if fx < 0 or fx > 4 or fy < 0 or fy > 6 then
            return false;
        end if;
        a := alphanum5x7(c);
        return a(fy * 5 + fx) = '1';
    end function;

    signal blocks : block_array;
    signal gs : std_logic_vector(NUM_TILES-1 downto 0);
    signal fs : std_logic_vector(NUM_TILES-1 downto 0);

    signal player_x : integer;
    signal player_y : integer;
    signal player_dir : direction_type;

    -- Inventory signals
    signal tnt_count : integer range 0 to 10;
    signal pickaxe_count : integer range 0 to 10;
    signal lives_count : integer range 0 to 10;
    signal shield_count : integer range 0 to 10;
    signal key_count : integer range 0 to 10;
    signal gold_count : integer range 0 to 10;
	signal onoff : std_logic;
	signal digging : std_logic; -- '1' while the shovel animation shows
	signal dead : std_logic; -- '1' after the player dies: show GAME OVER
	signal flags_left : integer range 0 to 99; -- flags the player can still place

	-- Button tester (debug), in the gray area under the map. For each button:
	-- a label, a box that's green while the FPGA sees the pin high, and a
	-- digit that counts the presses the game registered (after debouncing).
	-- Set DEBUG_BUTTONS to false to hide it.
	constant DEBUG_BUTTONS : boolean := true;
	constant BTN_LABELS : string(1 to 10) := "OMUDLRTPSF";  -- on/off, menu, up, down, left, right, tnt, pickaxe, shovel, flag
	constant DBG_X : integer := 16;   -- one column every 32 pixels
	constant DBG_Y : integer := 260;
	type press_count_t is array(0 to 9) of integer range 0 to 9;
	signal press_seen  : std_logic_vector(9 downto 0);
	signal press_count : press_count_t := (others => 0);

	-- where GAME OVER goes: the gray area under the map, centered; one
	-- 15x15 cell per letter (the same 2x font as the numbers)
	constant GAME_OVER_TEXT : string(1 to 9) := "GAME OVER";
	constant GAME_OVER_X : integer := 320 - (9 * 15) / 2;
	constant GAME_OVER_Y : integer := 320;

    component game is
        port(
            clk          : in std_logic;
            btn          : in std_logic_vector(9 downto 0);
            block_types_o  : out block_array;
            game_state_o   : out std_logic_vector(NUM_TILES-1 downto 0);
            flag_state_o   : out std_logic_vector(NUM_TILES-1 downto 0);
            player_x_o     : out integer;
            player_y_o     : out integer;
            player_dir_o   : out direction_type;
            tnt_count_o    : out integer range 0 to 10;
            pickaxe_count_o: out integer range 0 to 10;
            lives_count_o  : out integer range 0 to 10;
            shield_count_o : out integer range 0 to 10;
            key_count_o    : out integer range 0 to 10;
            gold_count_o   : out integer range 0 to 10;
			onoff		 : out std_logic;
			digging_o	 : out std_logic;
			dead_o		 : out std_logic;
			press_o		 : out std_logic_vector(9 downto 0);
			flags_left_o	 : out integer range 0 to 99
        );
    end component;

begin

    game_inst : game
	port map (
		clk           => clkfx,
		btn           => btn,
		block_types_o   => blocks,
		game_state_o    => gs,
		flag_state_o    => fs,
		player_x_o      => player_x,
		player_y_o      => player_y,
		player_dir_o    => player_dir,
		tnt_count_o     => tnt_count,
		pickaxe_count_o => pickaxe_count,
		lives_count_o   => lives_count,
		shield_count_o  => shield_count,
		key_count_o     => key_count,
		gold_count_o    => gold_count,
		onoff 		  => onoff,
		digging_o       => digging,
		dead_o          => dead,
		press_o         => press_seen,
		flags_left_o    => flags_left
	);

	tx<='1';

	-- debug: LED 0 lights while the FPGA sees the up input high, LED 1 the down
	-- input. Press each button and check that only its own LED lights.
	led(0) <= btn(2);
	led(1) <= btn(3);

	------------------------------------------------------------------
	-- Clock management tile
	--
	-- Input clock: 12 MHz
	-- Output clock: 25.2 MHz
	--
	-- CLKFBOUT_MULT_F: 50.875
	-- CLKOUT0_DIVIDE_F: 24.250
	-- DIVCLK_DIVIDE: 1
	------------------------------------------------------------------
	cmt: MMCME2_BASE generic map (
		-- Jitter programming (OPTIMIZED, HIGH, LOW)
		BANDWIDTH=>"OPTIMIZED",
		-- Multiply value for all CLKOUT (2.000-64.000).
		CLKFBOUT_MULT_F=>50.875,
		-- Phase offset in degrees of CLKFB (-360.000-360.000).
		CLKFBOUT_PHASE=>0.0,
		-- Input clock period in ns to ps resolution (i.e. 33.333 is 30 MHz).
		CLKIN1_PERIOD=>83.333,
		-- Divide amount for each CLKOUT (1-128)
		CLKOUT1_DIVIDE=>1,
		CLKOUT2_DIVIDE=>1,
		CLKOUT3_DIVIDE=>1,
		CLKOUT4_DIVIDE=>1,
		CLKOUT5_DIVIDE=>1,
		CLKOUT6_DIVIDE=>1,
		-- Divide amount for CLKOUT0 (1.000-128.000):
		CLKOUT0_DIVIDE_F=>24.250,
		-- Duty cycle for each CLKOUT (0.01-0.99):
		CLKOUT0_DUTY_CYCLE=>0.5,
		CLKOUT1_DUTY_CYCLE=>0.5,
		CLKOUT2_DUTY_CYCLE=>0.5,
		CLKOUT3_DUTY_CYCLE=>0.5,
		CLKOUT4_DUTY_CYCLE=>0.5,
		CLKOUT5_DUTY_CYCLE=>0.5,
		CLKOUT6_DUTY_CYCLE=>0.5,
		-- Phase offset for each CLKOUT (-360.000-360.000):
		CLKOUT0_PHASE=>0.0,
		CLKOUT1_PHASE=>0.0,
		CLKOUT2_PHASE=>0.0,
		CLKOUT3_PHASE=>0.0,
		CLKOUT4_PHASE=>0.0,
		CLKOUT5_PHASE=>0.0,
		CLKOUT6_PHASE=>0.0,
		-- Cascade CLKOUT4 counter with CLKOUT6 (FALSE, TRUE)
		CLKOUT4_CASCADE=>FALSE,
		-- Master division value (1-106)
		DIVCLK_DIVIDE=>1,
		-- Reference input jitter in UI (0.000-0.999).
		REF_JITTER1=>0.0,
		-- Delays DONE until MMCM is locked (FALSE, TRUE)
		STARTUP_WAIT=>FALSE
	) port map (
		-- User Configurable Clock Outputs:
		CLKOUT0=>clkfx,  -- 1-bit output: CLKOUT0
		CLKOUT0B=>open,  -- 1-bit output: Inverted CLKOUT0
		CLKOUT1=>open,   -- 1-bit output: CLKOUT1
		CLKOUT1B=>open,  -- 1-bit output: Inverted CLKOUT1
		CLKOUT2=>open,   -- 1-bit output: CLKOUT2
		CLKOUT2B=>open,  -- 1-bit output: Inverted CLKOUT2
		CLKOUT3=>open,   -- 1-bit output: CLKOUT3
		CLKOUT3B=>open,  -- 1-bit output: Inverted CLKOUT3
		CLKOUT4=>open,   -- 1-bit output: CLKOUT4
		CLKOUT5=>open,   -- 1-bit output: CLKOUT5
		CLKOUT6=>open,   -- 1-bit output: CLKOUT6
		-- Clock Feedback Output Ports:
		CLKFBOUT=>clkfb,-- 1-bit output: Feedback clock
		CLKFBOUTB=>open, -- 1-bit output: Inverted CLKFBOUT
		-- MMCM Status Ports:
		LOCKED=>open,    -- 1-bit output: LOCK
		-- Clock Input:
		CLKIN1=>clk,   -- 1-bit input: Clock
		-- MMCM Control Ports:
		PWRDWN=>'0',     -- 1-bit input: Power-down
		RST=>'0',        -- 1-bit input: Reset
		-- Clock Feedback Input Port:
		CLKFBIN=>clkfb  -- 1-bit input: Feedback clock
	);

	------------------------------------------------------------------
	-- VGA display counters
	--
	-- Pixel clock: 25.175 MHz (actual: 25.2 MHz)
	-- Horizontal count (active low sync):
	--     0 to 639: Active video
	--     640 to 799: Horizontal blank
	--     656 to 751: Horizontal sync (active low)
	-- Vertical count (active low sync):
	--     0 to 479: Active video
	--     480 to 524: Vertical blank
	--     490 to 491: Vertical sync (active low)
	------------------------------------------------------------------
	process(clkfx)
	begin
		if rising_edge(clkfx) then
			-- Pixel position counters
			if (hcount>=to_unsigned(799,10)) then
				hcount<=(others=>'0');
				if (vcount>=to_unsigned(524,10)) then
					vcount<=(others=>'0');
				else
					vcount<=vcount+1;
				end if;
			else
				hcount<=hcount+1;
			end if;
			-- Sync, blank and frame
			-- button tester: count each registered press (0-9, then 0 again)
			for i in 0 to 9 loop
				if press_seen(i) = '1' then
					if press_count(i) = 9 then press_count(i) <= 0;
					else press_count(i) <= press_count(i) + 1; end if;
				end if;
			end loop;

			if (hcount>=to_unsigned(656,10)) and
				(hcount<=to_unsigned(751,10)) then
				hsync<='0';
			else
				hsync<='1';
			end if;
			if (vcount>=to_unsigned(490,10)) and
				(vcount<=to_unsigned(491,10)) then
				vsync<='0';
			else
				vsync<='1';
			end if;
			if (hcount>=to_unsigned(640,10)) or
				(vcount>=to_unsigned(480,10)) then
				blank<='1';
			else
				blank<='0';
			end if;
			if (hcount=to_unsigned(640,10)) and
				(vcount=to_unsigned(479,10)) then
				frame<='1';
				frame_count <= frame_count + 1;  -- for the blinking PRESS START
			else
				frame<='0';
			end if;
		end if;
			
	end process;

	process(hcount, vcount, blank, onoff,
        blocks, gs, fs,
        player_x, player_y, player_dir,
        tnt_count, pickaxe_count, lives_count,
        shield_count, key_count, gold_count, digging, dead, frame_count,
        btn, press_count, flags_left)
		variable x, y : integer;
		variable tile_x, tile_y : integer;
		variable idx : integer;
		variable item_idx  : integer;
		variable item_x    : integer;
		variable sprite_id : integer;
		variable count_val : integer range 0 to 99;
		variable char_to_draw : character;
		variable char_px_x : integer range 0 to 14;
		variable char_px_y : integer range 0 to 14;
		variable sprite_x, sprite_y : integer;
		variable pixval : sprite_color_t;
		-- start screen
		variable sx, sy : integer range 0 to 1023;  -- position inside a block of the start screen
		variable cell   : integer range 0 to 63;    -- which letter / picture
		variable sp_id  : integer;
	begin
		red   <= "00";
		green <= "00";
		blue  <= "00";
		pixval := x"000";

		if blank = '0' and onoff = '1' then
			x := to_integer(hcount);
			y := to_integer(vcount);

			-- Brown background for bottom bar
			if y >= 420 then

				-- Brown background across the entire bar
				pixval := SPRITE_PALETTE(7);

				-- 7 slots of 85 pixels: the 6 items, then the flags left
				if x >= 10 and x < 10 + 7 * 85 and
				y >= 442 and y < 457 then

					item_idx := (x - 10) / 85;
					item_x := (x - 10) mod 85;

					-- Select inventory item
					case item_idx is
						when 0 =>
							sprite_id := 14;
							count_val := gold_count;

						when 1 =>
							sprite_id := 22;
							count_val := shield_count;

						when 2 =>
							sprite_id := 23;
							count_val := tnt_count;

						when 3 =>
							sprite_id := 15;
							count_val := pickaxe_count;

						when 4 =>
							sprite_id := 21;
							count_val := lives_count;

						when 5 =>
							sprite_id := 24;
							count_val := key_count;

						when 6 =>
							sprite_id := FLAG_SPRITE;  -- flags you can still place
							count_val := flags_left;

						when others =>
							sprite_id := 13;
							count_val := 0;
					end case;

					-- Draw the 15x15 inventory icon
					if item_x < 15 then

						if sprite_index(sprite_id, item_x, y - 442) /= 0 then -- transparent: keep the brown bar
							pixval := SPRITE_PALETTE(sprite_index(sprite_id, item_x, y - 442));
						end if;

					-- Draw the count beside the icon
					elsif item_x >= 20 and item_x < 50 then

						char_px_x := (item_x - 20) mod 15;
						char_px_y := y - 442;

						if item_x < 35 then
							char_to_draw := digit_char(count_val / 10);
						else
							char_to_draw := digit_char(count_val mod 10);
						end if;

						if big_char_on(char_to_draw, char_px_x, char_px_y) then
							pixval := SPRITE_PALETTE(10);
						end if;

					end if;
				end if;

				-- Output color
				red   <= pixval(11 downto 10);
				green <= pixval(7 downto 6);
				blue  <= pixval(3 downto 2);

			-- Gray border
			elsif (x < GRID_START_X) or
			(x >= (GRID_START_X + MAP_W * SPRITE_SIZE)) or
			(y < GRID_START_Y) or
			(y >= (GRID_START_Y + MAP_H * SPRITE_SIZE)) then

				red   <= "10";
				green <= "10";
				blue  <= "10"; -- TODO make this textured

				-- button tester (debug)
				if DEBUG_BUTTONS and y >= DBG_Y and y < DBG_Y + 52 and
				   x >= DBG_X and x < DBG_X + 10 * 32 then
					sx := x - DBG_X;
					cell := sx / 32;           -- which button
					sx := sx mod 32;           -- x inside its column
					sy := y - DBG_Y;
					if sy < 14 then
						-- label letter (2x font)
						if font_on(BTN_LABELS(cell + 1), sx / 2, sy / 2) then
							red <= "11"; green <= "11"; blue <= "11";
						end if;
					elsif sy >= 18 and sy < 34 and sx < 16 then
						-- box: green while the pin is high, dark gray otherwise
						if btn(cell) = '1' then
							red <= "00"; green <= "11"; blue <= "00";
						else
							red <= "01"; green <= "01"; blue <= "01";
						end if;
					elsif sy >= 38 then
						-- how many presses the game registered (0-9, wraps)
						if font_on(digit_char(press_count(cell)), sx / 2, (sy - 38) / 2) then
							red <= "11"; green <= "11"; blue <= "00";
						end if;
					end if;
				end if;

				-- GAME OVER in red under the map once the player has died
				if dead = '1' and y >= GAME_OVER_Y and y < GAME_OVER_Y + 15 and
				   x >= GAME_OVER_X and x < GAME_OVER_X + 9 * 15 then
					if big_char_on(GAME_OVER_TEXT((x - GAME_OVER_X) / 15 + 1),
					               (x - GAME_OVER_X) mod 15, y - GAME_OVER_Y) then
						red   <= "11";
						green <= "00";
						blue  <= "00";
					end if;
				end if;

			else
				-- Find tile coordinates
				tile_x := (x - GRID_START_X) / SPRITE_SIZE;
				tile_y := (y - GRID_START_Y) / SPRITE_SIZE;

				-- Convert to array index
				idx := tile_y * MAP_W + tile_x;

				-- Local pixel coordinates within tile
				sprite_x := (x - GRID_START_X) mod SPRITE_SIZE;
				sprite_y := (y - GRID_START_Y) mod SPRITE_SIZE;

				-- Get sprite
				if tile_x = player_x and tile_y = player_y then

					-- Player always takes priority
					-- shoveling (for a moment after the shovel button) or standing
					case player_dir is
						when UP =>
							if digging = '1' then sprite_id := MINER_UP_SHOVEL;
							else sprite_id := MINER_UP_IDLE; end if;

						when DOWN =>
							if digging = '1' then sprite_id := MINER_DOWN_SHOVEL;
							else sprite_id := MINER_DOWN_IDLE; end if;

						when RIGHT =>
							if digging = '1' then sprite_id := MINER_RIGHT_SHOVEL;
							else sprite_id := MINER_RIGHT_IDLE; end if;

						when LEFT =>
							-- the right-facing sprites, mirrored
							if digging = '1' then sprite_id := MINER_RIGHT_SHOVEL;
							else sprite_id := MINER_RIGHT_IDLE; end if;
							sprite_x := 14 - sprite_x;
					end case;

				-- Bombs and monsters are hidden until revealed
				elsif blocks(idx) = Bomb or blocks(idx) = Monster then

					if gs(idx) = '1' then
						sprite_id := block_sprite(blocks(idx));
					else
						sprite_id := EMPTY_SPRITE;
					end if;

				-- Doors and tunnels are always visible
				elsif blocks(idx) = Door or blocks(idx) = Tunnel then
					sprite_id := block_sprite(blocks(idx));

				-- Empty tiles must be revealed before displaying floor/numbers
				elsif blocks(idx) = Empty then
					if gs(idx) = '1' then
						sprite_id := FLOOR_SPRITE;
					else
						sprite_id := EMPTY_SPRITE;
					end if;

				-- Items and other special blocks are initially visible
				else

					if gs(idx) = '1' then
						sprite_id := FLOOR_SPRITE;
					else
						sprite_id := block_sprite(blocks(idx));
					end if;

				end if;

				-- Only calculate surrounding numbers for revealed floor tiles
				if sprite_id /= FLOOR_SPRITE then
					idx := NUM_TILES;
				end if;

				-- Get pixel color
				pixval := get_sprite_pixel(
					sprite_id,
					sprite_x,
					sprite_y,
					idx
				);

				-- A flag on an undug tile is drawn on top of it: where the flag
				-- sprite is transparent, the tile (e.g. the stone) shows through.
				-- (idx was set to NUM_TILES above unless the tile is floor, so
				-- use the tile's own index again here.)
				if not (tile_x = player_x and tile_y = player_y) and
				   fs(tile_y * MAP_W + tile_x) = '1' and gs(tile_y * MAP_W + tile_x) = '0' then
					if sprite_index(FLAG_SPRITE, sprite_x, sprite_y) /= 0 then
						pixval := SPRITE_PALETTE(sprite_index(FLAG_SPRITE, sprite_x, sprite_y));
					end if;
				end if;

				-- Output RGB
				red   <= pixval(11 downto 10);
				green <= pixval(7 downto 6);
				blue  <= pixval(3 downto 2);
			end if;

		------------------------------------------------------------------
		-- Start screen, while the game is off (before the start button,
		-- and after the menu button)
		------------------------------------------------------------------
		elsif blank = '0' and onoff = '0' then
			x := to_integer(hcount);
			y := to_integer(vcount);
			pixval := SPRITE_PALETTE(6);  -- dark brown background

			if y < 15 or y >= 465 then
				-- a row of unmined stone along the top and the bottom
				sx := x mod 16;
				if y < 15 then sy := y; else sy := y - 465; end if;
				if sx < 15 then
					pixval := get_sprite_pixel(EMPTY_SPRITE, sx, sy, NUM_TILES);
				else
					pixval := SPRITE_PALETTE(3);  -- dark line between the stones
				end if;

			elsif y >= TITLE_Y and y < TITLE_Y + 28 and x >= TITLE_X and x < TITLE_X + 11 * 32 then
				-- MINESWEEPER: 4x letters (20x28), one every 32 pixels
				sx := x - TITLE_X;
				sy := y - TITLE_Y;
				cell := sx / 32;
				if font_on(TITLE_TEXT(cell + 1), (sx mod 32) / 4, sy / 4) then
					pixval := SPRITE_PALETTE(9);  -- yellow
				end if;

			elsif y >= SUB_Y and y < SUB_Y + 14 and x >= SUB_X and x < SUB_X + 9 * 16 then
				-- ADVENTURE: 2x letters (10x14), one every 16 pixels
				sx := x - SUB_X;
				sy := y - SUB_Y;
				cell := sx / 16;
				if font_on(SUB_TEXT(cell + 1), (sx mod 16) / 2, sy / 2) then
					pixval := SPRITE_PALETTE(5);  -- light gray
				end if;

			elsif y >= PICS_Y and y < PICS_Y + 60 and x >= PICS_X and x < PICS_X + 3 * 64 then
				-- a bomb, the miner and gold, each sprite drawn 4x (60x60)
				sx := x - PICS_X;
				sy := y - PICS_Y;
				cell := sx / 64;
				case cell is
					when 0 => sp_id := BOMB_SPRITE;
					when 1 => sp_id := MINER_DOWN_IDLE;
					when others => sp_id := GOLD_SPRITE;
				end case;
				if (sx mod 64) / 4 < 15 then
					if sprite_index(sp_id, (sx mod 64) / 4, sy / 4) /= 0 then
						pixval := SPRITE_PALETTE(sprite_index(sp_id, (sx mod 64) / 4, sy / 4));
					end if;
				end if;

			elsif y >= PRESS_Y and y < PRESS_Y + 14 and x >= PRESS_X and x < PRESS_X + 11 * 16 then
				-- PRESS START: 2x letters, blinking (on for 32 frames, off for 32)
				sx := x - PRESS_X;
				sy := y - PRESS_Y;
				cell := sx / 16;
				if frame_count(5) = '0' and font_on(PRESS_TEXT(cell + 1), (sx mod 16) / 2, sy / 2) then
					pixval := SPRITE_PALETTE(2);  -- white
				end if;
			end if;

			red   <= pixval(11 downto 10);
			green <= pixval(7 downto 6);
			blue  <= pixval(3 downto 2);
		end if;
	end process;


	-- 	function get_sprite_pixel(
	--     sprite_id : integer;
	--     x         : integer range 0 to 14;
	--     y         : integer range 0 to 14;
	--     number    : integer
	-- ) return sprite_color_t is

end arch;
