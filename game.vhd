-- game entity that inputs buttons and outputs state for vga

entity game is
	port(
		clk:   in    std_logic;
		btn:   in    std_logic_vector(9 downto 0); -- (on/off, menu, up, down, left, right, tnt, pickaxe, shovel, flag)
		red:   out   std_logic_vector(2457599 downto 0); -- red values for each pixel in the frame (0-255)
		green: out   std_logic_vector(2457599 downto 0); -- green values for each pixel in the frame (0-255)
		blue:  out   std_logic_vector(2457599 downto 0); -- blue values for each pixel in the frame (0-255)
	);
end game;

architecture arch of game is
	type block_type is (Bomb, Empty, Gold, Pickaxe, TNT, Monster, Door, Tunnel, Unbreakable, Boulder, Lives, Shield, Key);
	type block_array is array(260 downto 0) of block_type;
	type state_type is (Menu, Game, Pause, GameOver);
	signal game_state: std_logic_vector(260 downto 0) := (others => '0'); -- 9 by 29 blocks (1 or 0), whether a block has been interacted with
	signal flag_state: std_logic_vector(260 downto 0) := (others => '0'); -- game_state but for flagging
	signal block_types : block_array := (others => Empty); -- what type of block is at each location, default to empty
	signal player_x: integer range 0 to 28 := 0; -- x location of player (29 total)
	signal player_y: integer range 0 to 8 := 0; -- y location of player (9 total)
	signal player_dir: integer range 0 to 3 := 0; -- udlr direction of player facing
	signal tnt_count: integer range 0 to 10 := 0; -- inventory
	signal shovel_count: integer range 0 to 10 := 0; -- inventory
	signal lives_count: integer range 0 to 10 := 0; -- inventory
	signal shield_count: integer range 0 to 10 := 0; -- inventory
	signal tnt: signal := 0; -- if selected by button
	signal pickaxe: signal := 0; -- if selected by button
	signal shovel: signal := 0; -- if selected by button

	function can_move(location : integer) return boolean is
	begin
		return (block_types(location) = Empty and game_state(location) = '1') or
			block_types(location) = Lives or
			block_types(location) = Shield or
			block_types(location) = Key or
			block_types(location) = Pickaxe or
			block_types(location) = TNT or
			(block_types(location) = Monster and game_state(location) = '1') or
			block_types(location) = Gold or 
			(block_types(location) = Door and game_state(location) = '1') or
			(block_types(location) = Tunnel and game_state(location) = '1') or
			(block_types(location) = Boulder and game_state(location) = '1');
	end function;
begin
	process(btn)
	begin

		game_state(player_y * 29 + player_x) <= '1'; -- set block at player location to interacted with
		-- TODO more presetting, create arrays for levels

		if btn(0) = '1' then -- on/off button
			-- TODO
		if btn(1) = '1' then -- menu button
			-- TODO
		if btn(2) = '1' then -- up button
		    player_dir <= 0; -- up
			if player_y > 0 then
				
				if can_move((player_y-1) * 29 + player_x) then
					player_y <= player_y - 1;
					game_state((player_y-1) * 29 + player_x) <= '1'; -- remove block at new location
				end
			end if;
		if btn(3) = '1' then -- down button	
			player_dir <= 2; -- down
			if player_y < 8 then
				if can_move((player_y+1) * 29 + player_x) then
					player_y <= player_y + 1;
					game_state((player_y+1) * 29 + player_x) <= '1'; -- remove block at new location
				end if;
			end if;
		if btn(4) = '1' then -- left button
			player_dir <= 3; -- left
			if player_x > 0 then
				if can_move(player_y * 29 + (player_x-1)) then
					player_x <= player_x - 1;
					game_state(player_y * 29 + (player_x-1)) <= '1'; -- remove block at new location
				end if;
			end if;
		if btn(5) = '1' then -- right button	
			player_dir <= 1; -- right
			if player_x < 28 then
				if can_move(player_y * 29 + (player_x+1)) then
					player_x <= player_x + 1;
					game_state(player_y * 29 + (player_x+1)) <= '1'; -- remove block at new location
				end if;
			end if;
		if btn(6) = '1' then -- tnt button
			tnt <= tnt + 1;
		if btn(7) = '1' then -- pickaxe button
			pickaxe <= pickaxe + 1;
		if btn(8) = '1' then -- shovel button	
			shovel <= shovel + 1;
		if btn(9) = '1' then -- flag button
			case player_dir is
				when 0 => -- up
					if player_y > 0 then
						flag_state((player_y-1) * 29 + player_x) <= '1';
					end if;
				when 1 => -- right
					if player_x < 28 then
						flag_state(player_y * 29 + (player_x+1)) <= '1';
					end if;
				when 2 => -- down
					if player_y < 8 then
						flag_state((player_y+1) * 29 + player_x) <= '1';
					end if;
				when 3 => -- left
					if player_x > 0 then
						flag_state(player_y * 29 + (player_x-1)) <= '1';
					end if;
			end case;
	end process;	
)
end architecture;

	