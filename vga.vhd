library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;
library UNISIM;
use UNISIM.vcomponents.all;
library work;
use work.game_pkg.ALL;
use work.sprite_pkg.ALL;

-- Draws the game. The map and the sprites are in block RAM, which answers one
-- clock after it's asked, so each pixel goes through 4 stages, one clock each:
--   1. from hcount/vcount: which tile and which pixel inside it; ask the map RAM
--      for that tile
--   2. with the tile's contents: choose the sprite (or a plain color) and what
--      goes on top of it (a flag, a number, text); ask the sprite ROM
--   3. wait for the sprite ROM
--   4. the final color
-- hsync and vsync are delayed by the same amount so the picture lines up.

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
    -- The 8 external buttons (btn 2-9) connect their pin to GND when pressed,
    -- with the FPGA's internal pull-up (PULLUP in game.xdc) holding the pin
    -- high when released: they read '0' when pressed. The Cmod's own buttons
    -- (btn 0-1) read '1' when pressed. Flip the external ones here, so that
    -- everywhere else '1' means pressed.
    constant ACTIVE_LOW : std_logic_vector(9 downto 0) := "1111111100";
    signal btn_p : std_logic_vector(9 downto 0);   -- '1' = pressed, for every button

    signal clkfb : std_logic;
    signal clkfx : std_logic;
    signal hcount : unsigned(9 downto 0) := (others => '0');
    signal vcount : unsigned(9 downto 0) := (others => '0');
    signal blank : std_logic;
    signal frame : std_logic;

    -- which tile (and which pixel inside it) hcount/vcount are on. They count
    -- along with hcount/vcount, so no dividing by 15 is needed.
    signal tile_col : integer range 0 to 63 := 0;
    signal tile_row : integer range 0 to 31 := 0;
    signal sub_col  : integer range 0 to SPRITE_SIZE - 1 := 0;
    signal sub_row  : integer range 0 to SPRITE_SIZE - 1 := 0;

    -- sync, delayed to match the 4 pixel stages
    signal hsync_1, vsync_1 : std_logic := '1';   -- from hcount/vcount (stage 1)
    signal hsync_d, vsync_d : std_logic_vector(2 downto 0) := (others => '1');

    -- from the game
    signal gs : std_logic_vector(NUM_TILES-1 downto 0);
    signal view_addr  : integer range 0 to NUM_TILES-1;
    signal view_block : block_type;
    signal view_flag  : std_logic;
    signal view_count : integer range 0 to 15;   -- bombs around that tile
    signal player_x : integer;
    signal player_y : integer;
    signal player_dir : direction_type;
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
	signal cur_level : integer range 0 to NUM_LEVELS-1; -- the level being played (0 = level 1)
	signal won : std_logic; -- '1' after finishing the last level: show YOU WIN
	signal hurt : std_logic; -- '1' for a moment after a monster hits: the miner flashes red

	-- LEVEL n: in the gray area under the map, on the right
	constant LEVEL_TEXT : string(1 to 6) := "LEVEL ";
	constant LEVEL_X : integer := 500;
	constant LEVEL_Y : integer := 260;
	constant WIN_TEXT : string(1 to 9) := " YOU WIN ";

	-- GAME OVER: in the gray area under the map, centered, 2x letters
	-- (10x14), one every 16 pixels
	constant GAME_OVER_TEXT : string(1 to 9) := "GAME OVER";
	constant GAME_OVER_X : integer := 320 - (9 * 16) / 2;
	constant GAME_OVER_Y : integer := 320;

	-- Button tester (debug), in the gray area under the map. For each button:
	-- a label, a box that's green while the FPGA sees the pin high, and a
	-- digit that counts the presses the game registered (after debouncing).
	-- (The box is green while the button is pressed.)
	-- Set DEBUG_BUTTONS to false to hide it.
	constant DEBUG_BUTTONS : boolean := true;
	constant BTN_LABELS : string(1 to 10) := "OMUDLRTPSF";  -- on/off, menu, up, down, left, right, tnt, pickaxe, shovel, flag
	constant DBG_X : integer := 16;   -- one column every 32 pixels
	constant DBG_Y : integer := 260;
	type press_count_t is array(0 to 9) of integer range 0 to 9;
	signal press_seen  : std_logic_vector(9 downto 0);
	signal press_count : press_count_t := (others => 0);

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

    -- inventory bar: 7 slots of 85 pixels (the 6 items, then the flags left)
    constant HUD_X : integer := 10;
    constant HUD_Y : integer := 442;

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

    -- stage 1 results (for the pixel the RAM is reading the tile of)
    signal vis_1     : boolean := false;   -- visible, game on
    signal start_1   : boolean := false;   -- visible, game off: start screen
    signal x_1, y_1  : integer range 0 to 1023 := 0;
    signal sx_1, sy_1 : integer range 0 to SPRITE_SIZE - 1 := 0;
    signal dug_1     : std_logic := '0';
    signal player_1  : boolean := false;

    -- stage 2 results
    signal use_sprite_2 : boolean := false;        -- the color comes from the sprite ROM
    signal solid_2      : sprite_color_t := x"000"; -- otherwise this color
    signal bg_2         : sprite_color_t := x"000"; -- behind transparent sprite pixels
    signal top_2        : boolean := false;        -- something on top: a flag, a number
    signal top_color_2  : sprite_color_t := x"000";
    signal sprite_id_2  : integer range 0 to NUM_SPRITES - 1 := 0;
    signal sprite_x_2   : integer range 0 to SPRITE_SIZE - 1 := 0;
    signal sprite_y_2   : integer range 0 to SPRITE_SIZE - 1 := 0;
    signal red_2        : boolean := false;        -- the hurt miner: his pixels in red

    -- stage 3 results (stage 2, one clock later, next to the sprite ROM's answer)
    signal use_sprite_3 : boolean := false;
    signal solid_3      : sprite_color_t := x"000";
    signal bg_3         : sprite_color_t := x"000";
    signal top_3        : boolean := false;
    signal top_color_3  : sprite_color_t := x"000";
    signal pal_idx_3    : integer range 0 to 15;
    signal red_3        : boolean := false;

    component game is
        port(
            clk          : in std_logic;
            btn          : in std_logic_vector(9 downto 0);
            view_addr    : in  integer range 0 to NUM_TILES-1;
            view_block   : out block_type;
            view_flag    : out std_logic;
            view_count   : out integer range 0 to 15;
            game_state_o   : out std_logic_vector(NUM_TILES-1 downto 0);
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
			flags_left_o	 : out integer range 0 to 99;
			level_o		 : out integer range 0 to NUM_LEVELS-1;
			won_o		 : out std_logic;
			hurt_o		 : out std_logic
        );
    end component;

    component sprite_rom is
        port(
            clk       : in  std_logic;
            sprite_id : in  integer range 0 to NUM_SPRITES - 1;
            x         : in  integer range 0 to SPRITE_SIZE - 1;
            y         : in  integer range 0 to SPRITE_SIZE - 1;
            pal_idx   : out integer range 0 to 15
        );
    end component;

begin

    game_inst : game
	port map (
		clk             => clkfx,
		btn             => btn_p,
		view_addr       => view_addr,
		view_block      => view_block,
		view_flag       => view_flag,
		view_count      => view_count,
		game_state_o    => gs,
		player_x_o      => player_x,
		player_y_o      => player_y,
		player_dir_o    => player_dir,
		tnt_count_o     => tnt_count,
		pickaxe_count_o => pickaxe_count,
		lives_count_o   => lives_count,
		shield_count_o  => shield_count,
		key_count_o     => key_count,
		gold_count_o    => gold_count,
		onoff           => onoff,
		digging_o       => digging,
		dead_o          => dead,
		press_o         => press_seen,
		flags_left_o    => flags_left,
		level_o         => cur_level,
		won_o           => won,
		hurt_o          => hurt
	);

	sprites : sprite_rom
	port map (
		clk       => clkfx,
		sprite_id => sprite_id_2,
		x         => sprite_x_2,
		y         => sprite_y_2,
		pal_idx   => pal_idx_3
	);

	tx<='1';

	-- debug: LED 0 lights while the up button is pressed, LED 1 while down is.
	-- Press each button and check that only its own LED lights.
	btn_p <= btn xor ACTIVE_LOW;
	led(0) <= btn_p(2);
	led(1) <= btn_p(3);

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

			-- Tile counters, for the hcount/vcount values of the next clock.
			-- Columns restart where the map starts on each line; rows restart
			-- where the map starts in each frame.
			if hcount = to_unsigned(GRID_START_X - 1, 10) then
				tile_col <= 0;
				sub_col <= 0;
			elsif sub_col = SPRITE_SIZE - 1 then
				sub_col <= 0;
				if tile_col < 63 then tile_col <= tile_col + 1; end if;
			else
				sub_col <= sub_col + 1;
			end if;
			if hcount >= to_unsigned(799, 10) then   -- vcount moves to the next line
				if vcount = to_unsigned(GRID_START_Y - 1, 10) then
					tile_row <= 0;
					sub_row <= 0;
				elsif sub_row = SPRITE_SIZE - 1 then
					sub_row <= 0;
					if tile_row < 31 then tile_row <= tile_row + 1; end if;
				else
					sub_row <= sub_row + 1;
				end if;
			end if;

			-- button tester: count each registered press (0-9, then 0 again)
			for i in 0 to 9 loop
				if press_seen(i) = '1' then
					if press_count(i) = 9 then press_count(i) <= 0;
					else press_count(i) <= press_count(i) + 1; end if;
				end if;
			end loop;

			-- Sync, blank and frame
			if (hcount>=to_unsigned(656,10)) and
				(hcount<=to_unsigned(751,10)) then
				hsync_1<='0';
			else
				hsync_1<='1';
			end if;
			if (vcount>=to_unsigned(490,10)) and
				(vcount<=to_unsigned(491,10)) then
				vsync_1<='0';
			else
				vsync_1<='1';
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

			-- delay sync by 3 more clocks, to line up with the colors (stage 4)
			hsync_d <= hsync_d(1 downto 0) & hsync_1;
			vsync_d <= vsync_d(1 downto 0) & vsync_1;
		end if;
	end process;
	hsync <= hsync_d(2);
	vsync <= vsync_d(2);

	------------------------------------------------------------------
	-- Stage 1: which tile; the map RAM gets its address now
	------------------------------------------------------------------
	-- the tile hcount/vcount are on (0 when outside the map: not drawn anyway)
	view_addr <= tile_row * MAP_W + tile_col when tile_col < MAP_W and tile_row < MAP_H else 0;

	stage1 : process(clkfx)
	begin
		if rising_edge(clkfx) then
			-- visible area, from hcount/vcount themselves (blank is one clock behind them)
			vis_1 <= hcount < 640 and vcount < 480 and onoff = '1';
			start_1 <= hcount < 640 and vcount < 480 and onoff = '0';
			x_1 <= to_integer(hcount);
			y_1 <= to_integer(vcount);
			sx_1 <= sub_col;
			sy_1 <= sub_row;
			dug_1 <= gs(view_addr);
			player_1 <= tile_col = player_x and tile_row = player_y;
		end if;
	end process;

	------------------------------------------------------------------
	-- Stage 2: the tile's contents are out of the map RAM; choose what to
	-- draw, and ask the sprite ROM for the pixel
	------------------------------------------------------------------
	stage2 : process(clkfx)
		variable x, y        : integer range 0 to 1023;
		variable sx, sy      : integer range 0 to 1023;  -- position inside a block
		variable cell        : integer range 0 to 63;    -- which letter / picture / button
		variable item_idx    : integer range 0 to 7;
		variable item_x      : integer range 0 to 127;
		variable sprite_id   : integer range 0 to NUM_SPRITES - 1;
		variable sprite_x    : integer range 0 to 14;
		variable sprite_y    : integer range 0 to 14;
		variable count_val   : integer range 0 to 99;
		variable use_sprite  : boolean;
		variable top         : boolean;
		variable top_color   : sprite_color_t;
		variable solid       : sprite_color_t;
		variable bg          : sprite_color_t;
		variable flag_px     : integer range 0 to 15;
		variable red_px      : boolean;
	begin
		if rising_edge(clkfx) then
			solid := x"000";
			bg := x"000";
			use_sprite := false;
			top := false;
			top_color := x"000";
			red_px := false;
			sprite_id := 0;
			sprite_x := 0;
			sprite_y := 0;
			x := x_1;
			y := y_1;

			if vis_1 then
				if y >= 420 then
					----------------------------------------------------------
					-- inventory bar: 7 slots of 85 pixels: the 6 items, then
					-- the flags left. Brown background across the entire bar.
					----------------------------------------------------------
					solid := SPRITE_PALETTE(7);

					if x >= HUD_X and x < HUD_X + 7 * 85 and y >= HUD_Y and y < HUD_Y + 15 then
						sx := x - HUD_X;
						-- which slot (0-6), and x inside it
						if sx < 85 then     item_idx := 0; item_x := sx;
						elsif sx < 170 then item_idx := 1; item_x := sx - 85;
						elsif sx < 255 then item_idx := 2; item_x := sx - 170;
						elsif sx < 340 then item_idx := 3; item_x := sx - 255;
						elsif sx < 425 then item_idx := 4; item_x := sx - 340;
						elsif sx < 510 then item_idx := 5; item_x := sx - 425;
						else                item_idx := 6; item_x := sx - 510;
						end if;

						case item_idx is
							when 0 => sprite_id := GOLD_SPRITE;    count_val := gold_count;
							when 1 => sprite_id := SHIELD_SPRITE;  count_val := shield_count;
							when 2 => sprite_id := TNT_SPRITE;     count_val := tnt_count;
							when 3 => sprite_id := PICKAXE_SPRITE; count_val := pickaxe_count;
							when 4 => sprite_id := LIFE_SPRITE;    count_val := lives_count;
							when 5 => sprite_id := KEY_SPRITE;     count_val := key_count;
							when others => sprite_id := FLAG_SPRITE; count_val := flags_left;  -- flags you can still place
						end case;

						if item_x < 15 then
							-- the 15x15 icon, on the brown bar
							use_sprite := true;
							sprite_x := item_x;
							sprite_y := y - HUD_Y;
							bg := SPRITE_PALETTE(7);
						elsif item_x >= 20 and item_x < 35 then
							-- tens digit of the count
							if big_char_on(digit_char(count_val / 10), item_x - 20, y - HUD_Y) then
								solid := SPRITE_PALETTE(10);
							end if;
						elsif item_x >= 35 and item_x < 50 then
							-- ones digit of the count
							if big_char_on(digit_char(count_val mod 10), item_x - 35, y - HUD_Y) then
								solid := SPRITE_PALETTE(10);
							end if;
						end if;
					end if;

				elsif (x < GRID_START_X) or (x >= GRID_START_X + MAP_W * SPRITE_SIZE) or
				      (y < GRID_START_Y) or (y >= GRID_START_Y + MAP_H * SPRITE_SIZE) then
					----------------------------------------------------------
					-- Gray border (and, under the map, the button tester and
					-- GAME OVER)
					----------------------------------------------------------
					solid := x"888";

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
								solid := x"FFF";
							end if;
						elsif sy >= 18 and sy < 34 and sx < 16 then
							-- box: green while the pin is high, dark gray otherwise
							if btn_p(cell) = '1' then solid := x"0F0"; else solid := x"444"; end if;
						elsif sy >= 38 then
							-- how many presses the game registered (0-9, wraps)
							if font_on(digit_char(press_count(cell)), sx / 2, (sy - 38) / 2) then
								solid := x"FF0";
							end if;
						end if;
					end if;

					-- LEVEL n, on the right (2x letters, one every 16 pixels)
					if y >= LEVEL_Y and y < LEVEL_Y + 14 and x >= LEVEL_X and x < LEVEL_X + 7 * 16 then
						sx := x - LEVEL_X;
						cell := sx / 16;
						if cell < 6 then
							if font_on(LEVEL_TEXT(cell + 1), (sx mod 16) / 2, (y - LEVEL_Y) / 2) then
								solid := x"FFF";
							end if;
						elsif font_on(digit_char(cur_level + 1), (sx mod 16) / 2, (y - LEVEL_Y) / 2) then
							solid := x"FFF";
						end if;
					end if;

					-- YOU WIN in green, where GAME OVER would go, after the last level
					if won = '1' and y >= GAME_OVER_Y and y < GAME_OVER_Y + 14 and
					   x >= GAME_OVER_X and x < GAME_OVER_X + 9 * 16 then
						sx := x - GAME_OVER_X;
						if font_on(WIN_TEXT(sx / 16 + 1), (sx mod 16) / 2, (y - GAME_OVER_Y) / 2) then
							solid := x"0F0";
						end if;
					end if;

					-- GAME OVER in red under the map once the player has died
					if dead = '1' and y >= GAME_OVER_Y and y < GAME_OVER_Y + 14 and
					   x >= GAME_OVER_X and x < GAME_OVER_X + 9 * 16 then
						sx := x - GAME_OVER_X;
						if font_on(GAME_OVER_TEXT(sx / 16 + 1), (sx mod 16) / 2, (y - GAME_OVER_Y) / 2) then
							solid := x"F00";
						end if;
					end if;

				else
					----------------------------------------------------------
					-- the map
					----------------------------------------------------------
					sprite_x := sx_1;
					sprite_y := sy_1;

					if player_1 then
						-- shoveling (for a moment after the shovel button) or standing
						case player_dir is
							when UP =>
								if digging = '1' then sprite_id := MINER_UP_SHOVEL; else sprite_id := MINER_UP_IDLE; end if;
							when DOWN =>
								if digging = '1' then sprite_id := MINER_DOWN_SHOVEL; else sprite_id := MINER_DOWN_IDLE; end if;
							when RIGHT =>
								if digging = '1' then sprite_id := MINER_RIGHT_SHOVEL; else sprite_id := MINER_RIGHT_IDLE; end if;
							when LEFT =>
								-- the right-facing sprites, mirrored
								if digging = '1' then sprite_id := MINER_RIGHT_SHOVEL; else sprite_id := MINER_RIGHT_IDLE; end if;
								sprite_x := 14 - sx_1;
						end case;
						red_px := hurt = '1';   -- just hit by a monster: flash red

					-- Bombs and monsters are hidden until dug
					elsif view_block = Bomb or view_block = Monster then
						if dug_1 = '1' then sprite_id := block_sprite(view_block);
						else sprite_id := EMPTY_SPRITE; end if;

					-- Doors and tunnels are always visible
					elsif view_block = Door or view_block = Tunnel then
						sprite_id := block_sprite(view_block);

					-- Empty tiles must be dug before showing the floor/numbers
					elsif view_block = Empty then
						if dug_1 = '1' then sprite_id := FLOOR_SPRITE;
						else sprite_id := EMPTY_SPRITE; end if;

					-- Items and other special blocks are visible until dug
					else
						if dug_1 = '1' then sprite_id := FLOOR_SPRITE;
						else sprite_id := block_sprite(view_block); end if;
					end if;

					use_sprite := true;
					bg := SPRITE_PALETTE(5);  -- the floor color, behind transparent pixels

					-- the bomb count on dug floor tiles (white)
					if (sprite_id = FLOOR_SPRITE or ((view_block = Gold or view_block = Key or view_block = Pickaxe or view_block = TNT or view_block = Shield or view_block = Lives) and (dug_1 = '1'))) and view_count >= 1 and view_count <= 8 then
						if big_char_on(digit_char(view_count), sx_1, sy_1) then
							top := true;
							top_color := SPRITE_PALETTE(2);
						end if;
					end if;

					-- a flag on an undug tile is drawn on top of it: where the
					-- flag sprite is transparent, the tile shows through
					if not player_1 and view_flag = '1' and dug_1 = '0' then
						flag_px := ROM(FLAG_SPRITE * SPRITE_SIZE * SPRITE_SIZE + sy_1 * SPRITE_SIZE + sx_1);
						if flag_px /= 0 then
							top := true;
							top_color := SPRITE_PALETTE(flag_px);
						end if;
					end if;
				end if;

			elsif start_1 then
				----------------------------------------------------------
				-- Start screen, while the game is off (before the start
				-- button, and after the menu button)
				----------------------------------------------------------
				solid := SPRITE_PALETTE(6);  -- dark brown background

				if y < 15 or y >= 465 then
					-- a row of unmined stone along the top and the bottom
					sx := x mod 16;
					if y < 15 then sy := y; else sy := y - 465; end if;
					if sx < 15 then
						use_sprite := true;
						sprite_id := EMPTY_SPRITE;
						sprite_x := sx;
						sprite_y := sy;
						bg := SPRITE_PALETTE(6);
					else
						solid := SPRITE_PALETTE(3);  -- dark line between the stones
					end if;

				elsif y >= TITLE_Y and y < TITLE_Y + 28 and x >= TITLE_X and x < TITLE_X + 11 * 32 then
					-- MINESWEEPER: 4x letters (20x28), one every 32 pixels
					sx := x - TITLE_X;
					sy := y - TITLE_Y;
					if font_on(TITLE_TEXT(sx / 32 + 1), (sx mod 32) / 4, sy / 4) then
						solid := SPRITE_PALETTE(9);  -- yellow
					end if;

				elsif y >= SUB_Y and y < SUB_Y + 14 and x >= SUB_X and x < SUB_X + 9 * 16 then
					-- ADVENTURE: 2x letters (10x14), one every 16 pixels
					sx := x - SUB_X;
					sy := y - SUB_Y;
					if font_on(SUB_TEXT(sx / 16 + 1), (sx mod 16) / 2, sy / 2) then
						solid := SPRITE_PALETTE(5);  -- light gray
					end if;

				elsif y >= PICS_Y and y < PICS_Y + 60 and x >= PICS_X and x < PICS_X + 3 * 64 then
					-- a bomb, the miner and gold, each sprite drawn 4x (60x60)
					sx := x - PICS_X;
					sy := y - PICS_Y;
					cell := sx / 64;
					if (sx mod 64) / 4 < 15 then
						case cell is
							when 0 => sprite_id := BOMB_SPRITE;
							when 1 => sprite_id := MINER_DOWN_IDLE;
							when others => sprite_id := GOLD_SPRITE;
						end case;
						use_sprite := true;
						sprite_x := (sx mod 64) / 4;
						sprite_y := sy / 4;
						bg := SPRITE_PALETTE(6);
					end if;

				elsif y >= PRESS_Y and y < PRESS_Y + 14 and x >= PRESS_X and x < PRESS_X + 11 * 16 then
					-- PRESS START: 2x letters, blinking (on for 32 frames, off for 32)
					sx := x - PRESS_X;
					sy := y - PRESS_Y;
					if frame_count(5) = '0' and font_on(PRESS_TEXT(sx / 16 + 1), (sx mod 16) / 2, sy / 2) then
						solid := SPRITE_PALETTE(2);  -- white
					end if;
				end if;
			end if;

			use_sprite_2 <= use_sprite;
			solid_2 <= solid;
			bg_2 <= bg;
			top_2 <= top;
			top_color_2 <= top_color;
			sprite_id_2 <= sprite_id;   -- to the sprite ROM
			sprite_x_2 <= sprite_x;
			sprite_y_2 <= sprite_y;
			red_2 <= red_px;
		end if;
	end process;

	------------------------------------------------------------------
	-- Stage 3: the sprite ROM is reading; carry the rest along
	-- Stage 4: the final color
	------------------------------------------------------------------
	stage34 : process(clkfx)
		variable pixval : sprite_color_t;
	begin
		if rising_edge(clkfx) then
			use_sprite_3 <= use_sprite_2;
			solid_3 <= solid_2;
			bg_3 <= bg_2;
			top_3 <= top_2;
			top_color_3 <= top_color_2;
			red_3 <= red_2;

			if top_3 then
				pixval := top_color_3;         -- a flag or a number, on top
			elsif not use_sprite_3 then
				pixval := solid_3;
			elsif pal_idx_3 = 0 then
				pixval := bg_3;                -- transparent
			elsif red_3 then
				pixval := x"F00";              -- the hurt miner, in red
			else
				pixval := SPRITE_PALETTE(pal_idx_3);
			end if;

			-- Output RGB (the top 2 bits of each 4-bit color)
			red   <= pixval(11 downto 10);
			green <= pixval(7 downto 6);
			blue  <= pixval(3 downto 2);
		end if;
	end process;

end arch;
